"""python3 record.py [names] [folder]: works out the clips the viewer plays. name = muscles do it; name-anim = the animation on its own"""
from search import *; from film import Film
def get(n,cw=.18):
    f=f"{HERE}/walks/{n}.json"; b=json.load(open(f)) if os.path.exists(f) else dict(base=BASE[n],v=GAITS[BASE[n]]["v"],power=1.6,x=dict(P=GAITS[BASE[n]]["P"],air=GAITS[BASE[n]]["air"],lift=GAITS[BASE[n]]["lift"],ease=.12,adjust=1.,k_=1.,follow=3.,soft=.35,spine=300.,seam=20.)); return b
def rec(a):
    n0,to=a; n=n0.split("-")[0]; b=get(n); x=b["x"]
    with contextlib.redirect_stdout(io.StringIO()): B=make(n,cw=.18,seam=x["seam"],spine=x["spine"],power=b["power"])
    F=Film(B,n0); snap=lambda k: F.shot() if k%2==0 else None; ok=True
    if n0.endswith("-stand"):
        q0=B.qt.copy(); ix=lambda s: [B.jn.index(s+z) for z in "rl"]
        for k in range(700):
            t=k*B.dt; q=q0.copy(); r=min(1,t/1.2)
            if n=="ogre":
                for a_,ph in (("a_",0),("b_",np.pi/2)):
                    for z,i in enumerate(ix(a_+"shoulder_elv_")): q[i]+=r*.55*np.sin(2.1*t+ph+z*np.pi)
                    for z,i in enumerate(ix(a_+"elbow_flexion_")): q[i]+=r*.6*np.sin(2.1*t+ph+z*np.pi+1.2)
            else: q[B.jn.index("a_flex_extension")]+=r*.10*np.sin(1.8*t)
            B.qt=np.clip(q,B.lo,B.hi); B.tick(); snap(k)
    else:
        for k in range(60): B.tick()
        W=Walk(B,**(GAITS[b["base"]]|{k:x[k] for k in ("P","air","lift","ease")}|dict(v=b["v"]))); keep=B.d.qpos.copy(),B.d.qvel.copy(),B.d.act.copy(); qt=B.qt.copy(); W.prepare(); B.qt=qt; B.d.qpos[:],B.d.qvel[:],B.d.act[:]=keep; mujoco.mj_forward(B.m,B.d)
        if not n0.endswith("-anim"): B.d.qvel[:]+=np.random.default_rng(10).normal(0,.02,B.m.nv); mujoco.mj_forward(B.m,B.d)
        if n0.endswith("-anim"):
            B.d.act[:]=.0; rx=[B.jn.index("root_x"),B.jn.index("root_y")]
            for k in range(700): q=W.pose(k*B.dt/W.P,1.)[0].copy(); q[rx[1]]-=W.v*k*B.dt; B.d.qpos[:]=B.full(q)[0]; snap(k)
        else: ok=stroll(B,W,12,each=snap,**{k:x[k] for k in ("adjust","k_","follow","soft")}); p=np.array(B.path); print(n0,"ok" if ok else "FELL",round(B.t,1),(p[-1]-p[0]).round(2))
    F.save(to); return ok
def fresh(j): n,sd=j; b=get(n); return n,play((n,b["base"],b["x"],b["v"],b["power"],sd,12))
if __name__=="__main__":
    a=sys.argv[1].split(","); to=sys.argv[2] if len(sys.argv)>2 else HERE+"/../godot/creatures"
    with Pool(2) as P:
        if a==["fresh"]:
            for n in ("crawler","centaur"): R=[r for _,r in P.map(fresh,[(n,s) for s in range(10,18)],1)]; print(n,sum(r[0] for r in R),"of",len(R),"still up after 12 s, metres",[round(r[2],1) for r in R],"up for",[round(r[1],1) for r in R],flush=True)
        else: P.map(rec,[(n,to) for n in a],1)
