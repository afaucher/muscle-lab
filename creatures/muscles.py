"""The muscles of each mixed body: python creatures/muscles.py [numbers] writes lab/skeletons/mNN.js for the review sheet.
Which muscles carry over, which had to move, and the ones made for joints no animal has."""
import sys; from twenty import *; from flesh import *
DO={}; NECK="Scalen|Sternocleido|Longus c|capitis|colli|Splenius|Levator scapulae|Descending part of trap"; HEAD="Occipital|Temporal|Parietal|Mastoid"
FACE="(Lateral|Medial|Inferior|Superior) rectus$|(Superior|Inferior) oblique$|palpebrae|Frontalis|Occipitalis|Temporop|Nasalis|orbicularis|Orbicularis|Zygomat|Corrug|Depressor|Levator (anguli|labii|naso)|Procerus|Risorius|Mentalis|Buccin|masseter|pterygoid|Temporalis"
def flesh(n):
    def f(g): DO[n]=g; return g
    return f
BACK=[("Spinalis",.010,.026,.010,.026,7,2.2,3),("Longissimus",.026,.018,.030,.016,9,5.,3),("Iliocostalis",.052,.012,.058,.014,8,3.,2)]          # as on a person: beside the spines, over the ribs' backs, further out
def off(d,x,b,s): """beside a back bone: x to the creature's side s, b behind it, at its own size"""; return d["p"]+d["lift"]+d["s"]*(unit(np.cross(d["t"],d["v"]))*x*d["left"]*s-d["v"]*b)
def lay(C):
    for c in C.chains:
        for d in c: d["lift"]=C.lift; d["left"]=1
def find(C,name,side="r",tag=None,src=None,k=0): return [b for b in C.bones if re.search(name,b.name) and (b.side==side or b.src!="human" or not SIDED.get(b.name,False)) and (tag is None or b.tag==tag) and (src is None or b.src==src)][k]
def bed(fl,P,t,vol):
    """how a muscle known only as a line lies on the bone under its belly: turned flat to it, and let down on to it where the line runs high above"""
    P=A(P); u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; at=lambda x: A([np.interp(x*u[-1],u,P[:,i]) for i in range(3)]); c=at(t); ax=unit(at(min(1,t+.12))-at(max(0,t-.12))); d,i=fl.bt.query(c,150); n=fl.bn[i]; n=n[((c-fl.bv[i])*n).sum(1)>0] if (((c-fl.bv[i])*n).sum(1)>0).any() else n; n=n.mean(0); n=n-ax*(ax@n)
    if d[0]>.09 or np.linalg.norm(n)<.25: return list(P),None
    n=unit(n); half=np.sqrt(vol*1e-3/(u[-1]*.55)/np.pi)/1.8; down=max(0,min(.05,(c-fl.bv[i[0]])@n-half)); Q=[p-n*down*np.sin(np.pi*x/u[-1]) if 0<x<u[-1] else p for p,x in zip(P,u)]
    if len(P)==2 or not ((u/u[-1]>t-.2)&(u/u[-1]<t+.2)&(u>0)&(u<u[-1])).any(): k=int(np.searchsorted(u,t*u[-1])); Q.insert(k,c-n*down)
    return Q,np.cross(ax,n)
def ashore(fl,P,far=.025):
    """a tendon whose own toe is not there ends on the nearest bone instead of in the air"""
    d,i=fl.bt.query(P[-1])
    if d<=far: return P
    P=list(P)
    while len(P)>2 and fl.bt.query(P[-2])[0]>far: P.pop(-2)
    P[-1]=fl.bv[i]+fl.bn[i]*.003; return P
def lines(fl,C,src,muscles,seg,scale,sides="rl",pick=None,put=None,state=None,say="",layer=1,wrap=None,around=None):
    """muscles known only as lines of pull"""
    for m in muscles:
        if pick and not pick(m): continue
        P=[]; ok=True
        for g,p in m["P"]:
            b=seg(g); 
            if b is None: ok=False; break
            P.append(b(p))
        if not ok or len(P)<2: fl.lost.append((m["n"],"","","no bone")); continue
        if wrap and wrap(m) is not None: P.insert(-1,wrap(m))
        z=scale; L=sum(np.linalg.norm(a-b) for a,b in zip(P,P[1:])); vol=(m.get("vol") or (m["mass"]/1.06 if m.get("mass") else max(1e-4,m["force"]/(SIGMA*1e4)*max(m["fib"],.02)*1000)))*z**3*GROW.get(C.n,{}).get((m["full"],""),1.); q=vol*1e-3/L; tn=float(np.clip(1-1.3*(m["fib"] or .5*L/z)*z/L,.06,.62))
        sd="l" if m["n"].endswith("_l") or "_l_" in m["n"] else "r"; P,w_=bed(fl,ashore(fl,[A(p) for p in P]),.5*(1+tn*.15-tn*.85),vol); P=around(m,P) if around else P; o_=fl.strand(P,wide=w_,vol=vol,name=m["full"],src=src,state=state or ("as is" if abs(z-1)<.06 else "resized"),note=say+("; "+STRONG if (m["full"],"") in GROW.get(C.n,{}) else ""),layer=layer,force=m["force"]*z*z*GROW.get(C.n,{}).get((m["full"],""),1.),flat=1.5,tendon=(tn*.15,tn*.85),side=sd)
        if o_: o_.segs=(m["P"][0][0],m["P"][-1][0])
def bird(C,trunk=True):
    """places on the ostrich's bones"""
    B={}; 
    for b in C.bones:
        if b.src=="ostrich" and b.M is not None: B["toes_"+b.tag if "phalanx" in b.name else b.name]=b
    def g(n):
        if n=="trunk": b=B.get("pelvis")
        elif n.startswith("toes"): b=C.toe.get(n[-1])
        else: b=B.get(n)
        return (lambda p: b.put(p)[0]) if b is not None else None
    C.toe={}; ph=[b for b in C.bones if b.src=="ostrich" and "phalanx" in b.name]; hips={w:OJ[f"toes_{w}"] for w in "rl"}
    for b in ph:
        for w in "rl":
            if np.linalg.norm(b.S.mean(0)*A(1,0,0)-hips[w]*A(1,0,0))<.08: C.toe.setdefault(w,b)
    return g
