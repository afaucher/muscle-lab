#!/usr/bin/env python3
"""Bakes muscle fibre coordinates and crevice shading for the atlas meshes.

  python3 bake_fibres.py ../atlas fibres.bin

Output: 8 bytes per muscle vertex, in the vertex order of v.bin (muscles come first in v.bin):
  int16 a, b   which fibre this vertex is on: a flattened cross-section position, /16000 = metres
  int16 s      distance along the fibre, /16000 = metres
  uint8 angle  fibre direction, as an angle around the vertex normal (see frame()), /256 = turns
  uint8 ao     crevice shading, 255 = open. Occluders are parts in the same layer or deeper, so it
               stays right when the outer layers are peeled away.

Because (a,b) is constant along a fibre, any noise in (a,b,s) is stretched exactly along the fibres, follows
curves and fans, and has no seam around the muscle.

Method, per connected piece: smooth 0..1 field u from origin to insertion (Laplace, area weighted) -> unit fibre
direction -> s by least squares -> (a,b) by a second least squares: constant along fibres, and changing across them at the
rate that position does, relaxed until the pattern follows the fibres to within about 8 degrees (median), so bundles keep a real width even where fibres start all along a bone.
"""
import sys,os,re,json,numpy as np,scipy.sparse as sp,scipy.sparse.linalg as sl,scipy.sparse.csgraph as cg
from scipy.spatial import cKDTree
SRC,OUT=(sys.argv+['../atlas','fibres.bin'])[1:3] if len(sys.argv)>2 else ('../atlas','fibres.bin')
d=json.load(open(f'{SRC}/atlas.json'))
Vi=np.fromfile(f'{SRC}/v.bin','<i2').reshape(-1,3);V=Vi/16000.
Ni=np.fromfile(f'{SRC}/n.bin','i1').reshape(-1,4);F=np.fromfile(f'{SRC}/f.bin','<u4').reshape(-1,3).astype(int)
MU=d['muscles'];NV=max(m['g'][0]+m['g'][1] for m in MU)
RING=re.compile('orbicularis|sphincter',re.I)
MIS=[]
ACROSS=(.25,.15,.09,.055,.033,.02);PENNATE=.9;FEATHER={'Vastus lateralis':'Rectus femoris','Vastus medialis':'Rectus femoris'}
nrm=lambda x:x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-12)

def frame(ni):
    """Tangent frame from the int8 normal: must match frame() in muscle-shader.js exactly."""
    ax=np.argmin(np.abs(ni.astype(int)),1);r=np.zeros((len(ni),3));r[np.arange(len(ni)),ax]=1
    n=nrm(ni.astype(float));x=nrm(np.cross(n,r));return x,np.cross(n,x)

def solve(A,b):
    return sl.spsolve(A.tocsc(),b)

