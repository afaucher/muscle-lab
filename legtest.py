"""What does a minion lose when a leg muscle is shot out (no force) or seizes (locked on full)?
A: share of peak strength lost for each leg movement.
B: standing on that one leg: the most body-weights it can hold up, at three knee bends."""
from muscle_pose import *; from scipy.optimize import linprog; import re,json
m=build(); c=MusclePose(m); d=c.d; nm=[mujoco.mj_id2name(m,mujoco.mjtObj.mjOBJ_ACTUATOR,i) for i in range(m.nu)]; jn=[mujoco.mj_id2name(m,3,j) for j in c.ind]
GR={"Quads (all four)":"vas|recfem","Vastus lateralis":"vaslat","Vastus medialis":"vasmed","Vastus intermedius":"vasint","Rectus femoris":"recfem","Hamstrings (all)":"bf|semi","Biceps femoris":"bf","Semimembranosus + semitendinosus":"semi","Gluteus maximus":"glmax","Gluteus medius":"glmed","Gluteus minimus":"glmin","Hip flexors (iliopsoas)":"iliacus|psoas","Adductors":"add","Sartorius":"sart","Gracilis":"grac","Tensor fasciae latae":"tfl","Calf (gastrocnemius)":"gas","Soleus":"soleus","Whole calf":"gas|soleus","Tibialis anterior":"tibant","Tibialis posterior":"tibpost","Fibularis longus + brevis":"per","Toe extensors":"edl|ehl","Toe flexors":"fdl|fhl"}
hit=lambda rx:np.array([bool(re.match(f"({rx})",n)) and n.endswith("_r") for n in nm])
def state(p):
    q,G=c.full(target(c,p)); d.qpos[:]=q; d.qvel[:]=0; d.act[:]=0; mujoco.mj_forward(m,d); f0=d.actuator_force.copy(); d.act[:]=1; mujoco.mj_forward(m,d); g=d.actuator_force-f0
    mom=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); return G,(mom@G).T,f0,g
leg=[i for i,n in enumerate(jn) if n.endswith("_r") and re.match("hip|knee|ankle|subtalar|mtp",n)]
MOVES={"Lift thigh":("hip_flexion_r",1),"Push thigh back":("hip_flexion_r",-1),"Leg out":("hip_adduction_r",-1),"Leg in":("hip_adduction_r",1),"Straighten knee":("knee_angle_r",-1),"Bend knee":("knee_angle_r",1),"Toes up":("ankle_angle_r",1),"Push off":("ankle_angle_r",-1)}
G,R,f0,g=state(dict(hip_flexion_r=15,knee_angle_r=20)); A={}
print("A"); 
for mv,(j,s) in MOVES.items():
    x=s*R[jn.index(j)]*g; full=x[x>0].sum(); A[mv]=dict(full=round(full),**{k:round(100*x[(x>0)&hit(r)].sum()/full) for k,r in GR.items()}); print(mv,round(full),"Nm",{k:v for k,v in A[mv].items() if k!="full" and v>=8})
W=m.body_mass.sum()*9.81; B={}; bid=lambda n:mujoco.mj_name2id(m,1,n); print("body weight N",round(W))
def support(p,dead=None,seiz=None):
    G,R,f0,g=state(p); lo=np.zeros(m.nu); hi=np.ones(m.nu)
    if dead is not None: hi[dead]=0
    if seiz is not None: lo[seiz]=1
    # contact points under heel and ball of the foot, vertical push only
    J=[]
    for b,off in (("calcn_r","heel"),("toes_r","ball")):
        P=np.concatenate([geomv(b)]); z=P[:,2].min(); near=P[P[:,2]<z+.012]; pt=near[np.argmax(near[:,1])] if off=="heel" else near.mean(0); pt=np.array([pt[0],pt[1],z]); Jp=np.zeros((3,m.nv)); mujoco.mj_jac(m,d,Jp,None,pt,bid(b)); J.append((Jp[2]@G)[leg])
    n=len(leg); Rl=R[leg]; mus=np.where(np.abs(Rl).sum(0)>1e-6)[0]; b=(G.T@(d.qfrc_bias-d.qfrc_passive))[leg]-Rl@f0
    # R g a + Jh Fh + Jb Fb = b ; maximise Fh+Fb ; a tiny allowance (1 Nm) per joint for ligament help
    Aeq=np.hstack([Rl[:,mus]*g[mus],np.c_[J[0],J[1]],np.eye(n)]); r=linprog(np.r_[np.zeros(len(mus)),-1,-1,np.zeros(n)],A_eq=Aeq,b_eq=b,bounds=[(lo[i],hi[i]) for i in mus]+[(0,None)]*2+[(-3,3)]*n)
    return (-r.fun/W) if r.success else 0.
def geomv(b):
    o=[]
    for gg in range(m.ngeom):
        if m.geom_type[gg]==7 and m.geom_bodyid[gg]==bid(b) and m.geom_group[gg]<=2:
            k=m.geom_dataid[gg]; o.append(m.mesh_vert[m.mesh_vertadr[k]:][:m.mesh_vertnum[k]]@d.geom_xmat[gg].reshape(3,3).T+d.geom_xpos[gg])
    return np.concatenate(o)
KB=(10,30,60); 
def pose(k): return dict(hip_flexion_r=k*.55,knee_angle_r=k,ankle_angle_r=k*.45,hip_adduction_r=6)
print("B  max body-weights on one leg at knee bend",KB); base=[support(pose(k)) for k in KB]; print("intact",np.round(base,2)); B["Intact"]=dict(cut=[round(x,2) for x in base])
for k,r in GR.items():
    h=hit(r); cu=[support(pose(a),dead=h) for a in KB]; se=[support(pose(a),seiz=h) for a in KB]; B[k]=dict(cut=[round(x,2) for x in cu],seized=[round(x,2) for x in se]); print(f"{k:34s} shot out {np.round(cu,2)}  seized {np.round(se,2)}",flush=True)
json.dump(dict(strength=A,support=B,knee=KB,groups=GR),open("legtest.json","w"))