def birdlegs(fl,C,z,say=""): lines(fl,C,"ostrich",[m for m in OSTM if not m["n"].startswith("neck")],bird(C),z,say=say,around=lambda m,P: pulley(C,m,P,z))
def pulley(C,m,P,z):
    """keep a bird's tendon on its own side of the ankle and the toe joint: known only as points on the bones, it would cut the corner when the joint is bent differently from the ostrich it was measured on"""
    a,b=m["P"][0][0],m["P"][-1][0]; w=b[-1]; k=bird(C); front="tibialis cran" in m["full"] or "extensor" in m["full"]; o=lambda n,on: k(f"{on}_{w}")(A(OJ[f"{n}_{w}"]))
    if w not in "rl" or k(f"tarsometatarsus_{w}") is None or a.startswith(("tarso","trunk")) and not b.startswith(("tarso","toes")): return P
    kn,an,to=o("tibiotarsus","tibiotarsus"),o("tarsometatarsus","tarsometatarsus"),o("toes","tarsometatarsus"); P=[A(p) for p in P]; V_=np.vstack([b.V for b in C.bones if b.src=="ostrich" and (b.name in (f"tarsometatarsus_{w}",f"tibiotarsus_{w}") or "phalanx" in b.name)])
    for J,u,v,yes in ((an,unit(an-kn),unit(to-an),b.startswith(("tarso","toes")) and not a.startswith("tarso")),(to,unit(to-an),A(0,0,1.),b.startswith("toes"))):
        if not yes: continue
        d=unit(u+v); q=np.cross(d,X); q=unit(q if q[2]<0 else -q); q=-q if front else q; W=V_[(np.abs((V_-J)@d)<.02*z)&(np.linalg.norm(V_-J,axis=1)<.09*z)]; far=min(.05*z,max(.018*z,((W-J)@q).max()+.004+.004*z*("gastroc" in m["full"]))); s=[(p-J)@d for p in P]; i=next((i for i,x in enumerate(s) if x>0),len(P)-1) or 1
        c=J+q*far; keep=[p for x,p in enumerate(P) if x in (0,len(P)-1) or np.linalg.norm(p-J)>(.085 if J is an else .055)*z or (p-J)@q>far]; i=next((i for i,p in enumerate(keep) if i and (p-J)@d>-.005),len(keep)-1)
        if not any(np.linalg.norm(p-J)<.055*z and (p-J)@q>=far for p in P): P=keep[:i]+([c-u*.035*z,c,c+v*.03*z] if J is an else [c])+keep[i:]
    return P
def birdneck(fl,C,pts,z,last=16,base=None,say=""):
    """the ostrich's own neck muscles: long cords front, back and sides, overlapping short ones. Those that ran to its skull end on the last bird bone or on the human skull"""
    g=bird(C); n0={f"neck_{i}" for i in range(1,18)}; tr=base
    def seg(n):
        if n=="trunk": return tr
        if n=="skull" or (n in n0 and int(n[5:])>last): return None
        return g(n)
    for m in OSTM:
        if not m["n"].startswith("neck"): continue
        P=[(n,p) for n,p in m["P"] if seg(n) is not None and not(n=="skull")]
        if len(P)<3: continue
        q=dict(m); q["P"]=P; ln_=sum(np.linalg.norm(a-b) for (_,a),(_,b) in zip(P,P[1:])); q["vol"]=max(m["force"],40)/(SIGMA*1e4)*.6*ln_*1000; q["full"]=re.sub(r"\d+","",m["full"].replace("neck_","neck ").replace("_"," ")).strip(); lines(fl,C,"ostrich",[q],seg,z,say=say or ("" if len(P)==len(m["P"]) else "ends on the last bird bone"),state=None if len(P)==len(m["P"]) else "moved",layer=1 if "long" in m["n"] or "complexus" in m["n"] else 2)
def both(fl,f):
    for w in "rl": f(w,SG[w])
def top(b,ax,q=.05): return end(b.V,A(ax),q)
def spots(b,*u,ax=None,out=(0,0,0),d=.0):
    """places along a bone from its first end to its last"""
    V=b.V; c=V.mean(0); a=np.linalg.svd(V-c,full_matrices=False)[2][0] if ax is None else unit(A(ax)); t=(V-c)@a; lo,hi=t.min(),t.max(); r=[]
    for x in u: k=np.abs(t-(lo+(hi-lo)*x))<.06*(hi-lo); r.append(V[k].mean(0)+unit(A(out))*d if np.any(out) else V[k].mean(0))
    return r
@flesh(1)
def _(fl,C):
    """second shoulders: a full set again, holding on to the ribs and back bones beside them"""
    fl.human(tags=[""]); fl.human(tags=["low"],rebase=["low"],skip="Descending part of trap|Levator scap|Sternocleido|Scalen",say="second set, for the lower arms")
    lay(C); q=C.chains[0]; both(fl,lambda w,s: fl.strand([off(q[k],x,b,s) for k,x,b in ((8,.030,.030),(12,.045,.034),(16,.060,.040))],area=4,name="Lower shoulder lifter",note="new: in place of the levator scapulae, which cannot reach the neck past the upper blade",flat=2.2,side=w,layer=2))
@flesh(2)
def _(fl,C):
    z=1.; birdlegs(fl,C,1.); fl.human(FACE); fl.human("Rectus posterior|Obliquus (inf|sup)|Rectus (ant|lat)eralis capitis|Rectus anterior",say="human, across the top two neck bones"); rc=find(C,"ribcage"); pv=find(C,"pelvis"); birdneck(fl,C,None,1.18,16,lambda p: pv.put(p)[0],"thicker, for the heavier head")
    sk=find(C,"Occipital"); hold=lambda x,y,zz: sk.put(A(x,y,zz))[0]; N=lambda i: find(C,f"^neck_{i}$"); bk=lambda i,s,x=.020: N(i).V.mean(0)+[s*x,.004,-.030]; fr=lambda i,s,x=.022: N(i).V.mean(0)+[s*x,-.004,.026]
    both(fl,lambda w,s: (fl.strand([bk(10,s),bk(12,s,.026),bk(14,s,.030),bk(16,s,.032),hold(s*.030,mk("occiput")[1]+.012,-.080)],area=7,name="Head lifter",note="new: joins the bird's complexus to the back of a human skull, which weighs several times more",flat=1.6,side=w),fl.strand([fr(9,s),fr(12,s,.028),fr(15,s,.034),hold(s*.058,mk("occiput")[1]+.004,-.018)],area=4,name="Head turner",note="new: does the job of our neck strap muscle, which has no collar bone here",flat=1.6,side=w)))
    pb=lambda s,x,y,zz: pv.V[cKDTree(pv.V).query(A(s*x,y,zz))[1]]; lo=rc.V[:,1].min(); bk_=rc.V[:,2].min(); pl=pv.V[pv.V[:,1]<np.quantile(pv.V[:,1],.12)]; both(fl,lambda w,s: [fl.strand([rc.V[cKDTree(rc.V).query([s*x,lo+u,rc.V[:,2].mean()-.05])[1]],.5*(A(s*x,lo+u,rc.V[:,2].mean())+pl[np.argmin(np.abs(pl[:,0]-s*x*.8))])+[s*.03,-.03,0],pl[np.argmin(np.abs(pl[:,0]-s*x*.8))]],area=7,name="Belly sheet",note="new: breast plate to pelvis; trunk muscles are not in our ostrich data",flat=5,wide=X,side=w,layer=2) for x,u in ((.04,.02),(.10,.10))])
    for w in "rl":
        s=SG[w]; hu=find(C,f"humerus_{w}$",src="ostrich"); fo=[b for b in C.bones if b.src=="ostrich" and re.search(f"(radius|ulna|forearm|manus|hand|carpo).*_{w}$",b.name)]; V=hu.V; sh=OJ[f"humerus_{w}"]+C.lift; el=OJ[f"forearm_{w}"]+C.lift; ax=unit(el-sh); T=rc.V[cKDTree(rc.V).query([sh+[-s*.05,-.12,.03],sh+[-s*.07,.05,-.12],sh+[-s*.05,-.19,-.05]])[1]]; at=lambda u,o=0: sh+(el-sh)*u+A(s,0,0)*o
        for nm,P,ar in (("Pectoral",[T[0],.5*(T[0]+at(.22))+[s*.02,0,.01],at(.22)],9),("Wing lifter",[T[1],.5*(T[1]+at(.15))+[s*.015,.02,0],at(.15)],6),("Wing puller",[T[2],.5*(T[2]+at(.3))+[s*.02,0,0],at(.3)],6)): fl.strand(P,area=ar,name=nm,note="new: ostrich wing muscles are not in our data",flat=2.5,wide=(0,1,.3),side=w)
        if fo: f1=fo[0]; tip=f1.V[np.argmax(np.linalg.norm(f1.V-el,axis=1))]; fa=unit(tip-el); nn=unit(np.cross(ax,fa)); fdir=unit(np.cross(nn,ax)); fl.strand([at(.08)+fdir*.012,at(.5)+fdir*.020,el+fa*.05],area=3,name="Wing biceps",note="new",side=w); fl.strand([at(.05)-fdir*.012,at(.5)-fdir*.020,el-fdir*.016,el+fa*.02-fdir*.010],area=3.5,name="Wing triceps",note="new",side=w); [fl.strand([el+fa*.01+nn*q,el+(tip-el)*.35+nn*q*1.5,el+(tip-el)*.95+nn*q*.6],area=1.6,name="Wing forearm",note="new",side=w,tendon=(.05,.5)) for q in (.010,-.010)]
