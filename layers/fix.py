"""Keeps the layers of muscle in order.  1. flesh that lies together moves together   2. what is underneath lies at least GAP below what covers it.   python fix.py <in> <out>"""
import shutil,os; from z import *
from scipy.spatial import cKDTree
import scipy.sparse as sp
OUT=sys.argv[2]; LIM=float(os.environ.get("LIM",.002)); SIG=float(os.environ.get("SIG",.012)); GAP=float(os.environ.get("GAP",.0014)); PASS=int(os.environ.get("PASS",4))
nb=len(bod); N=len(v0); rows=np.repeat(np.arange(N),4); M=sp.csr_matrix((W[:,4:].ravel()/255.,(rows,W[:,:4].ravel())),shape=(N,nb)).toarray()
# hands and feet: small parts lie close without belonging together, so neighbours count over a shorter distance there
main=M.argmax(1); pos=v0; tree=cKDTree(pos); small=np.array([any(k in (nm[b] or "").lower() for k in ("mc","phal","thumb","pm","md","finger","toe","calcn","lunate","firstmc","prox","dist","skull","head","jaw")) for b in main]) if 1 else 0
sig=np.where(small,.004,SIG)
K=48; dist,idx=tree.query(pos,k=K,distance_upper_bound=.03); ok=np.isfinite(dist); idx=np.where(ok,idx,0)
# a bone's own neighbours only: left never pulls on right, arm never on ribs unless they already share bones
for it in range(PASS):
    ov=np.zeros((N,K))
    for a in range(0,N,4000): ov[a:a+4000]=np.minimum(M[a:a+4000,None,:],M[idx[a:a+4000]]).sum(2)
    g=np.exp(-.5*(np.where(ok,dist,9)/sig[:,None])**2)*np.clip((ov-.03)/.25,0,1)*ok; g[:,0]=np.maximum(g[:,0],1e-6); g/=g.sum(1,keepdims=True); M=np.einsum("nk,nkb->nb",g,M[idx]) if N<3000 else np.concatenate([np.einsum("nk,nkb->nb",g[a:a+3000],M[idx[a:a+3000]]) for a in range(0,N,3000)])
o4=np.argsort(-M,1)[:,:4]; w4=np.take_along_axis(M,o4,1); w4/=w4.sum(1,keepdims=True); q8=np.floor(w4*255).astype(int); q8[:,0]+=255-q8.sum(1); W2=np.c_[o4,q8].astype("u1")
S2=S.copy(); V2=V.copy()
o=0
for p in P: n=p["v"][1]; S2[p["sk"]:p["sk"]+n]=W2[o:o+n]; o+=n
# 2: at rest, sink what is covered
gid=np.concatenate([np.arange(p["v"][0],p["v"][0]+p["v"][1]) for p in P]); mirror=np.concatenate([np.full(p["v"][1],p.get("side")=="left" and vcount[p["v"][0]]>1) for p in P])
edges=np.r_[Fa[:,[0,1]],Fa[:,[1,2]],Fa[:,[2,0]]]; A_=sp.csr_matrix((np.ones(len(edges)),(edges[:,0],edges[:,1])),shape=(N,N)); A_=((A_+A_.T)>0).astype(float); deg=np.maximum(np.asarray(A_.sum(1)).ravel(),1); Sm=sp.diags(1/deg)@A_
v=v0.copy(); total=np.zeros(N)
def thick(v):   # through my own flesh to its far side
    s=scene(v); T_=np.full(N,.03); al=np.arange(N); base=np.zeros(N)
    for _ in range(8):
        p2,t2,_r=cast(s,v[al]-n0[al]*(base[al]+2e-5)[:,None],-n0[al]); ok=(p2>=0)&(base[al]+t2<.03); al=al[ok];p2=p2[ok];base[al]+=t2[ok]+2e-5; hit=pid[p2]==vp[al]; T_[al[hit]]=base[al[hit]]; al=al[~hit]
        if not len(al): break
    return T_
