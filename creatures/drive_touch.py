"""The body can feel itself: simple round shapes, fitted to the drawn muscles and bones, that keep the limbs out of each other and out of the trunk.
  shapes(D)      capsules for every stiff body of the model: round parts along the bone, flat parts (trunk, hands, feet) lying across it
  sort_pairs     which shapes may touch: not within a piece, not across a joint, not where they already overlap in the resting pose
python creatures/drive_touch.py 1 3 18   lists the shapes, how well they fit, and every pair left out"""
import sys,re,numpy as np
W=np.array([[1,0,0],[0,0,-1],[0,1,0.]])
def surface(D):
    """the corners of the drawn bones and muscles, the stiff body each belongs to, in the model's axes"""
    S=D["skin"]; of=np.array(D["of_"]); o=np.zeros(len(S["bv"]),int)
    for i,(a,e) in enumerate(zip(S["boff"],S["boff"][1:])): o[a:e]=of[D["of"][i]]
    mw,mi=S["mw"],of[S["mi"]]; own=np.array([max(set(r),key=lambda b: w[r==b].sum()) for r,w in zip(mi,mw)]); return np.vstack([S["bv"],S["mv"]])@W.T,np.r_[o,own]
def title(D,b):
    """a name a person can read"""
    if b in D["role"]:
        l,j,n=D["role"][b]; L=D["limbs"][l]; same=[i for i,x in enumerate(D["limbs"]) if (x["kind"],x["side"])==(L["kind"],L["side"])]; part={"hip":"thigh","knee":"shin","ankle":"foot","shoulder":"upper arm","elbow":"forearm","wrist":"hand"}.get(n,n); return ("left " if L["side"]=="l" else "right ")+part+(" %d"%(same.index(l)+1) if len(same)>1 else "")
    n=D["seg"][D["B"][b][0]]["name"]; k=[i for i,q in enumerate(D["B"]) if D["seg"][q[0]]["name"]==n]; n={"root":"pelvis","lum":"lower back"}.get(n,n); return n+(" %d"%(k.index(b)+1) if len(k)>1 else "")
def outline(q,k=16):
    """how far the surface reaches in each direction round the middle of a slice (the muscles further in do not count)"""
    c=(np.quantile(q,.03,0)+np.quantile(q,.97,0))/2
    for _ in range(3):
        r=np.linalg.norm(q-c,axis=1); a=((np.arctan2(q[:,1]-c[1],q[:,0]-c[0])/(2*np.pi)*k).round().astype(int))%k; R=np.array([np.quantile(r[a==i],.9) if (a==i).sum()>2 else np.nan for i in range(k)]); ok=~np.isnan(R)
        if not ok.any(): return q[:0]
        t=np.arange(k)*2*np.pi/k
        P=c+np.c_[np.cos(t),np.sin(t)][ok]*R[ok][:,None]; c=(P.min(0)+P.max(0))/2
    return P
def shapes(D):
    X,own=surface(D); piv=D["piv"]; up=D["up_"]; o=[]
    for b in range(len(D["B"])):
        x=X[own==b]
        if len(x)<30: continue
        kid=[k for k in range(len(up)) if up[k]==b]; role=D["role"].get(b); nxt=[k for k in kid if (role and k in D["role"] and D["role"][k][0]==role[0]) or (not role and k not in D["role"])]
        if role and role[1]==99 or not nxt: C=x-x.mean(0); ax=np.linalg.svd(C,full_matrices=False)[2][0]          # an end piece: along its own length
        elif b==0: q=np.ptp(np.quantile(x,[.01,.99],axis=0),axis=0); ax=np.array([0,1.,0]) if q[1]>1.6*q[2] else np.array([0,0,1.])          # a trunk that lies along the ground, as a horse's does, is cut across its length
        else: ax=np.mean([piv[k] for k in nxt],0)-piv[b]; ax=ax/np.linalg.norm(ax)
        if not role and not nxt and not D["seg"][D["B"][b][0]]["name"].startswith("head"): ax=np.array([0,0,1.])
        u=np.cross(ax,[0,1,0] if abs(ax[1])<.8 else [1,0,0]); u/=np.linalg.norm(u); v=np.cross(ax,u); t=x@ax; lo,hi=np.quantile(t,[.01,.99]); L=hi-lo; F=np.c_[x@u,x@v]
        P=outline(F); e=np.linalg.svd(P-P.mean(0),full_matrices=False)[2]; w=np.ptp((P-P.mean(0))@e.T,axis=0); thick=max(.014,min(w)); flat=max(w)/thick>1.35; n=int(np.clip(np.ceil(L/(.55*thick if flat else max(.75*thick,.11))),1,9 if b==0 else 7)); E=np.linspace(lo,hi,n+1)
        for a,z in zip(E,E[1:]):
            q=F[(t>=a-.004)&(t<=z+.004)]
            if len(q)<12: continue
            P=outline(q)
            if len(P)<5: continue
            c=(P.min(0)+P.max(0))/2; e=np.linalg.svd(P-P.mean(0),full_matrices=False)[2]; s=(P-c)@e.T; w=np.ptp(s,axis=0); m=(s.min(0)+s.max(0))/2; mid=c+m@e; k=int(np.argmax(w)); r=w[1-k]/2; p3=lambda f,h: f[0]*u+f[1]*v+h*ax
            if w[k]/max(w[1-k],1e-6)>1.35:
                r=max(.007,r*.95); h=max(0,w[k]/2*.97-r); g=np.clip((a+z)/2,min(lo+r,(lo+hi)/2),max(hi-r,(lo+hi)/2)); A,B=p3(mid-e[k]*h,g),p3(mid+e[k]*h,g)
            else:
                r=max(.007,np.linalg.norm(P-mid,axis=1).mean()); a2=max(a+.3*r,lo+r); z2=min(z-.3*r,hi-r); a2,z2=(a2,z2) if z2>a2 else ((a+z)/2-.002,(a+z)/2+.002); A,B=p3(mid,a2),p3(mid,z2)
            if np.linalg.norm(B-A)<.004: B=A+.004*(e[k][0]*u+e[k][1]*v)
            o.append((b,A,B,float(r)))
    return o