@flesh(3)
def _(fl,C):
    """the doors carry chest muscle with them, and get a muscle to open and one to shut"""
    fl.human(tags=[""],skip="Rectus abdominis|External abd|Internal abd|Transversus|Diaphragm|pectoralis major|Pectoralis minor|Pyramid|Serratus anterior|intercostal")
    fl.human("Rectus abdominis|External abd|Internal abd|Transversus abd|Pyramid",tags=[""],ignore=r"Body of sternum|Xiphoid|Costal cart|(Fifth|Sixth|Seventh|Eighth|Ninth|Tenth) rib",say="lets go of the doors, holds the fixed lower ribs")
    fl.human("intercostal|Serratus anterior",tags=[""],say="split at the hinge"); fl.human("pectoralis major|Pectoralis minor",tags=[""],say="rides on the door; from here it also swings the door")
    fl.human(tags=["in"],skip="trapezius|Scalen|Sterno|Levator scap|Iliocost|Longissimus|Spinalis t|thoracis"); lay(C); c=[c for c in C.chains if c and c[0]["n"]=="Vertebra C5"][0]; t9=mk("Vertebra T9")+C.lift
    both(fl,lambda w,s: (fl.strand([t9+[s*.030,-.03,.010],off(c[1],.030,.012,s),off(c[3],.030,.016,s),off(c[4],.034,.022,s)+[0,.016,0]],area=2.4,name="Inner neck strap",note="new: raises the inner head from the front of the spine",side=w),fl.strand([t9+[s*.020,-.09,.022],off(c[0],.022,-.022,s),off(c[2],.020,-.020,s),off(c[4],.016,-.016,s)],area=1.8,name="Inner neck bender",note="new",side=w)))
    for w in "rl":
        s=SG[w]
        for i in range(3,11):
            P=[b for b in C.bones if b.name==RIB(i) and b.side==w and b.tag==""]; a,b=P[0],P[1]; d,k=cKDTree(b.V).query(a.V); j=np.argsort(d)[:8]; hg=a.V[j].mean(0); V=a.V; far=V[np.argsort(np.abs(np.linalg.norm(V-hg,axis=1)-.075))[:8]].mean(0); U=b.V; fb=U[np.argsort(np.abs(np.linalg.norm(U-hg,axis=1)-.060))[:8]].mean(0); n=unit(unit(hg-far)+unit(hg-fb)); o=n*.016
            fl.strand([far+o*.6,hg+o,fb+o*.6],area=2.6,name="Door opener",note="new: crosses the outside of the hinge and pulls the door back",flat=2.4,wide=Y,tendon=(.08,.08),side=w,layer=2); fl.strand([far-o*.5,.5*(far+fb)-o*.2,fb-o*.5],area=3.2,name="Door closer",note="new: inside the ribs, from the back wall to the door. Stronger than the opener, so it can bite",flat=2.0,wide=Y,tendon=(.08,.08),side=w,layer=2)
@flesh(4)
def _(fl,C):
    lay(C); q=C.chains[0]; fl.human(FACE,ignore="Xx"); z=lambda u: 1.25
    fl.slips(q,[("Spinalis",.009,.026,.009,.026,12,3.0,2),("Longissimus",.026,.016,.026,.016,10,6.5,2),("Iliocostalis",.050,.008,.056,.006,9,4.5,1)],3,"back muscle in long overlapping slips, as in snakes: each spans many bones",z); fl.between(q,say="between ribs, on our own pattern")
    R=[d for d in q if "tip" in d]
    for a,b in zip(R,R[3:]):
        if a["k"]%2: continue
        for w in "rl":
            s=SG[w]; m=int(.45*24); L=ribline(a["no"],w); r0=(L[14]-a["c"])@a["M"].T+a["p"]+C.lift; o=unit(r0-a["p"]-C.lift); fl.strand([off(b,.030,-.004,s),.5*(off(b,.030,-.004,s)+r0)+o*.006,r0+o*.004],area=1.6*a["s"]**2,name="Rib puller",note="new: swings a rib forward from a back bone further ahead; this is what walks the snake",flat=1.8,side=w,layer=2,n=8,out=False)
            t=a["tip"][w]+C.lift; t2=b["tip"][w]+C.lift; fl.strand([t,.5*(t+t2)+a["v"]*.004,t2],area=1.3*a["s"]**2,name="Belly strap",note="new: rib tip to rib tip, pulls the belly skin along",flat=3,wide=np.cross(a["t"],a["v"]),side=w,n=8,out=False)
    st=[b for b in C.bones if b.name=="Quadrate"]
    for b in st: s=1 if b.V[:,0].mean()>0 else -1; w="l" if s>0 else "r"; e=b.V; a_,b_=top(b,Y),top(b,-Y); d=q[-3]; fl.strand([off(d,.030,.016,s),.5*(off(d,.030,.016,s)+b_)+[s*.012,0,0],b_],area=3.,name="Jaw opener",note="new: neck to quadrate, along a snake's line; swings it back and drops the jaw",side=w); f=find(C,"Sphenoid").V; g=f[cKDTree(f).query(a_*.6+A(0,0,.4*a_[2])+[s*.01,-.01,.02])[1]]; fl.strand([g,.5*(g+b_)+[s*.004,0,.006],b_+[0,.006,.002]],area=2.,name="Quadrate puller",note="new: pulls one side of the jaw forward, then the other: how a snake walks its mouth over food",side=w); pt=[x for x in C.bones if x.name=="Pterygoid" and x.side==w][0]; pa,pb=top(pt,Z,.12),top(pt,-Z,.12); fl.strand([g,.5*(g+pb)+[0,-.002,0],pb],area=1.6,name="Palate puller",note="new: skull base to the back of the snake's palate bone; pulls its teeth forward (protractor pterygoidei)",side=w,n=8,out=False); fl.strand([g+[0,.0,.012],.5*(g+pa)+[0,0,.004],pa],area=1.2,name="Palate returner",note="new: skull base to the front of the palate bone; draws food in (retractor pterygoidei)",side=w,n=8,out=False)
    M=[b for b in C.bones if b.name=="Mandible"]; c=[b.V[np.argsort(-b.V[:,2])[:10]].mean(0) for b in M]; fl.strand([c[0],.5*(c[0]+c[1])+[0,-.004,.003],c[1]],area=1.2,name="Chin band",note="new: stretchy band between the two halves of the jaw",tendon=(.05,.05))
