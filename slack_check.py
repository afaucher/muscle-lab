from gym import *
G=Gym(); m,c,d=G.m,G.c,G.d; nm=[mujoco.mj_id2name(m,mujoco.mjtObj.mjOBJ_ACTUATOR,i) for i in range(m.nu)]
q,Gm=c.full(target(c,{})); d.qpos[:]=q; d.qvel[:]=0; d.act[:]=0; mujoco.mj_forward(m,d); f0=d.actuator_force.copy(); L=m.actuator_lengthrange; p=m.actuator_gainprm; L0=(L[:,1]-L[:,0])/(p[:,1]-p[:,0]); nl=p[:,0]+(d.actuator_length-L[:,0])/L0
mom=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); T=(mom@Gm)*f0[:,None]
print("passive tension at rest, >30 N:",[(nm[i],round(-f0[i]),round(float(nl[i]),2),"max",round(float(p[i,2]))) for i in np.argsort(f0) if f0[i]<-30][:24])
for j in ("flex_extension","shoulder_elv_r","elv_angle_r","shoulder_rot_r","elbow_flexion_r","hip_flexion_r","knee_angle_r","ankle_angle_r"):
    k=G.jn.index(j); g=(Gm.T@d.qfrc_bias)[k]; o=np.argsort(-np.abs(T[:,k]))[:4]; print(f"{j:16s} gravity needs {g:6.1f} Nm, slack-muscle pull {T[:,k].sum():6.1f} Nm:",[(nm[i],round(float(T[i,k]),1)) for i in o if abs(T[i,k])>.3])
A=G.problem.__func__
EX["Standing at rest"]=({},[],"",["Soleus"])
a,e=G.solve(*G.problem("Standing at rest")); print({k:round(v) for k,v in G.groups(a).items() if v>3})
