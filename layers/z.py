"""How close do the drawn muscles lie to each other, and do they swap places as he moves?  python z.py <data dir>"""
import json,sys,numpy as np,mujoco
from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
D=sys.argv[1]; d=json.load(open(D+"/demon.json")); m=mujoco.MjModel.from_binary_path(D+"/demon.mjb"); q=mujoco.MjData(m)
V=np.fromfile(D+"/muscle_verts.bin","<f4").reshape(-1,18); F=np.fromfile(D+"/muscle_faces.bin","<u4").reshape(-1,3).astype(int); S=np.fromfile(D+"/muscle_skin.bin","u1").reshape(-1,8)
U=np.array([[1,0,0],[0,0,1],[0,-1,0.]]); bind=[np.array(b["bind"]).reshape(3,4) for b in d["bones"]]; bod=[b["b"] for b in d["bones"]]; nm=[mujoco.mj_id2name(m,1,b) for b in bod]
vs=[];ns=[];ws=[];fs=[];pid=[];vp=[];o=0; P=d["parts"]; vcount=np.zeros(len(V),int)
for p in P: vcount[p["v"][0]]+=1
for i,p in enumerate(P):
    a,n=p["v"]; f0,nf=p["f"]; mir = p.get("side")=="left" and vcount[a]>1; s=np.array([-1,1,1]) if mir else np.ones(3)
    v=V[a:a+n,:3]*s; nn=V[a:a+n,3:6]*s; f=F[f0:f0+nf]; f=f-f.min() if f.min()>=a and f.max()<a+n and a>0 else f
    if mir: f=f[:,::-1]
    vs.append(v);ns.append(nn);ws.append(S[p["sk"]:p["sk"]+n]);fs.append(f+o);pid+= [i]*nf;vp+=[i]*n;o+=n
v0=np.concatenate(vs);n0=np.concatenate(ns);W=np.concatenate(ws);Fa=np.concatenate(fs);pid=np.array(pid);vp=np.array(vp); L=np.array([p["L"] for p in P])
def pose(ch):
    q.qpos[:]=m.qpos0; q.qpos[:len(m.qpos0)]=m.qpos0
    for j,a in ch.items():
        k=mujoco.mj_name2id(m,3,j)
        if k<0: raise SystemExit("no joint "+j)
        q.qpos[m.jnt_qposadr[k]]=np.radians(a)
    for e in range(m.neq):
        if m.eq_type[e]==2:
            a,b=m.eq_obj1id[e],m.eq_obj2id[e]; c=m.eq_data[e][:5]; x=q.qpos[m.jnt_qposadr[b]]-m.qpos0[m.jnt_qposadr[b]] if b>=0 else 0; q.qpos[m.jnt_qposadr[a]]=m.qpos0[m.jnt_qposadr[a]]+sum(c[i]*x**i for i in range(5))
    mujoco.mj_kinematics(m,q); R=[];t=[]
    for b,B in zip(bod,bind):
        M=U@q.xmat[b].reshape(3,3)@U.T; x=U@q.xpos[b]; R.append(M@B[:,:3]); t.append(M@B[:,3]+x)
    R=np.array(R);t=np.array(t); w=W[:,4:]/255.; out=np.zeros_like(v0); no=np.zeros_like(n0)
    for k in range(4): out+=w[:,k,None]*(np.einsum("nij,nj->ni",R[W[:,k]],v0)+t[W[:,k]]); no+=w[:,k,None]*np.einsum("nij,nj->ni",R[W[:,k]],n0)
    return out,no/(np.linalg.norm(no,axis=1,keepdims=True)+1e-9)
