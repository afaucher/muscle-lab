"""Write everything the Godot demon needs into godot/data: muscle meshes, how they follow the bones, bones with baked shading."""
import pickle,json,re,sys,ast,numpy as np,mujoco,fast_simplification as fs
from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
OUT=sys.argv[1]; A=json.load(open("atlas/atlas.json")); S=pickle.load(open("skin.pkl","rb")); m=mujoco.MjModel.from_binary_path(OUT+"/demon.mjb"); N=lambda t,i: mujoco.mj_id2name(m,t,i) or ""
src=open("atlasexport.py").read(); i=src.index("\nC={")+3; j=src.index("}",i)+1; C=ast.literal_eval(src[i:j])
mus=[N(mujoco.mjtObj.mjOBJ_ACTUATOR,i) for i in range(m.nu)]; up=lambda v:np.stack([v[...,0],v[...,2],-v[...,1]],-1); U=np.array([[1,0,0],[0,0,1],[0,-1,0.]])
STRAPS=r"Extensor retinaculum of wrist|Flexor retinaculum of wrist|Palmar apon|patellar retin|Calcaneal|retinaculum of ankle|fibular retin|Plantar apon|Linea alba|Iliotibial tract|Inguinal|Epicranial"
V=np.fromfile("atlas/v.bin","<i2").reshape(-1,3)/16000; Nn=np.fromfile("atlas/n.bin","i1").reshape(-1,4); F=np.fromfile("atlas/f.bin","<u4").reshape(-1,3); GV=np.fromfile("muscleshader/godot_verts.bin","<f4").reshape(-1,18)
def softverts(a,n):
    P=V[a:a+n]; nn=Nn[a:a+n,:3]/127.; nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-9; c=P.mean(0); ax=np.linalg.svd(P-c,full_matrices=False)[2]; q=(P-c)@ax.T; t=ax[0]-nn*(nn@ax[0])[:,None]; t/=np.linalg.norm(t,axis=1,keepdims=True)+1e-9
    return np.hstack([up(P),up(nn),up(t),np.full((n,1),1.),up(P),np.full((n,1),.3),q[:,1:],q[:,:1],np.full((n,1),230+.99)])
parts=[];VB=[];FB=[];SB=[];nv=nf=0; lay=[x for x in A["muscles"]]; mi={x["n"]:x for x in lay}; bodies=sorted(S["T"]); bi={b:i for i,b in enumerate(bodies)}
cat,_=pickle.load(open("cat.pkl","rb")); seen={}
rx=lambda n: next((v for k,v in C.items() if re.search(k,n)),None)
for (kind,n,sd,al,a,cnt,f0,nk),I,W in zip(S["info"],S["I"],S["W"]):
    if kind=="soft" and not re.search(STRAPS,n): continue
    if (a,) not in seen:
        g=GV[a:a+cnt] if kind=="muscle" else softverts(a,cnt); seen[(a,)]=(nv,nf); VB.append(g.astype("<f4")); FB.append(F[f0:f0+nk]); nv+=cnt; nf+=nk
    v0,t0=seen[(a,)]; q=np.floor(W*255).astype(int); q[:,0]+=255-q.sum(1); si=sum(len(x) for x in SB); SB.append(np.c_[np.vectorize(bi.get)(I),q].astype("u1"))
    e=dict(n=n,k=kind,side=("left" if sd<0 else "right") if (sd<0 or any(x[1]==n and x[2]<0 for x in S["info"])) else "mid",v=[v0,cnt],f=[t0,nk],sk=si,c=[])
    if kind=="muscle":
        ix,M_=next((i,x) for i,x in enumerate(lay) if x["g"][0]==a); e|=dict(L=M_["L"],vol=round(float(M_["v"]),1),i=ix); raw=cat[ix]["name"].strip(); pat=rx(raw)
        if pat: e["c"]=[i for i,x in enumerate(mus) if re.fullmatch(f"({pat})"+("_l" if sd<0 else "(_r)?"),x) and (sd<0)==x.endswith("_l")]
        e["r"]=round(float(np.sqrt(M_["v"]*1e-6/np.pi/max(.02,cat[ix]["len"]))),4)
    else: e|=dict(L=1 if "Linea" in n or "Ilio" in n else 2,vol=0,i=-1,r=0)
    parts.append(e)
