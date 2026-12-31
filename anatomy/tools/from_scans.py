"""Turn full bone scans into light meshes and measure what was lost.

python anatomy/tools/from_scans.py <folder with manifest.json> [part of a species or bone name]

Reads the scans listed in manifest.json, writes anatomy/bones/<species>/<bone>.ply (metres, in the
scan's own axes) and one record per bone in <folder>/results/.
A bone starts at the human mesh's face count and gets more, up to 4 times, until the surface is close enough.
"""
import sys,os,json,subprocess,tempfile,concurrent.futures as cf
import numpy as np
from scipy.spatial import cKDTree
from scipy import ndimage as ndi
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components as cc
import fast_simplification as fs
BLENDER=os.environ.get("BLENDER",r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe")
HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HUMAN={"femur":"femur_r","tibia":"tibia_r","fibula":None,"humerus":"humerus_r","radius":"radius_r","ulna":"ulna_r","talus":"talus_r","mc1":"firstmc_r","mc2":"secondmc_r","mc3":"thirdmc_r","mc4":"fourthmc_r","mc5":"fifthmc_r"}
HUMAN.update({k:k+"_r" for k in("capitate","hamate","lunate","pisiform","scaphoid","trapezium","trapezoid","triquetrum")})
# bones the human file only has joined to others: the count used instead
OTHER={"cranium":20000,"mandible":6000,"fibula":1000,"calcaneus":1500}
GOAL_MM={"cranium":0.8,"mandible":0.5};GOAL=0.25   # 95% of the surface within this
def faces_of(p):
    with open(p,"rb") as f:
        for l in f:
            if l.startswith(b"element face"): return int(l.split()[2])
def start_count(b):
    h=HUMAN.get(b); return faces_of(f"{HERE}/species/human/meshes/{h}.ply") if h else OTHER.get(b,600)
def read(p):
    raw=open(p,"rb").read(); i=raw.index(b"end_header\n")+11; head=raw[:i].decode().split("\n")
    assert "format ascii 1.0" in head,p
    nv=nf=nc=0
    for l in head:
        w=l.split()
        if w[:2]==["element","vertex"]: nv=int(w[2]); cur="v"
        elif w[:2]==["element","face"]: nf=int(w[2]); cur="f"
        elif w[:1]==["property"] and cur=="v": nc+=1
    a=np.fromstring(raw[i:],sep=" "); v=a[:nv*nc].reshape(nv,nc)[:,:3]; f=a[nv*nc:]
    assert len(f)==4*nf and (f[::4]==3).all(),("not all triangles",p)
    return v.copy(),f.reshape(nf,4)[:,1:].astype(np.int64)
def weld(v,f):
    q=np.round(v*1e5).astype(np.int64).astype(np.uint64); k=q[:,0]*np.uint64(0x9E3779B97F4A7C15)+q[:,1]*np.uint64(0xC2B2AE3D27D4EB4F)+q[:,2]*np.uint64(0x165667B19E3779F9)
    _,i,j=np.unique(k,return_index=True,return_inverse=True); f=j.ravel()[f]
    f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])]; return v[i],f
def area(v,f): return .5*np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1)
def edges(f): e=np.sort(np.r_[f[:,:2],f[:,1:],f[:,[2,0]]],1).astype(np.int64); u,c=np.unique(e[:,0]<<32|e[:,1],return_counts=True); return np.c_[u>>32,u&0xffffffff],c
def tidy(v,f): u,g=np.unique(f,return_inverse=True); return v[u],g.reshape(-1,3)
def outer(v,f,r=1.0,deep=1.0):
    """These are CT scans, with marrow space and spongy bone inside. Keep the faces a ball of radius r (mm)
    can come within `deep` of when it rolls in from outside; then drop loose crumbs."""
    rng=np.random.default_rng(1); h=.4 if np.prod(np.ptp(v,axis=0))<2.5e6 else .55; lo=v.min(0)-4*r; n=np.ceil((v.max(0)+4*r-lo)/h).astype(int)+1
    P=np.r_[v,sample(v,f,int(area(v,f).sum()/h**2*5),rng)[0]]; g=np.ones(n,bool); g[tuple(((P-lo)/h).round().astype(int).T)]=False
    free=ndi.distance_transform_edt(g).astype(np.float32)*h>r; l,_=ndi.label(free); far=ndi.distance_transform_edt(l!=l[0,0,0]).astype(np.float32)*h
    c=v[f].mean(1); keep=far[tuple(((c-lo)/h).round().astype(int).T)]<=r+deep; inside=1-area(v,f[keep]).sum()/area(v,f).sum()
    f=f[keep]; e,_=edges(f); k,l=cc(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(v),)*2),directed=False)
    a=np.bincount(l[f[:,0]],area(v,f),k); big=a>=.004*a.sum()
    return *tidy(v,f[big[l[f[:,0]]]]),float(inside),int(big.sum())
