"""The crab's movements, done by its own muscles in the physics: nothing here is an animation played back.
A crab walks sideways on alternating sets of four legs. The legs were turned outwards for that (shell.py): sideways is where a human hip and knee swing far and pull hard."""
import sys,os,json,time
HERE_=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE_+"/../lab"); _out=sys.stdout
import brain; sys.stdout=_out
from gait import *
brain.Body.draws=staticmethod(lambda: False)
FOUR=("R1","R3","L2","L4"); SPEC=HERE_+"/../lab/bodies/crab.json"
def ready(pose="Stand",seed=None,settle=.6,level=14):
    """the crab standing in the physics: (Lab body, beast)"""
    spec=json.load(open(SPEC,encoding="utf8")); L=brain.Body(spec); B=L.B; q=L.q(brain.crab_poses(L)[pose]); B.plant=[e for e in B.ends if "foot" in e]; B.begin(q,{"shell":level})
    for k in range(int(settle/B.dt)): B.tick()
    if seed is not None: B.d.qvel[:]+=np.random.default_rng(seed).normal(0,.02,B.m.nv)
    return L,B
def state(B): return f"{B.t:.2f}s weight off cm {(B.comerr*100).round(1)} effort {B.effort[-1]:.2f} flat out {(B.a>.98).sum()} short {np.abs(B.resid).max():.0f} {B.jn[np.abs(B.resid).argmax()]}"
ARM=("shoulder_elv","elv_angle","shoulder_rot","elbow_flexion","pro_sup")
WALK=dict(P=1.4,air=.40,v=.6,lift=.08,ease=.10,adjust=.5,k_=1.,follow=3.,soft=.35,level=40,arms=(0,20,0,0))      # arms: degrees added to the first four arm angles while it walks, so that the knees swing clear of the elbows
def walk(secs,way=1,seed=None,each=None,talk=0,also=None,**k):
    """sideways, to its left (way 1) or right (-1)"""
    k=WALK|k; L,B=ready(level=k["level"]); at={e:0. if e[:2] in FOUR else .5 for e in B.plant}; keep=B.d.qpos.copy(),B.d.qvel.copy(),B.d.act.copy(); qt=B.qt.copy()
    B.rest=qt.copy()
    for w in "RL":
        for a,x in zip(ARM,k["arms"]): i=B.jn.index(f"{w}A_{a}_{w.lower()}"); B.rest[i]=np.clip(B.rest[i]+np.radians(x),B.lo[i]+.03,B.hi[i]-.03)
    B.qt=B.rest.copy(); W=Walk(B,at=at,dir=(way,0.),**{n:k[n] for n in ("P","air","v","lift","ease")}); W.prepare(); B.qt=qt; B.d.qpos[:],B.d.qvel[:],B.d.act[:]=keep; mujoco.mj_forward(B.m,B.d); B.effort=[]
    if seed is not None: B.d.qvel[:]+=np.random.default_rng(seed).normal(0,.02,B.m.nv)
    B.tilt=[]; B.flat=[]; B.slip=[]
    def look(n):
        B.tilt.append(np.degrees(np.arccos(np.clip(B.d.xmat[B.bid("shell")][8],-1,1)))); B.flat.append((B.a>.98).sum()); J=np.zeros((3,B.m.nv)); v=[]
        for e in B.plant:
            if B.down[e]: mujoco.mj_jacBody(B.m,B.d,J,None,B.eb[e]); v.append(np.linalg.norm((J@B.d.qvel)[:2]))
        B.slip.append(np.mean(v)); 
        if each: each(n)
    ok=stroll(B,W,secs,each=look,talk=talk,also=also and also(B),**{n:k[n] for n in ("adjust","k_","follow","soft")}); return ok,B,W
# An attack: draw back, strike, hold, come back. The arm's five angles in degrees (raise, direction, turn, elbow, turn of the hand) drawn back and at the end of the strike; the seconds each part takes;
# how far the body leans in, drawn back and striking (forwards, up in metres, nose up in degrees). Found by trying (tune): the fastest hand that the muscles can make without the body tipping
ATTACK=dict(slam=dict(sides="RL",back=[144,65,-24,52,19],hit=[20,72,90,45,-10],secs=[.58,.31,.27,.86],lean=[-.073,.045,8.2,.184,-.063,-1.9]),
    claw=dict(sides="R",back=[144,75,-27,51,19],hit=[0,75,116,36,-23],secs=[.7,.31,.3,.96],lean=[-.104,.071,12.6,.16,-.02,-11.2]))
