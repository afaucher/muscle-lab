"""Cut the separate bones out of a CT scan.

python anatomy/tools/from_ct.py <snapping_turtle|alligator> <the scan's zip> <work folder> [part of a bone name]

1. Stack the slices. 2. Split: each bone's dense core is found first, then grown outward as the density limit falls;
cores that meet at a joint stay apart. 3. Join and name the pieces from ct_names.json (done by eye).
4. Surface at the `surface` density, inner hollows filled, thinned until 95% is within `goal_mm`.
Writes anatomy/bones/<animal>/*.ply (metres; x forward, y left, z up; all bones in place) and bones.json there.
"""
import sys,os,io,json,struct,zipfile,subprocess,tempfile,hashlib,concurrent.futures as cf
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components as cc
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import from_scans as fs
LONG={b"OB",b"OW",b"OF",b"SQ",b"UT",b"UN",b"UC",b"UR",b"OD",b"OL"}
def dicom(b):
    "the fields of one uncompressed little-endian slice"
    p=132 if b[128:132]==b"DICM" else 0; d={}; ts="1.2.840.10008.1.2.1" if p else "1.2.840.10008.1.2"
    def head(p,ex):
        t=struct.unpack("<HH",b[p:p+4])
        if not ex: return t,struct.unpack("<I",b[p+4:p+8])[0],p+8
        if b[p+4:p+6] in LONG: return t,struct.unpack("<I",b[p+8:p+12])[0],p+12
        return t,struct.unpack("<H",b[p+6:p+8])[0],p+8
    def seq(p,ex):
        while True:
            g,e,l=struct.unpack("<HHI",b[p:p+8]); p+=8
            if (g,e)==(0xfffe,0xe0dd): return p
            if l!=0xffffffff: p+=l; continue
            while struct.unpack("<HH",b[p:p+4])!=(0xfffe,0xe00d): _,l,p=head(p,ex); p=seq(p,ex) if l==0xffffffff else p+l
            p+=8
    while p<len(b)-8:
        ex=b[p:p+2]==b"\2\0" or ts!="1.2.840.10008.1.2"; t,l,p=head(p,ex)
        if l==0xffffffff:
            if t==(0x7fe0,0x10): raise ValueError("compressed slice "+ts)
            p=seq(p,ex); continue
        if t==(2,0x10): ts=b[p:p+l].strip(b"\0 ").decode()
        d[t]=b[p:p+l]; p+=l
    return d
def text(d,*t): return d.get(t,b"").decode("latin1").strip("\0 ")
def nums(d,*t): return [float(x) for x in text(d,*t).split("\\")]
def stack(path,c):
    z=zipfile.ZipFile(path)
    if c.get("inner_zip"): z=zipfile.ZipFile(io.BytesIO(z.read(c["inner_zip"])))
    L=[]
    for i in z.infolist():
        if i.is_dir() or i.file_size<20000 or not i.filename.startswith(c["folder"]): continue
        d=dicom(z.read(i))
        if text(d,0x20,0x11)!=c["series"]: continue
        R,C=(struct.unpack("<H",d[0x28,k][:2])[0] for k in(0x10,0x11)); sg=struct.unpack("<H",d[0x28,0x103][:2])[0]
        a=np.frombuffer(d[0x7fe0,0x10][:R*C*2],"<i2" if sg else "<u2").reshape(R,C).astype(np.float32)*nums(d,0x28,0x1053)[0]+nums(d,0x28,0x1052)[0]
        assert nums(d,0x20,0x37)==[1,0,0,0,1,0]; L.append((nums(d,0x20,0x32),a,nums(d,0x28,0x30)))
    L.sort(key=lambda l:l[0][2]); h=np.diff([l[0][2] for l in L]); assert np.ptp(h)<.01,"uneven slices"
    return np.clip(np.stack([l[1] for l in L]),-1024,8000).astype(np.int16),np.array([h.mean(),*L[0][2]]),np.array(L[0][0][::-1])
def touching(L,V):
    P=[];D=[]
    for ax in range(3):
        a=[slice(None)]*3; b=[slice(None)]*3; a[ax]=slice(1,None); b[ax]=slice(None,-1); a=tuple(a); b=tuple(b); x=L[a]; y=L[b]; q=(x!=y)&(x>0)&(y>0)
        P.append(np.sort(np.stack([x[q],y[q]],1),1)); D.append(np.minimum(V[a][q],V[b][q]))
    P=np.vstack(P); D=np.concatenate(D); u,i=np.unique(P,axis=0,return_inverse=True); n=np.bincount(i); return u,n,np.bincount(i,D)/n
