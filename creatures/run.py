import sys,time; from hold import *; np.set_printoptions(suppress=True,linewidth=200)
STAND={}
LEG=lambda t,h,k,a: {t+"hip_flexion_.":h,t+"knee_angle_.":k,t+"ankle_angle_.":a}
ARM=lambda t,sv,el,ps=0,ea=0: {t+"shoulder_elv_.":sv,t+"elv_angle_.":ea,t+"elbow_flexion_.":el,t+"pro_sup_.":ps}
def feet(t,y,w=.10): return {t+"foot_r":(MID-w,y),t+"foot_l":(MID+w,y)}
def hands(t,y,w=.25): return {t+"hand_r":(MID-w,y),t+"hand_l":(MID+w,y)}
Z=lambda z: (None,None,z)
def make(n,x=(.25,.27,.25),z=(.50,.52,.52),sv=50,el=45,br=(.5,-.35,50,.55,40,0),cw=.12,pel=8,**how):
    B=Beast(n,**how); I=np.eye(3)
    if n=="ogre": w=feet("a_",.2,.12); q=B.setup(list(w),w,{"a_torso":8,"b_torso":8},LEG("a_",25,40,15)|ARM("a_",35,50)|ARM("b_",40,60),yaw=8,lean=-.09,guide=[("a_pelvis",(I,.3,Z(.93))),("a_torso",(Rx(-3),.3,None)),("b_torso",(I,.3,None))])
    if n=="centaur": w=feet("a_",.98,cw)|feet("b_",.22,cw); q=B.setup(list(w),w,{"a_torso":8,"b_torso":8,"a_pelvis":pel},LEG("a_",75,30,10)|LEG("b_",15,30,10)|ARM("b_",30,60),yaw=8,lean=-.07,guide=[("a_pelvis",(I,.3,Z(.90))),("a_torso",(I,.1,None)),("b_pelvis",(I,.3,Z(.90))),("b_torso",(I,.3,None))])
    if n=="crawler": w=hands("a_",.16,x[0])|hands("b_",-.25,x[1])|hands("c_",-.66,x[2]); q=B.setup(list(w),w,{"a_torso":8,"b_torso":8,"c_torso":8},ARM("[abc]_",sv,el,20,30),yaw=20,lean=0,guide=[("a_torso",(I,.3,Z(z[0]))),("b_torso",(I,.3,Z(z[1]))),("c_torso",(I,.3,Z(z[2])))])
    if n=="brute": fy,hy,pt,pz,pp,le=br; w=feet("a_",fy,.17)|hands("a_",hy,.30); q=B.setup(list(w),w,{"a_torso":8},LEG("a_",85,50,10)|ARM("a_",50,20,20,40),yaw=12,lean=le,guide=[("a_torso",(Rx(pt),.2,None)),("a_pelvis",(Rx(pp),.2,Z(pz)))])
    return B
def real(B):
    f=np.zeros(6); t=0
    for c in range(B.d.ncon): mujoco.mj_contactForce(B.m,B.d,c,f); t+=f[0]
    return t
GAIT=dict(crawler=dict(groups=[["a_hand_r","b_hand_l","c_hand_r"],["a_hand_l","b_hand_r","c_hand_l"]],v=(0,-.35),T=.38,both=.10,lift=.07),
    centaur=dict(groups=[["a_foot_r"],["b_foot_r"],["a_foot_l"],["b_foot_l"]],v=(0,-.22),T=.42,both=.16,lift=.07),
    ogre=dict(groups=[['a_foot_r'],['a_foot_l']],v=(0,-.12),T=.45,both=.8,lift=.06,shift=.25),
    brute=dict(groups=[["a_foot_r"],["a_hand_r"],["a_foot_l"],["a_hand_l"]],v=(0,-.22),T=.42,both=.16,lift=.07))
if __name__=="__main__":
    for n in sys.argv[1].split(","):
        B=make(n); print("  start: off by (cm, deg)",{k:(float(a) if a is not None else None,float(b) if b is not None else None) for k,(a,b) in B.err.items()},"ends",{k:float(v) for k,v in B.report().items()},"height",round(B.com0[2],2)); t0=time.time(); secs=float(sys.argv[2])
        for k in range(int(secs/B.dt)):
            B.tick()
            if k%50==49: print(f"  {B.t:.1f}s off cm {(B.comerr*100).round(1)} floor plan {B.floor:.0f} real {real(B):.0f}/{B.m.body_mass.sum()*9.81:.0f} N effort {np.mean(B.effort[-50:]):.3f} flat out {(B.a>.98).sum()} short {np.abs(B.resid).max():.0f} {B.jn[np.abs(B.resid).argmax()]}")
            if B.d.subtree_com[0][2]<.6*B.com0[2] or not np.isfinite(B.d.qpos).all(): print("  FELL",round(B.t,2)); break
        print("  %.1f ms a tick"%((time.time()-t0)/(k+1)*1000))
