"""Bake crevice shading and thickness for the atlas's bones, so the bone shader can be used there."""
import json,numpy as np
from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
A=json.load(open("atlas/atlas.json")); V=np.fromfile("atlas/v.bin","<i2").reshape(-1,3)/16000; N=np.fromfile("atlas/n.bin","i1").reshape(-1,4)[:,:3]/127.; F=np.fromfile("atlas/f.bin","<u4").reshape(-1,3)
vs=[];fs=[];o=0; B=A["bones"]; lo=B[0]["g"][0]; hi=B[-1]["g"][0]+B[-1]["g"][1]
for b in B:
    a,n,f,k=b["g"]; f_=F[f:f+k].astype(int)
    for s in ((1,-1) if b["s"] else (1,)): vs.append(V[a:a+n]*[s,1,1]); fs.append(f_+o); o+=n
sc=rs.EmbreeScene(); TriangleMesh(sc,np.concatenate(vs).astype(np.float32),np.concatenate(fs).astype(np.int32)); rng=np.random.default_rng(1)
P=V[lo:hi]; n=N[lo:hi]; n=n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-9); R=96; ao=np.zeros(len(P)); th=np.zeros(len(P)); K=0
def hit(o,d,far): r=sc.run(o.astype(np.float32),d.astype(np.float32),query="DISTANCE"); return np.minimum(r,far)
for k in range(R):
    r=rng.normal(size=P.shape); r/=np.linalg.norm(r,axis=1,keepdims=True); d=n+r*.98; d/=np.linalg.norm(d,axis=1,keepdims=True); ao+=(hit(P+n*3e-4,d,.03)/.03)**.7
    if k<24: K+=1; d=-n+r*.6; d/=np.linalg.norm(d,axis=1,keepdims=True); th+=hit(P-n*2e-4,d,.04)/.04
ao/=R; th/=K; print("crevice",np.percentile(ao,[5,50,95]).round(2),"thickness",np.percentile(th,[5,50,95]).round(2)); np.c_[ao,th].__mul__(255).round().clip(0,255).astype("u1").tofile("atlas/b.bin"); print(len(P),"points from",lo)
