"""Which parts of a game body stop each other: one rule for the human and for every body made from him.
python creatures/touching.py [out.mjb]     builds the human again from his source, makes sure he is the same as godot/data/demon.mjb in everything, adds the missing rules and saves him"""
import sys,os,re,json; HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=HERE+"/.."; sys.path[:0]=[ROOT,HERE]
import numpy as np, mujoco
DATA=ROOT+"/godot/data"
def rest(m,hang={}):
    """how he stands: the human's joints, and the second arms hanging"""
    D=json.load(open(DATA+"/demon.json")); old=dict(zip(D["joints"],D["stand"])); q=m.qpos0.copy()
    for j in range(m.njnt): n=m.joint(j).name; q[m.jnt_qposadr[j]]=old.get(n,hang.get(n[4:-2],0) if n.startswith("low_") else q[m.jnt_qposadr[j]])
    for e in range(m.neq):
        j,k,c=m.eq_obj1id[e],m.eq_obj2id[e],m.eq_data[e]; u=q[k]-m.qpos0[k] if k>=0 else 0.; q[j]=m.qpos0[j]+c[0]+u*(c[1]+u*(c[2]+u*(c[3]+u*c[4])))
    return q
def apart(sp,hang={}):
    """which parts stop each other. The human's list came along with his bones, but it knows no second arms, and no hand against a thigh or hip: those are added here. Pairs that overlap as he stands are left out"""
    m=sp.compile(); d=mujoco.MjData(m); d.qpos[:]=rest(m,hang); mujoco.mj_kinematics(m,d); have={frozenset((m.geom(a).name,m.geom(b).name)) for a,b in zip(m.pair_geom1,m.pair_geom2)}
    S={}
    for g in range(m.ngeom):
        n=m.geom(g).name; b=m.body(m.geom_bodyid[g]).name.replace("low_","")
        if m.geom_group[g]!=4 or not n: continue
        k="upper" if b.startswith("humerus") else "fore" if b.startswith(("ulna","radius")) else "hand" if re.match("(low_)?([1-5]mcskin|proximal_thumb|distal_thumb|midph[2-5]_coll_[rl]$)",n) else "leg" if b.startswith(("femur","tibia")) else "trunk" if b.startswith(("torso","pelvis","head")) else None
        if k: S[n]=(g,k,"low_" in n,n[-1])
    N_=sorted(S); new=skip=0
    for i,a in enumerate(N_):
        for b in N_[i+1:]:
            (ga,ka,la,sa),(gb,kb,lb,sb)=S[a],S[b]; arm=("upper","fore","hand")
            if ka not in arm and kb not in arm or frozenset((a,b)) in have: continue
            if ka in arm and kb in arm and (la,sa)==(lb,sb): continue                          # one arm: its own elbow and wrist see to that
            if not (la or lb) and not {ka,kb} in ({"hand","leg"},{"hand","trunk"}): continue      # the human's own list has the rest of these
            if ka=="hand" and kb=="hand" and not ("3mc" in a and "3mc" in b): continue            # palm to palm is enough
            if mujoco.mj_geomDistance(m,d,ga,gb,.01,None)<=0: skip+=1; continue
            q=sp.add_pair(); q.geomname1,q.geomname2=a,b; q.condim=1; new+=1
    print("parts that stop each other:",len(have),"pairs from the human,",new,"added,",skip,"left out"); return sp.compile()
def fields(m): return {k:np.array(getattr(m,k)) for k in dir(m) if not k.startswith("_") and isinstance(getattr(m,k),(int,float,np.ndarray))}
def differ(a,b,but=()): A,B=fields(a),fields(b); return {k:("shape",A[k].shape,B[k].shape) if A[k].shape!=B[k].shape else float(np.abs(A[k].astype(float)-B[k].astype(float)).max()) for k in A if k in B and not k.startswith(tuple(but)) and (A[k].shape!=B[k].shape or A[k].size and (A[k]!=B[k]).any())}
def human():
    import myo_sim, gamemodel as G
    keep=[]; old=myo_sim.load_spec
    def catch(*a,**k): x=old(*a,**k); keep.append(x); return x
    myo_sim.load_spec=catch; G.slim(); myo_sim.load_spec=old; return keep[0]
TUNED="actuator_biasprm","actuator_gainprm","geom_contype","geom_conaffinity","geom_friction","geom_condim"          # set after the body was built; copied from the shipped file
if __name__=="__main__":
    out=sys.argv[1] if len(sys.argv)>1 else DATA+"/demon.mjb"; M=mujoco.MjModel.from_binary_path(DATA+"/demon.mjb"); sp=human()
    def tuned(m): [getattr(m,k).__setitem__(slice(None),getattr(M,k)) for k in TUNED]; return m
    bad={k:v for k,v in differ(M,tuned(sp.compile()),("pair","npair","signature","names","nnames") if M.npair>75 else ("signature",)).items() if isinstance(v,tuple) or v>1e-12}; assert not bad,bad; print("the human built again is the shipped one")
    m=tuned(apart(sp)); bad={k:v for k,v in differ(M,m,("pair","npair","signature","nbuffer","narena","name","nnames")).items() if isinstance(v,tuple) or v>1e-12}; assert not bad,bad; assert all([getattr(M,k)(i).name for i in range(n)]==[getattr(m,k)(i).name for i in range(n)] for k,n in (("body",M.nbody),("joint",M.njnt),("geom",M.ngeom),("site",M.nsite),("actuator",M.nu),("tendon",M.ntendon))); print("with the rules added, nothing else has changed")
    if m.npair<M.npair: sys.exit("fewer rules than before: not saved")
    mujoco.mj_saveModel(m,out); print(out,M.npair,"->",m.npair,"pairs")