np.concatenate(VB).tofile(OUT+"/muscle_verts.bin"); np.concatenate(FB).astype("<u4").tofile(OUT+"/muscle_faces.bin"); np.concatenate(SB).tofile(OUT+"/muscle_skin.bin")
used={c for e in parts for c in e["c"]}; print("parts",len(parts),"cables covered",len(used),"of",m.nu,"missing:",sorted({re.sub('_[rl]$','',mus[i]) for i in range(m.nu) if i not in used}))
# bones, thinned, with crevice shading and thickness
def norm(v,f):
    n=np.zeros_like(v)
    for k in range(3):
        a,b,c=v[f[:,k]],v[f[:,(k+1)%3]],v[f[:,(k+2)%3]]; x=np.cross(b-a,c-a); l=np.linalg.norm(x,axis=1); np.add.at(n,f[:,k],x/(l[:,None]+1e-20)*np.arctan2(l,((b-a)*(c-a)).sum(1))[:,None])
    return n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-20)
B=[];off=0;av=[];af=[]
for b in bodies:
    vs=[];fs_=[];o=0
    for v,f,n in S["src"][b]:
        _,ix,inv=np.unique(np.round(v,5),axis=0,return_index=True,return_inverse=True); v=v[ix]; f=inv.ravel()[f]; f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])]; keep=max(400,int(len(f)*.55))
        if len(f)>keep*1.15: v,f=fs.simplify(v.astype(np.float32),f.astype(np.int32),target_reduction=1-keep/len(f)); v=v.astype(float)
        if np.einsum("ij,ij->",v[f[:,0]]-v.mean(0),np.cross(v[f[:,1]]-v.mean(0),v[f[:,2]]-v.mean(0)))<0: f=f[:,::-1]
        vs.append(v);fs_.append(f+o);o+=len(v)
    v=np.concatenate(vs);f=np.concatenate(fs_);B.append((v,f,norm(v,f))); av.append(v);af.append(f+off);off+=len(v)
sc=rs.EmbreeScene(); TriangleMesh(sc,np.concatenate(av).astype(np.float32),np.concatenate(af).astype(np.int32)); rng=np.random.default_rng(1); hit=lambda o,d,far: np.minimum(sc.run(o.astype(np.float32),d.astype(np.float32),query="DISTANCE"),far)
bv=[];bf=[];bb=[];nv=nf=0
for b,(v,f,n) in zip(bodies,B):
    ao=np.zeros(len(v));th=np.zeros(len(v))
    for k in range(64):
        r=rng.normal(size=v.shape); r/=np.linalg.norm(r,axis=1,keepdims=True); d=n+.98*r; d/=np.linalg.norm(d,axis=1,keepdims=True); ao+=(hit(v+n*3e-4,d,.03)/.03)**.7/64
        if k<16: d=-n+.6*r; d/=np.linalg.norm(d,axis=1,keepdims=True); th+=hit(v-n*2e-4,d,.04)/.04/16
    bv.append(np.hstack([up(v),up(n),ao[:,None],th[:,None]]).astype("<f4")); bf.append(f); T=S["T"][b]; R=U@T[:,:3]@U.T; t=U@T[:,3]
    bb.append(dict(n=N(1,b),b=int(b),v=[nv,len(v)],f=[nf,len(f)],bind=[round(float(x),6) for x in np.c_[R,t].ravel()])); nv+=len(v);nf+=len(f)
np.concatenate(bv).tofile(OUT+"/bone_verts.bin"); np.concatenate(bf).astype("<u4").tofile(OUT+"/bone_faces.bin"); D=json.load(open(OUT+"/demon.json")); D|=dict(parts=parts,bones=bb); json.dump(D,open(OUT+"/demon.json","w"),separators=(",",":")); print("bones",len(bb),"tris",nf)