def scene(v): s=rs.EmbreeScene(); TriangleMesh(s,v.astype(np.float32),Fa.astype(np.int32)); return s
def cast(s,o,dr): r=s.run(o.astype(np.float32),dr.astype(np.float32),output=1); return r["primID"].astype(int),r["tfar"],r
def cams(v,px=.004):
    c=(v.min(0)+v.max(0))/2; h=(v.max(0)-v.min(0))/2+.02
    for a in np.arange(8)*np.pi/4+.2:
        dr=-np.array([np.sin(a),.12,np.cos(a)]); dr/=np.linalg.norm(dr); r=np.cross(dr,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,dr); w=np.hypot(h[0],h[2])
        X,Y=np.meshgrid(np.arange(-w,w,px),np.arange(-h[1],h[1],px)); o=c-dr*3+X.ravel()[:,None]*r+Y.ravel()[:,None]*u; yield o,np.repeat(dr[None],len(o),0)
def gaps(v,s=None):   # distance from what you see to the next muscle's outer skin behind it
    s=s or scene(v); fn=np.cross(v[Fa[:,1]]-v[Fa[:,0]],v[Fa[:,2]]-v[Fa[:,0]]); G=[];A=[];B=[];T=[];Bc=[];Dr=[]
    for o,dr in cams(v):
        p,t,r=cast(s,o,dr); k=p>=0; o=o[k]+dr[k]*t[k,None]; dr=dr[k]; first=p[k]; me=pid[first]; T.append(first); Bc.append(np.c_[r["u"][k],r["v"][k]]); Dr.append(dr)
        gap=np.full(len(o),9.); who=np.full(len(o),-1); al=np.arange(len(o)); base=np.zeros(len(o)); 
        for _ in range(8):
            p2,t2,_r=cast(s,o[al]+dr[al]*(base[al]+2e-6)[:,None],dr[al]); ok=(p2>=0)&(t2<.03); al=al[ok]; p2=p2[ok]; base[al]+=t2[ok]+2e-6
            hit=(pid[p2]!=me[al])&(np.einsum("ij,ij->i",fn[p2],dr[al])<0); gap[al[hit]]=base[al[hit]]; who[al[hit]]=pid[p2[hit]]; al=al[~hit]
            if not len(al): break
        G.append(gap);A.append(me);B.append(who)
    return map(np.concatenate,(G,A,B,T,Bc,Dr))
def swallowed(v,T,Bc,Dr,s,deep=.012):
    a,b,c=(v[Fa[T,i]] for i in range(3)); x=a*(1-Bc.sum(1))[:,None]+b*Bc[:,:1]+c*Bc[:,1:]; n=np.cross(b-a,c-a); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-12; out=n*np.sign((n*-Dr).sum(1))[:,None]
    p,t,_=cast(s,x+out*2e-5,out); return (p>=0)&(t<deep)&(pid[np.maximum(p,0)]!=pid[T]),np.where(p>=0,t,9)

WALK=[{}]
for f in np.arange(8)/8*2*np.pi:
    c=np.cos(f); WALK.append(dict(hip_flexion_r=10+22*c,hip_flexion_l=10-22*c,knee_angle_r=25-18*np.sin(f),knee_angle_l=25+18*np.sin(f),ankle_angle_r=6*np.sin(f),ankle_angle_l=-6*np.sin(f),flex_extension=-8,axial_rotation=6*c,shoulder_elv_r=25+12*c,shoulder_elv_l=25-12*c,elbow_flexion_r=45+15*c,elbow_flexion_l=45-15*c))
CLAW=dict(shoulder_elv_r=85,elbow_flexion_r=60,elv_angle_r=60,shoulder_elv_l=85,elbow_flexion_l=60,elv_angle_l=60,flex_extension=-15,hip_flexion_r=40,knee_angle_r=50)
def report(change=None,off=None):
    base=None; out=[]
    for i,ch in enumerate(WALK+[CLAW]):
        v,n=pose(ch); v=change(v,n) if change else v; s=scene(v); g,a,b,T,Bc,Dr=gaps(v,s)
        out.append([np.mean(g<x) for x in (.0002,.0005,.001,.002)])
        if i==0: base=(T,Bc)
        pass
    return np.array(out)
