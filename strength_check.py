from muscle_pose import *; from scipy.optimize import linprog
# static check: can activations 0..1 hold each pose at all?
for L in (0,1,2,3,5):
    m=build(L); c=MusclePose(m); jn=[mujoco.mj_id2name(m,3,j) for j in c.ind]; out=[]
    for pn,p in POSES[:5]:
        d=c.d; q,G=c.full(target(c,p)); d.qpos[:]=q; d.qvel[:]=0; d.act[:]=0; mujoco.mj_forward(m,d); f0=d.actuator_force.copy(); d.act[:]=1; mujoco.mj_forward(m,d); g=d.actuator_force-f0
        mom=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); R=(mom@G).T
        b=G.T@(d.qfrc_bias-d.qfrc_passive)-R@f0; n=len(b); A=R*g
        r=linprog(np.r_[np.zeros(m.nu),np.ones(2*n)],A_eq=np.hstack([A,np.eye(n),-np.eye(n)]),b_eq=b,bounds=[(0,1)]*m.nu+[(0,None)]*(2*n)); s=r.x[m.nu:m.nu+n]-r.x[m.nu+n:]
        i=np.argsort(-np.abs(s))[:2]; out.append(f"{pn[:8]} short {np.abs(s).sum():.1f}Nm {[jn[k] for k in i if abs(s[k])>.05]}")
    print(L,"kg |"," | ".join(out),flush=True)