@flesh(6)
def _(fl,C): fl.human(); 
@flesh(7)
def _(fl,C):
    """our own muscles from the neck back, the alligator's jaw and neck muscles, and the big thigh-to-tail muscle that drives a crocodile"""
    arm="^("+"|".join(re.escape(m["n"]) for m in ATLAS if 5<=rank(m["key"])<7.4)+")$"; fore="carpi|digitorum|pollicis|Palmaris|indicis|digiti|Pronator quad"; why="thicker: the arms carry a heavy head and jaws"; fl.human(skip=NECK+"|trapezius|"+FACE+"|"+arm,ignore="Axis|Atlas|Vertebra C"); fl.human(arm,skip=fore+"|of hand|Palmar inter",grow=1.75,say="75% "+why); fl.human(fore,skip="of foot|longus of foot|hallucis|Extensor digitorum (longus|brevis)|Flexor digitorum (longus|brevis)|digiti minimi of foot|"+"|".join(re.escape(m["n"]) for m in ATLAS if not 5<=rank(m["key"])<7.4),grow=2.2,say="2.2 times "+why); fl.human("Lumbrical of hand|interossei of hand|Palmar inter"); fl.human("trapezius|Levator scapulae|Scalen",ignore=HEAD+"|Axis|Atlas|Vertebra C",say="holds the alligator's neck bones"); gator(fl,C); lay(C); t=[c for c in C.chains if len(c)==26][0]; fl.slips(t,[("Tail top cord",.022,.040,.020,.038,7,17.,1),("Tail side cord",.050,.016,.046,.012,7,11.,1),("Tail lower cord",.022,-.050,.016,-.044,7,8.,2)],2,"new: cords along the tail for the side sweep")
    for w in "rl": s=SG[w]; f=find(C,"^Femur$",w); a,b=C_j(C,"hip",w),C_j(C,"knee",w); p=a+(b-a)*.32; u=unit(b-a); n=-unit(A(0,1,0)-u*u[1]); fl.strand([off(t[12],.026,-.040,s),off(t[17],.034,-.050,s),off(t[22],.046,-.052,s),.5*(off(t[24],.050,-.045,s)+p+n*.02),p+n*.012],area=34,name="Tail-to-thigh muscle",note="new: the crocodile's main running muscle (caudofemoralis). Runs under the tail beside the spurs and pulls the thigh back",flat=1.3,tendon=(.10,.22),side=w)
def gator(fl,C):
    """an alligator's jaw and neck muscles, laid where they run in the animal; places on the skull are millimetres in the scan. Sizes are ours"""
    g=C.gator; K=lambda s,x,y,z: g["skull"](A(g["mid"]+s*x*.001,y*.001,z*.001))+C.lift; L=lambda s,x,y,z: g["jaw"](A(g["mid"]+s*x*.001,y*.001,z*.001))+C.lift; O=A(g["neck"]); T=np.gradient(O,axis=0); N=lambda k,s,x,b: O[k]+C.lift+unit(np.cross(T[k],X))*b+A(s*x,0,0)
    f=lambda n,x,b,s: (lambda b_: b_.put(mk(n)+A(s*x,0,-b))[0])(find(C,"^"+n+"$")); m=find(C,"^Manubrium"); mt=lambda s: m.put(end(m.S,Y,.1)*A(0,1,1)+A(s*.014,0,.004))[0]; no="new: placed after the alligator's own "
    for w in "rl":
        s=SG[w]; q=dict(side=w)
        fl.strand([K(s,13,-24,150),L(s,24,-34,126),L(s,40,-26,108),L(s,45,-8,106)],area=38,name="Jaw closer, lower part",note=no+"(pterygoideus). Wraps under the back of the jaw: the bulge behind a crocodile's cheeks and most of its bite",flat=1.4,tendon=(.08,.06),**q)
        fl.strand([K(s,13,20,136),.5*(K(s,24,0,140)+L(s,26,0,140)),L(s,32,-14,146)],area=14,name="Jaw closer, upper part",note=no+"(jaw adductors), down through the holes in the skull roof",flat=1.6,layer=2,**q)
        fl.strand([K(s,30,16,113),.5*(K(s,36,14,102)+L(s,38,12,98)),L(s,38,7,94)],area=8,name="Jaw opener",note=no+"(depressor mandibulae). Small, so a held mouth stays shut",flat=1.6,**q)
        fl.strand([f("Vertebra T4",.012,.045,s),N(0,s,.026,.052),N(3,s,.028,.054),N(6,s,.027,.054),K(s,9,20,115)],area=25,name="Neck raiser",note=no+"cords beside the neck spines (spinalis and transversospinalis)",flat=1.5,tendon=(.12,.10),**q)
        fl.strand([f("Vertebra T4",.040,.022,s),N(0,s,.054,.012),N(3,s,.055,.010),N(6,s,.054,.012),K(s,24,8,115)],area=22,name="Neck side cord",note=no+"side cord (longissimus). Swings the head for the sideways snap",flat=1.5,tendon=(.12,.10),**q)
        fl.strand([mt(s),N(2,s,.026,-.052),N(5,s,.026,-.052),N(7,s,.025,-.048),K(s,9,-3,118)],area=15,name="Neck lowerer",note=no+"front neck muscles; pulls the head down",flat=1.6,**q)
        fl.strand([mt(s)+A(s*.012,0,0),N(3,s,.045,-.075),N(6,s,.050,-.085),L(s,16,-32,120)],area=4,name="Throat strap",note=no+"strap to the throat bones",flat=2.5,**q)
