"""Shared swelling: test. Each part's own swell and lag, versus a field shared by neighbours."""
from z import *
from collections import defaultdict
R_=np.array([p.get("r",0) for p in P]); tn=np.concatenate([(V[p["v"][0]:p["v"][0]+p["v"][1],17]%1)/.99 for p in P]); x_=np.clip((tn-.05)/.7,0,1); bel=1-x_*x_*(3-2*x_)
np_=len(P); 
def over():
    C=np.zeros((np_,np_))
    for ch in (WALK[0],WALK[3],CLAW):
        v,n=pose(ch); g,a,b,*_=gaps(v); k=(g<.012)&(b>=0); np.add.at(C,(a[k],b[k]),1)
    # layers below that you can't see count too: straight in from every inner skin
    v,n=pose({}); s=scene(v); fn=np.cross(v[Fa[:,1]]-v[Fa[:,0]],v[Fa[:,2]]-v[Fa[:,0]]); st=np.arange(0,len(v),3); al=st.copy(); base=np.zeros(len(st)); ix=np.arange(len(st))
    for _ in range(6):
        p2,t2,_r=cast(s,v[al]-n[al]*(base[ix]+2e-5)[:,None],-n[al]); ok=(p2>=0)&(base[ix]+t2<.05); al=al[ok];ix=ix[ok];p2=p2[ok];base[ix]+=t2[ok]+2e-5
        hit=(pid[p2]!=vp[al])&(np.einsum("ij,ij->i",fn[p2],-n[al])<0); np.add.at(C,(vp[al[hit]],pid[p2[hit]]),.5); al=al[~hit];ix=ix[~hit]
        if not len(al): break
    return C
C=over(); C=np.where(C>=4,C,0)
# neighbours share: symmetric, by how much they touch
Q=C+C.T; share=Q/np.maximum(Q.sum(1,keepdims=True),1)
rng=np.random.default_rng(3)
def run(kind):
    v0_,_=pose({}); s0=scene(v0_); g,a,b,T,Bc,Dr=gaps(v0_,s0); ev=np.zeros(len(T),int); G=[]
    r=np.random.default_rng(3)
    for ch in WALK[1:]:
        ac=r.random(np_)**2; ln=r.normal(0,.05,np_); sw=R_*(.9*np.clip(ln,-.2,.34)+.07*ac); lag=r.normal(0,.06,(np_,3))*R_[:,None]
        for _ in range({"alone":0,"share3":3,"share8":8}.get(kind,0)): sw=.35*sw+.65*share@sw; lag=.35*lag+.65*share@lag
        if kind=="none": sw=sw*0;lag=lag*0
        if kind.startswith("vert"):
            pass
        v,n=pose(ch)
        if kind=="vert": v=v+(FIELD@sw)[:,None]*n+FIELD@lag
        elif SIGN is not None: v=v+(FIELD@sw if FIELD is not None else bel*sw[vp])[:,None]*n*SIGN[:,None]+(FIELD@lag if FIELD is not None else bel[:,None]*lag[vp])
        else: v=v+bel[:,None]*(n*sw[vp][:,None]+lag[vp])
        s=scene(v); A3=[v[Fa[T,i]] for i in range(3)]; x=A3[0]*(1-Bc.sum(1))[:,None]+A3[1]*Bc[:,:1]+A3[2]*Bc[:,1:]; fn=np.cross(A3[1]-A3[0],A3[2]-A3[0]); fn/=np.linalg.norm(fn,axis=1,keepdims=True)+1e-12
        p,t,_=cast(s,x+fn*2e-5,fn); ev+=(p>=0)&(t<.012)&(pid[np.maximum(p,0)]!=a); g2,*_r=gaps(v,s); G.append([np.mean(g2<x) for x in (.0002,.0005,.001)])
    print("%-7s pops %.1f%%  near ties within .2 .5 1 mm"%(kind,100*np.mean((ev>0)&(ev<8))),(np.mean(G,0)*100).round(2),flush=True)
# a field: every point moves with the swelling of all the flesh around it, whoever it belongs to
from scipy.spatial import cKDTree; import scipy.sparse as sp
def field(sig=.012,K=64):
    t=cKDTree(v0); dist,idx=t.query(v0,k=K,distance_upper_bound=3*sig); ok=np.isfinite(dist); idx=np.where(ok,idx,0); w=np.exp(-.5*(np.where(ok,dist,9)/sig)**2)*ok; w/=w.sum(1,keepdims=True)
    M=sp.csr_matrix(((w*bel[idx]).ravel(),(np.repeat(np.arange(len(v0)),K),vp[idx].ravel())),shape=(len(v0),np_)); M.sum_duplicates(); return M

FIELD=None;SIGN=None
vv,_=pose({}); g,a,b,T,Bc,Dr=gaps(vv); A3=[vv[Fa[T,i]] for i in range(3)]; fx=(A3[0]+A3[1]+A3[2])/3; fn=np.cross(A3[1]-A3[0],A3[2]-A3[0]); fn/=np.linalg.norm(fn,axis=1,keepdims=True)+1e-12; vv,nn=pose({})
t_=cKDTree(fx); dist,idx=t_.query(vv,k=60); w=np.exp(-.5*(np.maximum(0,dist-dist[:,:1])/.02)**2); OUTW=np.einsum("nk,nki->ni",w,fn[idx]); OUTW/=np.linalg.norm(OUTW,axis=1,keepdims=True)+1e-9; SG=(nn*OUTW).sum(1)

import os
top=[]
for i in range(np_):
    js=np.argsort(-share[i])[:10]; js=[j for j in js if share[i,j]>.02]; t=share[i,js].sum(); top.append([[int(j),round(float(share[i,j]/t),3)] for j in js]); P[i]["w"]=top[-1]
gid=np.concatenate([np.arange(p["v"][0],p["v"][0]+p["v"][1]) for p in P]); a_=np.zeros(len(V));c_=np.zeros(len(V)); np.add.at(a_,gid,SG);np.add.at(c_,gid,1); k=np.round(np.clip(a_/np.maximum(c_,1),-1,1)*120).astype("i1"); k.tofile(D+"/muscle_out.bin"); json.dump(d,open(D+"/demon.json","w"),separators=(",",":")); print("neighbours each",np.mean([len(t) for t in top]))
