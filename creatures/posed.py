"""One moment of a planned walk as a finished mesh for the game's own muscle and bone shaders:
python creatures/posed.py 1:9 7:0 writes godot/tmp/art/bNN.pose, which godot/bench/body_photo.tscn takes pictures of (body number : frame, 0-35)."""
import sys,os,json; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, scipy.sparse as sp
from scipy.spatial import cKDTree
HERE=os.path.dirname(os.path.abspath(__file__)); OUT=HERE+"/../godot/tmp/art"
unit=lambda x: x/np.maximum(1e-9,np.linalg.norm(x,axis=-1,keepdims=True))
def normals(V,F):
    f=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); n=np.zeros_like(V); [np.add.at(n,F[:,i],f) for i in range(3)]; return unit(n)
def finer(V,F,W):
    """every triangle in four, rounded off (Loop); W goes along"""
    e=np.sort(np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1); E,inv,cnt=np.unique(e,axis=0,return_inverse=True,return_counts=True); inv=inv.ravel(); n,m,f=len(V),len(E),len(F); opp=np.concatenate([F[:,2],F[:,0],F[:,1]]); so=np.zeros((m,V.shape[1])); np.add.at(so,inv,V[opp]); wo=np.zeros((m,W.shape[1])); np.add.at(wo,inv,W[opp]); two=(cnt==2)[:,None]
    mid=lambda X,o: np.where(two,.375*(X[E[:,0]]+X[E[:,1]])+.125*o,.5*(X[E[:,0]]+X[E[:,1]])); A=sp.coo_matrix((np.ones(2*m),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),(n,n)).tocsr(); k=np.maximum(1,np.asarray(A.sum(1)).ravel()); b=np.where(k==3,3/16,3/(8*k)); edge=np.zeros(n,bool); edge[E[cnt!=2].ravel()]=True; b[edge]=0; b=b[:,None]; old=lambda X: (1-k[:,None]*b)*X+b*(A@X)
    a,c,d=(inv[i*f:(i+1)*f]+n for i in range(3)); return np.vstack([old(V),mid(V,so)]),np.vstack([np.c_[F[:,0],a,d],np.c_[a,F[:,1],c],np.c_[d,c,F[:,2]],np.c_[a,c,d]]),np.vstack([old(W),mid(W,wo)])
def fibres(L,V):
    """for points V of a muscle drawn round the line L: the way its fibres run, how far along they are, and where across"""
    L=np.array(L,float); L=L[np.r_[True,np.linalg.norm(np.diff(L,axis=0),axis=1)>1e-4]]; u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(L,axis=0),axis=1))]; g=np.linspace(0,u[-1],60); P=np.stack([np.interp(g,u,L[:,i]) for i in range(3)],1)
    for _ in range(12): P[1:-1]=.5*P[1:-1]+.25*(P[:-2]+P[2:])
    T=unit(np.gradient(P,axis=0)); X=np.zeros_like(T); X[0]=unit(np.cross(T[0],[.3,.1,1.]))
    for i in range(1,60): X[i]=unit(X[i-1]-T[i]*(X[i-1]@T[i]))
    Y=np.cross(T,X); d,j=cKDTree(P).query(V,k=4); w=1/(d+1e-3)**2; w/=w.sum(1)[:,None]; t,x,y,p=(np.einsum("nk,nki->ni",w,Q[j]) for Q in (T,X,Y,P)); s=(w*g[j]).sum(1); r=V-p; return unit(t),s,(r*x).sum(1),(r*y).sum(1),s/max(u[-1],1e-6),np.linalg.norm(r-t*(r*t).sum(1)[:,None],axis=1),unit(x),unit(y)
