import pickle,json,re,numpy as np,collections,time
from scipy.spatial import cKDTree
from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
exec(open("catalog.py").read().split("print([(base(n)")[0])
rng=np.random.default_rng(0)
drop=re.compile(r"sheath|Trochlea of|Intermediate tendon|Tendon of extensor",re.I); mus={n:g for n,g in mus.items() if not drop.search(n)}
def mirror(g): v=g["v"].copy(); v[:,0]*=-1; return v,g["f"][:,::-1]
def samp(v,F,n):
    t=v[F]; c=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); a=np.linalg.norm(c,axis=1)+1e-15; k=rng.choice(len(F),n,p=a/a.sum()); r=rng.random((n,2)); r=np.where(r.sum(1,keepdims=True)>1,1-r,r); q=t[k]
    return q[:,0]+r[:,:1]*(q[:,1]-q[:,0])+r[:,1:]*(q[:,2]-q[:,0]),c[k]/a[k][:,None]
sc=rs.EmbreeScene(); ids=[]
def add(v,F,name): TriangleMesh(sc,v.astype(np.float32),F.astype(np.int32)); ids.append(name)
for n,g in mus.items():
    add(g["v"],g["f"],n)
    if n.endswith(".r"): v,F=mirror(g); add(v,F,n[:-2]+".l")
nm=len(ids)
bones={}
for n,g in B.items():
    if re.search(r"\.(r|l)$",n) or not re.search(r"\.\w$",n):
        if len(g["f"])<40: continue
        add(g["v"],g["f"],"BONE:"+n); 
        if not n.endswith(".l"): bones[re.sub(r"\.(r|l)$","",n)]=cKDTree(samp(g["v"],g["f"],2500)[0])
print("scene",nm,"muscles",len(ids)-nm,"bones",len(bones)); idx={n:i for i,n in enumerate(ids)}
d=rng.normal(size=(40,3)); d/=np.linalg.norm(d,axis=1,keepdims=True); ALIAS={"triceps surae":r"gastroc|soleus","quadriceps femoris":r"vastus|rectus femoris","iliopsoas":r"iliacus|psoas major","biceps femoris":r"biceps femoris","biceps brachii":r"biceps brachii","triceps brachii":r"triceps brachii","deltoid":r"deltoid","pectoralis major":r"pectoralis major","pronator teres":r"pronator teres","flexor carpi ulnaris":r"flexor carpi ulnaris","extensor carpi ulnaris":r"extensor carpi ulnaris","flexor digitorum superficialis":r"flexor digitorum superficialis","adductor pollicis":r"adductor pollicis","lateral pterygoid":r"lateral pterygoid","masseter":r"masseter","common flexor tendon":r"flexor carpi radialis|palmaris longus|flexor digitorum superficialis|pronator teres|flexor carpi ulnaris","common extensor tendon":r"extensor carpi ulnaris|extensor digiti minimi"}
rows=[]; t0=time.time()
for n,g in mus.items():
    tend=np.array(["endon" in g["mats"][i] if i<len(g["mats"]) else False for i in g["mi"]]) if g["mats"] else np.zeros(len(g["f"]),bool)
    F=g["f"][~tend] if (~tend).sum()>30 else g["f"]; P,N=samp(g["v"],F,70); c=g["v"].mean(0)
    vv=g["v"]; t=vv[g["f"]]; vol=np.einsum("ij,ij->i",t[:,0],np.cross(t[:,1],t[:,2])).sum()/6
    if vol<0: N=-N
    O=np.repeat(P,len(d),0); D=np.tile(d,(len(P),1)); ok=np.einsum("ij,ij->i",np.repeat(N,len(d),0),D)>.15
    cnt=np.where(ok,0,99).astype(int); seen=[set() for _ in O]; live=np.where(ok)[0]; o_=O+D*5e-4; me=idx[n]; first={}
    for it in range(14):
        if not len(live): break
        r=sc.run(o_[live].astype(np.float32),D[live].astype(np.float32),output=1); hit=r["geomID"]>=0; gid=r["geomID"][hit]; L=live[hit]; dist=r["tfar"][hit]
        o_[L]+=D[L]*(dist[:,None]+3e-4); keep=[]
        for l,gi in zip(L,gid):
            if gi>=nm: cnt[l]=99; continue
            if gi!=me and gi not in seen[l]: seen[l].add(int(gi)); cnt[l]+=1
            keep.append(l)
        live=np.array(keep,int)
    C=cnt.reshape(len(P),len(d)); best=C.min(1); arg=C.argmin(1); cov=collections.Counter(ids[g_][:-2] if ids[g_][-2:] in(".r",".l") else ids[g_] for i in range(len(P)) for g_ in seen[i*len(d)+arg[i]] if best[i]<99)
    good=best<99; layer=int(np.median(best[good]))+1 if good.any() else 9; expo=float((best==0).mean())
    k=key(base(n)); X=ins.get(k,{"o":[],"e":[]}); X={"o":list(X["o"]),"e":list(X["e"])}; src="marked" if X["o"] and X["e"] else ""
    for a,rx in ALIAS.items():
        if a in ins and re.search(rx,base(n),re.I):
            for z in "oe":
                if not X[z] and ins[a][z] and not (a.startswith("common") and z=="e"): X[z]=ins[a][z]; src=src or "marked"
    Q,_=samp(vv,g["f"],1500); touch=[]
    for b,T in bones.items():
        q=(T.query(Q,distance_upper_bound=.0035)[0]<.0035).mean()
        if q>.004: touch.append((b,round(float(q),3)))
    touch.sort(key=lambda z:-z[1]); ch=chain(n)
    rows.append(dict(id=n,name=base(n).strip("()"),chain=ch,vol=round(abs(vol)*1e6,1),len=round(float(np.linalg.norm(np.ptp(vv@np.linalg.svd(vv-vv.mean(0),full_matrices=False)[2].T,axis=0).max())),3),tendon=round(float(np.linalg.norm(np.cross(t[tend][:,1]-t[tend][:,0],t[tend][:,2]-t[tend][:,0]),axis=1).sum()/np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1).sum()),2) if tend.any() else 0,
        layer=layer,exposed=round(expo,2),under=[a for a,b in cov.most_common(4) if b>=5],o=sorted({b for b,_ in X["o"]}),e=sorted({b for b,_ in X["e"]}),op=[p for _,p in X["o"]],ep=[p for _,p in X["e"]],touch=[b for b,_ in touch[:8]],src=src))
print("time",round(time.time()-t0)); pickle.dump((rows,mus),open("cat.pkl","wb"))
sel=re.compile(r"glut|vast|rectus fem|sartor|gracil|adduct|semi[tm]|biceps fem|gastroc|soleus|tibialis|fibul|tensor|psoas|iliacus|plantaris|poplit|digitorum longus|hallucis longus|pectin",re.I)
for r in rows:
    if sel.search(r["name"]): print(f'{r["name"][:34]:34s} L{r["layer"]} exp{r["exposed"]:.2f} {r["vol"]:6.0f}cc ten{r["tendon"]:.2f} | {",".join(r["o"])} -> {",".join(r["e"])} | under {", ".join(r["under"])}'[:230])
print(collections.Counter(r["layer"] for r in rows)); print("no o/e:",[(r["name"],r["touch"][:4]) for r in rows if not r["o"] or not r["e"]][:70])
