from splice import *
LEGS=under("femur_r","femur_l"); ARMS=under("clavicle_r","clavicle_l"); HEAD=under("neck"); ALL=set(BN[1:]); MID=-.025
CHEST=under("lumbar3")                                             # upper loins, ribs, arms, neck and head
def neck(tag,at,to,pivot,up):
    """the head of that copy as a piece of its own, tipped up, on a neck that can move"""
    d=mujoco.MjData(M); mujoco.mj_kinematics(M,d); p=np.asarray(to)+at@(d.xpos[BI["torso"]]+[0,.035,.40]-d.xpos[BI[pivot]])       # bottom of the neck
    h=Piece("h_",HEAD,at@Rx(-up),None,None,(tag,"torso"),bend=(35,30,45),stiff=8,same=tag); h.pivot="neck"; h.to=p+h.at@(d.xpos[BI["neck"]]-(d.xpos[BI["torso"]]+[0,.035,.40])); return h
def ogre():
    """two ribcages, four arms, one pair of legs"""
    a=Piece("a_",ALL-HEAD); b=Piece("b_",CHEST,Rx(0),"lumbar3",(MID,.235,1.485),("a_","torso"),bend=(20,15,15),stiff=30)
    return [a,b]
def centaur():
    """a whole body, with a second trunk and pair of legs behind it"""
    a=Piece("a_",ALL-HEAD-ARMS,Rx(68),"pelvis",(MID,.95,.98)); d=np.array([0,-1,0.]); 
    b=Piece("b_",ALL,np.eye(3),"pelvis",(MID,.30,1.10),("a_","torso"),bend=(20,15,15),stiff=40)
    return [a,b]
def crawler():
    """three ribcages in a row and six arms, belly to the floor"""
    R=Rx(90); y=.55; z=.42
    a=Piece("a_",ALL-HEAD-LEGS,R,"lumbar3",(MID,y,z),curl=0,wrist=85); b=Piece("b_",CHEST-HEAD,R,"lumbar3",(MID,y-.40,z),("a_","torso"),bend=(20,20,15),stiff=30,curl=0,wrist=85); c=Piece("c_",CHEST-HEAD,R,"lumbar3",(MID,y-.80,z),("b_","torso"),bend=(20,20,15),stiff=30,curl=0,wrist=85)
    return [a,b,c,neck("c_",R,(MID,y-.80,z),"lumbar3",38)]
def brute():
    """one body with arms half as long again and short legs, down on its hands"""
    z={"torso":1.18,"femur_r":.78,"femur_l":.78,"humerus_r":1.45,"humerus_l":1.45,"clavicle_r":1.25,"clavicle_l":1.25,"neck":1.0,"lunate_r":1.3,"lunate_l":1.3}
    a=Piece("a_",ALL,size=z,curl=0,wrist=85); return [a]
ALLB=dict(ogre=ogre,centaur=centaur,crawler=crawler,brute=brute)
if __name__=="__main__":
    for n,f in ALLB.items():
        p=f(); m,e=splice(p,n); mujoco.mj_saveModel(m,f"/tmp/{n}.mjb")
        L=m.actuator_lengthrange; d=mujoco.MjData(m); mujoco.mj_forward(m,d); print("   forces ok",np.isfinite(d.qacc).all(),"stand-ins",sum(1 for P in p for u in P.muscles if any(not P.K[M.site_bodyid[M.wrap_objid[k]]] for k in range(M.tendon_adr[u],M.tendon_adr[u]+M.tendon_num[u]) if M.wrap_type[k]==3)))