def between_(p,a,b): u=np.clip((p-a)@(b-a)/max(1e-9,(b-a)@(b-a)),0,1); return np.linalg.norm(p-a-u*(b-a))
def room(B,sides):
    """metres from the striking arms' elbows and hands to the nearest leg (its middle line) or head"""
    x=lambda n: B.d.xpos[B.bid(n)]; o=9.
    for w in sides:
        z=w.lower(); arm=[x(f"{w}A_ulna_{z}"),x(f"{w}A_lunate_{z}"),x(f"{w}A_thirdmc_{z}")]; arm.append(2*arm[2]-arm[1])
        for L in "12":
            t=f"{w}{L}_"; s=next(c for c in "lr" if B.bid(f"{t}tibia_{c}")>=0); leg=[x(f"{t}{b}_{s}") for b in ("femur","tibia","talus","toes")]
            for p in arm: o=min(o,*(between_(p,a,b) for a,b in zip(leg,leg[1:])))
    return o
def swing(B,A,rest=None):
    """the strike as curves over its own time: when each part ends, the joints, the lean of the body"""
    from scipy.interpolate import PchipInterpolator as Via
    q0=(B.qt if rest is None else rest).copy()
    def arms(v):
        q=q0.copy()
        for w in A["sides"]:
            for a,x in zip(ARM,v): k=B.jn.index(f"{w}A_{a}_{w.lower()}"); q[k]=np.clip(np.radians(x),B.lo[k]+.03,B.hi[k]-.03)
        return q
    a,b,c,e=A["secs"]; l=A["lean"]; T=np.array([0,a,a+.08,a+.08+b,a+.08+b+c,a+.08+b+c+e]); back,hit=arms(A["back"]),arms(A["hit"])
    return T,Via(T,np.array([q0,back,back,hit,hit,q0])),Via(T,np.array([[0,0,0],l[:3],l[:3],l[3:],l[3:],[0,0,0]],float))
def attack(kind,seed=None,each=None,after=.8,lead=.3,level=40,A=None):
    """one strike from standing. Returns (still standing, beast, what the hands did)"""
    A=A or ATTACK[kind]; L,B=ready(seed=seed,level=level); shell=B.bid("shell"); hand=[B.bid(f"{w}A_lunate_{w.lower()}") for w in A["sides"]]; q0=B.qt.copy(); R0=B.trunks[shell][0].copy(); z0=B.com0[2]
    T,f,g=swing(B,A); a,b,c,e=A["secs"]
    base=B.d.subtree_com[0][:2].copy(); B.path=[]; B.tilt=[]; B.flat=[]; J=np.zeros((3,B.m.nv)); did=dict(room=[],cocked=None,speed=[],place=[],short=[],strike=(lead+a+.08,lead+a+.08+b+c)); arm=np.array([n[:3] in ("RA_","LA_") for n in B.jn])
    for k in range(int((lead+T[-1]+after)/B.dt)):
        t=np.clip(k*B.dt-lead,0,T[-1]); on=0<t<T[-1]; B.qt=f(t); B.qv=f(t,1)*on; B.qa=f(t,2)*on*.5; d=g(t)
        B.goal=base+[0,-d[0]]; B.vgoal=np.array([0,-g(t,1)[0]*on]); B.tz=d[1]; B.trunks[shell]=(Rx(-d[2])@R0,B.trunks[shell][1])
        B.tick(); R=B.d.xmat[shell].reshape(3,3); B.path.append(B.d.subtree_com[0].copy()); B.tilt.append(np.degrees(np.arccos(np.clip(R[2,2],-1,1)))); B.flat.append((B.a>.98).sum()); v=[]
        for i in hand: mujoco.mj_jacBody(B.m,B.d,J,None,i); v.append(J@B.d.qvel)
        did["speed"].append(v); did["place"].append([B.d.xpos[i].copy() for i in hand]); did["short"].append(np.abs(B.resid*arm).max())
        if k%4==0: did["room"].append(room(B,A["sides"]))
        if did["cocked"] is None and k*B.dt>=lead+a+.04: did["cocked"]=B.d.xpos[hand[0]].copy()
        if each: each(k)
        if B.d.subtree_com[0][2]<.65*z0 or not np.isfinite(B.d.qpos).all(): return False,B,did
    B.qv=B.qa=0.; return True,B,did