TH=thick(v0); most=np.minimum(LIM,.33*TH); ab=np.array([p['n'] in ('Internal abdominal oblique','Transversus abdominis','Rectus abdominis','Pyramidalis') for p in P])[vp]; deep=np.where(ab,.006,LIM); most=np.minimum(most,Sm@most); thin=np.clip((.013-TH)/.005,0,1); thin=Sm@(Sm@thin); thin=np.where(ab,1.,thin)
g_,a_,b_,T_,Bc_,Dr_=gaps(v0); c3=[v0[Fa[T_,i]] for i in range(3)]; fx=(c3[0]+c3[1]+c3[2])/3; fn=np.cross(c3[1]-c3[0],c3[2]-c3[0]); fn/=np.linalg.norm(fn,axis=1,keepdims=True)+1e-12
dd,ii=cKDTree(fx).query(v0,k=60); ww=np.exp(-.5*(np.maximum(0,dd-dd[:,:1])/.02)**2); OUTW=np.einsum("nk,nki->ni",ww,fn[ii]); OUTW/=np.linalg.norm(OUTW,axis=1,keepdims=True)+1e-9   # which way is out of the limb here
same=(vp[idx]==vp[:,None])&ok; gs=np.exp(-.5*(np.where(same,dist,9)/.007)**2); Sp=sp.csr_matrix((gs.ravel(),(np.repeat(np.arange(N),K),idx.ravel())),shape=(N,N)); Sp=sp.diags(1/np.asarray(Sp.sum(1)).ravel())@Sp
moved=np.zeros((N,3)); sg=(n0*OUTW).sum(1); under=np.array(['abdominal oblique' in p['n'] or 'Transversus abd' in p['n'] for p in P])[vp]
for _ in range(4):      # a sheet has to have some thickness: its underside goes down until it is 1.2 mm below its top
    t3=thick(v0+moved); top=np.where(under&(sg>0),1,0); q=np.where(under&(sg<0),.0012,0)
    moved-=OUTW*q[:,None]
    st=moved*np.where(mirror,-1,1)[:,None]**np.array([1,0,0]); acc=np.zeros((len(V),3)); cnt=np.zeros(len(V)); np.add.at(acc,gid,st); np.add.at(cnt,gid,1); acc/=np.maximum(cnt,1)[:,None]; moved=acc[gid]*np.where(mirror,-1,1)[:,None]**np.array([1,0,0]); break
v=v0+moved; START=moved.copy()
for it in range(10):
    s=scene(v); fn=np.cross(v[Fa[:,1]]-v[Fa[:,0]],v[Fa[:,2]]-v[Fa[:,0]]); need=np.zeros(N)
    # looking out from just under the skin: the first foreign outer face within reach that looks the same way covers this place
    back=.004; o_=v-n0*back; al=np.arange(N); base=np.zeros(N)
    for _ in range(6):
        p2,t2,_r=cast(s,o_[al]+n0[al]*(base[al]+1e-6)[:,None],n0[al]); ok2=(p2>=0)&(base[al]+t2<.03); al=al[ok2];p2=p2[ok2];base[al]+=t2[ok2]+1e-6
        out=np.einsum("ij,ij->i",fn[p2],n0[al])>0; hit=out&(pid[p2]!=vp[al])
        d_=base[al]-back; a_=al[hit]; need[a_]=np.maximum(need[a_],np.clip(GAP-d_[hit],0,.0035)) # the cover's outer skin must be at least GAP outside mine
        al=al[~hit]
        if not len(al): break
    z=need
    for _ in range(3): z=np.maximum(need,Sm@z*.9)
    z=np.minimum(z*.6,np.maximum(0,most-total)); w_=np.maximum(need,0); z2=w_
    for _ in range(3): z2=np.maximum(z2,Sp@z2)
    z2=Sp@z2; whole=np.linalg.norm(moved-START,axis=1); z2=np.minimum(z2*.6,np.maximum(0,deep-whole)); step=-(OUTW*(z2*thin)[:,None]+n0*(z*(1-thin))[:,None])
    st=step*np.where(mirror,-1,1)[:,None]**np.array([1,0,0]); acc=np.zeros((len(V),3)); cnt=np.zeros(len(V)); np.add.at(acc,gid,st); np.add.at(cnt,gid,1); acc/=np.maximum(cnt,1)[:,None]; step=acc[gid]*np.where(mirror,-1,1)[:,None]**np.array([1,0,0])
    v=v+step; moved+=step; total+=z*(1-thin); print(it,"must sink:",(need>1e-5).mean().round(3),"by",(need[need>1e-5].mean()*1e3).round(2),"mm")
mv=np.zeros((len(V),3)); mv[gid]=moved*np.where(mirror,-1,1)[:,None]**np.array([1,0,0]); V2[:,:3]+=mv
# shade the belly again: what was half buried is now on top
sel=np.where(np.array(['abdominal oblique' in p['n'] or p['n']=='Rectus abdominis' for p in P])[vp])[0]; s=scene(v); ao=np.zeros(len(sel)); r_=np.random.default_rng(1)
for k in range(48):
    q=r_.normal(size=(len(sel),3)); q/=np.linalg.norm(q,axis=1,keepdims=True); dr=n0[sel]+.98*q; dr/=np.linalg.norm(dr,axis=1,keepdims=True); p_,t_,_=cast(s,v[sel]+n0[sel]*4e-4,dr); ao+=(np.minimum(np.where(p_>=0,t_,9),.03)/.03)**.7/48
ab_=np.zeros(len(V));cb_=np.zeros(len(V)); np.add.at(ab_,gid[sel],ao); np.add.at(cb_,gid[sel],1); hit=cb_>0; ab_[hit]/=cb_[hit]; V2[hit,17]=np.floor(np.clip(ab_[hit],0,1)*255)+V[hit,17]%1
if OUT!=D: shutil.copytree(D,OUT,dirs_exist_ok=True)
V2.astype("<f4").tofile(OUT+"/muscle_verts.bin"); S2.tofile(OUT+"/muscle_skin.bin")
