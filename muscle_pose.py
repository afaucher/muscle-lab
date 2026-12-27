"""Muscle-driven pose matching ("IK with muscles") on MyoSim's 416-muscle body.

Each control tick:
  1. PD on the target pose -> desired joint acceleration
  2. inverse dynamics      -> joint torque that needs
  3. bounded least squares -> least-effort activations (0..1) that produce it
  4. MuJoCo simulates forward with ONLY muscle forces; no joint motors anywhere.
The pelvis is held in space, so balance is not part of this problem."""
import warnings; warnings.filterwarnings("ignore")
import mujoco, numpy as np, myo_sim
from scipy.linalg import cho_factor, cho_solve

def build(load_kg=0.0):
    s = myo_sim.load_spec("myofullbody")
    for j in s.joints:
        if j.name == "root": s.delete(j); break
    for k in list(s.keys): s.delete(k)
    m = s.compile()
    if load_kg:                                    # a dense weight gripped in each palm
        for side in "rl":
            b=mujoco.mj_name2id(m,1,"thirdmc_"+side); m0=m.body_mass[b]
            grip=np.array([0,-.05,.03 if side=="r" else -.03])
            m.body_ipos[b]=(m.body_ipos[b]*m0+grip*load_kg)/(m0+load_kg)
            m.body_mass[b]=m0+load_kg; m.body_inertia[b]+=load_kg*4e-4
        mujoco.mj_setConst(m,mujoco.MjData(m))
    m.geom_contype[:]=0; m.geom_conaffinity[:]=0   # no ground/self contact in this version
    return m

class MusclePose:
    def __init__(s, m, kp=120., effort=1e-3, smooth=4e-3, dt=0.01, ki=0., zeta=.7, h=.05, amax=40.):
        s.m=m; s.d=mujoco.MjData(m); s.scr=mujoco.MjData(m)
        s.dt=dt; s.n=max(1,round(dt/m.opt.timestep)); s.kp=kp; s.kd=2*zeta*np.sqrt(kp); s.h=h; s.amax=amax
        s.ki=ki; s.I=0; s.effort=effort; s.smooth=smooth; s.disabled=np.zeros(m.nu,bool); s.seized=np.zeros(m.nu,bool); s.loose=False
        s.dep={int(m.eq_obj1id[i]):i for i in range(m.neq)}
        s.ind=[j for j in range(m.njnt) if j not in s.dep]
        s.col={j:k for k,j in enumerate(s.ind)}
        s.jn={mujoco.mj_id2name(m,3,j):j for j in range(m.njnt)}
        s.tau_scale=None
        q=s.full(np.array([np.clip(0,*(m.jnt_range[j]+np.array([.03,-.03]))) for j in s.ind]))[0]
        s.d.qpos[:]=q; mujoco.mj_forward(m,s.d)
    def full(s,qi):
        """independent coords -> all joint angles, and the Jacobian between them"""
        m=s.m; q=m.qpos0.copy(); G=np.zeros((m.nv,len(s.ind)))
        for k,j in enumerate(s.ind): q[j]=qi[k]; G[j,k]=1
        for j,i in s.dep.items():
            c=m.eq_data[i][:5]; j2=m.eq_obj2id[i]
            if j2<0: q[j]=m.qpos0[j]+c[0]; continue
            x=q[j2]-m.qpos0[j2]; q[j]=m.qpos0[j]+np.polyval(c[::-1],x)
            G[j]=G[j2]*np.polyval(np.polyder(c[::-1]),x)
        return q,G
    def tick(s,qt,vt=0,at=0,active=True):
        m,d=s.m,s.d; nu=m.nu
        mujoco.mj_forward(m,d)
        qi=d.qpos[s.ind]; vi=d.qvel[s.ind]; _,G=s.full(qi)
        if active:
            M=np.zeros((m.nv,m.nv)); mujoco.mj_fullM(m,d,M) if mujoco.mj_versionString()>="3.9" else mujoco.mj_fullM(m,M,d.qM)
            # Evaluate muscles and damping at the *target* speed, not the current one, so their
            # natural resistance to unwanted motion stays in the loop and keeps it stable.
            x=s.scr; x.qpos[:]=d.qpos; x.qvel[:]=G@(np.zeros(len(s.ind))+vt)
            x.act[:]=0; mujoco.mj_forward(m,x); f0=x.actuator_force.copy()
            x.act[:]=1; mujoco.mj_fwdActuation(m,x); g=x.actuator_force-f0
            Mr=G.T@M@G; Dr=(G**2).T@m.dof_damping
            s.I=np.clip(s.I+(qt-qi)*s.dt,-.05,.05)
            fb=np.clip(s.kd*(vt-vi)+s.kp*(qt-qi)+s.ki*s.I,-s.amax,s.amax)
            need=Mr@(at+fb)+s.h*Dr*(s.kp*(qt-qi)+s.ki*s.I)+G.T@(x.qfrc_bias-x.qfrc_passive)
            mom=np.zeros((nu,m.nv)); mujoco.mju_sparse2dense(mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind)
            R=(mom@G).T                       # dof x muscle moment arms
            A=R*g; b=need-R@f0
            w=1/np.sqrt(np.diag(Mr)*20+.4*Dr+1e-3)  # light joints need finer torque
            w=np.where(s.loose,0,w); A=A*w[:,None]; b=b*w
            seized=s.seized; b=b-A[:,seized].sum(1); A[:,seized]=0   # a locked muscle is a load the others must fight
            a=s.solve(A,b,d.act.copy()); a[s.disabled]=0; a[s.seized]=1
            s.resid=np.abs(A@np.where(s.seized,0,a)-b)/np.maximum(w,1e-9); s.need=need
            tau=np.where(a>d.act,.015,.05); u=np.clip(d.act+(a-d.act)*np.maximum(tau/s.dt,1),0,1)
        else: a=np.zeros(nu); u=a
        d.ctrl[:]=u
        for _ in range(s.n): mujoco.mj_step(m,d)
    def solve(s,A,b,prev):
        """min |Aa-b|^2 + effort|a|^2 + smooth|a-prev|^2 with 0<=a<=1, solved exactly.
        Newton on the (dof-sized) dual: a = clip((A'y + smooth*prev)/e), y = b - Aa"""
        ub=np.where(s.disabled,0.,1.); e=s.effort+s.smooth; off=s.smooth*prev/e
        y=getattr(s,'y',np.zeros_like(b))
        def phi(y):
            v=A.T@y/e+off; a=np.clip(v,0,ub)
            return .5*y@y-b@y+e*np.sum(v*a-.5*a*a),a,v
        f,a,v=phi(y); s.iters=0
        for _ in range(40):
            g=y-b+A@a
            if np.abs(g).max()<1e-6*(1+np.abs(b).max()): break
            F=A[:,(v>0)&(v<ub)]
            dy=-cho_solve(cho_factor(np.eye(len(b))+F@F.T/e),g); t=1.
            while True:
                f2,a2,v2=phi(y+t*dy)
                if f2<=f+1e-4*t*(g@dy)+1e-12 or t<1e-4: break
                t*=.5
            y=y+t*dy; f,a,v=f2,a2,v2; s.iters+=1
        s.y=y
        return a

