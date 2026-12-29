"""Tunes a walk: tries settings around the best so far, keeps what stays up longest and gets furthest.  search.py creature seconds [start.json]"""
import sys,json,time; from gait import *; import io,contextlib; from multiprocessing import Pool
BASE={"crawler":"crawler6","centaur":"centaur4","brute":"brute4","ogre":"ogre"}
KN=dict(P=(.7,3.2,.18),air=(.10,.45,.03),lift=(.03,.12,.01),ease=(.03,.3,.04),adjust=(0,2.5,.25),k_=(.3,3,.3),follow=(0,8,1),soft=(.1,1.5,.2),spine=(100,1200,150),seam=(8,80,10))
def play(j):
    n,b,x,v,power,seed,secs=j
    try:
        with contextlib.redirect_stdout(io.StringIO()): B=make(n,cw=.18,seam=x["seam"],spine=x["spine"],power=power)
        for k in range(60): B.tick()
        g=GAITS[b]|{k:x[k] for k in ("P","air","lift","ease")}|dict(v=v)
        if "at" in x: g["at"]=dict(zip(sorted(g["at"]),x["at"]))
        W=Walk(B,**g); keep=B.d.qpos.copy(),B.d.qvel.copy(),B.d.act.copy(); qt=B.qt.copy(); W.prepare(); B.d.qpos[:],B.d.qvel[:],B.d.act[:]=keep; B.d.qvel[:]+=np.random.default_rng(seed).normal(0,.02,B.m.nv); B.qt=qt; mujoco.mj_forward(B.m,B.d); t0=B.t
        ok=stroll(B,W,secs,**{k:x[k] for k in ("adjust","k_","follow","soft")}); p=np.array(B.path); return ok,B.t-t0,float(-(p[-1]-p[0])[1]),float(abs((p[-1]-p[0])[0]))
    except Exception as e: return False,0.,0.,0.
def score(R,v,secs): return sum(t/secs+(.6*min(1,max(0,d)/(v*(secs-2)))-.2*min(1,s)+.5*ok) for ok,t,d,s in R)/len(R)
if __name__=="__main__":
    n=sys.argv[1]; left=float(sys.argv[2]); f=f"walks/{n}.json"; os.makedirs("walks",exist_ok=True); g=GAITS[BASE[n]]; power=float(sys.argv[3]) if len(sys.argv)>3 else 1.6; secs=8; end=time.time()+left
    best=json.load(open(f)) if os.path.exists(f) else dict(x=dict(P=g["P"],air=g["air"],lift=g["lift"],ease=.12,adjust=1.,k_=1.,follow=3.,soft=.35,spine=400.,seam=30.),s=-1,v=g["v"],power=power,base=BASE[n]); rng=np.random.default_rng(int(time.time())); sig=1.; c=0
    with Pool(2) as P:
        if best["s"]<0: best["s"]=score(P.map(play,[(n,best["base"],best["x"],best["v"],power,sd,secs) for sd in (0,1)]),best["v"],secs); print("start",round(best["s"],2),flush=True)
        while time.time()<end:
            X=[]
            for i in range(4): x=dict(best["x"]); [x.__setitem__(k,float(np.clip(x[k]+rng.normal()*s*sig,lo,hi))) for k,(lo,hi,s) in KN.items() if rng.random()<.5]; X.append(x)
            R=P.map(play,[(n,best["base"],x,best["v"],power,0,secs) for x in X],1); S=[score([r],best["v"],secs) for r in R]; i=int(np.argmax(S)); c+=4
            if S[i]>best["s"]-.15:
                Q=P.map(play,[(n,best["base"],X[i],best["v"],power,sd,secs) for sd in (1,2)],1); sc=score([R[i]]+Q,best["v"],secs); c+=2
                if sc>best["s"]:
                    best|=dict(x=X[i],s=sc); json.dump(best,open(f,"w")); print(c,"tries: score",round(sc,2),"up for",[round(r[1],1) for r in [R[i]]+Q],"metres",[round(r[2],1) for r in [R[i]]+Q],{k:round(v,2) for k,v in X[i].items()},flush=True); sig=min(1.5,sig*1.2); continue
            sig=max(.4,sig*.93)
    print(n,c,"tries, best",round(best["s"],2))