def C_j(C,n,w,k=0):
    """a joint of the skeleton by its name, right or left"""
    P=[A(j["p"]) for j in C.joints if j["name"]==n or j["name"].startswith(n)]; P=[p for p in P if p[0]*SG[w]>0]; return P[k]
@flesh(11)
def _(fl,C):
    fl.human(tags=[""],ignore="Hip bone|Sacrum|Coccyx",say=""); J=C.hj
    def smap(a0,a1,b0,b1,z=1.): F0=frame(a1-a0,Z if abs(unit(a1-a0)[2])<.8 else Y); F1=frame(b1-b0,Z if abs(unit(a1-a0)[2])<.8 else Y); l=np.linalg.norm(b1-b0)/np.linalg.norm(a1-a0); M=F1@np.diag([l,1,1])@F0.T; return lambda p: M@(A(p)-a0)+b0+C.lift
    mid=.5*(HJ["femur_r"]+HJ["femur_l"]); m2=.5*(J["r"]["femur"]+J["l"]["femur"]); order=[("humerus","forearm"),("forearm","fore_cannon"),("fore_cannon","fore_digit"),("fore_digit",None),("femur","tibia"),("tibia","hind_cannon"),("hind_cannon","hind_digit"),("hind_digit",None)]; S={"trunk":lambda p: A(p)-mid+m2+C.lift}
    for w in "rl":
        for a,b in order: a0=HJ[f"{a}_{w}"]; b0=J[w][a]; a1=HJ[f"{b}_{w}"] if b else a0+A(0,-.12,.08); b1=J[w][b] if b else J[w]["fore_end" if "fore" in a else "hind_end"]; S[f"{a}_{w}"]=smap(a0,a1,b0,b1)
        g0,g1=HJ[f"humerus_{w}"],HJ[f"scapula_{w}"]; S[f"scapula_{w}"]=smap(g0,g1,J[w]["humerus"],J[w]["scap"]*.62+J[w]["humerus"]*.38) if np.linalg.norm(g0-g1)>.05 else None
    f=[b for b in C.bones if b.name==RIB(9) and b.tag==""]; ln=[c for c in C.chains if len(c)==5][0]; lay(C)
    def seg(n):
        if n in ("skull","neck"): return lambda p: off(ln[3] if n=="skull" else ln[1],.055,-.02 if n=="skull" else .0,1 if p[0]>0 else -1)
        return S.get(n)
    lines(fl,C,"horse",[m for m in HORSEM if not re.match("scapular_(pro|re)tractor_[rl]$|scapular_retractor_shoulder_flexor_",m["n"])],seg,1.,state="as is",say="horse muscle group, drawn along its measured line of pull")
    q=C.chains[0]; R=[d for d in q if "tip" in d]; fl.slips(q,[("Spinalis",.010,.028,.010,.028,8,3.,3),("Longissimus",.030,.018,.032,.016,9,9.,2),("Iliocostalis",.056,.004,.062,.004,8,4.,2)],2,"new: horse back muscle in slips; not in the horse data"); fl.between(q,say="between ribs, on our own pattern")
    low=C.low; rb=np.vstack([b.V for b in C.bones if b.src=="horse" and re.match("Horse (rib|rib cartilage) ",b.name)])-C.lift*0
    def skin(p,s,gap=.016):
        """the nearest place just outside the ribs, going sideways"""
        k=(np.abs(rb[:,1]-p[1])<.05)&(np.abs(rb[:,2]-p[2])<.05)&(rb[:,0]*s>0); return A(s*(np.abs(rb[k,0]).max()+gap),p[1],p[2]) if k.any() else p
    def belly(z,x,s): k=(np.abs(rb[:,2]-z)<.04)&(rb[:,0]*s>0)&(np.abs(rb[:,0])<x+.05); return A(s*x,(rb[k,1].min() if k.any() else .97)-.014,z)
    for w in "rl":
        s=SG[w]; tp=J[w]["scap"]+C.lift
        for i in range(1,10): d=R[-i]; L=ribat(d,w)+C.lift; e=L[13]+A(s*.010,0,0); fl.strand([tp+[s*-.022,-.05,-.012*(i-5)],.5*(tp+e)*A(0,1,1)+A(s*.5*(abs(tp[0])+abs(e[0])),0,0),e],area=5.5,name="Chest sling",note="new here, as in horses (serratus ventralis): the chest hangs from the shoulder blades by it, as there is no collar bone",flat=3,wide=Z,side=w,layer=3,tendon=(.06,.06),out=False)
        hm=J[w]["humerus"]+C.lift; ar=J[w]["forearm"]+C.lift
        e_=hm+.35*(ar-hm)+[s*-.005,0,-.045]
        for i in (6,8,10,12,14,16): L=ribat(R[-i],w)+C.lift; a_=skin(L[4],s); fl.strand([a_,skin(a_*.66+e_*.34,s),skin(a_*.33+e_*.67,s),e_],area=6,name="Broad back muscle",note="new sheet along the horse's latissimus line: back ribs to upper foreleg, pulls the leg back",flat=5,wide=np.cross(e_-a_,X),side=w,tendon=(.06,.2),out=False)
        P=[low[2]+C.lift+[s*.04,-.012,.02],belly(-.02,.05,s),belly(-.18,.06,s),m2+C.lift+[s*.075,-.20,.36],m2+C.lift+[s*.035,-.10,.05]]; fl.strand(P,area=16,name="Horse belly strap",note="new: breastbone to pelvis, holds the belly up (rectus abdominis)",flat=4,wide=X,side=w,tendon=(.05,.1),out=False)
        for i,(u,y) in enumerate(((3,-.33),(5,-.30),(7,-.24),(9,-.16))): d=R[u-3]; tpp=d["tip"][w]+C.lift; h_=m2+C.lift+A(s*(.21-.03*i),.12-.06*i,.24-.03*i); fl.strand([tpp,.5*(tpp+h_)+[s*.03,-.03,0],h_],area=9,name="Horse flank sheet",note="new: ribs to hip (oblique muscles)",flat=6,wide=Y,side=w,tendon=(.05,.08),layer=2)
        fl.strand([off(q[-3],.03,.045,s),off(ln[0],.045,.050,s),off(ln[2],.045,.045,s),off(ln[4],.040,.040,s)],area=22,name="Waist holder",note="new: the horse's neck muscle, now holding the human half upright from behind",flat=1.4,side=w); fl.strand([low[0]+C.lift+[s*.03,.02,.01],off(ln[1],.05,-.085,s),off(ln[3],.055,-.095,s),off(ln[4],.05,-.10,s)+[0,.03,0]],area=12,name="Waist bender",note="new: horse's breastbone to human ribs; bends the human half forward",flat=2,side=w)
        k=J[w]["femur"]+C.lift; ti=C.chains[1]; [fl.strand([off(ti[-2],.02,x,s),off(ti[7],.016,x*.8,s),off(ti[2],.008,x*.6,s)],area=3,name="Tail cord",note="new",side=w) for x in (.02,-.012)]