def go(j):
    import stride as S; n,fr=j; s=S.Slither() if n==4 else S.plan(n)
    if s.g.get("laps",1)>1: s.R,s.t=S.laps(s)
    R,t=s.R[fr],s.t[fr]; N=len(s.seg); pa=S.paths(s); tr={}; put=lambda V,W: np.einsum("nk,nk...->n...",W,np.einsum("kij,nj->nki",R,V)+t[None]); o={k:[] for k in ("V","N","T","C","U","A","B","D","F")}; at=0; rg=np.random.default_rng(n)
    for q,m in enumerate(s.fl.out):
        V,F=np.asarray(m.V,float),np.asarray(m.F,int); p=list(dict.fromkeys(pa[q])); w=np.stack([(tr.get(k) or tr.setdefault(k,cKDTree(s.pts(k)))).query(V)[0] for k in p],1); w=1/(w+.006)**3; w/=w.sum(1)[:,None]; E=np.unique(np.sort(np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1),axis=0); M=sp.coo_matrix((np.ones(len(E)*2),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),(len(V),)*2).tocsr(); g=np.maximum(1,np.asarray(M.sum(1)))
        for _ in range(6): w=.5*w+.5*np.asarray(M@w)/g
        W=np.zeros((len(V),N)); W[:,p]=w; V,F,W=finer(V,F,W); nr=normals(V,F); T,a_,x,y,u,r,ex,ey=fibres(m.line,V); T=unit(T-nr*(T*nr).sum(1)[:,None]); ac=np.cross(nr,T); P=put(V,W); e=1e-3; Tp=unit(put(V+e*T,W)-P); Np=normals(P,F)
        b=np.clip((u*24).astype(int),0,23); big=np.array([np.quantile(r[b==i],.8) if (b==i).sum()>3 else np.nan for i in range(24)]); big=np.where(np.isnan(big),np.nanmedian(big),big); thin=np.clip(1-big/max(1e-6,np.nanmax(big)),0,1); thin=np.interp(u*24-.5,np.arange(24),np.convolve(np.pad(thin,2,"edge"),np.ones(5)/5,"valid")); end=1-np.clip(np.minimum(u,1-u)/.16,0,1); ten=np.clip(end*1.15*(.35+.9*thin),0,1)
        k=len(V); o["V"].append(P); o["N"].append(Np); o["T"].append(np.c_[Tp,np.ones(k)]); o["C"].append(np.c_[ten,np.ones(k),np.zeros(k),np.ones(k)]); o["A"].append(np.c_[T,(ac*ex).sum(1)]); o["B"].append(np.c_[V,(ac*ey).sum(1)]); o["D"].append(np.c_[x,y,a_,np.full(k,127+.05+.9*rg.random())]); o["F"].append(F+at); at+=k
    fl={k:np.vstack(v) for k,v in o.items() if v}; V=[];F=[];Nn=[];Rs=[];at=0
    for b,k in zip(s.C.bones,s.of):
        v=np.asarray(b.V,float); f=np.asarray(b.F,int)
        if len(v)<9000: v,f,_=finer(v,f,np.zeros((len(v),1)))
        V.append(v@R[k].T+t[k]); Nn.append(normals(V[-1],f)); Rs.append((v,normals(v,f))); F.append(f+at); at+=len(v)
    bo=dict(V=np.vstack(V),N=np.vstack(Nn),F=np.vstack(F)); r0=np.vstack([x[0] for x in Rs]); n0=np.vstack([x[1] for x in Rs]); A=unit(np.cross(n0,[.31,.2,.93])); Ap=unit(np.cross(bo["N"],[.31,.2,.93])); one=np.ones((at,1))
    X=np.vstack([fl["V"],bo["V"]]); Q=np.vstack([fl["N"],bo["N"]]); tree=cKDTree(X)
    def opened(P,N_):
        v=np.zeros(len(P))
        for h,c in ((.006,.4),(.016,.35),(.04,.25)): d,i=tree.query(P+N_*h); under=((P+N_*h-X[i])*Q[i]).sum(1)<-.1*h; v+=c*np.where(under,0,np.clip(d/h*1.15-.15,0,1))
        return v
    fl["C"][:,1]=opened(fl["V"],fl["N"])**1.3; bo.update(T=np.c_[Ap,one],C=np.c_[opened(bo["V"],bo["N"]),one*.25,one*0,one],A=np.c_[r0,one*0],B=np.c_[A,one],D=np.c_[n0,one*0])
    low=min(fl["V"][:,1].min(),bo["V"][:,1].min()); eyes=[]
    for b,k in zip(s.C.bones,s.of):
        if b.name=="Occipital bone" and b.M is not None: e=np.vstack([np.zeros(3),np.eye(3)*.01]); q=b.put(e)@R[k].T+t[k]; eyes.append([*(((q[1:]-q[0])/.01).T).ravel().tolist(),*q[0].tolist()])
    lo,hi=X.min(0),X.max(0); os.makedirs(OUT,exist_ok=True); h=dict(n=n,name=s.C.name,lo=lo.tolist(),hi=hi.tolist(),eyes=eyes,parts=[[k,len(d["V"]),len(d["F"])] for k,d in (("flesh",fl),("bones",bo))],pipe=[[float(L.home[0]),float(L.home[1])+.06] for L in s.walk] if n==16 else [])
    with open(f"{OUT}/b{n:02d}.pose","wb") as f:
        q=json.dumps(h).encode(); f.write(np.uint32(len(q)).tobytes()+q)
        for d in (fl,bo): [f.write(d[k].astype("<f4").tobytes()) for k in ("V","N","T","C","A","B","D")]; f.write(d["F"][:,::-1].astype("<i4").tobytes())          # the game winds its triangles the other way
    return n,s.C.name,[len(fl["V"]),len(bo["V"])],"eyes",len(eyes),"low %.3f"%low,lo.round(2),hi.round(2)
if __name__=="__main__":
    from multiprocessing import Pool; N=[tuple(map(int,(a+":9").split(":")[:2])) for a in sys.argv[1:]]
    with Pool(min(5,len(N))) as P_: [print(*r,flush=True) for r in P_.imap_unordered(go,N,1)]
