"""Twenty mixed bodies, bones only: python creatures/twenty.py [numbers] writes lab/skeletons/bodies.json and .bin for the review sheet.
Each says which joints are as in nature, which are changed and where two animals or two copies were merged, and why."""
import sys,real; from bones import *
LUM,THO,CER=VERT[:5],VERT[5:17],VERT[17:]; T=lambda *k: [f"Vertebra T{i}" for i in k]; I3=np.eye(3); STERN=["Manubrium of sternum","Body of sternum","Xiphoid process"]; SG=dict(r=-1,l=1)
CAGE=THO+[RIB(i) for i in range(1,13)]+[CART(i) for i in range(1,11)]+STERN; NAT=lambda p,M,t: M@A(p)+A(t); OBO=lambda M,c,at: A(at)-M@A(c)
def sternum(C,top,low,front,size=1.,parts=1):
    """the plate in front, as long as it has to be"""
    m=MAN[STERN[1]].V; a0,a1=end(m,Y,.03),end(m,-Y,.03); a0[0]=a1[0]=0; P=[A(top)+(A(low)-A(top))*i/parts for i in range(parts+1)]
    for p,q in zip(P,P[1:]): C.seg([h(STERN[1])],a0,a1,Z,p,q,front,size)
def close(C,rings,line,front,free=3,r=.0065,rise=.035):
    """new cartilage from the rib tips to the plate in front; the last ones stay free. rings: from the head end"""
    L=A([list(p) for p in line]); u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(L,axis=0),axis=1))]; at=lambda s: A([np.interp(s,u,L[:,i]) for i in range(3)]); last=.004; d=unit(L[-1]-L[0]); side=unit(np.cross(d,front))
    for k,g in enumerate(rings[:len(rings)-free]):
        s=np.clip(max(last+.010,(g["tip"]["r"]-L[0])@d-rise*min(1,k/3)),0,u[-1]); last=s
        for w in g["tip"]: p=g["tip"][w]; q=at(s); sd=side*np.sign((p-q)@side)*.014; C.bones.append(tube([p,(p*.45+(q+sd)*.55)-d*-.012,q+sd],r*g["s"],1,name="Rib cartilage",note="new, to reach the longer plate"))
def scap(C,w,top,sh,out,size=1.5):
    """a shoulder blade standing up beside the chest, as in animals that walk on their hands"""
    v=mk("shoulder",w); a=A(-.075*(1 if w=="r" else -1),1.335,-.085); C.seg([h("Scapula",w)],a,v,A(-.35 if w=="r" else .35,0,-1),A(top),A(sh),A(out),size); return A(sh)
def legs(C,hp,za=.12,zb=-.18,x=.10,**k): C.leg("r",hp["r"],(-x,.115,za),**k); C.leg("l",hp["l"],(x,.115,zb),**k)
def ghosts(C,w,names,a,b,P0,P1,front):
    """where the bone above would lie if this were its joint: for muscles only"""
    a0,a1=mk(a,w),mk(b,w); l=np.linalg.norm(P1-P0)/np.linalg.norm(a1-a0); M=frame(P1-P0,front)@np.diag([l,min(l,1),min(l,1)])@frame(a1-a0,Z).T; [C.ghost(h(n,w),M,P0-M@a0) for n in names]
TIP=end(MAN["Sacrum"].V,-Y,.04)*A(0,1,1)          # the lower end of the sacrum, where a tail starts
ALL=[]
def body(n,name,made,ask):
    def f(g): ALL.append((n,name,made,ask,g)); return g
    return f
@body(1,"Four-armed man","Human throughout. Four extra rib pairs, a second breastbone top, a second pair of shoulders.","Is the lower pair the same size as the upper, or smaller?")
def _(C):
    hp,_=C.pelvis(); q=C.chain(LUM+T(12,11,10,9,8,8,7,7,6,6,5,5,4,3,2,1)+CER,mk(LUM[0])); t1=next(d for d in q if d["n"]=="Vertebra T1"); e=t1["p"]-mk("Vertebra T1"); C.head(q[-1]["p"]+mk("occiput")-mk(VERT[-1]),jaw=6); legs(C,hp)
    C.add(h(STERN[0]),I3,e); s=mk("sc"); top=A(0,1.357,.078)+e; low=A(0,1.235,.108)+[0,e[1]-.155,e[2]+.004]; dn=A(0,-.168,.022); C.tag="low"; C.add(h(STERN[0]),np.diag([1.35,1,1]),e+dn,"second one"); C.tag=""; sternum(C,A(0,1.358,.076)+e,A(0,1.258,.092)+e,Z); sternum(C,A(0,1.358,.076)+e+dn,low+[0,.0,.02],Z)
    R=[d for d in q[::-1] if " T" in d["n"]]; close(C,R,[A(0,1.40,.045)+e,A(0,1.23,.105)+e,low],Z,3)
    a={w:C.girdle(w,I3,e) for w in "rl"}; C.tag="low"; b={w:C.girdle(w,I3,e+dn+[SG[w]*.022,0,-.018]) for w in "rl"}; C.tag=""
    C.arm("r",a["r"],a["r"]+[-.24,.02,.38],elbow=(-.6,-1,-.3),along=(.1,.35,1),palm=(0,-1,.2),curl=28,spread=5); C.arm("l",a["l"],a["l"]+[.27,-.05,.36],elbow=(.6,-1,-.3),along=(-.1,.3,1),palm=(0,-1,.2),curl=28,spread=5)
    C.tag="low"; C.arm("r",b["r"],b["r"]+[-.05,-.30,.30],elbow=(-.7,-.3,-1),along=(.35,-.1,1),palm=(1,0,0),curl=62); C.arm("l",b["l"],b["l"]+[.05,-.32,.28],elbow=(.7,-.3,-1),along=(-.35,-.1,1),palm=(-1,0,0),curl=62); C.tag=""
    C.j(b["r"],"merge","second shoulder","A whole second shoulder blade gliding on the same ribs, just below the first. It sits 2 cm further out because the chest is wider there."); C.j(A(0,1.39,.05)+e+dn,"merge","second collar bone joint","The breastbone gets a second top piece, one third wider, so the lower collar bones have something to brace on."); C.j(R[7]["p"],"changed","16 rib levels, was 12","Levels 5 to 8 appear twice. One cage, 10 cm taller, instead of two stacked."); C.j(R[9]["tip"]["r"],"changed","new rib cartilage","Reaches from the extra ribs to the longer breastbone.")
@body(2,"Ostrich with a human head","Ostrich body, legs and wings. Human skull and top two neck bones.","Keep the wings, or change them into small arms?")
def _(C):
    s=1.; [C.add(OST[n]) for n in OST if not n.startswith(("neck","skull","femur","tib","tars","phal","thumb"))]; b0=OJ["neck_1"]
    pts=[b0,b0+[0,.06,.12],b0+[0,.27,.17],b0+[0,.52,.09],b0+[0,.76,.07],b0+[0,.90,.115]]; z=np.r_[np.ones(11),np.linspace(1.,1.45,5)]; p=C.bird_neck(pts,z,(0,0,1),1,16); e=p[-1]
    e=e+[0,-.014,0]; q=C.spine([e,e+[0,.016,.008],e+[0,.036,.012]],["Axis (C2)","Atlas (C1)"],(0,-.2,1),fit=False); C.head(q[-1]["p"]+[0,.013,.002],up=(0,1,.05),fwd=(0,-.08,1),jaw=9)
    hr,hl=OJ["femur_r"],OJ["femur_l"]; f=-1.0; C.bird_leg("r",hr,(-.09,-.80,.24),(-.35,-.55,.8)); C.bird_leg("l",hl,(.09,-.80,-.24),(.35,-.8,.45))
    C.j(e,"merge","bird neck to human neck","The top five ostrich neck bones thicken step by step to 145%, until they match the human axis bone. The skull is several times heavier than an ostrich's."); C.j(p[13],"changed","thickened neck bones","Same bones, wider. They carry the heavier head."); C.j(q[-1]["p"]+[0,.013,.0],"known","nodding joint"); C.j(b0,"known","neck base")