def skin(v,f,r=.8,h=.45):
    """A closed outer skin for porous bones (bird vertebrae) that will not thin cleanly: roll a ball of radius r (mm) round
    the bone, put a surface where it touches. Gaps narrower than the ball are bridged."""
    rng=np.random.default_rng(1); lo=v.min(0)-5*r; n=np.ceil((v.max(0)+5*r-lo)/h).astype(int)+1; P=np.r_[v,sample(v,f,int(area(v,f).sum()/h**2*8),rng)[0]]
    g=np.ones(n,bool); g[tuple(((P-lo)/h).round().astype(int).T)]=False; l,_=ndi.label(ndi.distance_transform_edt(g)*h>r); s=ndi.gaussian_filter((ndi.distance_transform_edt(l!=l[0,0,0])*h-r).astype(np.float32),.7)
    # one point per cell the surface passes through, one square per grid edge it cuts
    I=s>0; O=np.array([(i,j,k) for i in(0,1) for j in(0,1) for k in(0,1)]); c=[I[i:n[0]-1+i,j:n[1]-1+j,k:n[2]-1+k] for i,j,k in O]; cut=np.any(c,0)&~np.all(c,0); C=np.argwhere(cut); num=np.full(cut.shape,-1); num[cut]=np.arange(len(C))
    S=np.zeros((len(C),3)); W=np.zeros(len(C))
    for a in O:
        for d in range(3):
            if a[d]: continue
            b=a.copy(); b[d]=1; x=s[tuple((C+a).T)]; y=s[tuple((C+b).T)]; m=(x>0)!=(y>0); w=np.where(m,x/np.where(m,x-y,1),0); S+=m[:,None]*(a+w[:,None]*(b-a)); W+=m
    X=(C+S/W[:,None])*h+lo; F=[]
    for d in range(3):
        u,w=np.eye(3,dtype=int)[[(d+1)%3,(d+2)%3]]; e=np.argwhere(np.diff(I.astype(np.int8),axis=d)!=0); e=e[(e>0).all(1)]; q=np.stack([num[tuple((e-k).T)] for k in(u+w,w,0*u,u)],1); up=I[tuple(e.T)]; q[~up]=q[~up][:,::-1]; F+=[q[:,[0,1,2]],q[:,[0,2,3]]]
    F=np.concatenate(F); e,_=edges(F); k,l=cc(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(X),)*2),directed=False); a=np.bincount(l[F[:,0]],area(X,F),k); return tidy(X,F[l[F[:,0]]==a.argmax()])
def down(v,f,n,most=10):
    "quick first cut; it stops early when asked to be careful, so repeat, pushing harder each time"
    for agg in range(2,most+1):
        if len(f)<=n*1.02: break
        v,f=fs.simplify(v.astype(np.float32),f.astype(np.int32),target_count=n,agg=agg); v=v.astype(float); f=f.astype(np.int64)
    return v,f
def sample(v,f,n,rng):
    a=area(v,f); t=rng.choice(len(f),n,p=a/a.sum()); r=np.sqrt(rng.random((n,1))); s=rng.random((n,1)); A,B,C=(v[f[t,k]] for k in range(3))
    return A*(1-r)+B*r*(1-s)+C*r*s,t
def tri_dist(p,a,b,c):
    "exact distance from points to triangles, row by row"
    ab,ac,ap=b-a,c-a,p-a; n=np.cross(ab,ac); nn=np.maximum((n*n).sum(-1),1e-30); D=lambda x,y:(x*y).sum(-1)
    w=D(np.cross(ab,ap),n)/nn; u=D(np.cross(ap,ac),n)/nn; inside=(u>=0)&(w>=0)&(u+w<=1); d=np.abs(D(ap,n))/np.sqrt(nn)
    def seg(x,y): t=np.clip(D(p-x,y-x)/np.maximum(D(y-x,y-x),1e-30),0,1)[...,None]; return np.linalg.norm(p-x-t*(y-x),axis=-1)
    return np.where(inside,d,np.minimum(np.minimum(seg(a,b),seg(b,c)),seg(c,a)))
def dist(P,v,f,rng,n):
    S,t=sample(v,f,n,rng); S=np.r_[S,v[f].reshape(-1,3)] if len(f)<200000 else S; t=np.r_[t,np.repeat(np.arange(len(f)),3)] if len(S)>n else t
    d,i=cKDTree(S).query(P,k=10); T=f[t[i]]; return np.minimum(d[:,0],tri_dist(P[:,None],v[T[...,0]],v[T[...,1]],v[T[...,2]]).min(1))