def split(V,low=330,stand=200,least=60,top=1100,wide=.45,dense=620):
    """low: density where bone ends. stand: how far a core must stand out to count as its own bone. least: smallest piece, in voxels.
    wide, dense: pieces sharing a face this large and this dense are one bone."""
    m=V>low; l,_=nd.label(m); c=np.bincount(l.ravel()); k=c>=150; k[0]=0; m=k[l]; del l
    bb=tuple(slice(max(0,s.start-2),s.stop+2) for s in nd.find_objects(m.astype(np.uint8))[0]); m=m[bb]; V=nd.gaussian_filter(V[bb].astype(np.float32),.45); V[~m]=-1000
    sh=V.shape; L=np.zeros(V.size,np.int32); st=[sh[1]*sh[2],-sh[1]*sh[2],sh[2],-sh[2],1,-1]; birth=[0]; nl=1
    for t in [*range(top,low,-50),low]:
        c,n=nd.label(V>t); c=c.ravel(); idx=np.flatnonzero(c); ci=c[idx]; li=L[idx]
        def pairs(li): h=li>0; p=np.unique(np.stack([ci[h],li[h]],1),axis=0) if h.any() else np.zeros((0,2),int); return p,np.bincount(p[:,0],minlength=n+1)
        P,cnt=pairs(li); sz=np.bincount(L,minlength=nl); B=np.array(birth); mp=np.arange(nl)
        for k in np.flatnonzero(cnt>1): a=P[P[:,0]==k,1]; s=sz[a]; mp[a[(((B[a]-t)<stand)|(s<least))&(a!=a[np.argmax(s)])]]=0
        if (mp!=np.arange(nl)).any(): L=mp[L].astype(np.int32); li=L[idx]; P,cnt=pairs(li)
        one=np.zeros(n+1,np.int32); s=cnt[P[:,0]]==1; one[P[s,0]]=P[s,1]; new=np.flatnonzero((cnt==0)&(np.bincount(ci,minlength=n+1)>=12))
        for k in new[new>0]: one[k]=nl; birth.append(t); nl+=1
        f=li==0; L[idx[f]]=one[ci[f]]; todo=idx[(L[idx]==0)&(cnt[ci]>1)]
        while len(todo):
            w=np.zeros(len(todo),np.int32)
            for d in st: w=np.where(w==0,L[np.clip(todo+d,0,L.size-1)],w)
            g=w>0
            if not g.any(): break
            L[todo[g]]=w[g]; todo=todo[~g]
    def order(L): s=np.bincount(L.ravel()); s[0]=0; q=np.argsort(-s,kind="stable"); q=q[s[q]>=least]; o=np.zeros(len(s),np.int32); o[q]=np.arange(1,len(q)+1); return o[L]
    L=order(L.reshape(sh))
    for _ in range(12):
        s=np.bincount(L.ravel()); u,n,d=touching(L,V); r=n/np.minimum(s[u[:,0]],s[u[:,1]])**(2/3); j=((r>wide)&(d>dense))|((r>.12)&(np.minimum(s[u[:,0]],s[u[:,1]])<150))
        if not j.any(): break
        w=cc(coo_matrix((np.ones(j.sum()),(u[j,0],u[j,1])),shape=(len(s),)*2),directed=False)[1]+1; w[0]=0; L=w[L]
    return order(L).astype(np.int16),np.array([b.start for b in bb])
def nets(F,h,o):
    "closed surface where F crosses zero: one point per cell it passes through"
    I=F>0; O=np.array([(i,j,k) for i in(0,1) for j in(0,1) for k in(0,1)]); n=F.shape; c=[I[i:n[0]-1+i,j:n[1]-1+j,k:n[2]-1+k] for i,j,k in O]; cut=np.any(c,0)&~np.all(c,0); C=np.argwhere(cut); num=np.full(cut.shape,-1); num[cut]=np.arange(len(C)); S=np.zeros((len(C),3)); W=np.zeros(len(C))
    for a in O:
        for d in range(3):
            if a[d]: continue
            b=a.copy(); b[d]=1; x=F[tuple((C+a).T)]; y=F[tuple((C+b).T)]; m=(x>0)!=(y>0); w=np.where(m,x/np.where(m,x-y,1),0); S+=m[:,None]*(a+w[:,None]*(b-a)); W+=m
    X=(C+S/W[:,None])*h+o; Q=[]
    for d in range(3):
        u,w=np.eye(3,dtype=int)[[(d+1)%3,(d+2)%3]]; e=np.argwhere(np.diff(I.astype(np.int8),axis=d)!=0); e=e[(e>0).all(1)]; q=np.stack([num[tuple((e-k).T)] for k in(u+w,w,0*u,u)],1); up=~I[tuple(e.T)]; q[~up]=q[~up][:,::-1]; Q+=[q[:,[0,1,2]],q[:,[0,2,3]]]
    return X,np.concatenate(Q)