def piece(p,t,n,ten,pat,ring,side):
    nv=len(p);p0,p1,p2=p[t[:,0]],p[t[:,1]],p[t[:,2]];c=np.cross(p1-p0,p2-p0);A2=np.maximum(np.linalg.norm(c,axis=1),1e-10);fn=c/A2[:,None];W=A2/2
    m=len(t);g=[np.cross(fn,e)/A2[:,None] for e in(p2-p1,p0-p2,p1-p0)]
    G=[sp.coo_matrix((np.concatenate([g[k][:,x] for k in range(3)]),(np.tile(np.arange(m),3),np.concatenate([t[:,k] for k in range(3)]))),shape=(m,nv)).tocsr() for x in range(3)]
    grad=lambda f:np.stack([Gx@f for Gx in G],1);D=sp.diags(W);L=sum(Gx.T@D@Gx for Gx in G);reg=sp.eye(nv)*W.sum()*1e-9
    e=np.unique(np.sort(np.vstack([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),axis=1),axis=0);el=np.linalg.norm(p[e[:,0]]-p[e[:,1]],axis=1)
    E=sp.coo_matrix((el,(e[:,0],e[:,1])),shape=(nv,nv)).tocsr();geo=lambda src:cg.dijkstra(E,False,src,min_only=True)
    v2f=sp.coo_matrix((np.tile(W,3),(t.T.ravel(),np.tile(np.arange(m),3))),shape=(nv,m)).tocsr()
    if ring:
        q,_,vt=np.linalg.svd(p-p.mean(0),full_matrices=False);x=(p-p.mean(0))@vt.T;th=np.arctan2(x[:,1],x[:,0]);R=np.hypot(x[:,0],x[:,1])
        return np.stack([R,x[:,2]],1),np.abs(th)*R.mean(),-np.sin(th)[:,None]*vt[0]+np.cos(th)[:,None]*vt[1]
    # ends of the muscle
    a=geo([int(np.argmin(p@np.linalg.svd(p-p.mean(0),full_matrices=False)[2][0]))]);i0=int(np.argmax(a));da=geo([i0]);span=da.max();i1=int(np.argmax(da))
    ends={}
    for z in 'oe':
        if not len(pat[z]):continue
        dist=cKDTree(pat[z]).query(p)[0];lo=dist.min()
        if lo>max(.02,.12*span):continue
        w=np.where(dist<=max(lo+.0015,np.quantile(dist,.02),.0035))[0]
        if len(w)>.45*nv:w=np.argsort(dist)[:int(.3*nv)]
        ends[z]=w
    if len(ends)==2 and len(np.intersect1d(*ends.values())):
        both=np.intersect1d(ends['o'],ends['e']);ends={k:np.setdiff1d(x,both) for k,x in ends.items()}
        if min(map(len,ends.values()))==0:ends={}
    if len(ends)==1:
        z,w=next(iter(ends.items()));dd=geo(w);far=dd.max();s=dd+.25*far*(ten>.5);ends['e' if z=='o' else 'o']=np.where(s>=max(.93*s.max(),np.quantile(s,.97)))[0]
    if len(ends)<2:
        db=geo([i1]);ends={'o':np.where(da<=max(.07*span,np.quantile(da,.02)))[0],'e':np.where(db<=max(.07*span,np.quantile(db,.02)))[0]}
        ends['e']=np.setdiff1d(ends['e'],ends['o'])
    # a tendon that runs on well past the marked patch (patellar tendon): use its tip as the end instead
    for tip in(i0,i1):
        dt=geo([tip]);z=min('oe',key=lambda z:dt[ends[z]].min());near=dt[ends[z]].min()
        if near>.07*span and ten[dt<near].mean()>.2:ends[z]=np.where(dt<=max(.02*span,np.quantile(dt,.006)))[0]
    fix=np.concatenate([ends['o'],ends['e']]);val=np.r_[np.zeros(len(ends['o'])),np.ones(len(ends['e']))]
    P=sp.coo_matrix((np.ones(len(fix)),(fix,fix)),shape=(nv,nv));k=L.diagonal().mean()*1e4;b=np.zeros(nv);b[fix]=val*k
    u=solve(L+reg+P*k,b);g=grad(u);mag=np.linalg.norm(g,axis=1);ref=np.median(mag)
    if side is not None:   # feather-shaped heads of the quads: fibres slant onto the tendon sheet beside the rectus
        w2=np.setdiff1d(np.where((cKDTree(side).query(p)[0]<.006)&(ten<.5))[0],fix)
        if len(w2)>5:
            f2=np.concatenate([fix,w2]);P2=sp.coo_matrix((np.ones(len(f2)),(f2,f2)),shape=(nv,nv));b2=np.zeros(nv);b2[f2]=np.r_[val,np.ones(len(w2))]*k
            g2=grad(solve(L+reg+P2*k,b2));m2=np.linalg.norm(g2,axis=1);g=(nrm(g)*np.minimum(mag/ref,1)[:,None]+PENNATE*nrm(g2)*np.minimum(m2/np.median(m2),1)[:,None])*ref/(1+PENNATE);mag=np.linalg.norm(g,axis=1)
    # smooth the direction field, trusting triangles where the field is well defined
    w=np.clip(mag/ref,0,1);T=nrm(g)*w[:,None]
    for _ in range(6):
        Tv=v2f@T;Tv-=n*(Tv*n).sum(1,keepdims=True);Tv=nrm(Tv);S=(Tv[t[:,0]]+Tv[t[:,1]]+Tv[t[:,2]])/3;S-=fn*(S*fn).sum(1,keepdims=True);T=nrm(nrm(g)*(w[:,None]**2)*.5+S)
    Tv=v2f@T;Tv=nrm(Tv-n*(Tv*n).sum(1,keepdims=True))
    s=solve(L+reg,sum(G[x].T@(W*T[:,x]) for x in range(3)))
    # across-fibre coordinate: constant along fibres, and moving across them it changes as position does
    TG,BG=(sum(sp.diags(X[:,x])@G[x] for x in range(3)) for X in(T,np.cross(fn,T)));Bf=np.cross(fn,T)
    for across in ACROSS:
        K=TG.T@D@TG+BG.T@D@BG*across+L*.0005+reg;q=np.stack([solve(K,across*(BG.T@(W*Bf[:,x]))) for x in range(3)],1)
        gb=BG@q;ev=np.linalg.eigh((gb*W[:,None]).T@gb)[1][:,::-1][:,:2];ab=(q-q.mean(0))@ev
        kk=np.linalg.norm(BG@ab,axis=1);o=np.argsort(kk);ab*=min(6,.95/max(1e-3,kk[o][np.searchsorted(np.cumsum(W[o]),.5*W.sum())]))
        an=np.degrees(np.arctan2(np.linalg.norm(TG@ab,axis=1),np.linalg.norm(BG@ab,axis=1)+1e-9));o=np.argsort(an);mis=an[o][np.searchsorted(np.cumsum(W[o]),.5*W.sum())]
        if mis<8:break
    MIS.append((mis,W.sum()))
    return ab,s,Tv

out=np.zeros((NV,4),'<i2');AB=np.zeros((NV,2));S=np.zeros(NV);TT=np.zeros((NV,3));bad=[]
for i,m in enumerate(MU):
    a,n,f,k=m['g'];p=V[a:a+n];t=F[f:f+k];no=nrm(Ni[a:a+n,:3].astype(float));ten=Ni[a:a+n,3]/127
    pat={z:np.vstack([V[q['g'][0]:q['g'][0]+q['g'][1]] for q in d['patches'] if q['m']==i and q['z']==z] or [np.zeros((0,3))]) for z in 'oe'}
    side=next((V[q['g'][0]:sum(q['g'][:2])] for q in MU if q['n']==FEATHER.get(m['n'])),None)
    e=np.vstack([t[:,[0,1]],t[:,[1,2]]]);nc,l=cg.connected_components(sp.coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(n,n)),False)
    for c in range(nc):
        w=np.where(l==c)[0];r=np.full(n,-1);r[w]=np.arange(len(w));tt=r[t[l[t[:,0]]==c]]
        ok=len(w)>=16
        if ok:
            try:
                ab,s,T=piece(p[w],tt,no[w],ten[w],pat,bool(RING.search(m['n'])),side);ok=all(np.isfinite(x).all() for x in(ab,s,T)) and np.abs(ab).max()<1
            except Exception as ex:ok=False;print('fallback',m['n'],repr(ex)[:80])
        if not ok:
            q=p[w]-p[w].mean(0);vt=np.linalg.svd(q,full_matrices=False)[2];x=q@vt.T;ab,s,T=x[:,1:3],x[:,0],np.tile(vt[0],(len(w),1));bad.append((m['n'],len(w)))
        AB[a+w]=ab;S[a+w]=s-s.mean()+c*.05;TT[a+w]=T