def quick(V,F,v,f,rng): return np.percentile(dist(sample(V,F,20000,rng)[0],v,f,rng,80000),95)
def deviation(V,F,v,f,rng):
    P,_=sample(V,F,150000,rng); Q,_=sample(v,f,60000,rng)
    a=dist(P,v,f,rng,400000); b=dist(Q,V,F,rng,1500000)
    return dict(median=np.median(a),p95=np.percentile(a,95),p99=np.percentile(a,99),max=a.max(),back_p95=np.percentile(b,95),back_max=b.max())
def turned(f):
    "edges whose two faces disagree about which side is out"
    e=np.r_[f[:,:2],f[:,1:],f[:,[2,0]]].astype(np.int64); return int((np.unique(e[:,0]<<32|e[:,1],return_counts=True)[1]>1).sum())
def write(p,v,f,note):
    os.makedirs(os.path.dirname(p),exist_ok=True); r=np.empty(len(f),dtype=[("n","u1"),("i","<i4",3)]); r["n"]=3; r["i"]=f
    with open(p,"wb") as o:
        o.write(f"ply\nformat binary_little_endian 1.0\ncomment {note}\nelement vertex {len(v)}\nproperty float x\nproperty float y\nproperty float z\nelement face {len(f)}\nproperty list uchar int vertex_indices\nend_header\n".encode()); o.write(v.astype("<f4").tobytes()); o.write(r.tobytes())
def one(a):
    D,e=a; rng=np.random.default_rng(0); b=e["bone"]; V,F=weld(*read(f"{D}/{e['raw']}")); nraw=len(F); V,F,inside,parts=outer(V,F)
    if e["mirrored"]: V=V*[-1,1,1]; F=F[:,::-1].copy()
    n0=start_count(b); goal=GOAL_MM.get(b,GOAL)
    K=[int(n0*k) for k in(1,1.5,2,3,4)]
    with tempfile.TemporaryDirectory() as T:
        c=V.mean(0); m=down(V-c,F,120000,4); np.savez(T+"/i.npz",v=m[0],f=m[1])
        subprocess.run([BLENDER,"-b","--factory-startup","-P",HERE+"/tools/decimate_blender.py","--",T+"/i.npz",T+"/o.npz",*map(str,K)],check=True,capture_output=True); z=dict(np.load(T+"/o.npz"))
    for k in K:
        v,f=tidy(z[f"v{k}"]+c,z[f"f{k}"].astype(np.int64))
        if quick(V,F,v,f,rng)<=.97*goal: break
    d=deviation(V,F,v,f,rng)
    name=b+("_"+e["out_side"][0] if e["out_side"] else ""); out=f"{HERE}/bones/{e['species']}/{name}.ply"
    write(out,v*.001,f,f"Smithsonian NMNH USNM {e['specimen']}, CC0, simplified{', mirrored' if e['mirrored'] else ''}")
    _,c=edges(f); _,C=edges(F); s=v.max(0)-v.min(0); w=v-v.mean(0); ax=np.linalg.svd(w-w.mean(0),full_matrices=False)[2]; L=float(np.ptp(w@ax[0]))
    vol=lambda v,f:float((np.cross(v[f[:,0]],v[f[:,1]])*v[f[:,2]]).sum()/6)
    r=dict(species=e["species"],bone=name,specimen="USNM "+e["specimen"],scanned_side=e["side"],mirrored=e["mirrored"],filled_from_other_animal=e["fill"],raw_file=e["raw"],raw_bytes=e["bytes"],raw_faces=nraw,sha256=e["sha256"],url=e["url"],faces=len(f),human_faces=n0,bytes=os.path.getsize(out),length_mm=round(L,1),deviation_mm={k:round(float(x),3) for k,x in d.items()},inner_surface_dropped=round(inside,3),pieces=parts,open_edges=int((c==1).sum()),raw_open_edges=int((C==1).sum()),odd_edges=int((c>2).sum()),turned_edges=turned(f),volume_cm3=round(vol(v,f)/1000,2),licence="CC0")
    os.makedirs(f"{D}/results",exist_ok=True); json.dump(r,open(f"{D}/results/{e['species']}_{name}.json","w"),indent=1)
    return f"{e['species']:17}{name:14}{nraw:9} -> {len(f):6} ({len(f)/n0:.1f}x) len {L:6.1f}  p95 {d['p95']:.2f}/{d['back_p95']:.2f} max {d['max']:.2f}/{d['back_max']:.2f} inner {inside:.2f} pieces {parts} open {r['open_edges']}/{r['raw_open_edges']} odd {r['odd_edges']} turned {r['turned_edges']} vol {r['volume_cm3']}"
if __name__=="__main__":
    D=sys.argv[1]; q=sys.argv[2] if len(sys.argv)>2 else ""
    P=[e for e in json.load(open(f"{D}/manifest.json")) if q in e["species"]+"/"+e["bone"] and "failed" not in e]
    with cf.ProcessPoolExecutor(3) as x:
        for r in x.map(one,[(D,e) for e in sorted(P,key=lambda e:e["bytes"])]): print(r,flush=True)
