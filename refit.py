"""Fit BodyParts3D's detailed bones onto MyoSim's coarse ones. Each simulated bone gets its own best
affine fit, saved to bonefit.npz so soft tissue can later be carried across by the same transforms."""
from atlaslib import *; from export import *
O=["Second","Third","Fourth","Fifth","Sixth","Seventh"]; W={"r":"right","l":"left"}
def maps():
    M={}; F=dict(zip("2345",["index","middle","ring","little"])); T="First Second Third Fourth Fifth Sixth Seventh Eighth Ninth Tenth Eleventh Twelfth".split()
    M["lumbar"]=None
    for i in range(1,6): M[f"lumbar{i}_geom_1"]=[f"{T[i-1]} lumbar vertebra",f"Intervertebral disk of {T[i-1].lower()} lumbar vertebra"]
    del M["lumbar"]; M["sacrum_geom_1"]=["Sacrum"]
    M["THORAX"]=[f"{t} thoracic vertebra" for t in T]+[f"Intervertebral disk of {t.lower()} thoracic vertebra" for t in T]+["Intervertebral disk","Manubrium","Body of sternum","Xiphoid process"]+[f"{s} {t.lower()} rib" for s in("Left","Right") for t in T]+[f"{s} {t.lower()} costal cartilage" for s in("Left","Right") for t in T[:7]]
    M["hat_cervical"]=["Atlas","Axis","Intervertebral disk of axis"]+[f"{t} cervical vertebra" for t in T[2:7]]+[f"Intervertebral disk of {t.lower()} cervical vertebra" for t in T[2:7]]
    up=[p["name"] for p in A["parts"] if p["system"]=="skeletal" and "tooth" in p["name"]]
    M["hat_jaw"]=["Mandible"]+[n for n in up if " lower " in n]
    M["hat_skull"]=["Frontal bone","Occipital bone","Sphenoid bone","Ethmoid","Vomer"]+[f"{s} {b}" for s in("Left","Right") for b in("parietal bone","temporal bone","zygomatic bone","maxilla","nasal bone","palatine bone")]+[n for n in up if " upper " in n]
    for z,s in W.items():
        S=s.capitalize()
        for g,n in dict(clavicle="clavicle",scapula="scapula",humerus="humerus",ulna="ulna",radius="radius",lunate="lunate",scaphoid="scaphoid",pisiform="pisiform",triquetrum="triquetral",capitate="capitate",trapezium="trapezium",trapezoid="trapezoid",hamate="hamate",femur="femur",tibia="tibia",fibula="fibula",talus="talus",patella="patella",pelvis="hip bone").items(): M[f"{g}_{z}"]=[f"{S} {n}"]
        M[f"1mc_{z}"]=[f"{S} first metacarpal bone"]; M[f"thumbprox_{z}"]=[f"Proximal phalanx of {s} thumb"]; M[f"thumbdist_{z}"]=[f"Distal phalanx of {s} thumb"]
        for k,f in F.items():
            M[f"{k}mc_{z}"]=[f"{S} {T[int(k)-1].lower()} metacarpal bone"]
            for a,b in(("proxph","Proximal"),("midph","Middle"),("distph","Distal")): M[f"{k}{a}_{z}"]=[f"{b} phalanx of {s} {f} finger"]
        M[f"foot_{z}"]=[f"{S} calcaneus",f"{S} cuboid bone",f"Navicular bone of {s} foot"]+[f"{S} {c} cuneiform bone" for c in("medial","intermediate","lateral")]+[f"{S} {t.lower()} metatarsal bone" for t in T[:5]]+[f"Sesamoid bone of {s} foot"]
        M[f"bofoot_{z}"]=[f"{p} phalanx of {s} {t} toe" for p in("Proximal","Middle","Distal") for t in("big","second","third","fourth","little")]
    return M
def sample(v,F,n,rng):
    t=v[F]; a=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1)+1e-15; r=rng.random((n,2)); r=np.where(r.sum(1,keepdims=True)>1,1-r,r); q=t[rng.choice(len(t),n,p=a/a.sum())]
    return q[:,0]+r[:,:1]*(q[:,1]-q[:,0])+r[:,1:]*(q[:,2]-q[:,0])
def sim(X,Y,scale=True):
    cx,cy=X.mean(0),Y.mean(0); U,S,Vt=np.linalg.svd((Y-cy).T@(X-cx)); D=np.diag([1,1,np.sign(np.linalg.det(U@Vt))]); R=U@D@Vt; s=(S*np.diag(D)).sum()/((X-cx)**2).sum() if scale else 1.; return s*R,cy-s*R@cx
