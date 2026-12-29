"""An uncut copy must behave exactly like the body it was copied from."""
from beasts import *
m,e=splice([Piece("a_",ALL,curl=0)],"copy",palms=False); a=mujoco.MjData(m); b=mujoco.MjData(M); rng=np.random.default_rng(0)
J=[(mujoco.mj_name2id(m,3,"a_"+n),j) for j,n in enumerate(JN) if not n.startswith("root") and not isfinger(j)]; A=int(O.mjOBJ_ACTUATOR); u=[mujoco.mj_name2id(m,A,"a_"+N(A,i)) for i in range(M.nu)]; keep=m.actuator_gainprm[u,2]>1e-3
for t in range(5):
    b.qpos[:]=fused_pose(0)
    for k,j in J:
        a.qpos[k]=b.qpos[j]=M.qpos0[j]+rng.uniform(-.4,.4)*(M.jnt_type[j]==3)
    a.act[:]=b.act[:]=.5; mujoco.mj_forward(m,a); mujoco.mj_forward(M,b); l=np.abs(a.actuator_length[u]-b.actuator_length)*1000*keep; f=np.abs(a.actuator_force[u]-b.actuator_force)*keep
    i=l.argmax(); k=f.argmax(); print("worst length mm %.3f %s   worst force N %.2f %s of %.0f"%(l[i],N(A,i),f[k],N(A,k),abs(b.actuator_force[k])))
import sys
if len(sys.argv)>1:
    bad=[N(A,i) for i in np.argsort(-l)[:14]]; print(bad,np.round(np.sort(-l)[:14],2))
    i=N_=[N(A,x) for x in range(M.nu)].index("vasmed_r"); t=M.actuator_trnid[i][0]; t2=m.actuator_trnid[u[i]][0]
    for MM,dd,tt in ((M,b,t),(m,a,t2)):
        for k in range(MM.tendon_adr[tt],MM.tendon_adr[tt]+MM.tendon_num[tt]):
            o=MM.wrap_objid[k]; ty=MM.wrap_type[k]; n=mujoco.mj_id2name(MM,6 if ty==3 else 5,o); print(ty,n,MM.wrap_prm[k],(dd.site_xpos if ty==3 else dd.geom_xpos)[o].round(4),mujoco.mj_id2name(MM,1,(MM.site_bodyid if ty==3 else MM.geom_bodyid)[o]), None if ty==3 else MM.geom_size[o])
        print()
    for n in BN:
        i2=mujoco.mj_name2id(m,1,"a_"+n)
        if i2>0 and np.abs((a.xpos[i2]-a.xpos[mujoco.mj_name2id(m,1,"a_pelvis")])-(b.xpos[BI[n]]-b.xpos[BI["pelvis"]])).max()>1e-4: print("bone off",n)
