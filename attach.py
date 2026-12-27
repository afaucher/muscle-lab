"""Give every muscle a real bone attachment in MyoSim's composed full body.

The torso model and the leg model each came with their own pelvis, and the two do not line up: torso
muscles that should start on the pelvis start about 3.5 cm off it, in mid-air. Moving those points
would weaken the back (some lower-back leverage falls by more than half), so we keep them as guides
and continue the tendon from there to the bone. Both points are fixed to the same body, so the extra
piece has constant length and no leverage: the simulated forces are exactly unchanged.
Oblique ends on the "Abdomen" body get no bone: they end in the fascia down the front of the belly."""
import mujoco, numpy as np
from scipy.spatial import cKDTree
FIT=None   # optional {name: dict(b=body, V=body-local vertices, F=faces)}: detailed bones that replace the model's own
def surface(m,d,bodies,n=60000):
    if FIT:
        o=[]; rng=np.random.default_rng(0)
        for f in FIT.values():
            if f["b"] not in bodies: continue
            v=f["V"]@d.xmat[f["b"]].reshape(3,3).T+d.xpos[f["b"]]; t=v[f["F"]]; ar=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1)+1e-15
            r=rng.random((n//2,2)); r=np.where(r.sum(1,keepdims=True)>1,1-r,r); q=t[rng.choice(len(t),n//2,p=ar/ar.sum())]; o.append(q[:,0]+r[:,:1]*(q[:,1]-q[:,0])+r[:,1:]*(q[:,2]-q[:,0]))
        return np.concatenate(o) if o else None
    out=[]; rng=np.random.default_rng(0)
    for g in range(m.ngeom):
        b=m.geom_bodyid[g]
        if m.geom_type[g]!=7 or m.geom_group[g]>2 or m.geom_rgba[g][3]==0 or b not in bodies: continue
        k=m.geom_dataid[g]; v=m.mesh_vert[m.mesh_vertadr[k]:][:m.mesh_vertnum[k]]@d.geom_xmat[g].reshape(3,3).T+d.geom_xpos[g]
        t=v[m.mesh_face[m.mesh_faceadr[k]:][:m.mesh_facenum[k]]]; ar=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1)+1e-12
        r=rng.random((n//2,2)); r=np.where(r.sum(1,keepdims=True)>1,1-r,r); q=t[rng.choice(len(t),n//2,p=ar/ar.sum())]
        out.append(q[:,0]+r[:,:1]*(q[:,1]-q[:,0])+r[:,1:]*(q[:,2]-q[:,0])); out.append(v)
    return np.concatenate(out) if out else None
def ends(m):
    r=[]
    for i in range(m.nu):
        a,n=m.tendon_adr[m.actuator_trnid[i,0]],m.tendon_num[m.actuator_trnid[i,0]]; r.append((int(m.wrap_objid[a]),int(m.wrap_objid[a+n-1])))
    return r
def extensions(m,qpos,gap=.004):
    """-> {(actuator, 0 or 1): (body, attachment in body coordinates, added length)}"""
    d=mujoco.MjData(m); d.qpos[:]=qpos; mujoco.mj_forward(m,d); B=lambda n:mujoco.mj_name2id(m,1,n)
    sac,pel,abd=B("sacrum"),B("pelvis"),B("Abdomen"); T={}; out={}
    for i,e in enumerate(ends(m)):
        t=m.actuator_trnid[i,0]; w=d.wrap_xpos.reshape(-1,3)[d.ten_wrapadr[t]:][:d.ten_wrapnum[t]]
        for k,s in enumerate(e):
            b=int(m.site_bodyid[s]); 
            if b==abd: continue
            key=pel if b==sac else b
            if key not in T: S=surface(m,d,{sac,pel} if key==pel else {b}); T[key]=None if S is None else (S,cKDTree(S))
            if T[key] is None: continue
            S,tree=T[key]; p=d.site_xpos[s]; g,q=tree.query(p)
            if g<gap: continue
            u=p-(w[1] if k==0 else w[-2]); u/=np.linalg.norm(u)+1e-9; r=S-p; n=np.linalg.norm(r,axis=1)
            q=S[np.argmin(n*(1.6-(r@u)/(n+1e-9)))]        # near, and carrying on in the same direction
            out[i,k]=(b,(q-d.xpos[b])@d.xmat[b].reshape(3,3),float(np.linalg.norm(q-p)))
    return out