@body(3,"Opening rib cage","Human throughout, with a second, smaller head and neck inside the chest.","Should the doors open sideways, as here, or upwards like a car bonnet?")
def _(C):
    hp,_=C.pelvis(); legs(C,hp); C.man(LUM+THO,I3,(0,0,0)); C.man([RIB(1),CART(1),STERN[0]]+[RIB(i) for i in (11,12)],I3,(0,0,0)); zh=-.012
    for w in "rl":
        s=SG[w]
        for i in range(2,11):
            c=A(s*(.075+.0085*min(i,8)+(0 if i<8 else .002)),0,zh); b=h(RIB(i),w); H_=c.copy(); v=b.V; side=v[np.abs(v[:,2]-zh)<.02]; H_[0]=side[np.argmax(np.abs(side[:,0])),0]*.97; ang=s*(96+2.0*(i-2)); R=rot(Y,ang); b=b.to(b.V,note="hinged at the side")
            C.add(cut(b,lambda c: c[:,2]<=zh)); f=cut(b,lambda c: c[:,2]>zh); f.to(f.V); C.add(f,R,H_-R@H_); C.add(h(CART(i),w),R,H_-R@H_)
            if i in (5,): C.j([H_[0],side[:,1].mean(),zh],"changed","hinge in every rib","A new joint in ribs 2 to 10, at the side where the rib bends most. I first said they would hinge at the spine, but the shoulder blades lie on the back of the ribs, so the back third has to stay still.")
        i=4; b=h(RIB(i),w); side=b.V[np.abs(b.V[:,2]-zh)<.02]; H_=A(side[np.argmax(np.abs(side[:,0])),0]*.97,0,zh); R=rot(Y,s*100); m=cut(h(STERN[1]),lambda c: (c[:,0]*s)>0); C.add(m,R,H_-R@H_,"half"); 
        if w=="r": C.j(R@(A(0,1.30,.09)-H_)+H_,"changed","split breastbone","Halves part along the middle; each rides on its own door. The top piece stays whole, so the collar bones still hold.")
    q=C.spine([(0,1.440,.0-.045),(0,1.475,-.02),(0,1.505,.03),(0,1.515,.075)],CER,(0,-.9,.6),size=1.); C.head(q[-1]["p"]+[0,-.002,.013],up=(0,.05,1),fwd=(0,-1,.10),jaw=18)
    c8=mk("Vertebra T9"); C.tag="in"; q=C.spine([c8+[0,.0,.022],c8+[0,.012,.05],c8+[0,.045,.075],c8+[0,.085,.082]],["Vertebra C5","Vertebra C4","Vertebra C3","Axis (C2)","Atlas (C1)"],(0,-.25,1),size=.72); C.head(q[-1]["p"]+[0,.011,.0],up=(0,1,-.18),fwd=(0,.1,1),size=.72,jaw=34); C.tag=""
    C.j(c8+[0,0,.02],"merge","second neck on the front of the spine","Five neck bones at 72% stand on the front of the ninth chest bone, where the heart would be. Its nerves have to join the main cord through that bone."); C.j(q[-1]["p"],"merge","second head","72% size: the largest that still fits when the doors shut.")
    for w in "rl": sh=C.girdle(w); s=SG[w]; C.arm(w,sh,sh+[s*.15,-.47,-.16],elbow=(s*.4,0,-1),palm=(-s,0,.2),curl=22)
def snake_jaw():
    """the left side of a garter snake's jaw hanger and palate, upright, midline at x=0, at about the size of a human palate"""
    S=real.load("snake"); z=.031; O={}; T=lambda v: np.c_[-(v[:,0]-np.interp(v[:,2],[1,4.3],[1.645,1.5])),-v[:,1],v[:,2]]*z
    for n in ("Quadrate","Supratemporal","Pterygoid","Palatine"): q=[(T(v),f) for v,f in real.parts(*S[n])]; O[n]=max([p for p in q if p[0][:,0].mean()>0],key=lambda p: len(p[0]))
    v=O["Quadrate"][0]; p=O["Pterygoid"][0]; l=O["Palatine"][0]; O["at"]=dict(top=real.touch(v,O["Supratemporal"][0]),jaw=end(v,-Y,.05),pal=A(end(l,Z,.04)[0],l[:,1].max(),end(l,Z,.04)[2]),mid=end(p,Z,.05),back=end(p,-Z,.05)); return O
@body(4,"Snake","Human back bones and ribs, repeated. Human skull hung on a garter snake's jaw bones.","Should it keep a pair of small arms near the head?")
def _(C):
    n=84; seq=[]; 
    for k in range(n): u=k/(n-1); seq.append("Vertebra L3" if u<.12 else T(*[11,10,9,8,7,6,5,4])[int(np.clip((u-.12)/.80*8,0,7))] if u<.92 else CER[int(np.clip((u-.92)/.08*6.99,0,6))])
    u=np.linspace(0,1,n); z=np.interp(u,[0,.12,.3,.7,.92,1],[.32,.62,1.0,1.08,1.,1.]); P=[]
    for t in np.linspace(0,1,13): P.append((.27*np.sin(t*11.)*(1-.25*t),.075+.055*min(1,t*4),-1.45+1.5*t))
    x=P[-1]; P=P[:-1]+[(x[0]*.7,.17,.10),(x[0]*.25,.38,.20),(0,.64,.12),(0,.84,.08),(0,.955,.12)]; V=[(0,-1,0)]*12+[(0,-1,.35),(0,-.45,1),(0,.1,1),(0,0,1),(0,-.1,1)]
    def rb(k,nm,u): 
        if " T" not in nm or u<.12: return None
        w=np.interp(u,[.12,.25,.6,.85,.92],[.35,.62,.72,.66,.45]); return int(np.clip(round(np.interp(u,[.12,.5,.92],[8,6,3])),3,8)),(1.,w*.92,w)
    q=C.spine(P,seq,V,size=z,ribs=rb); p=q[-1]["p"]+q[-1]["t"]*.012; f=C.head(p,up=(0,1,.25),fwd=(0,-.15,1),jaw=0,jaws=False)
    J0=mk("tmj"); Rm=rot(X,27); SN=snake_jaw()
    for w in "rl":
        s=SG[w]; m_=A(s,1,1); S=lambda n: (lambda v,g: Bone(v*m_,g if s>0 else g[:,::-1],"snake",n))(*SN[n]); k=SN["at"]; k={i:v*m_ for i,v in k.items()}; a=f(J0+[s*.070,.010,-.014]); jt=f(J0+[s*.060,-.036,.002]); n0=len(C.bones); HM=C.HM
        C.add(S("Supratemporal"),HM*1.3,a-HM@k["top"]*1.3); C.seg([S("Quadrate")],k["top"],k["jaw"],A(s,0,0),a,jt,HM@A(s,0,0)); pf=f(A(s*.011,1.549,.066)); C.add(S("Palatine"),HM,pf-HM@k["pal"]); mid=pf+HM@(k["mid"]-k["pal"]); C.seg([S("Pterygoid")],k["mid"],k["back"],Y,mid,jt+HM@A(-s*.011,.006,.004),HM@Y)
        for b_ in C.bones[n0:]: b_.side=w; b_.state="resized"; b_.note="scaled up from a garter snake to fit a human head"
        m=cut(h(JAW[0]),lambda c: c[:,0]*s>0); M=C.HM@rot(Y,s*7)@Rm; piv=J0+[s*.046,0,0]; C.add(m,M,jt-M@piv,"half")
        for nme in JAW[1:]: C.add(h(nme,w),M,jt-M@piv)
        if w=="r": C.j(a,"merge","snake's jaw hanger on a human skull","A garter snake's supratemporal and quadrate, scaled up, lie over the ear. The quadrate swings."); C.j(jt,"merge","double jaw joint","The human jaw hinges on the lower end of the quadrate, so it opens in two stages, as when a snake swallows."); C.j(mid,"merge","second row of teeth","The snake's own palate bones, toothed, inside the human tooth row. Each side slides on its own and walks food down the throat."); C.j(jt+M@(A(0,1.515,.07)-piv),"changed","split chin","The two jaw halves are joined only by a stretchy band and can spread.")
    C.j(q[45]["p"],"changed","84 back bones, was 24","Mostly chest bones, each with ribs, tapering to lumbar shapes in the tail. Many small bends add up to the coils."); g=q[58]; C.j(g["tip"]["r"],"changed","free rib tips","No breastbone. The tips press on the belly skin and walk, as in a real snake."); C.j(q[78]["p"],"merge","chest bones to neck bones","Ribs shrink away over four levels.")