def fit(X,Y):
    """X atlas samples -> Y simulated-bone samples"""
    from scipy.spatial.transform import Rotation as Ro
    best=None; TY=cKDTree(Y); u=np.linalg.svd(X-X.mean(0),full_matrices=False); ax=u[2][0]; long=u[1][0]>2.2*u[1][1]
    s0=np.sqrt(((Y-Y.mean(0))**2).sum()/((X-X.mean(0))**2).sum()*len(X)/len(Y))
    uy=np.linalg.svd(Y-Y.mean(0),full_matrices=False)[2][0]; uy=uy*np.sign(uy@ax); al=Ro.align_vectors([uy],[ax])[0].as_matrix() if long else np.eye(3)
    for ang in (range(0,360,45) if long else (0,-30,30)):
        M=s0*Ro.from_rotvec(np.radians(ang)*(uy if long else np.array([0,0,1.]))).as_matrix()@al; t=Y.mean(0)-M@X.mean(0)
        for it in range(45):
            Z=X@M.T+t; d1,i1=TY.query(Z); TZ=cKDTree(Z); d2,i2=TZ.query(Y); k1=d1<=np.quantile(d1,.92); k2=d2<=np.quantile(d2,.92)
            M,t=sim(np.r_[X[k1],X[i2[k2]]],np.r_[Y[i1[k1]],Y[k2]])
        e=d1.mean()+d2.mean()+ (0.0004*min(ang,360-ang)/45 if long else 0)
        if best is None or e<best[0]: best=(e,M,t)
    e,M,t=best
    for it in range(25):                          # let it stretch a little per axis, held close to the plain fit
        Z=X@M.T+t; d1,i1=TY.query(Z); d2,i2=cKDTree(Z).query(Y); k1=d1<=np.quantile(d1,.94); k2=d2<=np.quantile(d2,.94)
        P=np.r_[X[k1],X[i2[k2]]]; Q=np.r_[Y[i1[k1]],Y[k2]]; M0,t0=sim(P,Q); cp=P.mean(0); H=np.c_[P-cp]; lam=.15*np.trace(H.T@H)/3
        M=np.linalg.solve(H.T@H+lam*np.eye(3),H.T@(Q-Q.mean(0))+lam*M0.T).T; t=Q.mean(0)-M@cp
    return M,t,(d1.mean()+d2.mean())/2
def main():
    m=build(); names={p["name"]:p for p in A["parts"] if p["system"]=="skeletal"}; rng=np.random.default_rng(0); d=mujoco.MjData(m); c=MusclePose(m); d.qpos[:]=c.d.qpos; mujoco.mj_forward(m,d)
    low={}
    for p in A["parts"]:
        if p["system"]=="skeletal": low.setdefault(p["name"].lower(),[]).append(p)
    G={}
    for g in range(m.ngeom):
        if m.geom_type[g]==7 and m.geom_group[g]<=2 and m.geom_rgba[g][3]>0:
            n=mujoco.mj_id2name(m,5,g); n={"capitate":"capitate_r","thumbprox":"thumbprox_r","5distph":"5distph_r"}.get(n,n); v,F=weld(*geom_mesh(m,g))
            if n=="torso_geom_13": nc,lab=connected_components(coo_matrix((np.ones(len(F)),(F[:,0],F[:,1])),shape=(len(v),)*2),directed=False); F=F[lab[F[:,0]]!=np.argmax(np.bincount(lab))]
            k="THORAX" if n.startswith("torso") else n; G.setdefault(k,[int(m.geom_bodyid[g]),[]])[1].append((v,F))
    out={}; tot=0
    for k,ns in maps().items():
        if k not in G: print("no geom",k); continue
        b,L=G[k]; Rm=d.xmat[b].reshape(3,3); mv=[];mf=[];o=0
        for n in ns:
            if n.lower() not in low: 
                if "disk" not in n: print("missing",n)
                continue
            for p in low[n.lower()]: v,F=part(p); mv.append(v); mf.append(F+o); o+=len(v)
        V=np.concatenate(mv);F=np.concatenate(mf); X=sample(V,F,2500,rng); ys=[sample(v,f,2500//len(L)+200,rng) for v,f in L]; Y=np.concatenate(ys)@Rm.T+d.xpos[b]
        M,t,e=fit(X,Y); sc=np.linalg.svd(M)[1]; Vb=(V@M.T+t-d.xpos[b])@Rm; out[k]=dict(b=b,V=Vb,F=F,M=M,t=t); tot+=len(F)
        if e>.003 or sc.min()<.7 or sc.max()>1.35 or k in("hat_skull","hat_cervical","hat_jaw","THORAX","pelvis_r","femur_r","humerus_r","radius_r","ulna_r"): print(f"{k:16s} fit {e*1000:.1f} mm  scale {sc.round(2)} tris {len(F)}")
    print("bones",len(out),"tris",tot,"geoms unused",set(G)-set(out)); import pickle; pickle.dump(out,open("bonefit.pkl","wb"))
if __name__=="__main__": main()
