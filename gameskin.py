"""Hang the real muscles and bones on the simulated body.
Each simulated bone gets the best affine map from the atlas's matching bones (T: atlas space -> that bone's own frame).
Each muscle point then follows a blend of the bones it touches or passes, so tendons stay down where they cross a joint."""
import pickle,re,json,sys,numpy as np,mujoco
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix,diags
from refit import fit,sample
T_="First Second Third Fourth Fifth".split(); A=json.load(open("atlas/atlas.json"))
def groups():
    G={"sacrum_geom_1":["Sacrum","Coccyx"],"THORAX":[f"Vertebra T{i}" for i in range(1,13)]+[t+" rib" for t in T_+"Sixth Seventh Eighth Ninth Tenth Eleventh Twelfth".split()]+[f"Costal cartilage of {t} rib" for t in "first second third fourth fifth sixth seventh eighth ninth tenth".split()]+["Manubrium of sternum","Body of sternum","Xiphoid process"],
       "hat_cervical":["Atlas (C1)","Axis (C2)"]+[f"Vertebra C{i}" for i in range(3,8)],"hat_jaw":["Mandible"],"hat_skull":["Frontal bone","Occipital bone","Sphenoid bone","Ethmoid bone","Vomer","Parietal bone","Temporal bone","Zygomatic bone","Maxilla","Nasal bone","Palatine bone"]}
    for i in range(1,6): G[f"lumbar{i}_geom_1"]=[f"Vertebra L{i}"]
    for g,n in dict(clavicle="Clavicle",scapula="Scapula",humerus="Humerus",ulna="Ulna",radius="Radius",lunate="Lunate bone",scaphoid="Scaphoid bone",pisiform="Pisiform bone",triquetrum="Triquetrum bone",capitate="Capitate bone",trapezium="Trapezium bone",trapezoid="Trapezoid bone",hamate="Hamate bone",femur="Femur",tibia="Tibia",fibula="Fibula",talus="Talus",patella="Patella",pelvis="Hip bone").items(): G[g+"_"]=[n]
    G["1mc_"]=["First metacarpal bone"]; G["thumbprox_"]=["Proximal phalanx of first finger of hand"]; G["thumbdist_"]=["Distal phalanx of first finger of hand"]
    for k in range(2,6):
        t=T_[k-1]; G[f"{k}mc_"]=[t+" metacarpal bone"]
        for a,b in(("proxph","Proximal"),("midph","Middle"),("distph","Distal")): G[f"{k}{a}_"]=[f"{b} phalanx of {t.lower()} finger of hand"]
    G["foot_"]=["Calcaneus","Cuboid bone","Navicular bone","Medial cuneiform bone","Intermediate cuneiform bone","Lateral cuneiform bone"]+[t+" metatarsal bone" for t in T_]
    G["bofoot_"]=[f"{p} phalanx of {t.lower()} finger of foot" for p in("Proximal","Middle","Distal") for t in T_]
    return G
