import sys; from gait import *; import io,contextlib; from multiprocessing import Pool
def one(j):
    n,mk,g,kw,secs,seeds=j; r=[]
    for sd in range(seeds):
        with contextlib.redirect_stdout(io.StringIO()): B=make(n.rstrip('46'),**mk)
        for k in range(60): B.tick()
        W=Walk(B,**(GAITS[n]|g)); keep=B.d.qpos.copy(),B.d.qvel.copy(),B.d.act.copy(); qt=B.qt.copy(); W.prepare(); B.d.qpos[:],B.d.qvel[:],B.d.act[:]=keep; B.d.qvel[:]+=np.random.default_rng(sd).normal(0,.02,B.m.nv); B.qt=qt; mujoco.mj_forward(B.m,B.d); t0=B.t
        ok=stroll(B,W,secs,**kw); p=np.array(B.path); r.append((ok,B.t-t0,-(p[-1]-p[0])[1]))
    return f"{n} {mk} {g} {kw}: {sum(x[0] for x in r)}/{seeds} up after {secs}s, metres {[round(float(x[2]),1) for x in r]}, fell at {[round(x[1],1) for x in r if not x[0]]} effort {np.mean(B.effort):.3f}"
def run(J):
    with Pool(2) as P:
        for x in P.imap(one,J): print(x,flush=True)
if __name__=="__main__": run([(n,{},{},{},8,2) for n in ("crawler","centaur","brute","ogre")])
