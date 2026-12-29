"""Writes a creature and what it did for the Godot viewer (../godot/beasts.tscn): where every bone of every copy is, frame by frame."""
import json,sys; from hold import *
J=json.load(open(DATA+"/demon.json")); SK=[b["n"] for b in J["bones"]]; PARTS=J["parts"]; W=np.fromfile(DATA+"/muscle_skin.bin","u1").reshape(-1,8); U=np.array([[1,0,0],[0,0,1],[0,-1,0.]])
class Film:
    def __init__(s,B,name):
        s.B,s.name=B,name; s.rows=[]; s.act=[]; s.map=[]; s.head=dict(name=name,mass=round(float(B.m.body_mass.sum())),muscles=int((B.m.actuator_gainprm[:,2]>1e-3).sum()),pieces=[]); s.links=[]
        for P in B.pieces:
            off=[]; keep=np.array([n in P.keep for n in SK])
            for n in SK:
                b=BI[n]; h=P.standin(b); i=B.bid(h); hp,hr=P.world[h]; far=0
                R=hr.T@P.R[b]; p=hr.T@(P.X[b]-hp); off.append((i,R,p))
            parts=[]; links=[]
            for q,e in enumerate(PARTS):
                w=W[e["sk"]:e["sk"]+e["v"][1]]; k=(keep[w[:,:4]]*w[:,4:]).sum()/w[:,4:].sum(); up=np.array([x in ('neck','head') for x in SK]); torn=0 if keep[up].all() else (up[w[:,:4]]*w[:,4:]).sum()/w[:,4:].sum(); cab=[P.muscles[c] for c in e["c"] if c in P.muscles]
                if k>(.35 if cab else .6) and torn<.12: parts.append(q); links.append([mujoco.mj_name2id(B.m,int(O.mjOBJ_ACTUATOR),c) for c in cab])
            s.map.append(off); s.links.append(links); s.head["pieces"].append(dict(parts=parts,keep=[bool(x) for x in keep],scale=[float(P.S[BI[n]]) for n in SK],head="head" in P.keep))
    def shot(s):
        d=s.B.d; mujoco.mj_kinematics(s.B.m,d); r=[]; a=[]
        for off,links in zip(s.map,s.links):
            for i,R,p in off:
                X=d.xmat[i].reshape(3,3); q=quat(U@X@R@U.T); r+=[*(U@(d.xpos[i]+X@p)),q[1],q[2],q[3],q[0]]
            a+=[int(255*min(1,d.act[l].mean())) if l else 0 for l in links]
        s.rows.append(r); s.act.append(a)
    def save(s,to,fps=50):
        os.makedirs(to,exist_ok=True); s.head|=dict(fps=fps,frames=len(s.rows)); json.dump(s.head,open(f"{to}/{s.name}.json","w")); np.array(s.rows,"<f4").tofile(f"{to}/{s.name}.pose"); np.array(s.act,"u1").tofile(f"{to}/{s.name}.act"); print(s.name,len(s.rows),"frames",round(os.path.getsize(f"{to}/{s.name}.pose")/1e6,1),"MB")
