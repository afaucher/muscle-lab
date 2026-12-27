"""Gym test: does the body use the muscles each exercise is known to work?  python gym.py
Static hold at the hard part of each exercise, real loads. 'held' = joints the bench, seat, bar or grip takes care of."""
from muscle_pose import *; import re, sys, strengths
from scipy.linalg import cho_factor, cho_solve
GR={"Biceps":"BIC.*","Brachialis":"BRA","Brachioradialis":"BRD","Triceps":"TRI.*|ANC","Front deltoid":"DELT1","Side deltoid":"DELT2","Rear deltoid":"DELT3","Rotator cuff":"SUPSP|INFSP|SUBSC|TMIN","Chest":"PECM.*","Lats":"LAT.*|TMAJ","Quads (vasti)":"vas.*","Rectus femoris":"recfem","Hamstrings":"bflh|semi.*","Glute max":"glmax.*","Glute med/min":"glm(ed|in).*","Adductors":"add.*|grac","Hip flexors":"iliacus|psoas","Gastrocnemius":"gas.*","Soleus":"soleus","Tibialis anterior":"tibant","Abs":"rect_abd","Obliques":"EO.*|IO.*","Back extensors":"IL_.*|LTp.*|MF_.*"}
A_=lambda **k:{f"{a}_r":v for a,v in k.items()}; g9=9.81; H="thirdmc_r"; GRIP="pro_sup|deviation|^flexion_"; HIP="hip_"; TR="flex_ext|lat_b|axial"
EX={"Curl, palms up":(A_(elbow_flexion=80,pro_sup=-75),[(H,(0,0,-10*g9))],GRIP,["Biceps","Brachialis"]),
"Curl, palms down":(A_(elbow_flexion=80,pro_sup=75),[(H,(0,0,-10*g9))],GRIP,["Brachialis","Brachioradialis"]),
"Triceps pushdown":(A_(elbow_flexion=80),[(H,(0,0,110))],GRIP,["Triceps"]),
"Side raise":(A_(shoulder_elv=80,elv_angle=0,elbow_flexion=15),[(H,(0,0,-1*g9))],GRIP+"|elbow",["Side deltoid"]),
"Front raise":(A_(shoulder_elv=80,elv_angle=88,elbow_flexion=15),[(H,(0,0,-2*g9))],GRIP+"|elbow",["Front deltoid"]),
"Rear pull":(A_(shoulder_elv=80,elv_angle=30,elbow_flexion=60),[("ulna_r",(0,-90,0))],GRIP+"|elbow",["Rear deltoid","Rotator cuff"]),
"Chest press":(A_(shoulder_elv=70,elv_angle=35,elbow_flexion=80),[(H,(0,200,0))],GRIP,["Chest","Front deltoid","Triceps"]),
"Pulldown":(A_(shoulder_elv=120,elv_angle=20,elbow_flexion=60),[(H,(0,0,220))],GRIP,["Lats","Biceps"]),
"Leg extension":(A_(hip_flexion=85,knee_angle=45),[("shin",-250)],HIP,["Quads (vasti)","Rectus femoris"]),
"Leg curl":(A_(hip_flexion=20,knee_angle=45),[("shin",180)],HIP,["Hamstrings"]),
"Side leg raise":(A_(hip_adduction=-20),[("talus_r",(70,0,0))],"",["Glute med/min"]),
"Leg squeeze":(A_(hip_adduction=-10),[("talus_r",(-150,0,0))],"",["Adductors"]),
"Hip bridge, knee 90":(A_(hip_flexion=10,knee_angle=90),[("bridge",380)],"",["Glute max","Hamstrings"]),
"Hip bridge, knee 120":(A_(hip_flexion=10,knee_angle=118),[("bridge",380)],"",["Glute max"]),
"Calf raise, knee straight":(A_(knee_angle=3,ankle_angle=-5),[("ball",(0,0,1000))],HIP+"|knee",["Gastrocnemius","Soleus"]),
"Calf raise, knee bent":(A_(hip_flexion=85,knee_angle=90,ankle_angle=-5),[("ball",(0,0,1000))],HIP+"|knee",["Soleus"]),
"Single-leg squat":(A_(hip_flexion=65,knee_angle=70,ankle_angle=25,hip_adduction=5),[("mid",(0,0,800))],"",["Quads (vasti)","Glute max"]),
"Straight leg raise":(A_(hip_flexion=35,knee_angle=3),[("talus_r",(0,30,-60))],"",["Rectus femoris","Hip flexors"]),
"Toe raise":(A_(ankle_angle=5),[("ball",(0,0,-120))],"",["Tibialis anterior"]),
"Crunch":(dict(flex_extension=-10),[("torso",(0,330,0))],"",["Abs","Obliques"]),
"Back extension":(dict(flex_extension=-15),[("torso",(0,-150,0))],"",["Back extensors"])}
class Gym:
    def __init__(s,**kw):
        m=s.m=build()
        if kw: strengths.tune(m,**kw)
        c=s.c=MusclePose(m); s.d=c.d; s.jn=[mujoco.mj_id2name(m,3,j) for j in c.ind]; nm=[mujoco.mj_id2name(m,mujoco.mjtObj.mjOBJ_ACTUATOR,i) for i in range(m.nu)]; bs=[re.sub(r"_[rl]$","",n) for n in nm]
        s.F=m.actuator_gainprm[:,2].copy(); s.ix={k:np.array([bool(re.fullmatch(v,b)) and not n.endswith("_l") for b,n in zip(bs,nm)]) for k,v in GR.items()}
        s.keep=np.array([not re.match("cmc|mp_|ip_|mcp|pm|md|mtp|.*_l$",x) for x in s.jn])
        L=m.actuator_lengthrange; p=m.actuator_gainprm; L0=np.clip((L[:,1]-L[:,0])/(p[:,1]-p[:,0]),.03,.75*L.mean(1)); s.vol=s.F*L0; s.vol/=np.average(s.vol,weights=s.vol)
    def problem(s,name):
        pose,F,held,_=EX[name]; m,c,d=s.m,s.c,s.d; bid=lambda n:mujoco.mj_name2id(m,1,n); q,G=c.full(target(c,pose)); d.qpos[:]=q; d.qvel[:]=0; d.act[:]=0; mujoco.mj_forward(m,d); f0=d.actuator_force.copy(); d.act[:]=1; mujoco.mj_forward(m,d); g=d.actuator_force-f0
        mom=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); R=(mom@G).T; b=G.T@(d.qfrc_bias-d.qfrc_passive)-R@f0
        for f in F:
            x=lambda n:d.xpos[bid(n)]
            if f[0]=="shin": t=x("talus_r")-x("tibia_r"); t/=np.linalg.norm(t); v=np.cross([1,0,0],t); B="tibia_r"; P=x("talus_r"); v=v*f[1]
            elif f[0]=="bridge": h,k=x("femur_r"),x("talus_r"); t=x("tibia_r")-h; t/=np.linalg.norm(t); v=-np.cross([1,0,0],t); v*=-f[1]*np.sign(v[1])*-1; B="calcn_r"; P=x("calcn_r")
            elif f[0] in("ball","mid"): B="toes_r" if f[0]=="ball" else "calcn_r"; P=x("toes_r") if f[0]=="ball" else x("toes_r")*.6+x("calcn_r")*.4; v=np.array(f[1],float)
            else: B=f[0]; P=x(B)+(np.array([0,0,.25]) if B=="torso" else 0); v=np.array(f[1],float)
            J=np.zeros((3,m.nv)); mujoco.mj_jac(m,d,J,None,P,bid(B)); e=(J.T@v)@G
            if f[0] in("shin",) : # make sure the load opposes the named movement: extension machine bends the knee, curl machine straightens it
                k=s.jn.index("knee_angle_r"); e*= (1 if f[1]<0 else -1)*np.sign(e[k])
            if f[0]=="bridge": k=s.jn.index("hip_flexion_r"); e*=np.sign(e[k])
            b=b-e
        use=s.keep&np.array([not(held and re.search(held,x)) for x in s.jn]); return (R*g)[use],b[use]
    def solve(s,A,b,rule="squared",tol=1e-5):
        p={"squared":2,"cubed":3,"energy":2,"tissue":1.15}[rule]; w=(s.vol if rule in("energy","tissue") else np.ones(len(s.F)))+1e-3; y=np.zeros(len(b)); r=1/(p-1)
        def act(y): v=np.maximum(A.T@y/w,0); return np.minimum(v**r,1),v
        def phi(y): a,v=act(y); return tol/2*y@y-b@y+np.sum(w*(v*a-a**p/p))
        f=phi(y)
        for _ in range(200):
            a,v=act(y); gr=tol*y-b+A@a
            if np.abs(gr).max()<1e-3: break
            da=np.where((a<1)&(v>0),r*np.maximum(a,1e-3)**(2-p),1e-6)/w; dy=-cho_solve(cho_factor(tol*np.eye(len(b))+(A*da)@A.T+1e-9*np.eye(len(b))),gr); t=1.
            while t>1e-6:
                f2=phi(y+t*dy)
                if f2<=f+1e-4*t*(gr@dy): break
                t*=.5
            y=y+t*dy; f=f2
        a=act(y)[0]; return a,float(np.abs(A@a-b).max())
    def groups(s,a): return {k:100*float(np.average(a[i],weights=s.F[i])) for k,i in s.ix.items()}
