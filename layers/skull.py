"""How cleanly do the face's muscles lie on the skull?  BIAS=.0035 python skull.py <data dir>
The muscles are thin sheets lying in the bone's surface, so the two used to show through each other in patches that crawled as he moved.
muscle.gdshader now draws them BIAS metres nearer the eye. BIAS=0 is how it was."""
import sys,os,json,numpy as np; from z import *
HINGE=np.array([0,1.5735,.0069])
BV=np.fromfile(D+"/bone_verts.bin","<f4").reshape(-1,8); BF=np.fromfile(D+"/bone_faces.bin","<u4").reshape(-1,3).astype(int); FJ=json.load(open(D+"/face.json")); FB=open(D+"/face.bin","rb").read()
hb=next(b for b in d["bones"] if b["n"]=="head"); a,n=hb["v"]; f0,nf=hb["f"]; bv=BV[a:a+n,:3].copy(); bn=BV[a:a+n,3:6]; bf=BF[f0:f0+nf]; j0,jn=FJ["jaw"]; bw=((np.arange(a,a+n)>=j0)&(np.arange(a,a+n)<j0+jn)).astype(float)
wo,wn=FJ["weights"]; wt=np.frombuffer(FB[wo:wo+wn],"u1").reshape(-1,2)/255.; at={v:(o,c) for v,o,c in FJ["weight_parts"]}
jw=np.zeros(len(v0)); lip=np.zeros(len(v0)); o=0; first=[]
for p in P:
    first.append(o); n_=p["v"][1]
    if p["v"][0] in at: q0=at[p["v"][0]][0]; jw[o:o+n_]=wt[q0:q0+n_,0]; lip[o:o+n_]=wt[q0:q0+n_,1]
    o+=n_
hid=np.array([p["n"].startswith("Palpebral part") for p in P]); hd=[b["n"] for b in d["bones"]].index("head"); onhead=((W[:,:4]==hd)*W[:,4:]).sum(1)/255.
def shift(p,w,l,j):
    a_=max(j[0],0)*w; c,s=np.cos(a_),np.sin(a_); q=p-HINGE; r=np.c_[np.zeros(len(p)),q[:,1]*c-q[:,2]*s,q[:,1]*s+q[:,2]*c]-np.c_[np.zeros(len(p)),q[:,1:]]+w[:,None]*np.array([j[2],-.35*j[1],j[1]])
    mid=4*w*(1-w); up=1-2*w; t=np.clip((abs(p[:,0])-.002)/.014,0,1); pk=.45+.55*t*t*(3-2*t)
    return p+r+l[:,None]*np.c_[np.sign(p[:,0])*(.009*j[3]-.003*np.clip(j[0]/.6,0,1))*mid,j[3]*up*np.where(up>0,.0085*pk,.007),j[3]*(.0015-.01*mid)]
use=np.where(~hid[pid]&(v0[Fa].mean(1)[:,1]>1.47))[0]
POSES=[(0,0,0,0),(.25,0,0,0),(.55,.004,0,.6),(0,0,0,1)]
rng=np.random.default_rng(2)
tn=np.concatenate([(V[p["v"][0]:p["v"][0]+p["v"][1],17]%1)/.99 for p in P]); x_=np.clip((tn-.05)/.7,0,1); bel=1-x_*x_*(3-2*x_); R_=np.array([p.get("r",0) for p in P]); OW=np.concatenate([np.fromfile(D+"/muscle_out.bin","i1")[p["v"][0]:p["v"][0]+p["v"][1]] for p in P])/120.
BY=np.zeros((len(P),len(P)))
for i_,p in enumerate(P):
    for j_,w_ in p.get('w',[]): BY[i_,j_]+=w_
def swell(v,amp,seed):
    r=np.random.default_rng(seed); sw=r.uniform(-.1,.25,len(P))*R_*amp; lg=r.normal(0,.04,(len(P),3))*R_[:,None]*amp; o0=np.c_[lg,sw]; q=o0.copy()
    for _ in range(6): q=np.where(BY.sum(1,keepdims=True)>0,.35*q+.65*BY@q,o0)      # as Demon::together does: neighbours sway together
    lg,sw=q[:,:3],q[:,3]; return v+bel[:,None]*(lg[vp]+n0*(sw[vp]*OW)[:,None])
BIAS=float(os.environ.get('BIAS',.0035))
def look(v,b,px=.0007):   # what shows from round the head: -1 nothing, 0 bone, 1 muscle; and how close the other one is behind it
    sm=rs.EmbreeScene(); TriangleMesh(sm,v.astype("f4"),Fa[use].astype("i4")); sb=rs.EmbreeScene(); TriangleMesh(sb,b.astype("f4"),bf.astype("i4")); K=[];G=[];X=[];M=[]
    c=np.array([0,1.60,.02])
    for y in (-1.3,-.65,0,.65,1.3):
        dr=-np.array([np.sin(y),.05,np.cos(y)]); dr/=np.linalg.norm(dr); r=np.cross(dr,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,dr); g=np.arange(-.12,.12,px); A_,B_=np.meshgrid(g,g); o=c-dr+A_.ravel()[:,None]*r+B_.ravel()[:,None]*u; dd=np.repeat(dr[None],len(o),0)
        pm,tm,_=cast(sm,o,dd); pb,tb,_=cast(sb,o,dd); tm=np.where(pm>=0,tm-BIAS,9); tb=np.where(pb>=0,tb,9); K.append(np.where(np.minimum(tm,tb)>8,-1,(tm<tb).astype(int))); G.append(np.abs(tm-tb)); M.append(np.where(pm>=0,pid[use[np.maximum(pm,0)]],-1)); X.append(o+dr*np.minimum(tm,tb)[:,None])
    return map(np.concatenate,(K,G,M,X))
def measure(v,name):
    out=[]
    for j in POSES:
        b=shift(bv,bw,np.zeros(len(bv)),j); q=shift(v,jw,lip,j); K,G,M,X=look(q,b); s=K>=0; mm=np.zeros(len(K),bool)
        k0=K; ev=np.zeros(len(K),bool)
        for sd in range(4): k1,_g,m1,_x=look(swell(q,1,sd),b); ev|=(k1!=k0)&(k1>=0)&(k0>=0); mm|=(k1==1)&(k0==1)&(m1!=M)
        N=int(np.sqrt(len(K)/5)); im=K.reshape(5,N,N); e=((im[:,1:]!=im[:,:-1])&(im[:,1:]>=0)&(im[:,:-1]>=0)).sum()+((im[:,:,1:]!=im[:,:,:-1])&(im[:,:,1:]>=0)&(im[:,:,:-1]>=0)).sum()
        out.append([100*np.mean(G[s]<x) for x in (.0002,.0005,.001)]+[100*ev.sum()/s.sum(),e,100*np.mean(K[s]==1),100*mm.sum()/s.sum()])
        if j==POSES[0]:
            c=np.bincount(M[(K>=0)&(G<.0005)&(M>=0)],minlength=len(P)); worst=[(P[i]["n"]+" "+P[i]["side"][0],int(c[i])) for i in np.argsort(-c)[:12]]
    print(name); 
    for j,r in zip(POSES,out): print("  jaw %.2f snarl %.1f: within .2/.5/1 mm %4.1f %4.1f %4.1f %%   swaps when it sways %4.1f %%   edge length %d   muscle on top %.0f %%   muscles swap %.1f %%"%(j[0],j[3],*r))
    print("  worst:",worst,flush=True)

if __name__=="__main__": measure(v0,"drawn %.1f mm nearer"%(BIAS*1e3))
