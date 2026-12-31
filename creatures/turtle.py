"""Turtle man on a real snapping turtle's bones. Set aside: not on the review sheet, not planned for the game.
python creatures/turtle.py writes lab/skeletons/b08.js with it; python creatures/twenty.py 8 puts the old one back."""
from twenty import *; import twenty
twenty.ALL[:]=[a for a in twenty.ALL if a[0]!=8]
@body(8,"Turtle man","A whole snapping turtle at 300%: shell, shoulders, hips, neck and tail. Human arms, legs and head.","A human head, as here, or the turtle's beak?")
def _(C):
    G=real.load("snapping_turtle"); z=3.; Y0=.375; P=lambda p: A(p)*z+[0,Y0,0]; W=dict(r="R",l="L"); nm=dict(shell="Shell",pelvis="Pelvis",belly_front_centre="Front middle belly plate",belly_front="Front belly plate",belly_middle="Middle belly plate",belly_rear="Rear belly plate",scapula="Shoulder blade",coracoid="Lower shoulder bone (coracoid)",hip_vertebra="Hip back bone",tail="Tail bone",tail_plate="Tail plate")
    for k,(v,f) in G.items():
        g=re.sub(r"_(\d+|[LR])$","",k)
        if g in nm: b=Bone(v,f,"turtle",nm[g]); b.side="l" if k[-2:]=="_L" else "r"; C.add(b,np.eye(3)*z,P((0,0,0)))
    J=[real.touch(G[a][0],G[b][0]) for a,b in zip(["shell"]+[f"neck_{i}" for i in range(8,1,-1)],[f"neck_{i}" for i in range(8,0,-1)])]; p=P(J[0])*A(0,1,1); O=[p]
    for k,an in enumerate(np.radians([-55,-38,-8,22,38,42])): a0,a1=J[k],J[k+1]; d=A(0,np.sin(an),np.cos(an)); p1=p+d*np.linalg.norm(a1-a0)*z; C.seg([Bone(*G[f"neck_{8-k}"],"turtle",f"Neck bone {8-k}")],a0,a1,rod(a0,a1),p,p1,rod(A(0,0,0),d),z); p=p1; O.append(p)
    q=C.spine([p,p+[0,.013,.016],p+[0,.034,.028]],["Axis (C2)","Atlas (C1)"],(0,-.8,.6),fit=False); C.head(q[-1]["p"]+[0,.013,.004],up=(0,1,.05),fwd=(0,-.04,1),jaw=10)
    for w in "rl":
        s=SG[w]; u=W[w]; sh=P(real.touch(G["humerus_"+u][0],np.vstack([G["scapula_"+u][0],G["coracoid_"+u][0]]))); hi=P(real.touch(G["femur_"+u][0],G["pelvis"][0])); C.arm(w,sh,(s*.43,.042,.47 if w=="r" else .33),elbow=(s,.35,-.5),along=(s*.35,-.05,1),palm=(0,-1,0),curl=[-5,8,8],spread=12,size=.86); C.leg(w,hi,(s*.42,.065,-.38 if w=="r" else -.24),knee=(s*.9,.25,.6),toe=(s*.6,0,.8),size=.7)
        if w=="r": C.j(sh,"merge","human arm in a turtle's shoulder","The turtle's shoulder blade stands upright inside the ribs and props up the shell; a second strut runs back along the belly plate."); C.j(hi,"merge","human leg in a turtle's hip","Legs at 70% size, or they could not fold under the rim.")
    C.j(O[-1],"merge","turtle neck to human neck","The turtle's top two neck bones make way for ours. A turtle's skull turns on one ball, ours rocks on two, so our skull needs our own top bones."); C.j(O[2],"changed","neck bent in an S","The turtle folds it further, until the head is under the shell. A human head is too big to follow."); C.j(P((-.07,.033,.0)),"known","ribs grown into a shell","The turtle's own. It can't breathe with its ribs; belly muscles do it.")
if __name__=="__main__": print(*export(8))
