import sys; from run import *; import io,contextlib; from multiprocessing import Pool
W=[["a_hand_r","c_hand_l"],["b_hand_r"],["a_hand_l","c_hand_r"],["b_hand_l"]]; O1=[["a_hand_r"],["b_hand_l"],["c_hand_r"],["a_hand_l"],["b_hand_r"],["c_hand_l"]]; WAVE=[["a_hand_r"],["b_hand_r"],["c_hand_r"],["a_hand_l"],["b_hand_l"],["c_hand_l"]]; TRI=GAIT["crawler"]["groups"]; CEN=GAIT["centaur"]["groups"]; TROT=[["a_foot_r","b_foot_l"],["a_foot_l","b_foot_r"]]
def one(j):
    n,mk,g,secs=j
    with contextlib.redirect_stdout(io.StringIO()): B=make(n,**mk); G=dict(GAIT[n]); G.update(g); ok=B.walk(secs=secs,**G)
    p=np.array(B.path); s={k:v for k,v in g.items() if k!="groups"}; gn=next((k for k,v in globals().items() if v is g.get("groups")),""); return f"{n} {mk} {len(g.get('groups',[]))} groups {s} -> {'ok' if ok else 'FELL %.1f s'%B.t} went {(p[-1]-p[0]).round(2)} effort {np.mean(B.effort):.3f}"
def sweep(J):
    with Pool(2) as P:
        for r in P.imap(one,J): print(r,flush=True)