@body(5,"Arm centipede","Human throughout: one rib cage, six pairs of shoulders, no pelvis.","End in a tail stump, as here, or a second head?")
def _(C):
    G=6; sp=.172; L=G*sp+.10; n=46; Y0=.43; seq=[T(12,11,10,9,8)[min(4,k)] if k<5 else T(7,6,5)[(k//2)%3] if k<n-4 else T(4,3,2,1)[k-(n-4)] for k in range(n)]
    ln=np.r_[np.linspace(.55,1,6),np.ones(n-6)]; ends=lambda k: np.interp(k,[0,6,n-7,n-1],[.62,1.02,1.,.62]); q=C.spine([(0,Y0-.05,-L*.5),(0,Y0+.01,-L*.3),(0,Y0+.02,0),(0,Y0+.02,L*.3),(0,Y0+.02,L*.5)],seq,(0,-1,0),size=np.interp(np.arange(n),[0,5,n],[.75,1,1]),fit=True,ribs=lambda k,nm,u:(int(nm.split("T")[1]) if k>=n-3 or k<3 else 6 if k<n-6 else 4,(1,ends(k)*.9,ends(k))),thick=1)
    a=q[-1]; c=C.spine([a["p"],a["p"]+[0,.02,.05],a["p"]+[0,.065,.10],a["p"]+[0,.12,.115]],CER,[(0,-1,0),(0,-1,.3),(0,-.6,1),(0,-.1,1)]); C.head(c[-1]["p"]+[0,.012,.002],up=(0,1,-.1),fwd=(0,-.05,1),jaw=14); t=q[0]["p"]; C.spine([t+[0,-.10,-.15],t+[0,-.03,-.09],t+[0,-.005,-.012]],LUM[1:]+["Vertebra T12"],(0,-1,.0),size=np.linspace(.4,.75,5))
    yb=Y0-.205; top=A(0,yb+.05,L*.5-.0); low=A(0,yb+.03,-L*.42); sternum(C,top,low,(0,-1,0),1.1,6); close(C,q[::-1],[A(0,yb+.055,L*.5),A(0,yb,L*.25),A(0,yb,-L*.2),low],(0,-1,0),5,r=.0045,rise=.02)
    R=rot(X,88)
    for g in range(G):
        zc=L*.5-.045-g*sp; big=[1,1.04,1.04,1.04,1.,.9][g]
        for w in "rl":
            s=SG[w]; ph=np.sin(2*np.pi*(g/3.+(0 if w=="r" else .5))); M=R*big; at=OBO(M,(0,1.36,-.035),(s*.004,Y0+.012,zc)); sh=C.girdle(w,M,at); sw=.10*ph; lift=max(0,np.cos(2*np.pi*(g/3.+(0 if w=="r" else .5))))*.07
            C.arm(w,sh,(s*(.40),.042+lift,sh[2]+.02+sw),elbow=(s*1,1.0,-.15),along=(s*.35,-.05,1),palm=(0,-1,0),curl=[-8,12,10],spread=9,size=big)
            C.joints=C.joints if g in (1,) and w=="r" else C.joints[:-3]
            if g==2 and w=="r": C.j(sh,"merge","six shoulder pairs on one cage","One every 17 cm: the height of a shoulder blade. They would collide any closer.")
    C.j((0,yb+.01,.10),"changed","one long breastbone","Six pieces with a little give between them, so the body can bend."); C.j(q[22]["p"],"changed","46 rib levels","Close-set middle ribs, narrowing at both ends."); C.j(t,"merge","tail stump","Lumbar bones shrinking to 40% instead of a pelvis.")
@body(6,"Backbend","One human, every bone as it is. Only the joints go further.","Face upright, as here, or hanging upside down?")
def _(C):
    hy,hz=.60,-.20; R=frame((0,.35,1),(0,1,-.35))@frame(Y,Z).T; at=OBO(R,mk("hip")*A(0,1,1),(0,hy,hz)); hp,top=C.pelvis(R,at)
    s=A(top); P=[s+[0,.0,.02],s+[0,.045,.10],s+[0,.055,.20]]; q=C.spine(P,LUM,[(0,1,.2),(0,1,0),(0,1,-.1)],fit=True); a=q[-1]; tz=unit(A(0,-.30,1)); Rt=frame(tz,(0,1,.0))@frame(Y,Z).T; c=mk("Vertebra T12"); t0=OBO(Rt,c,a["p"]+[0,-.004,.030]); C.man(CAGE,Rt,t0); f=lambda p: NAT(p,Rt,t0)
    b=f(mk("Vertebra T1")); n=C.spine([b+tz*.012,b+[0,.0,.07],b+[0,.045,.115],b+[0,.115,.125]],CER,[(0,1,.1),(-.9,.4,.0),(-.75,-.5,.6),(0,-.1,1)]); C.head(n[-1]["p"]+[0,.012,.002],fwd=(0,.02,1),jaw=12)
    for w in "rl":
        q_=-SG[w]; g=rot(Z,SG[w]*22); M=Rt@g; ce=(SG[w]*.05,1.36,-.04); tg=OBO(M,ce,f(ce)); sh=C.girdle(w,M,tg); C.arm(w,sh,sh+[q_*.10,.045-sh[1],.20 if w=="r" else .05],elbow=(q_*.8,.4,-.5),along=(q_*.3,-.05,1),palm=(0,-1,0),curl=[-10,8,8],spread=8); C.leg(w,hp[w],(q_*.19,.075,-.52 if w=="r" else -.38),knee=(q_*.25,1,-.35),toe=(q_*.25,0,-1),shin=(q_*.25,0,-1))
    C.j(n[3]["p"],"changed","neck turned half round","180° over seven bones, 26° each. A human manages about 80° in all, so this neck is the one real break with nature."); C.j(q[2]["p"],"changed","low back bent hard","Arched backwards further than a person can."); C.j(sh,"changed","shoulders behind the head","Past the human limit; the blades have turned up beside the neck.")
def rod(j0,j1): t=unit((j1-j0)*A(0,1,1)); return A(0,-t[2],t[1])          # which way the belly side of a neck or tail bone faces, from the way it runs
def alligator_front(C,p0,pitch,z=3.,jaw=24,lift=12):
    """the alligator's own neck and head from its last neck bone on, bent joint by joint. p0: where the neck starts"""
    G=real.load("alligator"); bo=lambda n,say: Bone(*G[n],"alligator",say); mid=lambda n: (lambda v: A(.5*(v[:,0].min()+v[:,0].max()),v[:,1].min()+.3*np.ptp(v[:,1]),.5*(v[:,2].min()+v[:,2].max())))(G[n][0]); c=[mid("back_1")]+[mid(f"neck_{i}") for i in range(9,0,-1)]; q=real.touch(G["skull"][0],G["neck_1"][0]); J=[.5*(a+b) for a,b in zip(c,c[1:])]+[q]; p=A(p0); O=[p]
    for k,i in enumerate(range(9,0,-1)):
        a0,a1=J[k],J[k+1]; an=np.radians(pitch[k]); d=A(0,np.sin(an),np.cos(an)); p1=p+d*np.linalg.norm(a1-a0)*z; B=[bo(f"neck_{i}",f"Neck bone {i}")]; r=G[f"neck_rib_{i}_L"]; m=r[0]*FL+[2*c[k+1][0],0,0]; B+=[Bone(*r,"alligator","Neck rib"),Bone(m,r[1][:,::-1],"alligator","Neck rib")]+([bo("proatlas","Proatlas")] if i==1 else []); B=B[:1] if i==9 else B; C.seg(B,a0,a1,rod(a0,a1),p,p1,rod(A(0,0,0),d),z); p=p1; O.append(p)
    v,m=G["skull"][0],G["mandible"][0]; h0=.5*sum(real.touch(m[(m[:,2]<.135)&((m[:,0]>q[0])==k)],v) for k in (True,False)); e=v[v[:,2]>.255]; yaw=np.degrees(np.arctan2(.5*(e[:,0].min()+e[:,0].max())-q[0],.265-q[2])); M=rot(X,-lift)@rot(Y,-yaw)*z; K=lambda x: p+M@(A(x)-q); H_=K(h0); N=rot(X,jaw)@M; L=lambda x: H_+N@(A(x)-h0)
    C.add(bo("skull","Skull"),M,K((0,0,0))); [C.add(bo("eyelid_bone_"+w,"Eyelid bone"),M,K((0,0,0))) for w in "LR"]; C.add(bo("mandible","Lower jaw"),N,L((0,0,0))); [C.add(bo("hyoid_"+w,"Throat bone"),N,L((0,0,0))) for w in "LR"]; C.gator=dict(skull=K,jaw=L,neck=O,hinge=H_,mid=q[0]); return O
@body(7,"Crocodile man","A person laid flat, from the hips to the last chest bone. A real alligator's neck, head and jaws; its back bones, shrinking, make the tail.","How long a tail: as here, or as long as the body and legs together?")
def _(C):
    R=rot(X,84); hy=.30; at=OBO(R,mk("hip")*A(0,1,1),(0,hy,-.10)); hp,top=C.pelvis(R,at,sac=False); C.add(h("Sacrum"),R,at); q=C.spine([top+[0,.004,.015],top+[0,.012,.10],top+[0,.0,.195]],LUM,(0,-1,0)); a=q[-1]; Rt=frame((0,-.02,1),(0,-1,0))@frame(Y,Z).T; t0=OBO(Rt,mk("Vertebra T12"),a["p"]+[0,-.002,.031]); C.man(CAGE,Rt,t0); f=lambda p: NAT(p,Rt,t0); b=f(mk("Vertebra T1"))
    n=alligator_front(C,b+[0,.0,.014],(4,12,20,25,25,20,12,4,0))
    e=C.bones; k=26; s0=NAT(TIP,R,at)+[0,.004,-.012]; z=np.linspace(1.12,.26,k); t=C.spine([(0.22,.045,-1.32),(.20,.055,-1.05),(.05,.12,-.75),(0,.22,-.45),s0],["Vertebra L4"]*k,(0,-1,0),size=z[::-1],add=False); G=real.load("alligator"); ce=lambda v: A(.5*(v[:,0].min()+v[:,0].max()),v[:,1].min()+.2*np.ptp(v[:,1]),.5*(v[:,2].min()+v[:,2].max())); g0,g1=ce(G["back_13"][0]),ce(G["back_12"][0]); pt=A([d["p"] for d in t]); st=np.linalg.norm(np.gradient(pt,axis=0),axis=1)
    for d,l in zip(t,st): m=l/np.linalg.norm(g1-g0); M=frame(d["t"],d["v"])@frame(g1-g0,-Y).T*m; C.add(Bone(*G["back_13"],"alligator","Back bone 13"),M,d["p"]-M@g0,"used as a tail bone, because the scan stops before the tail")
    for d in t[3:]: r=.016*d["s"]; C.bones.append(tube([d["p"]+d["v"]*.022*d["s"],d["p"]+d["v"]*.055*d["s"]-d["t"]*.012,d["p"]+d["v"]*.095*d["s"]-d["t"]*.03],[r*.5,r*.35,r*.4],.5,name="Tail spur",note="new: hangs under each tail bone and shields the big blood vessel, as in crocodiles"))
    for w in "rl":
        s=SG[w]; M=Rt; sh=C.girdle(w,Rt,t0); C.arm(w,sh,(s*.40,.042,sh[2]+(.12 if w=="r" else -.03)),elbow=(s,.75,-.5),along=(s*.45,-.05,1),palm=(0,-1,0),curl=[-8,10,10],spread=10); C.leg(w,hp[w],(s*.43,.075,hp[w][2]+(-.05 if w=="r" else .14)),knee=(s*.9,.9,.5),toe=(s*.7,0,.75))
    C.j(b+[0,0,.014],"merge","alligator neck on a human chest","Nine alligator neck bones at 300%, on our first chest bone. The last one gives up its ribs, because our own first ribs start there. The bones match in width there."); C.j(C.gator["hinge"],"known","jaw joint","The alligator's own. It lies behind the skull, so the mouth opens very wide."); C.j(t[-1]["p"],"merge","tail on the sacrum","The human tail bone is gone. 26 alligator back bones carry on from the sacrum, shrinking to a quarter. The scan has no tail, so these stand in for real tail bones."); C.j(hp["r"],"changed","hip turned outwards","Thighs held out to the side. The socket has to face more sideways than ours."); C.j(t[14]["p"],"merge","spurs under the tail","New. Leverage for the big thigh muscle that pulls the leg back from the tail.")
@body(8,"Turtle man","Human bones under a new shell: broad plates in place of the ribs, a rim and belly plates, until we have turtle bones.","A human head, as here, or a beak?")
def _(C):
    Y0=.47; ax,az,hi=.29,.345,.19; yr=Y0-.215; top=lambda z,drop=.0: yr+hi*np.sqrt(max(.02,1-(z/az)**2))-drop; zz=np.linspace(-.30,.30,9); q=C.spine([(0,top(z,.022),z) for z in (-.32,-.24,-.12,0,.12,.24,.32)],T(10,9,8,8,7,7,6,6,5,5,4,3),(0,-1,0),size=1.0)
    for z in np.linspace(-.262,.262,8):                                # ribs broadened into plates that meet, laid on the dome
        e=np.sqrt(1-(z/az)**2)
        for sd in (1,-1): C.bones.append(tube([(sd*ax*e*np.sin(a),yr+hi*e*np.cos(a),z*(1+.10*np.sin(a))) for a in np.linspace(.07,1.5,9)],[.030,.034,.037,.038,.038,.038,.037,.035,.030],.13,(0,0,1),n=12,name="Rib plate",note="new: a rib broadened until it meets its neighbours"))
    rim=[]; N=40
    for i in range(N+1): a=2*np.pi*i/N; rim.append((.29*np.cos(a),Y0-.215+.008*np.cos(2*a),.345*np.sin(a)))
    C.bones.append(tube(rim,.017,.55,(0,1,0),name="Shell rim",note="new")); 
    for z0,z1,w0 in ((.24,.10,.13),(.09,-.05,.17),(-.06,-.22,.13)): C.bones.append(tube([(0,Y0-.262,z0),(0,Y0-.270,(z0+z1)/2),(0,Y0-.262,z1)],[w0*.75,w0,w0*.75],.06,(1,0,0),n=16,name="Belly plate",note="new"))
    for s in (1,-1):
        for z_ in (.09,-.09): C.bones.append(tube([(s*.14,Y0-.262,z_*.9),(s*.23,Y0-.25,z_),(s*.285,Y0-.215,z_*1.1)],.022,.4,(0,0,1),name="Bridge",note="new"))
    R=rot(X,68); hp,top=C.pelvis(R*.86,OBO(R*.86,mk("hip")*A(0,1,1),(0,.31,-.17)))
    b=q[-1]["p"]; nk=C.spine([b+[0,-.012,.005],b+[0,-.065,-.035],b+[0,-.095,.035],b+[0,-.055,.12],b+[0,-.0,.175]],["Vertebra C7"]*2+CER[:5]+CER[3:],[(0,-1,0),(0,-.6,1),(0,-1,.0),(0,-1,.2),(0,-.6,1)],size=.95); C.head(nk[-1]["p"]+[0,.010,.004],up=(0,1,.05),fwd=(0,-.04,1),jaw=10)
    for w in "rl":
        s=SG[w]; sh=A(s*.155,Y0-.185,.215); scap(C,w,(s*.085,Y0-.065,.12),sh,(s*.9,.2,-.1),1.0); C.bones.append(tube([sh+[-s*.01,-.01,0],sh+[-s*.06,-.035,-.02],(s*.03,Y0-.25,.12)],[.009,.007,.009],name="Lower shoulder strut",note="new: braces the shoulder on the belly plate")); C.arm(w,sh,(s*.40,.042,.40 if w=="r" else .28),elbow=(s,.75,-.7),along=(s*.35,-.05,1),palm=(0,-1,0),curl=[-5,8,8],spread=12,size=.86); C.leg(w,hp[w],(s*.36,.065,-.30 if w=="r" else -.17),knee=(s*.9,.5,.6),toe=(s*.6,0,.8),size=.62)
        if w=="r": C.j(sh,"merge","shoulder blade inside the ribs","As in real turtles: the blade stands upright under the shell and props it up, held by a strut to the belly plate.")
    C.j((-.20,yr+.137,.0),"changed","ribs fused into a shell","Eight broad plates a side in place of twelve thin ribs. It can no longer breathe with its ribs; turtles use belly muscles instead."); C.j(nk[2]["p"],"changed","neck that folds","Eleven neck bones, was seven, in an S so the head can shoot out."); C.j((-.285,Y0-.215,.0),"merge","shell to belly plate","New bony bridges between the legs.")
@body(9,"Hip wheel","Human throughout: two pelvises back to back around one sacrum, a head hanging below.","Four legs, or six?")
def _(C):
    w_=1.0; H={}
    for nme,ry,dz in (("front",0,.075),("back",180,-.075)): R=rot(Y,ry); h_=C.pelvis(R,(0,0.02,dz),sac=False)[0]; H[nme]=h_
    c=MAN["Sacrum"].V; M=np.diag([1.05,1,1.]); C.add(h("Sacrum"),M,(0,.02,.038)); C.add(h("Sacrum"),rot(Y,180)@M,(0,.02,-.038),"second one, fused")
    for nme,sz in (("front",1),("back",-1)):
        for w in "rl": p=H[nme][w]; s=np.sign(p[0]); C.leg(w,p,(s*(.33 if (s*sz)>0 else .31),.27,sz*(.36 if s>0 else .30)),knee=(s*.8,.35,sz*.8),toe=(s*.7,0,sz*.8))
    q=C.spine([(0,.885,.0),(0,.835,.0),(0,.79,-.02),(0,.75,-.035)],CER[2:],(0,0,-1),size=.95); C.head(q[-1]["p"]+[0,-.006,-.006],up=(0,-.05,-1),fwd=(0,-1,.05),jaw=30)
    C.j((0,.955,.0),"merge","two sacra fused","Back to back, making a hub. No spine above it."); C.j(H["front"]["r"],"merge","four hip sockets","Each pelvis keeps its own pair, 15 cm apart front to back."); C.j(q[0]["p"],"merge","neck on the underside","Five neck bones hang through the pelvic opening where a birth canal would be."); C.j(C.tmj,"changed","mouth facing the floor","It has to crouch to bite, or drop.")
def real_horse(C,skip=()):
    """a whole horse from the last neck bone back, every bone where the model has it. Lays down the spine, ribs and joints the muscles ask for"""
    H=real.load("horse"); C.tag="horse"; o0=len(C.bones); NICE=dict(os_coxae="hip bones",radius="forearm",carpus="knee bones",tarsus="hock bones",metacarpus="cannon bone",metatarsus="hind cannon bone",phalanx_proximal_fore="long pastern",phalanx_middle_fore="short pastern",phalanx_distal_fore="hoof bone",phalanx_proximal_hind="hind long pastern",phalanx_middle_hind="hind short pastern",phalanx_distal_hind="hind hoof bone",scapula="shoulder blade",sternum="breastbone",patella="kneecap",tibia="shin bone",femur="thigh bone",humerus="upper foreleg bone",fibula="splint of the shin")
    for n,(v,f) in H.items():
        if any(re.match(k,n) for k in skip): continue
        m=re.match(r"(.*)_([LR])$",n); base,w=(m[1],m[2].lower()) if m else (n,"r"); t=re.match(r"(vertebra_|rib|cartilage)(\D*)(\d+)$",base); nm=NICE.get(base) or (f"{dict(vertebra_='back bone',rib='rib',cartilage='rib cartilage')[t[1]]} {t[2].upper()}{t[3]}" if t else base); b=Bone(v,f,"horse","Horse "+nm); b.side=w; C.add(b); C.bones[-1].side=w
    V=lambda n: H[n][0]; body=lambda n: (lambda v: A(0,v[np.abs(v[:,0])<.02][:,1].min()+.022,.5*(v[:,2].min()+v[:,2].max())))(V(n)); L=[f"vertebra_l{i}" for i in range(6,0,-1)]+[f"vertebra_t{i}" for i in range(18,0,-1)]; P=A([body(n) for n in L]); T_=np.gradient(P,axis=0); q=[]
    for k,(n,p,t) in enumerate(zip(L,P,T_)):
        t=unit(t); v=unit(-Y-t*(-Y@t)); d=dict(n=n,p=p,t=t,v=v,R=I3,s=1.5,k=k,u=k/23); q.append(d)
        if "_t" in n: no=int(n.split("_t")[1]); d["no"]=no; d["line"]={w:real.midline(*H[f"rib{no}_{w.upper()}"]) for w in "rl"}; d["tip"]={w:d["line"][w][-1] for w in "rl"}; d["head"]={w:d["line"][w][0] for w in "rl"}
    C.chains.append(q); P=A([V(f"vertebra_cd{i}").mean(0) for i in range(18,0,-1)]); C.chains.append([dict(n="tail",p=p,t=unit(t),v=unit(A(0,-t[2],t[1])*-1) if abs(t[2])>.1*abs(t[1]) else A(0,0,1.),R=I3,s=z,k=k,u=k/17) for k,(p,t,z) in enumerate(zip(P,np.gradient(P,axis=0),np.linspace(.3,.72,18)))])
    C.hj={}
    for w in "rl":
        W=w.upper(); g=lambda a,b: real.touch(V(f"{a}_{W}" if f"{a}_{W}" in H else a),V(f"{b}_{W}")); sc=V("scapula_"+W); fe=V("phalanx_distal_fore_"+W); hi=V("phalanx_distal_hind_"+W); tip=lambda v: A(v[:,0].mean(),0,v[:,2].max()-.02)
        C.hj[w]=dict(scap=end(sc,Y,.06),humerus=g("scapula","humerus"),forearm=g("humerus","radius"),fore_cannon=.5*(g("radius","carpus")+g("carpus","metacarpus")),fore_digit=g("metacarpus","phalanx_proximal_fore"),fore_end=tip(fe),femur=g("os_coxae","femur"),tibia=g("femur","tibia"),hind_cannon=g("tibia","tarsus"),hind_digit=g("metatarsus","phalanx_proximal_hind"),hind_end=tip(hi))
        for k,n in (("humerus","foreleg shoulder"),("forearm","foreleg elbow"),("fore_cannon","foreleg knee"),("fore_digit","fetlock"),("femur","hip"),("tibia","knee"),("hind_cannon","hock"),("hind_digit","hind fetlock")): C.j(C.hj[w][k],"known",n)
    st=V("sternum"); C.low=[A(0,st[st[:,2]>np.quantile(st[:,2],a)][:,1].mean() if a>.8 else st[np.abs(st[:,2]-np.quantile(st[:,2],a))<.03][:,1].mean(),np.quantile(st[:,2],a)) for a in (.97,.5,.03)]; C.tag=""; return H,q
@body(10,"Horse on hands","A whole horse down to its elbows and knees. From there every leg is a human forearm and hand.","")
def _(C):
    H,q=real_horse(C,("radius","carpus","metacarpus","phalanx","tibia","fibula","patella","tarsus","metatarsus")); C.joints=[j for j in C.joints if j["name"] in ("hip","foreleg shoulder")]
    for w in "rl":
        s=SG[w]; J=C.hj[w]
        for a,b,back in ((J["forearm"],J["fore_cannon"],-1),(J["tibia"],J["hind_cannon"],-1)):
            fore=a is J["forearm"]; wr=A(b[0]+s*.035,.455,b[2]+(0 if fore else .03)); front=(0,0,-1) if not fore else (0,0,1); C.seg([h("Radius",w),h("Ulna",w)],mk("elbow",w),mk("wrist",w),Z,a+[0,.012,0],wr,front,2.3 if fore else 2.6); C.hand(w,wr,(0,-1,.10),(0,0,-1),[-45,-5,14],2.35,spread=2,thumb=5); k="merge" if w=="r" else "known"
            if fore: C.j(a,k,"horse's upper foreleg on a human forearm","The human bones are 230% thick, to fill the horse's joint. The hook points backwards, as in both animals."); C.j(wr,k,"wrist","Where a horse has its front knee. The hand is 235% size to reach the ground."); w=="r" and C.j(wr+[0,-.17,.02],"changed","runs on its fingers","Knuckles bent back 40°, the hand upright, like a horse's lower leg. Five fingers share what one hoof carries.")
            else: C.j(a,k,"knee: thigh meets forearm","A horse's thigh bone on the elbow end of a human forearm. The elbow's hook points forward here and does the kneecap's job."); C.j(wr,k,"hock is a wrist","It bends the other way from a front wrist.")
@body(11,"Centaur","A whole horse from the last neck bone back, no bone changed; a human from the waist up.","Should the horse's rib cage and the human's be linked by ribs, or keep the soft waist shown here?")
def _(C):
    H,q=real_horse(C,("skull","mandible","teeth","atlas","axis","vertebra_c[3-6]")); c=lambda n: H[n][0].mean(0)*A(0,1,1); b=.5*(c("vertebra_c7")+c("vertebra_c6"))+[0,-.012,.004]; m=1.08; Rt=rot(X,2); L=C.spine([b,b+[0,.052,.026],b+[0,.13,.040],b+[0,.215,.032]],LUM,[(0,-.5,1),(0,-.3,1),(0,0,1),(0,0,1)],size=1.25); a=L[-1]["p"]; t0=OBO(Rt*m,mk("Vertebra T12"),a+[0,.036,-.004]); C.man(CAGE+CER,Rt*m,t0); f=lambda p: NAT(p,Rt*m,t0); C.head(f(mk("occiput")),size=m,jaw=5)
    for w in "rl": s=SG[w]; sh=C.girdle(w,Rt*m,t0); C.arm(w,sh,sh+([-.18,-.02,.42] if w=="r" else [.12,-.42,.20]),elbow=(s*.6,-1,-.5),along=(0,.2,1) if w=="r" else (0,-.8,.6),palm=(1,0,0) if w=="r" else (-1,0,0),curl=70 if w=="r" else 20,size=m)
    C.j(b,"merge","human waist on a horse's neck bone","The horse keeps its last neck bone. Five human low-back bones at 125% stand on it, where the horse's sixth would be: no human pelvis."); C.j(L[2]["p"],"changed","the bend","Spread over five bones, held by the horse's neck ligament.")
@body(12,"Knuckle-runner","Human trunk, head and short legs; gorilla arm bones; human hand bones enlarged.","A human skull, or the gorilla's?")
def _(C):
    hy=.50; R=rot(X,52); hp,top=C.pelvis(R,OBO(R,mk("hip")*A(0,1,1),(0,hy,-.30))); Rt=rot(X,60); a=top; L=C.spine([a+[0,.004,.012],a+[0,.047,.070],a+[0,.086,.132]],LUM,[(0,-.6,1)]*3); M=Rt@np.diag([1.22,1.08,1.12]); t0=OBO(M,mk("Vertebra T12"),L[-1]["p"]+[0,.016,.030]); C.man(CAGE,M,t0); f=lambda p: NAT(p,M,t0); b=f(mk("Vertebra T1")); n=C.spine([b+[0,.010,.010],b+[0,.045,.055],b+[0,.09,.085],b+[0,.145,.10]],CER,[(0,-.8,1),(0,-.7,1),(0,-.4,1),(0,-.1,1)],size=1.1); C.head(n[-1]["p"]+[0,.012,.003],size=1.05,jaw=10,fwd=(0,-.05,1))
    for w,ph in (("r",1),("l",-1)):
        s=SG[w]; sh=C.girdle(w,M,t0+[s*.01,0,0]); wr=A(s*.30,.196,sh[2]+.16*ph+.02); C.arm(w,sh,wr,elbow=(s*.7,0,-1),kind="gorilla",hand=False,palm=(0,0,-1)); C.hand(w,wr,(0,-1,.03),(0,0,-1),[8,98,62],1.42,thumb=15); C.leg(w,hp[w],(s*.16,.062,-.22-.17*ph),knee=(s*.35,.1,1),toe=(s*.3,0,1),size=.80)
        if w=="r": C.j(sh,"merge","gorilla arm in a human shoulder","The gorilla's ball is wider than our socket. The blade is stretched to 122% across; the socket will need deepening."); C.j(wr,"merge","wrist","Gorilla forearm, human hand bones at 142%: we have no gorilla fingers."); C.j(wr+[0,-.115,.0],"changed","walks on its knuckles","The wrist locks straight; the weight goes through the middle finger bones.")
    C.j(f((0,1.25,-.03)),"changed","broader chest","Human cage, 122% wide.")
@body(13,"Leaper","Greyhound pelvis, hind legs and tail; human chest, arms and head; a longer human back.","Hands to grab with, as here, or claws?")
def _(C):
    s=1.75; P,J=DOG; hj=J["hip"]; mid=hj*A(0,1,1); hy=.47; R=rot(X,-20)*s; t0=OBO(R,mid,(0,hy,-.42)); v=P["PelvisTail"][0].copy(); y1=hj[1]-.012; dy=np.minimum(0,v[:,1]-y1); an=np.radians(62)*np.clip(-dy/.07,0,1); v[:,1]=np.where(dy<0,y1+dy*np.cos(an),v[:,1]); v[:,2]+=dy*np.sin(an); C.add(Bone(v,P["PelvisTail"][1],"greyhound","Pelvis and tail"),R,t0); pv=P["PelvisTail"][0]; fr=pv[pv[:,2]>np.quantile(pv[:,2],.90)]; tp=NAT(A(0,np.quantile(fr[:,1],.6),fr[:,2].max()),R,t0)
    b=tp+[0,.0,.43]; q=C.spine([tp,tp+[0,.075,.13],tp+[0,.085,.28],b],LUM[:3]+LUM[1:4]+LUM[2:],[(0,-1,.6),(0,-1,.3),(0,-1,0),(0,-1,-.2)],size=1.05); Rt=frame((0,-.30,1),(0,-1,-.3))@frame(Y,Z).T@np.diag([.80,1,1.05]); t1=OBO(Rt,mk("Vertebra T12"),b+[0,-.006,.030]); C.man(CAGE,Rt,t1); f=lambda p: NAT(p,Rt,t1); c=f(mk("Vertebra T1")); n=C.spine([c+[0,-.002,.012],c+[0,.01,.06],c+[0,.05,.10],c+[0,.11,.12]],CER,[(0,-1,.0),(0,-1,.3),(0,-.5,1),(0,-.1,1)]); C.head(n[-1]["p"]+[0,.012,.002],fwd=(0,-.05,1),jaw=16)
    for w,ph in (("r",1),("l",-1)):
        g=SG[w]; f_=A(1,1,1) if w=="r" else FL; h0=NAT(hj*f_,R,t0); C.dog_leg(w,h0,(g*.13,.03,h0[2]+.10+.04*ph),(g*.35,-.25,1),size=s,ank=(0,0,-1)); sh=C.girdle(w,Rt,t1); C.arm(w,sh,(g*.17,.05,sh[2]+.12+.06*ph),elbow=(g*.5,.3,-1),along=(g*.15,-.05,1),palm=(0,-1,0),curl=[-12,14,12],spread=9)
        if w=="r": C.j(h0,"known","greyhound hip")
    C.j(tp,"merge","human back on a greyhound pelvis","Low-back bones at 105% meet the dog's sacrum. The dog's is far narrower: the joint face needs a new, wedge-shaped bone or the step you see."); C.j(q[5]["p"],"changed","9 low-back bones, was 5","This arch stores the leap: it folds under, then snaps straight."); C.j(f((0,1.25,.05)),"changed","narrow chest","80% width, so the arms can swing past it.")
@body(14,"Hanging strider","Ostrich pelvis and legs at 175%; a whole human upper body hanging beneath, from the ribs to the hands as they are.","Face forwards upside down, as here, or neck twisted so the face is upright?")
def _(C):
    s=1.75; hm=.5*(OJ["femur_r"]+OJ["femur_l"]); hy=1.98; M=I3*s; t0=OBO(M,hm,(0,hy,0)); C.add(OST["pelvis"],M,t0); sx=1.9
    pv=NAT(OST["pelvis"].V.T,M,t0[:,None]).T; near=pv[(np.abs(pv[:,0])<.05)&(np.abs(pv[:,2]-.10)<.05)]; u=A(0,near[:,1].min() if len(near) else hy-.05,.10)
    R=rot(Z,180); L=C.spine([u+[0,.015,0],u+[0,-.07,.012],u+[0,-.17,.0]],LUM,(0,0,1)); t1=OBO(R,mk("Vertebra T12"),L[-1]["p"]+[0,-.031,-.002]); C.man(CAGE+CER,R,t1); f=lambda p: NAT(p,R,t1); C.head(f(mk("occiput")),up=(0,-1,.10),fwd=(0,.1,1),jaw=22)
    for w in "rl": q=-SG[w]; sh=C.girdle(w,R,t1); C.arm(w,sh,sh+[q*.08,-.47 if w=="r" else -.40,.20 if w=="r" else .06],elbow=(q*.7,.2,-1),along=(0,-1,.35),palm=(-q*.3,.1,1) if False else (0,.3,1),curl=[12,18,14],spread=8)
    for w,ph in (("r",1),("l",-1)):
        q=SG[w]; h0=NAT(OJ[f"femur_{w}"],M,t0); kn,an,to=C.bird_leg(w,h0,(q*.27,.40,.12+.26*ph),(q*.75,-.35,.75),size=s); 
        if w=="r": C.j(h0,"changed","thighs spread wide","The short thigh bone points out as well as forward, to clear the shoulders. Further than an ostrich's hip is made for.")
    C.j(u,"merge","human spine under a bird pelvis","A bird's pelvis is one long roof with nothing below it. The low back hangs from its underside, so the joint is pulled, not pressed: it needs strong bands, not a thick disc."); C.j(f(mk("shoulder")),"known","shoulder")
@body(15,"Long neck","A whole human with 16 of the ostrich's 17 neck bones and two of our own in place of our seven.","About 1 m of neck, as here, or longer still?")
def _(C):
    hp,_=C.pelvis(); legs(C,hp,.05,-.10,.12); C.man(LUM+CAGE,I3,(0,0,0)); b=mk("Vertebra T1")+[0,.014,.004]; P=[b,b+[0,.10,.055],b+[0,.31,.06],b+[0,.52,.13],b+[0,.62,.30],b+[0,.56,.46],b+[0,.555,.55]]; z=np.r_[np.linspace(1.25,1,4),np.ones(8),np.linspace(1,1.4,4)]; p=C.bird_neck(P,z,[(0,0,1),(0,0,1),(0,-.1,1),(0,-.7,.7),(0,-1,0),(0,-1,0),(0,-1,.4)],1,16); e=p[-1]
    q=C.spine([e,e+[0,.008,.018],e+[0,.026,.032]],["Axis (C2)","Atlas (C1)"],(0,-1,.6),fit=False); C.head(q[-1]["p"]+[0,.012,.006],up=(0,1,.12),fwd=(0,-.12,1),jaw=14)
    for w in "rl": s=SG[w]; sh=C.girdle(w); C.arm(w,sh,sh+[s*.10,-.50,.05],elbow=(s*.4,0,-1),palm=(-s,0,.3),curl=20)
    C.j(b,"merge","bird neck on a human chest","The lowest three neck bones are 125% to 108%, to sit on our first chest bone."); C.j(e,"merge","bird neck to skull","The top four thicken to 140%, then our own top two neck bones carry the head."); C.j(p[9],"known","S-bend: bird range is enough")
@body(16,"Ceiling hanger","A human chest mirrored end to end, with chimpanzee arms at all four corners.","Head at one end, as here, or a head at both?")
def _(C):
    up=THO[2:]; low=THO[2:5]; q=C.chain(up+CER,mk("Vertebra T10"),carts=True,skip=(0,1,2)); [C.ribs(d,(1,1,1),no=12) for d in q[:3]]; C.man(STERN[:2],I3,(0,0,0)); C.head(mk("occiput"),up=(0,1,-.25),fwd=(0,.25,1),jaw=16); R=rot(Z,180); piv=mk("Vertebra T10")+[0,-.0135,0]; t1=OBO(R,piv,piv); C.tag="low"; d=C.chain(up,R@mk("Vertebra T10")+t1,R=R,carts=True,skip=(0,1,2)); [C.ribs(e,(1,1,1),no=12) for e in d[:3]]; a_=end(MAN[STERN[1]].V,-Y,.03)*A(0,1,1); sternum(C,a_,NAT(a_,R,t1),Z); C.man(STERN[:2],R,t1); C.tag=""
    for w,gr in (("r",(-.24,.47,.06)),("l",(.10,.53,.05))): s=SG[w]; g=rot(Z,-s*30); ce=A(s*.05,1.36,-.04); tg=OBO(g,ce,ce+[0,.0,0]); sh=C.girdle(w,g,tg); C.arm(w,sh,sh+gr,elbow=(s,-.2,.5),kind="chimp",along=(0,1,.12),palm=(0,0,1),names=("shoulder","elbow","wrist"))
    top_sh=sh; C.tag="low"
    for w,gr in (("r",(.16,-.50,.12)),("l",(-.10,-.22,.42))): s=-SG[w]; sh=C.girdle(w,R,t1); C.arm(w,sh,sh+gr,elbow=(s*.8,.1,-1),kind="chimp",along=(0,-1,.2) if w=="r" else (0,.5,1),palm=(0,0,1) if w=="r" else (0,-1,.4))
    C.tag=""; C.j(piv,"merge","two chests joined at the tenth back bone","The lower half is the upper one turned upside down. Barrel-shaped, no waist, no pelvis."); C.j(sh,"merge","lower shoulders where hips would be","A shoulder reaches much further than a hip, so all four limbs can grip overhead."); C.j(NAT(mk("Vertebra T1"),R,t1),"changed","blunt end","The spine just stops. Gut and bladder have to open here."); C.j(top_sh,"merge","chimpanzee arm, human shoulder","Close enough in size to fit without rescaling.")
@body(17,"Back to back","Human throughout: two chests and faces on one double spine, one pair of legs that bend both ways.","Two legs, as here, or four?")
def _(C):
    dz=.026; mz=mk("Vertebra T6")[2]
    for ry in (0,180):
        R=rot(Y,ry); t0=OBO(R,(0,0,0),(0,0,0))+R@A(0,0,dz+.045); k=-.045-dz
        for n in LUM+THO+CER: b=h(n); cz=mk(n)[2]; C.add(cut(b,lambda c,cz=cz:(c[:,2]>k)),R,t0,"spines trimmed")
        C.man([CART(i) for i in range(1,11)]+STERN,R,t0); [C.add(cut(h(RIB(i),w),lambda c:c[:,2]>k),R,t0) for i in range(1,13) for w in "rl"]; 
        for n in SKULL:
            for w in ("r","l") if SIDED[n] else ("r",):
                b=cut(h(n,w),lambda c:c[:,2]>k); len(b.F) and C.add(b,R,t0,"back trimmed")
        C.man(JAW,rot(X,0)@R,t0)
        for w in "rl":
            s=SG[w]*(1 if ry==0 else -1); g=R@rot(Y,-SG[w]*30); ce=A(SG[w]*.09,1.36,-.02); tg=OBO(g,ce,NAT(ce+[SG[w]*.022,0,.01],R,t0)); sh=C.girdle(w,g,tg); f=1 if ry==0 else -1; C.arm(w,sh,sh+[s*.18,-.34 if w=="r" else -.12,f*(.30 if w=="r" else .38)],elbow=(s*.9,-.6,-.1*f),along=(0,.1 if w=="r" else .3,f),palm=(0,-1,.1*f),curl=26,spread=6)
            if ry==0 and w=="r": C.j(sh,"changed","shoulder blade on the side","There is no back to lie on, so each blade turns 30° and slides on the side of the ribs.")
    for n in (LUM+THO)[1:]:
        c=mk(n); g=c[2]+dz+.045; [C.bones.append(tube([(x,c[1],g*.92),(x*1.15,c[1]+.002,0),(x,c[1],-g*.92)],[.007,.0055,.007],name="Shared arch",note="new: walls of the one nerve canal between the two blocks")) for x in (-.015,.015)]
    R=rot(Y,180); hp,_=C.pelvis(I3,(0,0,.03),sac=False); C.pelvis(R,(0,0,-.03),sac=False,say="fused to the first"); C.add(h("Sacrum"),np.diag([1,1,1.]),(0,0,.045)); C.add(h("Sacrum"),R,(0,0,-.045),"second one, fused")
    for w in "rl":
        s=SG[w]; h0=A(s*.084,.861,0); an=A(s*.10,.075,0); kn=C.leg(w,h0,an,knee=(s*.2,0,1),foot=False)[0]; C.foot(w,an+[0,0,.0],Z,keep=lambda c:c[:,2]>-.045); C.foot("l" if w=="r" else "r",an,(0,0,-1),keep=lambda c:c[:,2]>-.045)
        if w=="r": C.j(kn+[0,0,0],"changed","knee that bends both ways","Straight is its middle position. It needs a kneecap on each side and crossed bands that let go in turn."); C.j(an,"merge","foot with toes at both ends","Two front feet joined at the ankle, no heel."); C.j(h0,"merge","one socket from two pelvises","The two hip bones share one ball.")
    C.j((0,1.25,0),"merge","one spine, two fronts","Each level has two weight-bearing blocks with one nerve canal between them. The spines of the back bones are gone."); C.j((0,1.62,0),"merge","skulls fused at the ears","One brain case, two faces.")
@body(18,"The divider","Two human upper bodies on one widened pelvis.","Same size, as here, or one full-grown and one smaller?")
def _(C):
    M=np.diag([1.45,1,1.05]); t=A(0,0,0); hp,top=C.pelvis(M,t)
    for sd in (1,-1):
        P=[top+[sd*.048,.012,0],top+[sd*.085,.075,.012],top+[sd*.165,.165,.008]]; C.tag="L" if sd>0 else "R"; L=C.spine(P,LUM,(0,0,1)); R=rot(Z,-sd*37)@rot(X,(6 if sd>0 else -4)); t0=OBO(R,mk("Vertebra T12"),L[-1]["p"]+R@A(0,.031,0)); C.man(CAGE+CER,R,t0); f=lambda p: NAT(p,R,t0); C.head(f(mk("occiput")),up=(sd*.25,1,0),fwd=(sd*.25,-.05,1),jaw=10 if sd>0 else 24)
        for w in "rl":
            s=SG[w]; g=R; tg=t0
            inner=s!=sd
            if inner: gg=R@rot(Z,-s*20); ce=A(s*.05,1.36,-.04); tg=OBO(gg,ce,f(ce)); g=gg
            sh=C.girdle(w,g,tg); C.arm(w,sh,sh+([sd*.20,-.40,.20] if not inner else [sd*.04,.20,.40]),elbow=(s*.8,-.3,-.8) if not inner else (s*.5,-.8,-.2),along=(0,-.5,1) if not inner else (0,.6,1),palm=(-s,0,.1) if not inner else (0,-.8,.5),curl=30,spread=5)
        C.j(L[0]["p"],"merge","spine foot, "+("left" if sd>0 else "right"),"Each body stands on its own half of the sacrum.") if sd>0 else C.j(L[2]["p"],"changed","leaning low back","37° sideways, past the human limit. It is held there all the time.")
    C.tag=""; C.leg("r",hp["r"],(-.17,.115,.10)); C.leg("l",hp["l"],(.17,.115,-.12)); C.j(NAT((0,.92,-.0),M,t),"merge","the seam","The sacrum is 145% wide with a line of weak, unfused bone down the middle. This is where it tears in two: each half keeps one leg."); C.j(hp["r"],"changed","hips further apart","145%, to stand under two bodies.")
@body(19,"Biting hands","A whole human; the hands are replaced by small human skulls on two neck bones.","Baby skulls in shape, or shrunken adult ones, as here?")
def _(C):
    hp,_=C.pelvis(); legs(C,hp); C.man(LUM+CAGE+CER,I3,(0,0,0)); C.head(mk("occiput"),up=(0,1,.35),fwd=(0,-.35,1),jaw=3); z=.52
    for w,g,fw,j in (("r",(-.20,-.02,.40),(.15,-.10,1),34),("l",(.24,-.30,.28),(.05,-.05,1),16)):
        s=SG[w]; sh=C.girdle(w); el,wr=C.arm(w,sh,sh+A(*g),elbow=(s*.7,-1,-.4),hand=False,palm=(0,-1,.1)); a=unit(wr-el); q=C.spine([wr+a*.004,wr+a*.02+[0,.006,0],wr+a*.034+[0,.022,0]],["Vertebra C3","Axis (C2)","Atlas (C1)"],unit(np.cross(X,a)*-1),size=.62,fit=True); C.head(q[-1]["p"]+[0,.008,.003],up=A(0,1,.12)-0*a,fwd=fw,size=z,jaw=j)
        if w=="r": C.j(wr,"merge","forearm to neck","The two forearm bones end on a small neck bone in place of the eight wrist bones. Turning the forearm turns the head."); C.j(q[-1]["p"],"merge","head for a hand","52% size: jaws about as wide as a palm. The arm's nerves become its spinal cord.")
@body(20,"The folded one","Human, with a second forearm in each arm and a second shin in each leg. Long bones stretched.","Shown unfolded. Should the extra joint bend the same way as the elbow and knee, as here, or the opposite way?")
def _(C):
    hy=1.12; R=rot(X,62); hp,top=C.pelvis(R,OBO(R,mk("hip")*A(0,1,1),(0,hy,-.22))); L=C.spine([top+[0,.006,.012],top+[0,.055,.09],top+[0,.085,.18]],LUM,[(0,-1,.5)]*3); Rt=frame((0,.20,1),(0,-1,.2))@frame(Y,Z).T@np.diag([.86,1,.9]); t0=OBO(Rt,mk("Vertebra T12"),L[-1]["p"]+[0,.006,.030]); C.man(CAGE,Rt,t0); f=lambda p: NAT(p,Rt,t0); b=f(mk("Vertebra T1")); n=C.spine([b+[0,.003,.012],b+[0,-.005,.07],b+[0,.02,.13],b+[0,.075,.155]],CER,[(0,-1,.2),(0,-1,.2),(0,-.7,1),(0,-.2,1)],size=1.15); C.head(n[-1]["p"]+[0,.012,.003],fwd=(0,-.15,1),up=(0,1,.15),jaw=12)
    g=1.55
    for w,ph in (("r",1),("l",-1)):
        s=SG[w]; sh=C.girdle(w,Rt,t0); e1=sh+[s*.26,.34,.10+.05*ph]; e2=A(s*.72,.80,sh[2]+.28+.10*ph); wr=A(s*.86,.055,sh[2]+.34+.17*ph); m=lambda k: mk(k,w); C.seg([h("Humerus",w)],m("shoulder"),m("elbow"),Z,sh,e1,(s,-1,0),1.0); C.seg([h("Radius",w),h("Ulna",w)],m("elbow"),m("wrist"),Z,e1,e2,(s*.2,-1,0),1.0); C.tag="two"; ghosts(C,w,["Humerus"],"shoulder","elbow",e1,e2,(s*.2,-1,0)); C.seg([h("Radius",w),h("Ulna",w)],m("elbow"),m("wrist"),Z,e2,wr,(-s,-.2,0),.95); C.hand(w,wr,(s*.35,-.08,1),(0,-1,0),[-8,10,10],1.15,spread=10,fl=1.45); C.tag=""
        k1=hp[w]+[s*.36,.55,.02*ph]; k2=A(s*.92,.74,hp[w][2]-.14-.10*ph); an=A(s*1.02,.08,hp[w][2]-.18-.16*ph); C.seg([h("Femur",w)],m("hip"),m("knee"),Z,hp[w],k1,(-s*.2,1,0),1.0); G_=frame(unit(hp[w]-k1)+unit(k1-k2),(s*.6,1,0))@frame(Y,Z).T; C.add(h("Patella",w),G_,k1-G_@m("knee")); sh_=[h("Tibia",w),h("Fibula",w)]; C.seg(sh_,m("knee"),m("ankle"),Z,k1,k2,(s,1,0),1.0); C.tag="two"; ghosts(C,w,["Femur"],"hip","knee",k1,k2,(s,1,0)); G_=frame(unit(k1-k2)+unit(k2-an),(s,.6,0))@frame(Y,Z).T; C.add(h("Patella",w),G_*.9,k2-G_*.9@m("knee")); C.seg(sh_,m("knee"),m("ankle"),Z,k2,an,(s,.2,0),.92); C.foot(w,an,(s*.8,0,-.45),1.05); C.tag=""
        for p,nm in ((sh,"shoulder"),(e1,"elbow"),(wr,"wrist"),(hp[w],"hip"),(k1,"knee"),(an,"ankle")): C.j(p,"known",nm)
        if w=="r": C.j(e2,"merge","second elbow","A second pair of forearm bones. Its hook fits the end of the first pair, where a wrist would be."); C.j(k2,"merge","second knee","A second shin under the first. The upper shin's ankle end is widened into a knee."); C.j(wr+[0,0,.09],"changed","long fingers","145% length beyond the knuckles.")
        else: C.j(e2,"known","second elbow"); C.j(k2,"known","second knee")
    C.j(f((0,1.25,.05)),"changed","flat chest","86% wide, 90% deep, to fold into a crate.")
def make(only=None):
    out=[]
    for n,name,made,ask,g in sorted(ALL,key=lambda a:a[0]):
        if only and n not in only: continue
        C=Body(name,n=n,made=made,ask=ask); g(C); lo=min(b.V[:,1].min() for b in C.bones); 
        for b in C.bones+C.ghosts: b.V=b.V-[0,lo,0]; b.lift=A(0,-lo,0)
        for j in C.joints: j["p"][1]=round(j["p"][1]-lo,4)
        C.lo=lo; out.append(C)
    return out
def export(n,want=60000):
    """one body -> lab/skeletons/bNN.js for the review sheet"""
    import json,base64,os; C=make([n])[0]
    ar=A([np.linalg.norm(np.cross(b.V[b.F[:,1]]-b.V[b.F[:,0]],b.V[b.F[:,2]]-b.V[b.F[:,0]]),axis=1).sum() for b in C.bones])**.55; fl=A([len(b.F) for b in C.bones]); lo_,hi_=0,1e7
    for _ in range(40): m=(lo_+hi_)/2; q=np.minimum(fl,np.maximum(36,ar*m)); lo_,hi_=(m,hi_) if q.sum()<want else (lo_,m)
    P=[thin(b.V,b.F,int(k)) for b,k in zip(C.bones,q)]; t=sum(len(f) for _,f in P)       # fewer triangles for the web page
    V=np.concatenate([p[0] for p in P]); lo,hi=V.min(0),V.max(0); s=float((hi-lo).max())/65000; q=np.round((V-lo)/s).astype("<u2"); o=np.cumsum([0]+[len(p[0]) for p in P]); F=np.concatenate([p[1]+k for p,k in zip(P,o)]); B64=lambda a: base64.b64encode(a.tobytes()).decode()
    sr=["human","ostrich","greyhound","gorilla","chimpanzee","new","horse","snake","alligator","turtle"]; st=["as is","resized","reshaped","new"]; key={}; ids=[]
    for b in C.bones: ids.append(key.setdefault((b.name,sr.index(b.src),st.index(b.state),b.note or ""),len(key)))
    d=dict(n=n,name=C.name,made=C.made,ask=C.ask,lo=lo.round(4).tolist(),s=s,size=(hi-lo).round(2).tolist(),counts=[sum(b.state==k for b in C.bones) for k in st],bones=[list(k) for k in key],ids=ids,off=o.tolist(),joints=[dict(p=np.round(j["p"],4).tolist(),k=j["kind"],n=j["name"],t=j["note"] or "") for j in C.joints],v=B64(q),f=B64(F.astype("<u4" if len(V)>65535 else "<u2")),w=len(V)>65535)
    os.makedirs("lab/skeletons",exist_ok=True); p=f"lab/skeletons/b{n:02d}.js"; open(p,"w",encoding="utf8",newline="\n").write("BODY("+json.dumps(d,ensure_ascii=False,separators=(",",":"))+")\n"); return n,C.name,len(V),t,os.path.getsize(p)//1024,d["size"],d["counts"],[j["k"] for j in d["joints"]].count("merge"),[j["k"] for j in d["joints"]].count("changed"),[j["k"] for j in d["joints"]].count("known")
if __name__=="__main__":
    from multiprocessing import Pool; N=[int(a) for a in sys.argv[1:]] or list(range(1,21))
    with Pool(min(10,len(N))) as P: [print(*r) for r in P.map(export,N,1)]