def main():
    o,_=pickle.load(open("z.pkl","rb")); B=o["1: Skeletal system"]; FT=pickle.load(open("bonefit.pkl","rb")); rng=np.random.default_rng(0)
    from muscle_pose import build,MusclePose
    m=build(); c=MusclePose(m); d=mujoco.MjData(m); d.qpos[:]=c.d.qpos; mujoco.mj_forward(m,d)
    src={}; body={}                                       # atlas mesh and simulated mesh per simulated bone
    for g,ns in groups().items():
        for z in (("r","l") if g.endswith("_") else ("",)):
            f=FT[g+z]; b=f["b"]; L=src.setdefault(b,[]); body.setdefault(b,[]).append((f["V"],f["F"],g+z))
            for n in ns:
                hit=[k for k in (n+".r",n) if k in B]
                if not hit: print("missing",n); continue
                v,F=B[hit[0]]["v"],B[hit[0]]["f"]; paired=hit[0].endswith(".r")
                if z!="l": L.append((v,F,n))
                if (z=="l" or z=="") and paired: L.append((v*[-1,1,1],F[:,::-1],n+" (left)"))
    T={}; 
    for b,L in src.items():
        per=[sample(v,F,max(60,int(4000*len(F)/sum(len(q[1]) for q in L))),rng) for v,F,_ in L]; X=np.concatenate(per); R=d.xmat[b].reshape(3,3); Y=np.concatenate([sample(v,F,4000//len(body[b])+50,rng) for v,F,_ in body[b]])@R.T+d.xpos[b]
        M,t,e=fit(X,Y); sc=np.linalg.svd(M)[1]; T[b]=np.c_[R.T@M,R.T@(t-d.xpos[b])]; nm=mujoco.mj_id2name(m,1,b)
        if e>.003 or sc.min()<.75 or sc.max()>1.3: print(f"{nm:18s} fit {e*1000:.1f} mm scale {sc.round(2)}")
    # which bodies lie between two bodies in the skeleton's tree
    par=m.body_parentid
    def path(b): 
        r=[b]
        while b: b=par[b]; r.append(b)
        return r
    def between(S):
        S=list(S); r=set(S)
        for i in S:
            for j in S:
                pi,pj=path(i),path(j); com=next(x for x in pi if x in pj); r|=set(pi[:pi.index(com)+1])|set(pj[:pj.index(com)+1])
        return {b for b in r if b in T}
    trees={b:cKDTree(np.concatenate([v for v,_,_ in L]+[sample(v,F,1500,rng) for v,F,_ in L])) for b,L in src.items()}
    V=np.fromfile("atlas/v.bin","<i2").reshape(-1,3)/16000; F=np.fromfile("atlas/f.bin","<u4").reshape(-1,3).astype(int); rows,_=pickle.load(open("cat.pkl","rb"))
    def weights(P,f,name="",near=.02):
        ks=list(trees); D=np.array([trees[b].query(P)[0] for b in ks]); mn=D.min(1); key={ks[i] for i in range(len(ks)) if mn[i]<.004 or (D[i]<near).mean()>.12}
        if not key: key={ks[int(mn.argmin())]}
        if 'Calcaneal' in name: key|={b for b in ks if mujoco.mj_id2name(m,1,b)==('tibia_r' if P[:,0].mean()<0 else 'tibia_l')}
        if 'Iliotibial' in name: key|={b for b in ks if mujoco.mj_id2name(m,1,b)=='pelvis'}
        al=between(key); al=[b for b in al if mn[ks.index(b)]<.09]; E=np.array([D[ks.index(b)] for b in al]).T
        W=1/(E+.003)**3; W/=W.sum(1,keepdims=True); pin=E.min(1)<.004
        _,ix,inv=np.unique(np.round(P,5),axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); q=inv[f]; n=len(ix); e=np.r_[q[:,:2],q[:,1:],q[:,[2,0]]]; G=coo_matrix((np.ones(2*len(e)),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(n,n)).tocsr(); G=diags(1/np.maximum(np.asarray(G.sum(1)).ravel(),1))@G
        w=W[ix]; w0=w.copy(); pn=pin[ix][:,None]
        for _ in range(40): w=.5*w+.5*(G@w); w=np.where(pn,.7*w0+.3*w,w)
        w=w[inv]; I=np.argsort(-w,1)[:,:4]; ww=np.take_along_axis(w,I,1); 
        if ww.shape[1]<4: pad=4-ww.shape[1]; ww=np.pad(ww,((0,0),(0,pad))); I=np.pad(I,((0,0),(0,pad)))
        ww/=ww.sum(1,keepdims=True); return np.array(al)[I],ww,al
    out=dict(I=[],W=[]); info=[]
    for k,s in [(x,"muscle") for x in A["muscles"]]+[(x,"soft") for x in A["soft"]]:
        a,n,f0,nf=k["g"]; f=F[f0:f0+nf]
        for sd in ((1,-1) if k["s"] else (1,)): I,W,al=weights(V[a:a+n]*[sd,1,1],f,k["n"]); info.append((s,k["n"],sd,[mujoco.mj_id2name(m,1,b) for b in al],a,n,f0,nf)); out["I"].append(I); out["W"].append(W)
    pickle.dump(dict(T=T,src=src,info=info,I=out["I"],W=out["W"]),open("skin.pkl","wb"))
    for s,n,sd,al,*_ in info:
        if sd==1 and re.search(r"Biceps|biceps|Flexor digitorum|Gastroc|Gluteus max|Rectus|Latiss|Vastus lat|Trap|Fibularis longus|Calcaneal|Sartor|Pector",n): print(s,n,al)
if __name__=="__main__": main()
