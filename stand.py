"""Standing free: pelvis unpinned, feet on the floor, muscles only.
Each tick: (1) choose joint accelerations that keep the feet planted, the centre of mass over them, the trunk upright and
the pose close to target; (2) find the muscle activations AND floor pushes that produce them (floor can only push)."""
from muscle_pose import *; import strengths, re
def model(root=True,load=0):
    s=myo_sim.load_spec("myofullbody"); b=None
    for j in s.joints:
        if j.name=="root": b=j.parent; s.delete(j); break
    for k in list(s.keys): s.delete(k)
    m0=s.compile()
    b=s.body("Full Body")
    for n,t,ax in (("root_x",0,(1,0,0)),("root_y",0,(0,1,0)),("root_z",0,(0,0,1)),("root_rz",1,(0,0,1)),("root_ry",1,(0,1,0)),("root_rx",1,(1,0,0))):
        j=b.add_joint(); j.name=n; j.type=mujoco.mjtJoint.mjJNT_SLIDE if t==0 else mujoco.mjtJoint.mjJNT_HINGE; j.axis=ax; j.pos=[0,0,0]; j.damping=[0,0,0]; j.armature=0; j.limited=0
    m=s.compile(); return m
class Stand:
    def __init__(s,m,tune=True,effort=1e-3,smooth=3e-3,dt=.01,mu=.9):
        s.m=m
        if tune: s.tuned(m)
        s.d=mujoco.MjData(m); s.scr=mujoco.MjData(m); s.dt=dt; s.n=round(dt/m.opt.timestep); s.e=effort; s.sm=smooth; s.mu=mu
        N=lambda t,i:mujoco.mj_id2name(m,t,i) or ""; s.jn_all=[N(3,j) for j in range(m.njnt)]; s.dep={int(m.eq_obj1id[i]):i for i in range(m.neq)}; s.ind=[j for j in range(m.njnt) if j not in s.dep]; s.jn=[s.jn_all[j] for j in s.ind]; s.col={j:k for k,j in enumerate(s.ind)}
        s.mus=[N(mujoco.mjtObj.mjOBJ_ACTUATOR,i) for i in range(m.nu)]; s.disabled=np.zeros(m.nu,bool); s.seized=np.zeros(m.nu,bool)
        s.bid=lambda n:mujoco.mj_name2id(m,1,n); s.gn=[N(5,g) for g in range(m.ngeom)]
        foot=[g for g,n in enumerate(s.gn) if re.match(r"(foot_col|bofoot_col)",n)]; floor=[g for g in range(m.ngeom) if m.geom_type[g]==0]; s.foot=foot
        m.geom_contype[:]=0; m.geom_conaffinity[:]=0
        for g in foot+floor: m.geom_contype[g]=1; m.geom_conaffinity[g]=1; m.geom_friction[g,0]=mu; m.geom_condim[g]=3
        s.body=[g for g in range(m.ngeom) if m.geom_group[g]==4 and g not in foot]          # the rest of the body can hit the floor too
        for g in s.body: m.geom_contype[g]=1; m.geom_conaffinity[g]=0; m.geom_condim[g]=3; m.geom_friction[g,0]=.7
        m.geom_contype[foot]=1; m.geom_conaffinity[foot]=0; m.geom_contype[floor]=0; m.geom_conaffinity[floor]=1
        s.root=[k for k,n in enumerate(s.jn) if n.startswith("root")]; s.y=None
    def tuned(s,m):
        """same corrections as strengths.tune, worked out on the pinned body and copied over by name"""
        p=build(); strengths.tune(p,fibres=False); ix={mujoco.mj_id2name(p,mujoco.mjtObj.mjOBJ_ACTUATOR,i):i for i in range(p.nu)}
        for i in range(m.nu): k=ix[mujoco.mj_id2name(m,mujoco.mjtObj.mjOBJ_ACTUATOR,i)]; m.actuator_gainprm[i]=p.actuator_gainprm[k]; m.actuator_biasprm[i]=p.actuator_biasprm[k]
    full=MusclePose.full
    def pose(s,p):
        q=np.zeros(len(s.ind))
        for n,v in (REST|p).items(): q[s.col[s.jn_all.index(n)]]=np.radians(v)
        lo,hi=s.m.jnt_range[s.ind].T; lim=s.m.jnt_limited[s.ind]>0; return np.where(lim,np.clip(q,lo+.03,hi-.03),q)
    def place(s,q):
        """drop the feet onto the floor"""
        d=s.d; d.qpos[:]=s.full(q)[0]; d.qvel[:]=0; mujoco.mj_forward(s.m,d)
        low=min(d.geom_xpos[g][2]-s.m.geom_rbound[g]*0-s.low(g) for g in s.foot); q=q.copy(); q[s.jn.index("root_z")]-=low-.0005; d.qpos[:]=s.full(q)[0]; mujoco.mj_forward(s.m,d); return q
    def low(s,g):
        t,z=s.m.geom_type[g],s.m.geom_size[g]; R=s.d.geom_xmat[g].reshape(3,3)
        if t==2: return z[0]
        if t==3: return z[0]+z[1]*abs(R[2,2])
        if t==4: return np.linalg.norm(z*R[2])
        if t==5: return z[1]*abs(R[2,2])+z[0]*np.sqrt(max(0,1-R[2,2]**2))
        if t==6: return np.abs(z*R[2]).sum()
        return 0
    def flat(s,q):
        d=s.d
        for _ in range(12):
            d.qpos[:]=s.full(q)[0]; mujoco.mj_forward(s.m,d)
            for z in "rl":
                for gn,jn,k in (("foot_col1_"+z,"ankle_angle_"+z,1.),("bofoot_col2_"+z,"mtp_angle_"+z,1.)):
                    g=s.gn.index(gn); i=s.jn.index(jn); f=lambda: s.d.geom_xmat[g].reshape(3,3)[2,2]*np.sign(-s.d.geom_xmat[g].reshape(3,3)[1,2]); z0=f(); q1=q.copy(); q1[i]+=.01; d.qpos[:]=s.full(q1)[0]; mujoco.mj_forward(s.m,d); sl=(f()-z0)/.01; q=q.copy(); q[i]-=np.clip(z0/sl if abs(sl)>.1 else 0,-.1,.1); d.qpos[:]=s.full(q)[0]; mujoco.mj_forward(s.m,d)
        q=s.place(q)
        return q
    def balanced(s,q):
        """tilt the body at the ankles until its weight sits 4.5 cm in front of them"""
        d=s.d
        for _ in range(8):
            q=s.flat(q); ank=np.mean([d.xpos[s.bid('talus_'+z)][1] for z in 'rl']); e=d.subtree_com[0][1]-(ank-.045)
            if abs(e)<.002: break
            i=s.jn.index('root_rx'); q=q.copy(); q[i]+=1e-3; d.qpos[:]=s.full(q)[0]; mujoco.mj_forward(s.m,d); q0=q.copy(); a0=d.subtree_com[0][1]-np.mean([d.xpos[s.bid('talus_'+z)][1] for z in 'rl']); q[i]-=1e-3; d.qpos[:]=s.full(q)[0]; mujoco.mj_forward(s.m,d); a1=d.subtree_com[0][1]-np.mean([d.xpos[s.bid('talus_'+z)][1] for z in 'rl']); q[i]-=np.clip((a1+.045)/((a0-a1)/1e-3),-.1,.1)
        return s.flat(q)
    def start(s,q):
        d=s.d; q=s.balanced(q)
        s.qr=q; s.com0=d.subtree_com[0].copy(); s.feet0={}
        for b in ("calcn_r","calcn_l"): s.feet0[b]=(d.xpos[s.bid(b)].copy(),d.xmat[s.bid(b)].reshape(3,3).copy())
        P=np.array([d.geom_xpos[g]+sg*d.geom_xmat[g].reshape(3,3)[:,2]*(s.m.geom_size[g][1] if s.m.geom_type[g]==3 else 0) for g in s.foot for sg in(-1,1)]); s.heel,s.toe=P[:,1].max()+.015,P[:,1].min()-.015; s.poly=(np.array([P[:,0].min()-.01,s.toe]),np.array([P[:,0].max()+.01,s.heel])); s.kcp=getattr(s,'kcp',1.2); s.edge=getattr(s,'edge',.03); s.support=np.array([P[:,0].mean(),d.subtree_com[0][1],0]); s.torso0=d.xmat[s.bid("torso")].reshape(3,3).copy(); s.y=None
        return q
    def tick(s,qt=None,active=True,comxy=None,push=None):
        m,d=s.m,s.d; mujoco.mj_forward(m,d); qt=s.qr if qt is None else qt; qi=d.qpos[s.ind]; vi=d.qvel[s.ind]; _,G=s.full(qi); n=len(s.ind)
        if not active: d.ctrl[:]=0
        else:
            rows=[];rhs=[]
            def task(J,acc,w): rows.append(np.sqrt(w)*(J@G)); rhs.append(np.sqrt(w)*np.asarray(acc))
            def err(R,R0): E=R0@R.T; return .5*np.array([E[2,1]-E[1,2],E[0,2]-E[2,0],E[1,0]-E[0,1]])
            for b,(p0,R0) in s.feet0.items():
                i=s.bid(b); Jp=np.zeros((3,m.nv)); Jr=np.zeros((3,m.nv)); mujoco.mj_jacBody(m,d,Jp,Jr,i); v=np.r_[Jp@d.qvel,Jr@d.qvel]
                pass
                task(Jp,-20*v[:3]+np.clip(100*(p0-d.xpos[i]),-20,20),300); task(Jr,-20*v[3:]+np.clip(100*err(d.xmat[i].reshape(3,3),R0),-20,20),30)
            Jc=np.zeros((3,m.nv)); mujoco.mj_jacSubtreeCom(m,d,Jc,0); com=d.subtree_com[0]; vc=Jc@d.qvel; tgt=np.r_[(s.support[:2] if comxy is None else comxy),s.com0[2]]
            s.comerr=com-tgt; h=max(.4,com[2]); w2=9.81/h; cp=com[:2]+vc[:2]/np.sqrt(w2)      # where the body is headed ("capture point")
            cop=cp+s.kcp*(cp-tgt[:2]); lo,hi=s.poly; cop=np.clip(cop,lo+s.edge,hi-s.edge)            # press there, but only under the feet
            axy=w2*(com[:2]-cop); task(Jc,np.r_[axy,np.clip(40*(tgt[2]-com[2])-12*vc[2],-5,8)],60)
            i=s.bid("torso"); Jr=np.zeros((3,m.nv)); mujoco.mj_jacBody(m,d,None,Jr,i); task(Jr,40*err(d.xmat[i].reshape(3,3),s.torso0)-12*(Jr@d.qvel),8)
            i=s.bid("pelvis"); 
            free=np.ones(n); free[s.root]=0; D=np.sqrt(1.)*np.diag(free); rows.append(D); rhs.append(free*(60*(qt-qi)-13*vi)); rows.append(np.eye(n)*.03); rhs.append(np.zeros(n))
            qdd=np.linalg.lstsq(np.vstack(rows),np.concatenate(rhs),rcond=None)[0]
            M=np.zeros((m.nv,m.nv)); mujoco.mj_fullM(m,d,M); Mr=G.T@M@G; x=s.scr; x.qpos[:]=d.qpos; x.qvel[:]=0; x.act[:]=0; mujoco.mj_forward(m,x); f0=x.actuator_force.copy(); x.act[:]=1; mujoco.mj_fwdActuation(m,x); g=x.actuator_force-f0
            mom=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); R=(mom@G).T; Dr=(G**2).T@m.dof_damping
            need=Mr@qdd+.05*Dr*free*60*(qt-qi)+G.T@(x.qfrc_bias-x.qfrc_passive)-R@f0
            C=[]
            for g_ in s.foot:                                     # foot points on, or a hair above, the floor
                if m.geom_type[g_]!=3: continue
                ax=d.geom_xmat[g_].reshape(3,3)[:,2]*m.geom_size[g_][1]
                for sg in (-1,1):
                    p=d.geom_xpos[g_]+sg*ax; p=np.array([p[0],p[1],p[2]-m.geom_size[g_][0]])
                    if p[2]>.03: continue
                    Jp=np.zeros((3,m.nv)); mujoco.mj_jac(m,d,Jp,None,p,m.geom_bodyid[g_]); JG=Jp@G
                    for e in ((s.mu*.7,0),(-s.mu*.7,0),(0,s.mu*.7),(0,-s.mu*.7)): C.append(JG.T@np.array([e[0],e[1],1.])*100)
            A=np.c_[R*g,np.array(C).T] if C else R*g; nc=A.shape[1]-m.nu; w=1/np.sqrt(np.diag(Mr)*20+.4*Dr+1e-3); w[s.root]=.6
            seiz=A[:,:m.nu][:,s.seized].sum(1); A=A.copy(); A[:,:m.nu][:,s.seized]=0; b=(need-seiz)*w; A=A*w[:,None]
            a=s.solve(A,b,np.r_[d.act,np.zeros(nc)],np.r_[np.where(s.disabled|s.seized,0.,1.),np.full(nc,30.)],nc); s.resid=(A@a-b)/w; s.floor=100*a[m.nu:].sum(); a=a[:m.nu]; a[s.seized]=1; s.a=a
            tau=np.where(a>d.act,.015,.05); d.ctrl[:]=np.clip(d.act+(a-d.act)*np.maximum(tau/s.dt,1),0,1)
        d.xfrc_applied[:]=0
        if push is not None: d.xfrc_applied[s.bid(push[0]),:3]=push[1]
        for _ in range(s.n): mujoco.mj_step(m,d)
    def solve(s,A,b,prev,ub,nc):
        e=np.full(A.shape[1],s.e+s.sm); sm=np.full(A.shape[1],s.sm)
        if nc: e[-nc:]=4e-3; sm[-nc:]=0
        off=sm*prev/e; y=s.y if s.y is not None else np.zeros_like(b); v=A.T@y/e+off
        for it in range(80):
            a=np.clip(v,0,ub); g=y-b+A@a
            if np.abs(g).max()<1e-6*(1+np.abs(b).max()): break
            F=(v>0)&(v<ub); AF=A[:,F]; dy=-cho_solve(cho_factor(np.eye(len(b))+(AF/e[F])@AF.T),g); u=A.T@dy/e
            # exact line search: the slope along dy only ever rises, so bisect for where it crosses zero
            slope=lambda t: dy@(y+t*dy-b)+(A.T@dy)@np.clip(v+t*u,0,ub); lo,hi=0.,1.
            if slope(1.)>0:
                for _ in range(40):
                    t=.5*(lo+hi); lo,hi=(t,hi) if slope(t)<0 else (lo,t)
                t=.5*(lo+hi)
            else: t=1.
            y=y+t*dy; v=v+t*u
        s.y=y; s.iters=it; return np.clip(v,0,ub)
if __name__=="__main__":
    m=model(); s=Stand(m); print("dofs",len(s.ind),"foot shapes",[(s.gn[g],int(m.geom_type[g]),m.geom_size[g].round(3).tolist()) for g in s.foot]); q=s.start(s.pose(dict(hip_flexion_r=6,hip_flexion_l=6,knee_angle_r=10,knee_angle_l=10,ankle_angle_r=5,ankle_angle_l=5)))
    print("heel",round(s.heel,3),"toe",round(s.toe,3),"target",s.support.round(3),"com",s.com0.round(3),"foot z",[round(float(s.d.geom_xpos[g][2]),3) for g in s.foot])
    for k in range(500):
        s.tick()
        if k%25==0: print(f"{k*s.dt:.2f}s com off cm {(s.comerr*100).round(1)} contacts {s.d.ncon} floor {s.floor:.0f}N act {s.a.mean():.3f} sat {(s.a>.98).sum()} resid {np.abs(s.resid).max():.1f} ({s.jn[int(np.abs(s.resid).argmax())]}) head z {s.d.xpos[s.bid('head')][2]:.2f}",flush=True)
        if s.d.xpos[s.bid('head')][2]<1.2: print("FELL at",k*s.dt); break