@flesh(13)
def _(fl,C):
    s_=1.75; fl.human(tags=[""],say=""); P={}
    for b in C.bones:
        if b.src=="greyhound": P.setdefault(b.name,[]).append(b)
    def go(w):
        g=lambda n: [b for b in P[n] if (b.S[:,0].mean()<0)==(w=="r")][0]; body=P["Pelvis and tail"][0]; fm=A(1,1,1) if w=="r" else FL; m=dict(Body=body,Thigh=g("Femur"),Shank=g("TibFib"),Foot=g("Tarsals")); return lambda n: (lambda p: m[n].put(A(p)*fm)[0])
    def cap(w):                                              # the knee is folded far tighter than it was measured, so the thigh muscles go round the front of it, over the kneecap
        J=lambda n: [A(j["p"]) for j in C.joints if j["name"].startswith(n) and (j["p"][0]<0)==(w=="r")][0]; h,k,a=J("hip"),J("knee"),J("hock"); pt=k-unit(unit(h-k)+unit(a-k))*.05; return lambda m: pt if m["n"].split("_")[0] in ("VL","VM","RF","SartA","SRA","Sar1") or m["full"].startswith(("vastus","rectus femoris")) else None
    for w in "rl": k=len(fl.out); lines(fl,C,"greyhound",DOGM,go(w),s_,wrap=cap(w),say="greyhound muscle along its measured line of pull"); [setattr(o,"side",w) for o in fl.out[k:]]
    lay(C); q=C.chains[0]; fl.slips(q,[("Leap cord",.022,.030,.030,.026,8,14.,2)],1,"new: extra back muscle; this is the spring that throws the body")
    both(fl,lambda w,s: fl.strand([off(q[0],.030,-.030,s),off(q[3],.032,-.045,s),off(q[6],.032,-.042,s),off(q[8],.024,-.020,s)],area=14,name="Fold muscle",note="new: under the back, folds it to load the spring (a longer psoas)",side=w,layer=3))
@flesh(14)
def _(fl,C):
    birdlegs(fl,C,1.75); fl.human(say=""); lay(C); q=C.chains[0]; pv=find(C,"^pelvis$").V; t=cKDTree(pv)
    for w in "rl":
        s=SG[w]
        for k,(x,z,a,lv) in enumerate(((.10,.18,9,-1),(.11,.0,9,-1),(.09,-.18,8,-2))): d=q[lv]; up=pv[t.query(q[0]["p"]+C.lift+[s*x*1.3,.05,z])[1]]; e=off(d,.055,-.02+(-z)*.12,s); fl.strand([up,.5*(up+e)+[s*.02,0,z*.10],e],area=a,name="Hanging band",note="new: a bird's pelvis has nothing to hold a body underneath; these carry it in tension, with thick tendon at both ends",flat=2.5,side=w,tendon=(.22,.22))
@flesh(15)
def _(fl,C):
    fl.human(skip=NECK+"|trapezius|sternalis",ignore="Axis|Atlas",say=""); fl.human("trapezius|Levator scapulae|Scalen",ignore=HEAD+"|Axis|Atlas",say="holds the lowest bird neck bones"); fl.human("Rectus posterior|Obliquus (inf|sup)|Rectus (lateralis|anterior) capitis"); t1=find(C,"^Vertebra T1$"); o0=OJ["neck_1"]; b=mk("Vertebra T1")+A(0,.014,.004); base=lambda p: (A(p)-o0)*1.1@rot(X,-60).T*A(1,1,1)+b+C.lift
    pv=OJ["neck_1"]; R=frame(Y,Z)@frame(unit(OJ["neck_2"]-OJ["neck_1"]),Y if abs(unit(OJ["neck_2"]-OJ["neck_1"])[1])<.7 else -Z).T; base=lambda p: b+C.lift+np.clip(R@(A(p)-o0),-.05,.05)*A(1,1,1)-A(0,.01,0); birdneck(fl,C,None,1.12,16,base); sk=find(C,"Occipital"); N=lambda i: find(C,f"^neck_{i}$").V.mean(0)
    pts=[N(i) for i in range(1,17)]; T=np.gradient(A(pts),axis=0); up=lambda i: unit(np.cross(X,T[i-1]))*-1
    def side(i,x,b_,s): u=up(i); u=u*(1 if u@(A(0,.0,-1) if i<8 else A(0,1,-.2))>0 else -1); return pts[i-1]+u*b_+A(s*x,0,0)
    both(fl,lambda w,s: (fl.strand([side(9,.018,.030,s),side(12,.026,.034,s),side(15,.030,.036,s),sk.put(A(s*.030,mk("occiput")[1]+.014,-.080))[0]],area=7.5,name="Head lifter",note="new: bird's complexus on to the back of a human skull",flat=1.6,side=w),fl.strand([side(9,.022,-.026,s),side(13,.032,-.030,s),sk.put(A(s*.058,mk("occiput")[1]+.004,-.018))[0]],area=4,name="Head turner",note="new: our neck strap muscle can't reach the collar bone, so it starts half way up the neck",flat=1.6,side=w)))
@flesh(16)
def _(fl,C):
    fl.human(tags=[""],rebase=[],skip=r"interossei|Lumbrical|abdom|Pyramid|Quadratus lumb|Iliocostalis l|Serratus posterior inf|Interspinales l|lumborum|Diaphragm",ignore="Hip bone|Sacrum|Vertebra L"); fl.human(tags=["low"],skip=NECK+"|interossei|Lumbrical|abdom|Pyramid|Quadratus lumb|Iliocostalis l|Serratus posterior inf|lumborum|Interspinales l|Interspinales c|cervic|Diaphragm",ignore="Hip bone|Sacrum|Vertebra L|Vertebra C|Axis|Atlas|"+HEAD,say="second set, upside down")
    lay(C); p=mk("Vertebra T10")+C.lift
    for w in "rl": s=SG[w]; [fl.strand([p+[s*x,.13,-.035-b],p+[s*x*1.05,0,-.04-b],p+[s*x,-.13,-.035-b]],area=a,name="Mid-body cord",note="new: ties the two chests together down the back",flat=1.8,side=w,layer=2) for x,b,a in ((.025,.006,7),(.055,.002,6))]; [fl.strand([A(s*x,1.31,z-.005)+C.lift,A(s*x*1.1,p[1]-C.lift[1],z+.012)+C.lift,A(s*x,2*(p[1]-C.lift[1])-1.31,z-.005)+C.lift],area=7,name="Front strap",note="new: chest to chest down the front, one belly muscle shared by two rib cages",flat=4,wide=X,side=w) for x,z in ((.035,.105),)]