print('plain fallback:',bad)
np.savez_compressed('/tmp/fib.npz',AB=AB,S=S,T=TT)
x,y=frame(Ni[:NV,:3]);ang=np.round(np.arctan2((TT*y).sum(1),(TT*x).sum(1))/(2*np.pi)*256).astype(int)%256

# crevice shading
from embreex import rtcore_scene as rs;from embreex.mesh_construction import TriangleMesh
RAYS=96;REACH=.055;k=np.arange(RAYS)+.5;z=np.sqrt(1-k/RAYS*.97);ph=k*2.399963;H=np.stack([np.sqrt(1-z*z)*np.cos(ph),np.sqrt(1-z*z)*np.sin(ph),z],1).astype('f4')
AO=np.ones(NV)
def tris(L):
    o=[]
    for grp in('muscles','bones'):
        for m in d[grp]:
            if m.get('L',99)<L:continue
            a,n,f,k=m['g'];q=V[a:a+n][F[f:f+k]]
            o.append(q)
            if m['s']:o.append(q[:,::-1]*[-1,1,1])
    return np.vstack(o).astype('f4')
nn=nrm(Ni[:NV,:3].astype(float))
for L in sorted({m['L'] for m in MU}):
    sc=rs.EmbreeScene();TriangleMesh(sc,tris(L))
    for m in MU:
        if m['L']!=L:continue
        a,n=m['g'][:2];p=V[a:a+n];N=nn[a:a+n];xx,yy=x[a:a+n],y[a:a+n]
        D=(H[None,:,0:1]*xx[:,None]+H[None,:,1:2]*yy[:,None]+H[None,:,2:]*N[:,None]).reshape(-1,3).astype('f4');O=np.repeat(p+N*.0009,RAYS,0).astype('f4')
        h=sc.run(O,D,query='DISTANCE');h=np.where(np.isfinite(h)&(h<1e30)&(h>0),h,9.);occ=np.clip(1-h/REACH,0,1)**1.3
        AO[a:a+n]=1-occ.reshape(n,RAYS).mean(1)
M_=np.array(MIS);print('pattern vs fibre direction, median degrees off, averaged over muscles:',np.average(M_[:,0],weights=M_[:,1]).round(1),'worst',np.sort(M_[:,0])[-8:].round(0));print('ao',np.quantile(AO,[0,.1,.25,.5,.75,.9,1]).round(2))
out[:,0:2]=np.clip(np.round(AB*16000),-32767,32767);out[:,2]=np.clip(np.round(S*16000),-32767,32767)
out[:,3]=(ang|(np.round(AO*255).astype(int)<<8)).astype('<u2').view('<i2')
out.tofile(OUT);print(OUT,os.path.getsize(OUT),'bytes; ranges',np.abs(AB).max(),np.abs(S).max())