def report(G,rule,show=False):
    res={}; ok=0
    for n,(_,_,_,want) in EX.items():
        a,e=G.solve(*G.problem(n),rule); g=G.groups(a); res[n]=g; top=sorted(g,key=lambda k:-g[k]); hit=min(top.index(w) for w in want)<2; ok+=hit
        if show: print(f"{'ok ' if hit else 'NO '}{n:26s} {', '.join(f'{w} {g[w]:.0f}' for w in want)} | top: {', '.join(f'{k} {g[k]:.0f}' for k in top[:5])}"+(f"  SHORT {e:.0f}Nm" if e>1 else ""))
    c=lambda x:res[x[0]][x[1]]; T=[("biceps: palms up beats palms down",("Curl, palms up","Biceps"),("Curl, palms down","Biceps")),("gastrocnemius: straight knee beats bent",("Calf raise, knee straight","Gastrocnemius"),("Calf raise, knee bent","Gastrocnemius")),("hamstrings: bridge at 90 beats 120",("Hip bridge, knee 90","Hamstrings"),("Hip bridge, knee 120","Hamstrings")),("side deltoid: side raise beats press",("Side raise","Side deltoid"),("Chest press","Side deltoid")),("front deltoid: front raise beats side raise",("Front raise","Front deltoid"),("Side raise","Front deltoid")),("chest: press beats side raise",("Chest press","Chest"),("Side raise","Chest"))]
    con=[(n,round(c(a)),round(c(b))) for n,a,b in T]; return ok,len(EX),con,res
if __name__=="__main__":
    CF=[("as supplied",{}),("slack fixed",dict(forces=False,fibres=False)),("slack + forces",dict(fibres=False)),("slack + forces + arm fibres",dict(slack=True))]
    for lab,kw in CF:
        G=Gym(**kw); EX["zz"]=({},[],"",[]); a,_=G.solve(*G.problem("zz")); rest={k:round(v) for k,v in G.groups(a).items() if v>=3}; del EX["zz"]; print("######",lab,"| standing relaxed:",rest)
        for rule in ("squared","cubed","energy","tissue"):
            ok,n,con,_=report(G,rule,show=rule=="squared" and lab.endswith("fibres")); print("  ",rule,"exercises",ok,"/",n,"| contrasts",sum(a>b*1.05 for _,a,b in con),"/",len(con),[(a,b) for _,a,b in con],flush=True)