REST=dict(shoulder_elv_r=6,shoulder_elv_l=6,elbow_flexion_r=12,elbow_flexion_l=12,knee_angle_r=5,knee_angle_l=5)
for side in "rl":
    for f in "2345": REST[f"mcp{f}_flexion_{side}"]=20
REST|={"pm2_flexion_r":25,"pm3_flexion_r":25,"pm4_flexion":25,"pm5_flexion_r":25,**{f"pm{f}_flexion_l":25 for f in "2345"}}
def both(**k): return {f"{a}_{s}":v for a,v in k.items() for s in "rl"}
POSES=[("Rest",{}),
 ("Arms out",both(shoulder_elv=88,elv_angle=0,elbow_flexion=8)),
 ("Reach forward",both(shoulder_elv=85,elv_angle=88,elbow_flexion=10)),
 ("Overhead",both(shoulder_elv=150,elv_angle=45,elbow_flexion=15)),
 ("Double biceps",both(shoulder_elv=88,elv_angle=0,elbow_flexion=115,shoulder_rot=-60,pro_sup=-50)),
 ("Bend and twist",dict(flex_extension=-30,axial_rotation=20,**both(shoulder_elv=40,elv_angle=80,elbow_flexion=30))),
 ("High kick",dict(hip_flexion_r=62,knee_angle_r=20,hip_flexion_l=-12,shoulder_elv_l=70,elv_angle_l=80,shoulder_elv_r=45)),
 ("Seated",both(hip_flexion=88,knee_angle=88,shoulder_elv=45,elv_angle=70,elbow_flexion=60)),
]
def target(ctl,p):
    q=np.zeros(len(ctl.ind)); t=REST|p
    for n,v in t.items(): q[ctl.col[ctl.jn[n]]]=np.radians(v)
    lo,hi=ctl.m.jnt_range[ctl.ind].T
    return np.clip(q,lo+.03,hi-.03)