# Striking while it walks: the same strikes laid over the walk, one every second round of steps, begun `when` (0-1) in the round, going left and going right; `lean`: how much of the lean that it has standing
ON=dict(slam=dict(when=(0.,.5),lean=.2),claw=dict(when=(.7,.2),lean=.2)); FIRST=4.2; EVERY=2
def fight(kind,secs,way=1,seed=None,each=None,when=None,lean=None,A=None,**k):
    """walks sideways and strikes as it goes. Returns (still standing, beast, walk, what each strike did)"""
    A=A or ATTACK[kind]; when=ON[kind]["when"][way<0] if when is None else when; lean=ON[kind]["lean"] if lean is None else lean; P=(WALK|k)["P"]; first=FIRST+when*P; did=[]; keep={}
    def also(B):
        T,f,g=swing(B,A,B.rest); q0=B.rest; shell=B.bid("shell"); R0=B.trunks[shell][0].copy(); hand=[B.bid(f"{w}A_lunate_{w.lower()}") for w in A["sides"]]; J=np.zeros((3,B.m.nv)); keep.update(B=B)
        def lay(t):
            n=int((t-first)//(EVERY*P)); u=t-first-n*EVERY*P if n>=0 else -1.
            on=0<=u<T[-1]; u=np.clip(u,0,T[-1]); d=g(u)*lean; v=g(u,1)*lean*on; B.qt=B.qt+f(u)-q0; B.qv=B.qv+f(u,1)*on; B.qa=B.qa+f(u,2)*on*.5; C,V,Z,w,k_=B.ref; o=np.array([0,-d[0]]); B.ref=(C+o,V+[0,-v[0]],Z+o,w,k_); B.tz=d[1]; B.trunks[shell]=(Rx(-d[2])@R0,B.trunks[shell][1])
            if on:
                while len(did)<=n: did.append(dict(speed=0.,reach=0.,room=9.))
                r=did[n]; mujoco.mj_jacSubtreeCom(B.m,B.d,J,0); vc=J@B.d.qvel; com=B.d.subtree_com[0]
                for i in hand:
                    mujoco.mj_jacBody(B.m,B.d,J,None,i)
                    if u>T[2]: r["speed"]=max(r["speed"],float(np.linalg.norm(J@B.d.qvel-vc))); r["reach"]=max(r["reach"],float(com[1]-B.d.xpos[i][1]))
                r["room"]=min(r["room"],room(B,A["sides"])) if int(t/B.dt)%4==0 else r["room"]
        return lay
    ok,B,W=walk(secs,way,seed,each,also=also,**k); return ok,B,W,did
def hits(kind,A=None,seed=None):
    ok,B,d=attack(kind,seed=seed,A=A); v=np.linalg.norm(np.array(d["speed"]),axis=2)[:,0]; x=np.array(d["place"])[:,0]; t=np.arange(len(v))*B.dt; on=(t>=d["strike"][0])&(t<=d["strike"][1]+.1); front=on&(x[:,1]<-.90)&(np.abs(x[:,0])<.45); i=int(np.argmax(v*front)) if front.any() else 0
    r=dict(ok=ok,speed=round(float(v[i]*front[i]),2),at=[round(float(-x[i,0])*0+float(x[i,0]),2),round(float(-x[i,1]),2),round(float(x[i,2]),2)],reach=round(float(-x[on,1].min()),2) if on.any() else 0,middle=round(float(np.abs(x[on,0]).min()),2) if on.any() else 9,tilt=round(float(max(B.tilt)),1),short=round(float(np.mean(d["short"]))),flat=int(max(B.flat)))
    c=d["cocked"] if d["cocked"] is not None else np.zeros(3); r["room"]=round(float(min(d["room"])),2); r["cocked"]=[round(float(v),2) for v in (abs(c[0]),-c[1],c[2])]; two=len((A or ATTACK[kind])["sides"])==2
    show=(max(0,.42-abs(c[0]))+max(0,.60+c[1])+max(0,.50-c[2]) if two else max(0,.75-c[2]))      # drawn back where one sees it coming: both hands up in front, one hand up
    want=.16 if len(A["sides"] if A else ATTACK[kind]["sides"])==2 else 0; r["score"]=round(float(r["speed"]+3*min(r["reach"],1.25)-3*abs(r["middle"]-want)-.12*max(0,r["tilt"]-5)-.004*r["short"]-5*(not ok)-8*show-25*max(0,.13-r["room"])),2); return r
def one(j):
    import io,contextlib
    with contextlib.redirect_stdout(io.StringIO()): return hits(*j)
def tune(kind,secs,seed=0,n=6):
    """random tries around the best so far"""
    from multiprocessing import Pool
    rng=np.random.default_rng(seed); best=ATTACK[kind]; end=time.time()+secs; s=1.
    with Pool(n) as P:
        r=P.map(one,[(kind,best)])[0]; print(kind,"start",r,flush=True)
        while time.time()<end:
            X=[]
            for _ in range(n):
                w=lambda v,sd: [round(float(x+rng.normal()*sd*s*(rng.random()<.6)),3) for x in v]; A=best|dict(back=w(best["back"],18),hit=w(best["hit"],15),secs=[max(.15,x) for x in w(best["secs"],.08)],lean=[*w(best["lean"][:2],.02),*w(best["lean"][2:3],2),*w(best["lean"][3:5],.02),*w(best["lean"][5:],2)]); X.append(A)
            Q=P.map(one,[(kind,A) for A in X],1); i=int(np.argmax([q["score"] for q in Q]))
            if Q[i]["score"]>r["score"]: r,best=Q[i],X[i]; s=min(1.3,s*1.1)
            else: s=max(.3,s*.9)
    print(kind,"best",r,"\n",json.dumps(best),flush=True)
def record(name,out):
    """one movement for the Lab to play: every moment's joints, muscles and pushes on the floor, 100 a second"""
    H=[]; get=globals()["ready"]; keep=[]
    def mine(*a,**b): L,B=get(*a,**b); keep.append(B); return L,B
    globals()["ready"]=mine; f=np.zeros(6)
    def each(n):
        B=keep[-1]; m,d=B.m,B.d; F=np.zeros((len(B.plant),4))
        for c in range(d.ncon):
            g=d.contact[c]; b=int(m.geom_bodyid[max(g.geom1,g.geom2)]); mujoco.mj_contactForce(m,d,c,f); n_=B.nm(1,b)[:2]
            for i,e in enumerate(B.plant):
                if e[:2]==n_: F[i,:3]+=f[0]*np.array(g.pos); F[i,3]+=f[0]
        F[:,:3]/=np.maximum(F[:,3:],1e-9); H.append((d.qpos.copy(),d.qvel.copy(),d.act.copy(),F))
    if "walking" in name: kind=name.split()[0]; P=WALK["P"]; way=1 if name.endswith("left") else -1; loop=round(EVERY*P*100); a=round((FIRST+ON[kind]["when"][way<0]*P-.2)*100)+loop; ok=fight(kind,(a+loop)/100+.05,way,each=each)[0]; loop=loop*ok; a=a*ok
    elif name.startswith("walk"): ok=walk(7.6,way=1 if name=="walk left" else -1,each=each)[0]; a=int(6/.01); loop=140 if ok else 0
    else: ok=attack(name,each=each,after=.5)[0]; a=0; loop=0
    H=H[a:a+loop+1] if loop else H; np.savez_compressed(out,ok=ok,loop=loop,q=np.array([h[0] for h in H],"f4"),v=np.array([h[1] for h in H],"f4"),a=np.array([h[2] for h in H],"f4"),f=np.array([h[3] for h in H],"f4"))
def tell(j):
    """one try in short"""
    import io,contextlib
    secs,way,seed,k=j
    did=None
    if "strike" in k:
        z=dict(k); kind=z.pop("strike")
        with contextlib.redirect_stdout(io.StringIO()): ok,B,W,did=fight(kind,secs,way,seed,**z)
    elif "kind" in k: return dict(set=k,seed=seed)|one((k["kind"],None,seed))
    else:
        with contextlib.redirect_stdout(io.StringIO()): ok,B,W=walk(secs,way,seed,**k)
    p=np.array(B.path)-B.path[0]; n=min(len(p)-1,300); return dict(set=k,seed=seed,way=way,ok=bool(ok),up=round(len(p)*B.dt,1),went=p[-1][:2].round(2).tolist(),speed=round(float((p[-1][0]-p[-n][0])/(n*B.dt)),2),tilt=round(float(max(B.tilt)),1),effort=round(float(np.mean(B.effort)),2),flat=round(float(np.mean(B.flat)),1),slip=round(float(np.mean(B.slip)),3),bob=round(float(100*np.ptp(p[-n:,2])),1))|(dict(strikes=len(did),hand=[round(x["speed"],1) for x in did],reach=[round(x["reach"],2) for x in did],room=round(min([x["room"] for x in did]+[9]),2)) if did is not None else {})
if __name__=="__main__":
    from multiprocessing import Pool
    if sys.argv[1]=="record": SPEC=sys.argv[4]; record(sys.argv[2],sys.argv[3]); sys.exit()
    if sys.argv[1]=="tune": tune(sys.argv[2],float(sys.argv[3]),int(sys.argv[4]) if len(sys.argv)>4 else 0,int(sys.argv[5]) if len(sys.argv)>5 else 6); sys.exit()
    T=[eval("dict(%s)"%a) for a in sys.argv[2:]] or [{}]
    with Pool(min(12,len(T))) as P:
        for r in P.imap(tell,[(float(sys.argv[1]),k.pop("way",1),k.pop("seed",None),k) for k in T]): print(r,flush=True)
