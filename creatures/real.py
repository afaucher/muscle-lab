"""Real bones that came as one big file, taken apart once and kept thin in godot/tmp/bones/real/ (scratch, not in the repository).
Horse: Diego Luján García, "Horse Skeleton", CC BY 4.0, an artist's model, split by the Vetomy project. Snake: garter snake skull from CT, Zenodo 5000987, CC0. Snapping turtle and alligator: CC0 CT scans, cut into bones in the anatomy library.
Same axes as everything here: x left, y up, z forwards; metres. python creatures/real.py rebuilds the files."""
import numpy as np,json,os,struct,zipfile
HERE=os.path.dirname(os.path.abspath(__file__)); LIB=os.environ.get("MUSCLELAB_ANATOMY",HERE+"/../../anatomy-library-33ada4")+"/prior-art/anatomy/"; OUT=HERE+"/../godot/tmp/bones/real/"
def parts(V,F):
    """loose pieces of one mesh"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    u,k=np.unique(V.round(5),axis=0,return_inverse=True); F=k.ravel()[F]; F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]; n,l=connected_components(coo_matrix((np.ones(len(F)*2),(np.r_[F[:,0],F[:,1]],np.r_[F[:,1],F[:,2]])),(len(u),len(u)))); R=[]
    for i in range(n): f=F[l[F[:,0]]==i]; a,b=np.unique(f,return_inverse=True); R.append((u[a],b.reshape(-1,3)))
    return [r for r in R if len(r[1])>3]
def _horse():
    b=open(LIB+"horse_lujan/horse.glb","rb").read(); n=struct.unpack("<I",b[12:16])[0]; j=json.loads(b[20:20+n]); B=b[28+n:]; O={}
    def acc(i): a=j["accessors"][i]; v=j["bufferViews"][a["bufferView"]]; k={"SCALAR":1,"VEC3":3}[a["type"]]; return np.frombuffer(B,{5126:"<f4",5125:"<u4",5123:"<u2"}[a["componentType"]],a["count"]*k,v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
    for x in j["nodes"]:
        if "mesh" not in x: continue
        p=j["meshes"][x["mesh"]]["primitives"][0]; V=acc(p["attributes"]["POSITION"]).astype(float); F=acc(p["indices"]).reshape(-1,3).astype(int); V=np.c_[-V[:,2],V[:,1],V[:,0]]; nm=x["name"]
        if nm[:4]!="ribs": O[nm]=(V,F); continue
        w=nm[-1]; Q=parts(V,F); rib=sorted([q for q in Q if q[0][:,1].max()>1.35],key=lambda q:-q[0][q[0][:,1]>q[0][:,1].max()-.03][:,2].mean()); assert len(rib)==18,len(rib)
        for i,q in enumerate(rib): O[f"rib{i+1}_{w}"]=q
        s=1 if w=="L" else -1; car=[]
        for q in Q:
            if q[0][:,1].max()>1.35: continue
            for v,f in [q]: g=(v[f][:,:,0].mean(1)*s)>-.004; f=f[g]; a,b_=np.unique(f,return_inverse=True); car.append((v[a],b_.reshape(-1,3)))      # one piece strays over to the other side
        for i,q in enumerate(sorted(car,key=lambda q:-q[0][:,2].max())): O[f"cartilage{i+1}_{w}"]=q
    np.savez_compressed(OUT+"horse.npz",**{k+e:v for k,q in O.items() for e,v in zip(("_v","_f"),q)}); return len(O)
def _snake1(n):
    import fast_simplification as fs      # one process each: it mixes meshes up when run in threads
    b=zipfile.ZipFile(LIB+"thamnophis/adult.zip").read(n); V=np.fromstring(b" ".join(l.split(b"vertex")[1] for l in b.splitlines() if b"vertex" in l),"f4",sep=" ").reshape(-1,3) if b[:5]==b"solid" else np.frombuffer(b,np.dtype([("n","<3f4"),("v","<9f4"),("a","<u2")]),-1,84)["v"].reshape(-1,3)
    u,i=np.unique(V,axis=0,return_inverse=True); F=i.reshape(-1,3); v,f=fs.simplify(u.astype("f4"),F.astype("i4"),1-min(1,3000/len(F))); return os.path.basename(n)[:-4],v,f
def _snake():
    from multiprocessing import Pool
    N=[i.filename for i in zipfile.ZipFile(LIB+"thamnophis/adult.zip").infolist() if i.filename.endswith(".stl")]
    with Pool(6) as P: R=P.map(_snake1,N,1)
    np.savez_compressed(OUT+"snake.npz",**{n+e:v for n,a,b in R for e,v in (("_v",a),("_f",b))}); return [(n,v.min(0).round(2).tolist(),v.max(0).round(2).tolist()) for n,v,f in R]
def _ct(n,limits,skip):
    """an animal the library has cut into bones already: turned to our axes, big pieces thinned"""
    import glob,re; from bones import ply,thin
    O={}; D=LIB+"../../anatomy/bones/"+n+"/"
    for f in sorted(glob.glob(D+"*.ply")):
        k=os.path.basename(f)[:-4]
        if re.search(skip,k): continue
        v,t=ply(f); v,t=thin(v,t,limits.get(k,1500)); O[k]=(np.c_[v[:,1],v[:,2],v[:,0]],t)
    assert O,D; np.savez_compressed(OUT+n+".npz",**{k+e:v for k,q in O.items() for e,v in zip(("_v","_f"),q)}); return n,len(O)
def load(n):
    if not os.path.exists(OUT+n+".npz"): raise SystemExit("run python creatures/real.py first")
    z=np.load(OUT+n+".npz"); return {k[:-2]:(z[k].astype(float),z[k[:-2]+"_f"].astype(int)) for k in z.files if k.endswith("_v")}
def touch(a,b):
    """where two bones meet"""
    from scipy.spatial import cKDTree
    d,i=cKDTree(b).query(a); k=np.argsort(d)[:25]; return (.5*(a[k]+b[i[k]])).mean(0)
def midline(V,F,n=24):
    """the middle line of a horse's rib from its head to its tip"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import dijkstra
    e=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); G=coo_matrix((np.linalg.norm(V[e[:,0]]-V[e[:,1]],axis=1),(e[:,0],e[:,1])),(len(V),)*2); h=np.argmin(np.abs(V[:,0])*2-V[:,1]); d=dijkstra(G,directed=False,indices=h); u=d/d.max(); t=np.linspace(0,1,n); L=np.array([V[np.argsort(np.abs(u-x))[:8]].mean(0) for x in t]); L[1:-1]=.25*L[:-2]+.5*L[1:-1]+.25*L[2:]; return L
if __name__=="__main__": os.makedirs(OUT,exist_ok=True); print(_horse()); [print(*r) for r in _snake()]; print(_ct("snapping_turtle",dict(shell=11000,skull=3000,pelvis=2500),"^(hand|wrist)")); print(_ct("alligator",dict(skull=11000,mandible=5000),"^(rib_|hand|wrist|back_plates|belly)"))