def apart(A,B,r,C,E,q):
    """room between capsules A-B and C-E (many at once); below nought they overlap"""
    d1,d2,w=B-A,E-C,A-C; a=(d1**2).sum(-1); e=(d2**2).sum(-1); f=(d2*w).sum(-1); c=(d1*w).sum(-1); b=(d1*d2).sum(-1); den=a*e-b*b
    s=np.where(den>1e-12,np.clip((b*f-c*e)/np.maximum(den,1e-12),0,1),0.); t=(b*s+f)/e; t2=np.clip(t,0,1); s=np.where(t==t2,s,np.clip((b*t2-c)/a,0,1)); return np.linalg.norm(w+s[...,None]*d1-t2[...,None]*d2,axis=-1)-r-q
def sort_pairs(D,o):
    """(pairs that may touch, pairs left out because they overlap at rest: (i,j,depth))"""
    up=D["up_"]; n=len(o); I,J=np.triu_indices(n,1); limb=D["role"]
    def over(a,b):                                                      # a sits somewhere above b on the same back or neck: soft parts of one trunk, which fold and are not pushed apart
        while b>=0 and b!=a: b=up[b]
        return b==a
    def blade(a,b): return a in limb and limb[a][2]=="shoulder blade" and b not in limb          # a shoulder blade lies on the trunk and slides over it, with only soft parts between
    b=np.array([x[0] for x in o]); A,B,r=(np.array([x[k] for x in o]) for k in (1,2,3)); near=np.array([b[i]==b[j] or up[b[i]]==b[j] or up[b[j]]==b[i] or blade(b[i],b[j]) or blade(b[j],b[i]) or (b[i] not in limb and b[j] not in limb and (over(b[i],b[j]) or over(b[j],b[i]))) for i,j in zip(I,J)]); I,J=I[~near],J[~near]; g=apart(A[I],B[I],r[I],A[J],B[J],r[J]); return list(zip(I[g>=0],J[g>=0])),[(int(i),int(j),float(x)) for i,j,x in zip(I[g<0],J[g<0],g[g<0])]
def fit(D,o):
    """for every stiff body: how far the drawn surface stands out of its shapes, and how far the shapes stand out of the surface (90th percentile, metres)"""
    from scipy.spatial import cKDTree
    X,own=surface(D); q=[]; rg=np.random.default_rng(0)
    for b in range(len(D["B"])):
        c=[x for x in o if x[0]==b]; x=X[own==b]
        if not c: q.append((b,None,None,0)); continue
        z=np.min([apart(x,x+1e-6,0,np.array(A)[None],np.array(B)[None],r) for _,A,B,r in c],0); N=rg.normal(size=(200,3)); N/=np.linalg.norm(N,axis=1)[:,None]; s=np.vstack([(A if i%2 else B)+N*r for i,(_,A,B,r) in enumerate(c)]); s=s[np.min([apart(s,s+1e-6,0,A[None],B[None],r) for _,A,B,r in c],0)>-1e-4]; d,j=cKDTree(X).query(s); q.append((b,np.quantile(z,.98),np.quantile(d,.9),len(c)))
    return q
if __name__=="__main__":
    from drive import pack,model
    for n in map(int,sys.argv[1:]):
        D=pack(n); model(D); o=shapes(D); yes,no=sort_pairs(D,o); print(n,D["name"],len(o),"shapes,",len(yes),"pairs may touch,",len(no),"left out because they overlap at rest"); T=lambda b: title(D,b)
        for b,a,c,k in fit(D,o): print("   %-18s %d shapes, radius %s cm | flesh outside the shapes %s cm, shapes outside the flesh %s cm"%(T(b),k,"/".join("%.1f"%(x[3]*100) for x in o if x[0]==b),"-" if a is None else "%.1f"%(a*100),"-" if c is None else "%.1f"%(c*100)))
        G={}
        for i,j,x in no: G.setdefault((T(o[i][0]),T(o[j][0])),[]).append(x)
        for (a,b),x in sorted(G.items(),key=lambda z:min(z[1])): print("   left out: %s - %s, %d shape pairs, deepest %.1f cm"%(a,b,len(x),-min(x)*100))