@flesh(18)
def _(fl,C):
    fl.human(tags=["","L","R"],prefer=[""]); lay(C); q={c_[0]["k"]:0 for c_ in C.chains}; ch=[c for c in C.chains if len(c)==5]
    for c in ch: s=np.sign(c[-1]["p"][0]); [fl.strand([off(c[i],-.0,.0,1)+A(-s*.05,-.01,z),off(c[2],0,0,1)+A(-s*.075,.02,z),off(c[4],0,0,1)+A(-s*.085,.03,z)],area=9,name="Lean holder",note="new: on the inner side; pulls each body up against its lean",flat=1.6,side="l" if s>0 else "r",layer=2) for i,z in ((0,-.03),(1,.02))]
    a,b=ch[0],ch[1]; [fl.strand([a[0]["p"]*A(1,1,1)+C.lift+[0,y,z],A(0,a[0]["p"][1]+y-.012,z*1.2)+C.lift,b[0]["p"]+C.lift+[0,y,z]],area=5,name="Seam muscle",note="new: holds the two halves shut across the seam; when it lets go, the body divides",flat=1.8,wide=Y) for y,z in ((-.03,.045),(-.045,-.05),(-.075,-.045))]
@flesh(20)
def _(fl,C):
    fore="carpi|digitorum|pollicis|Palmaris|indicis|digiti|Lumbrical of hand|interossei of hand|Palmar inter|Pronator quad|thumb"; shin="digitorum|hallucis|Tibialis|Fibularis|Soleus|gastroc|Plantaris|of foot|Plantar|plantae"
    # only the muscles that hold the body up are thicker: thickening all of them adds more weight than strength
    one={"Gluteus medius":5,"Semimembranosus":2.5,"Supraspinatus":5,"Subscapularis":4.3,"Gluteus minimus":2.9,"Popliteus":1.4}; two={"Flexor pollicis longus":5,"Humeral head of flexor carpi ulnaris":3.6}; ex=lambda d: "^("+"|".join(map(re.escape,d))+")$"; why="as thick: the limbs reach a metre out and this one holds the body up between them"
    fl.human(tags=[""],skip=fore+"|"+shin+"|"+ex(one))
    for n,g in one.items(): fl.human(ex([n]),tags=[""],grow=g,say=f"{g:g} times "+why)
    fl.human("Brachialis|(Medial|Lateral) head of triceps|Brachioradialis|Anconeus|pronator teres|Supinator|"+fore,tags=["two"],skip=ex(two),say="repeated for the second elbow: starts on the first forearm instead of the upper arm")
    for n,g in two.items(): fl.human(ex([n]),tags=["two"],grow=g,say=f"repeated for the second elbow, {g:g} times as thick to hold the wrist")
    fl.human("Vastus|Short head of biceps f|Popliteus|"+shin,tags=["two"],say="repeated for the second knee: starts on the first shin instead of the thigh")
def build(n): C=make([n])[0]; C.lift=A(0,-C.lo,0); fl=Flesh(C); DO[n](fl,C); heel(C,fl); return C,fl
def heel(C,fl):
    """the calf muscles pull on the heel through the Achilles tendon, which the anatomy atlas keeps apart: put back, drawn with the soleus"""
    for m in fl.out:
        if m.src!="human" or not re.search("gastrocnemius|Soleus",m.name): continue
        low=min(m.line[[0,-1]],key=lambda p: min(np.linalg.norm(b.V.mean(0)-p) for b in C.bones if b.name=="Calcaneus")); b=min((b for b in C.bones if b.name=="Calcaneus"),key=lambda b: np.linalg.norm(b.V.mean(0)-low)); t=min((b for b in C.bones if b.name=="Talus"),key=lambda t: np.linalg.norm(t.V.mean(0)-b.V.mean(0)))
        d=unit(b.V.mean(0)-t.V.mean(0)); f=[c for c in C.bones if "metatarsal" in c.name and np.linalg.norm(c.V.mean(0)-b.V.mean(0))<.2]; back=unit(b.V.mean(0)-np.mean([c.V.mean(0) for c in f],axis=0)); q=b.V@back; tip=b.V[q>q.max()-.006].mean(0)+back*.002
        L=m.line if np.allclose(low,m.line[-1]) else m.line[::-1]; e=list(m.ends) if np.allclose(low,m.line[-1]) else list(m.ends)[::-1]; up=[p for p in L[:-1] if np.linalg.norm(p-tip)>.06]; m.line=np.array(up+([L[-1]] if np.linalg.norm(L[-1]-tip)>.03 else [])+[tip]); m.ends=[e[0],b]
        if m.name=="Soleus":
            n0=len(fl.out); a=L[-1]*.5+L[-2]*.5; mid=(a+tip)/2+back*.003; o=fl.strand([a,mid,tip],wide=X,area=.65,name="tendon",src="human",flat=2.2,force=1.,tendon=(0,0),n=10,side=m.side); fl.out[:]=fl.out[:n0]
            if o: m.F=np.vstack([m.F,o.F+len(m.V)]); m.V=np.vstack([m.V,o.V])