def volume(v,f): return float((np.cross(v[f[:,0]],v[f[:,1]])*v[f[:,2]]).sum()/6)
def surface(V,L,ids,h,o,at,ball):
    m=np.isin(L,ids); pad=int(np.ceil(3*ball/h.min()))+3; s=nd.find_objects(m.astype(np.uint8))[0]
    b=tuple(slice(max(0,a.start-2),a.stop+2) for a in s); m=np.pad(m[b],pad); other=np.pad((L[b]>0),pad)&~m; v=np.pad(V[b].astype(np.float32),pad,mode="edge"); edge=np.pad(np.ones([q.stop-q.start if q.stop<=n else n-q.start for q,n in zip(b,L.shape)],bool),pad)
    v=nd.gaussian_filter(v,.45)-at; near=nd.binary_dilation(m,iterations=2); v[~near]=-300; v[other]=np.minimum(-np.abs(v[other]),-60); v[~edge]=-300; v=np.clip(v,-600,600)
    # fill what a ball this size cannot roll into: marrow space and small vessel holes
    out,_=nd.label(nd.distance_transform_edt(v<=0,sampling=h)>ball); solid=nd.distance_transform_edt(out!=out[0,0,0],sampling=h)>ball+h.max(); v[solid]=np.maximum(v[solid],300)
    q,k=nd.label(v>0); c=np.bincount(q.ravel()); c[0]=0; v[(q>0)&(c[q]<max(20,.02*c.max()))]=-60
    x,f=nets(v,h,o+(np.array([a.start for a in b])-pad)*h); return x,f,int((c>=max(20,.02*c.max())).sum())
def one(a):
    W,name,ids,c,out=a; z=np.load(W+"/cut.npz"); V=np.load(W+"/scan.npy",mmap_mode="r"); L=z["L"]; o=z["off"]; h=z["h"]; V=V[tuple(slice(p,p+n) for p,n in zip(o,L.shape))]
    m=np.isin(L,ids); touch=[t for t,q in(("first slice",m[0].any() and o[0]==0),("last slice",m[-1].any() and o[0]+L.shape[0]==z["n"][0]),("side of the picture",m[:,:,[0,-1]].any() or m[:,[0,-1]].any())) if q]
    v,f,parts=surface(V,L,ids,h,z["first"]+o*h,c["surface"],c["ball_mm"])          # z, y, x of the scanner
    A=np.array(c["axes"],float); v=v@A.T; f=f if np.linalg.det(A)*-1>0 else f[:,::-1]          # x forward, y left, z up (mm)
    if volume(v,f)<0: f=f[:,::-1]
    v=v-c["origin_mm"]; rng=np.random.default_rng(0); n0=max(200,int(fs.area(v,f).sum()/c["mm2_per_face"])); K=[int(n0*k) for k in(1,1.6,2.5,4,7)]; mid=v.mean(0)
    with tempfile.TemporaryDirectory() as T:
        g=fs.down(v-mid,f,150000,4); np.savez(T+"/i.npz",v=g[0],f=g[1]); subprocess.run([fs.BLENDER,"-b","--factory-startup","-P",fs.HERE+"/tools/decimate_blender.py","--",T+"/i.npz",T+"/o.npz",*map(str,K)],check=True,capture_output=True); q=dict(np.load(T+"/o.npz"))
    for k in K:
        x,g=fs.tidy(q[f"v{k}"]+mid,q[f"f{k}"].astype(np.int64)); p=fs.sample(v,f,20000,rng)[0]; d=fs.dist(p,x,g,rng,80000)
        if np.percentile(d,95)<=c["goal_mm"]: break
    fs.write(f"{out}/{name}.ply",x*.001,g,c["credit"]); w=x-x.mean(0); ax=np.linalg.svd(w,full_matrices=False)[2]; _,n=fs.edges(g)
    r=dict(bone=name,faces=len(g),bytes=os.path.getsize(f"{out}/{name}.ply"),length_mm=round(float(np.ptp(w@ax[0])),1),volume_cm3=round(abs(volume(x,g))/1000,3),middle_m=[round(float(t),5) for t in (x.max(0)+x.min(0))/2000],off_scan_mm=dict(p95=round(float(np.percentile(d,95)),3),max=round(float(d.max()),2)),pieces=parts,open_edges=int((n==1).sum()))
    if touch: r["cut_off_at"]=touch
    return r
if __name__=="__main__":
    who,src,W=sys.argv[1:4]; only=sys.argv[4] if len(sys.argv)>4 else ""; c=json.load(open(fs.HERE+"/tools/ct_names.json"))[who]; os.makedirs(W,exist_ok=True); out=f"{fs.HERE}/bones/{who}"
    if not os.path.exists(W+"/cut.npz"):
        V,h,first=stack(src,c); y=c.get("rows",[0,V.shape[1]]); V=V[:,y[0]:y[1]]; first=first+[0,y[0]*h[1],0]; np.save(W+"/scan.npy",V); L,off=split(V,**c["split"]); np.savez(W+"/cut.npz",L=L,off=off,h=h,first=first,n=V.shape)
    assert hashlib.md5(np.load(W+"/cut.npz")["L"].astype("<i2").tobytes()).hexdigest()==c["pieces_md5"],"the split came out differently, so the piece numbers in ct_names.json do not fit"
    R=[]
    with cf.ProcessPoolExecutor(5) as x:
        for r in x.map(one,[(W,n,i,c,out) for n,i in c["bones"].items() if only in n]): R.append(r); print(r["bone"],r["faces"],r["length_mm"],r["off_scan_mm"],"pieces",r["pieces"],r.get("cut_off_at",""),flush=True)
    if not only: json.dump(dict(species=who,source=c["source"],licence="CC0",axes="x forward, y left, z up; metres; every bone where it lay in the scan",origin=c["origin_note"],bones=R),open(out+"/bones.json","w",newline="\n"),indent=1)
