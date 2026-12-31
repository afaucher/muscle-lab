"""The physics walks on the review sheet: python creatures/taped.py 1 3 18 writes lab/skeletons/pNN.js, a stretch of a real run (drive.py) that loops.
The sheet has the shapes and the planned walk already (b, m and w files); this adds only how every piece moved."""
import sys,os,json,base64; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.spatial.transform import Rotation as Ro
from drive import Body,W,HERE
FPS=30
def tape(j):
    n,secs,seed,laps=j; B=Body(n); bid=[B.bid[i] for i in range(len(B.bid))]; B.begin(seed=seed); m,d,D=B.m,B.d,B.D; of=np.array(D["of_"]); piv=np.array(D["piv"]); L=[]; mx=[]
    def each(i):
        X=d.xmat[bid].reshape(-1,3,3); x=d.xpos[bid]; L.append((B.ph,B.t,W.T@X@W,(x-np.einsum("bij,bj->bi",X,piv))@W)); mx.append(d.act.copy())
    ok=B.go(secs,each)
    if not ok: return n,"fell",round(B.t,1)
    ph,t=np.array([l[0] for l in L]),np.array([l[1] for l in L]); R=np.array([l[2] for l in L]); T=np.array([l[3] for l in L])
    a=int(np.searchsorted(t,4.)); e=int(np.searchsorted(ph,ph[a]+laps)); fade=int(np.searchsorted(ph,ph[a]+laps)-np.searchsorted(ph,ph[a]+laps-.5)); P=t[e]-t[a]; c=T.mean(1); go=(c[e]-c[a])/P; go[1]=0          # after the start has settled; the walk's own drift is taken out, so that it stays on the spot
    def at(ts):
        i=np.clip(np.searchsorted(t,ts)-1,0,len(t)-2); u=((ts-t[i])/(t[i+1]-t[i]))[:,None,None]; Q=(1-u)*R[i].reshape(len(i),-1,9)+u*R[i+1].reshape(len(i),-1,9); return Q,(1-u)*T[i]+u*T[i+1]-((ts-t[a])[:,None]*go)[:,None]
    K=int(round(P*FPS)); ts=t[a]+np.arange(K)*P/K; Q,X=at(ts); Q0,X0=at(ts-P*(ts>t[e]-(t[e]-t[max(a,e-fade)])))          # the last half step melts into the one before the start, so that the end meets the beginning
    w=np.clip((ts-(t[e]-(t[e]-t[e-fade])))/(t[e]-t[e-fade]),0,1); w=(w*w*(3-2*w))[:,None,None]; Q=(1-w)*Q+w*Q0; X=(1-w)*X+w*X0; Q=Ro.from_matrix(Q.reshape(-1,3,3)).as_matrix().reshape(K,-1,3,3)
    mid=X.mean(0)[0]; X=X-np.array([mid[0],0,mid[2]])+np.array([D["com"][0][0],0,D["com"][0][2]])*0; s_=np.array(of); Q,X=Q[:,s_],X[:,s_]
    V=D["skin"]["bv"][::9]; own=np.zeros(len(D["skin"]["bv"]),int)
    for i,(p,q) in enumerate(zip(D["skin"]["boff"],D["skin"]["boff"][1:])): own[p:q]=D["of"][i]
    own=own[::9]; Z=np.einsum("kvij,vj->kvi",Q[:,own],V)+X[:,own]; mz=(Z.min((0,1))+Z.max((0,1)))/2; X[...,0]-=mz[0]; X[...,2]-=mz[2]; Z-=np.array([mz[0],0,mz[2]]); act=np.array(mx)[a:e]; b=lambda x: base64.b64encode(x.tobytes()).decode()
    o=dict(n=n,K=K,P=round(float(P),3),v=round(float(abs(go[2])),3),N=len(of),secs=secs,lo=Z.min((0,1)).round(3).tolist(),hi=Z.max((0,1)).round(3).tolist(),flat=int(round((act>.97).sum(1).mean())),many=len(D["muscles"]),R=b(np.round(Q*32000).astype("<i2")),t=b(X.astype("<f4")))
    p=f"{HERE}/../lab/skeletons/p{n:02d}.js"; open(p,"w",encoding="utf8",newline="\n").write("REAL("+json.dumps(o,separators=(",",":"))+")\n"); jump=np.abs(X[0]-X[-1]).max()*1000; usual=np.abs(np.diff(X,axis=0)).max()*1000
    return n,D["name"],os.path.getsize(p)//1024,"KB",K,"frames",o["P"],"s",o["v"],"m/s; lowest point %.3f m; step from the last frame to the first %.0f mm, most between others %.0f mm"%(Z[...,1].min(),jump,usual)
if __name__=="__main__":
    from multiprocessing import Pool
    with Pool(3) as P_: [print(*r,flush=True) for r in P_.imap(tape,[(int(a),14.,300,5) for a in sys.argv[1:]])]