# ---- can the joints hold the body up, and sending it to the review sheet
LEG=("hip","knee","ankle"); ARM=("shoulder","elbow","wrist")
LIMBS={1:[(.5,LEG)],2:[(.5,("hip","knee","ankle","toe joint"))],3:[(.5,LEG)],6:[(.25,LEG),(.25,ARM)],7:[(.25,LEG),(.25,ARM)],11:[(.25,("hip","knee","hock")),(.25,("foreleg shoulder","foreleg elbow","foreleg knee"))],13:[(.25,("hip","knee","hock")),(.25,ARM)],14:[(.5,("hip","knee","ankle","toe joint"))],15:[(.5,LEG)],16:[(.5,ARM)],18:[(.5,LEG)],20:[(.25,("hip","knee","second knee","ankle")),(.25,("shoulder","elbow","second elbow","wrist"))]}
CUTS=dict(shoulder=(4.9,5),elbow=(5.5,6),wrist=(6.5,7),hip=(7.4,7.5),knee=(7.8,8),ankle=(8.5,9))      # between which bones a joint lies, by how far out they are
def check(n,C,fl):
    """for each weight-bearing joint: the turning force that standing still asks of it, and the most its muscles can give that way with every one at full force. The weight may sit anywhere under the foot. Estimates"""
    mass=1060*sum(m.vol for m in fl.out)/.42; V=np.vstack([b.V for b in C.bones]); out=[]; hang=n==16
    for share,names in LIMBS.get(n,[]):
        both_=[]
        for sd in (-1,1):
            P=[]
            for nm in names:
                q=[A(j["p"]) for j in C.joints if (j["name"]==nm or j["name"].startswith(nm+":")) and j["p"][0]*sd>0]; q=[p for p in q if not hang or p[1]>.5*V[:,1].max()]
                if not q: q=[A(j["p"])*A(-1,1,1) for j in C.joints if j["name"].startswith(nm) and j["p"][0]*sd<0][:1]
                P.append((nm,q[0]))
            e=P[-1][1]; Q=V[(np.linalg.norm((V-e)*A(1,0,1),axis=1)<(.30 if n in (11,20,14) else .22))&((V[:,1]>e[1]) if hang else (V[:,1]<e[1]))]; Q=Q[(Q[:,1]>Q[:,1].max()-.03) if hang else (Q[:,1]<Q[:,1].min()+.03)]; F=Q[np.random.default_rng(0).permutation(len(Q))[:40]]; arms=[]
            for nm,p in P:
                a=[]; base=nm.replace("second ","").split(" ")[-1]
                for m in fl.out:
                    L=m.line; d=np.linalg.norm(L-p,axis=1); k=int(np.argmin(d))
                    if m.src=="human":
                        E=getattr(m,"ends",None)
                        if base not in CUTS or not E or None in E or d[k]>.13: continue
                        if "foreleg" in nm: continue
                        r0,r1=[rank(x.name) for x in E]; lo,hi=CUTS[base]
                        if not (min(r0,r1)<=lo and max(r0,r1)>=hi): continue
                        if (base in ARM)!=(max(r0,r1)<7.4 and max(r0,r1)>=5): continue
                        L=L if r0<r1 else L[::-1]
                    elif hasattr(m,"segs"):
                        q=[(1 if x[:5] in("femur","humer","Thigh") else 2 if x[:5] in("tibio","tibia","forea","Shank") else 3 if x[:5] in("tarso","hind_","fore_","Foot") and "digit" not in x else 4 if x[:4]=="toes" or "digit" in x else 0) for x in m.segs]; J_={"hip":1,"knee":2,"ankle":3,"hock":3,"toe joint":4,"foreleg shoulder":1,"foreleg elbow":2,"foreleg knee":3}.get(nm)
                        if J_ is None or d[k]>.25 or np.sign(L[-1][0])!=sd or not (min(q)<J_<=max(q)): continue
                        if m.src=="horse" and any(x[:4] in("hume","fore","scap") for x in m.segs)!=("foreleg" in nm): continue
                        L=L if q[0]<q[1] else L[::-1]
                    else:
                        if d[k]>.13*max(1,(mass/70)**(1/3)) or k in (0,len(L)-1): continue
                        g=F.mean(0); L=L if np.linalg.norm(L[0]-g)>np.linalg.norm(L[-1]-g) else L[::-1]
                        if unit(L[0]-p)@unit(L[-1]-p)>.92: continue
                    k=int(np.argmin(np.linalg.norm(L-p,axis=1))); t=unit(L[max(0,k-1)]-L[min(len(L)-1,k+1)]); a.append(np.cross(L[k]-p,t)*m.force)
                arms.append(A(a) if a else np.zeros((1,3)))
            best=None
            for f,tx,tz in [(f,tx,tz) for f in F for tx in (0,.25,.5) for tz in (-.25,0,.25)]:      # the foot may also push outwards or along, as far as friction allows
                R=[]
                for i_,((nm,p),a) in enumerate(zip(P,arms)):
                    need=np.cross(f-p,A(-sd*tx,1,tz)*mass*9.81*share)
                    if 0<i_<len(P)-1:                                   # a hinge: its side bands take what does not bend it
                        ax=np.cross(p-P[i_-1][1],P[i_+1][1]-p); 
                        if np.linalg.norm(ax)>.15*np.linalg.norm(p-P[i_-1][1])*np.linalg.norm(P[i_+1][1]-p): ax=unit(ax); need=ax*(need@ax)
                    N=np.linalg.norm(need); cap=np.maximum(0,a@(-need/max(N,1e-9))).sum(); R.append((N,cap,cap/max(N,2.)))
                w=min(x[2] for x in R)
                if best is None or w>best[0]: best=(w,R)
            both_.append((best[0],P,best[1]))
        for (nm,p),(N,cap,x) in zip(*max(both_,key=lambda b:b[0])[1:]): out.append(dict(n=nm,p=p.round(4).tolist(),need=round(float(N)),can=round(float(cap)),x=round(float(x),1)))
    return mass,out
def export_flesh(n,want=70000):
    import json,base64,os; C,fl=build(n); mass,ch=check(n,C,fl); L=sorted(fl.out,key=lambda m:-m.layer); ar=A([np.linalg.norm(np.cross(m.V[m.F[:,1]]-m.V[m.F[:,0]],m.V[m.F[:,2]]-m.V[m.F[:,0]]),axis=1).sum() for m in L])**.6; F0=A([len(m.F) for m in L]); a,b=0,1e7
    for _ in range(40): x=(a+b)/2; q=np.minimum(F0,np.maximum(40,ar*x)); a,b=(x,b) if q.sum()<want else (a,x)
    P=[thin(m.V,m.F,int(k)) for m,k in zip(L,q)]; V=np.concatenate([p[0] for p in P]); lo,hi=V.min(0),V.max(0); s=float((hi-lo).max())/65000; o=np.cumsum([0]+[len(p[0]) for p in P]); F=np.concatenate([p[1]+k for p,k in zip(P,o)]); B=lambda a: base64.b64encode(a.tobytes()).decode()
    sr=["human","ostrich","greyhound","horse","new"]; st=["as is","resized","moved","new"]; clean=lambda t: re.sub(r"^neck |_[rl]$","",t.replace("_"," ")).strip(); key={}; ids=[key.setdefault((clean(m.name)[:1].upper()+clean(m.name)[1:],sr.index(m.src),st.index(m.state),m.note),len(key)) for m in L]
    d=dict(n=n,lo=lo.round(4).tolist(),s=s,counts=[sum(m.state==k for m in L) for k in st],kinds=[list(k) for k in key],ids=ids,off=o.tolist(),deep=int(sum(m.layer>=2 for m in L)),force=[int(round(float(m.force),-1)) for m in L],kg=round(sum(m.vol for m in L)*1060,1),mass=round(float(mass)),check=ch,v=B(np.round((V-lo)/s).astype("<u2")),f=B(F.astype("<u4" if len(V)>65535 else "<u2")),w=len(V)>65535)
    p=f"lab/skeletons/m{n:02d}.js"; open(p,"w",encoding="utf8",newline="\n").write("FLESH("+json.dumps(d,ensure_ascii=False,separators=(",",":"))+")\n"); return n,C.name,len(L),d["counts"],d["kg"],"kg",os.path.getsize(p)//1024,"KB","mass",round(mass),{k:min(c["x"] for c in ch if c["n"]==k) for k in dict.fromkeys(c["n"] for c in ch)}
if __name__=="__main__":
    from multiprocessing import Pool; N=[int(a) for a in sys.argv[1:]] or sorted(DO)
    with Pool(min(8,len(N))) as P: [print(*r) for r in P.map(export_flesh,N,1)]
