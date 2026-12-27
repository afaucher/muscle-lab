from stand import *; import sys, pickle
LEG=dict(hip_flexion_r=6,hip_flexion_l=6,knee_angle_r=10,knee_angle_l=10,ankle_angle_r=5,ankle_angle_l=5)
def squat(k): return {f"{a}_{z}":v for a,v in dict(knee_angle=k,hip_flexion=k*.95,ankle_angle=k*.42).items() for z in "rl"}|dict(shoulder_elv_r=6+k*.8,shoulder_elv_l=6+k*.8,elv_angle_r=80,elv_angle_l=80)
def run(name,T=4,push=None,shots=(),path=None,rec=None,giveup=.28):
    """push=(t0,t1,body,force)  shots=[(time,'cut'|'seize',regex)]  path=function(t)->pose"""
    m=model(); s=Stand(m); q0=s.start(s.pose(LEG)); fell=None; out=[]; kn=[s.jn.index("knee_angle_"+z) for z in "rl"]; mx=0; q=q0
    for k in range(int(T/s.dt)):
        t=k*s.dt
        for tt,kind,rx in shots:
            if abs(t-tt)<s.dt/2: h=np.array([bool(re.match(rx,n)) for n in s.mus]); (s.disabled if kind=="cut" else s.seized)[h]=True
        z=None
        if path:
            p=path(t); q=s.pose(LEG|p); q[s.root]=q0[s.root]; s_=s
            # knees decide how low the weight goes
            s.com0[2]=s.h0-path.drop(t) if hasattr(s,"h0") else s.com0[2]
        if not hasattr(s,"h0"): s.h0=s.com0[2]
        f=(push[2],push[3]) if push and push[0]<=t<push[1] else None
        s.tick(q,active=fell is None,push=f); off=np.linalg.norm(s.comerr[:2]); mx=max(mx,off)
        if fell is None and (off>giveup or s.d.xpos[s.bid("head")][2]<.95 and not path or s.comerr[2]<-.35): fell=t
        if rec: rec(s,t)
        if fell and t>fell+1.3: break
    d=s.d; print(f"{name:46s} {'FELL at %.2fs'%fell if fell is not None else 'stayed up'} | worst sway {mx*100:.1f} cm | end knees {np.degrees(d.qpos[[s.ind[i] for i in kn]]).round()} | effort {s.a.mean()*100:.1f}%",flush=True); return s,fell
class Squat:
    def __init__(s,k=55,drop=.16,t0=.5,t1=1.7,hold=9): s.k,s.d,s.t0,s.t1,s.t2=k,drop,t0,t1,t1+hold
    def f(s,t): x=np.clip((t-s.t0)/(s.t1-s.t0),0,1)-np.clip((t-s.t2)/(s.t1-s.t0),0,1); return x**3*(10-15*x+6*x*x)
    def __call__(s,t): return squat(10+(s.k-10)*s.f(t))
    def drop(s,t): return s.d*s.f(t)
if __name__=="__main__":
    for F in (100,200,300,450): run(f"shove from the front, {F} N for 0.15 s",3,push=(.5,.65,"torso",(0,F,0)))
    for F in (200,350): run(f"shove from behind, {F} N",3,push=(.5,.65,"torso",(0,-F,0)))
    for F in (200,350): run(f"shove from the side, {F} N",3,push=(.5,.65,"torso",(F,0,0)))
    run("squat down and back up",5,path=Squat(hold=.8))
    run("right quads shot out, standing",3,shots=[(1,"cut",r"(vas|recfem).*_r$")])
    run("right quads shot out, in a squat",4,path=Squat(),shots=[(2.2,"cut",r"(vas|recfem).*_r$")])
    run("both quads shot out, in a squat",4,path=Squat(),shots=[(2.2,"cut",r"(vas|recfem).*$")])
    run("both calves shot out, standing",4,shots=[(1,"cut",r"(gas|soleus).*$")])
    run("right hip muscles shot out, standing",3,shots=[(1,"cut",r"(glm).*_r$")])
    run("right hamstrings seize, standing",3,shots=[(1,"seize",r"(bf|semi).*_r$")])
    run("right calf seizes, standing",3,shots=[(1,"seize",r"(gas|soleus).*_r$")])
    run("back muscles shot out",3,shots=[(1,"cut",r"(IL_|LTp|MF_|QL).*$")])
