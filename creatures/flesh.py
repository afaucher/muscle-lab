"""Muscles for the mixed bodies. Real ones first, new ones only where no animal we have has the place.
  human:     the drawn muscles (Z-Anatomy). Where a muscle sits on a bone it moves with that bone; the rest is solved so that it keeps its shape and volume.
             A muscle that has lost a rib, back bone or pelvis takes hold of the nearest one there is ("moved"); one that has lost a limb bone is left out.
  ostrich, greyhound, horse: no drawn muscles, but measured lines of pull and weights: spindles along those lines.
  new:       slips along the back, sheets between ribs, straps for changed joints. Sizes are ours."""
from bones import *; import scipy.sparse as sp; from scipy.sparse.linalg import splu; from scipy.sparse.csgraph import connected_components; from scipy.spatial import cKDTree; from scipy.spatial.transform import Rotation
class Muscle:
    def __init__(s,V,F,name,src,state,note="",layer=1,line=None,force=0.,vol=0.,side="r",ends=None): s.V,s.F,s.name,s.src,s.state,s.note,s.layer,s.line,s.force,s.vol,s.side,s.ends=np.asarray(V,float),np.asarray(F,int),name,src,state,note,layer,line,force,vol,side,ends
SIGMA=30.                                                               # newtons per square centimetre, for muscles no source gives a force for
def volume(V,F): a,b,c=V[F[:,0]],V[F[:,1]],V[F[:,2]]; return abs(np.einsum("ij,ij->i",a,np.cross(b,c)).sum()/6)
# ---- the human ones
def _atlas():
    R=ROOT+"/atlas/"; J=json.load(open(R+"atlas.json",encoding="utf8")); V=np.fromfile(R+"v.bin","<i2").reshape(-1,3)/16000; V=np.c_[V[:,0],V[:,2],-V[:,1]]; F=np.fromfile(R+"f.bin","<u4").reshape(-1,3).astype(int); pt={}
    for p in J["patches"]: a,n,_,_=p["g"]; pt.setdefault(p["m"],{}).setdefault(p["z"],[]).append(V[a:a+n])
    D=json.load(open(LIB+"/anatomy/species/human/species.json",encoding="utf8")); f={m["name"]:m.get("peak_force_N",0) for m in D["muscles"]}; f={k:(v["v"] if isinstance(v,dict) else v) for k,v in f.items()}; fo={}
    for m in D["muscle_shapes"]:
        if m["side"]!="left" and m["cables"]: fo[m["name"]]=sum(f.get(c,0) for c in m["cables"])
    out=[]; skip=re.compile("haryng|arytenoid|crico|thyro|epiglott|Hyoglossus|Genioglossus|Palatoph|anal|coccyg|Coccyg|Platysma|Omohyoid|hyoid|digastric|Diaphragm|Occipitofrontalis",re.I)
    for i,m in enumerate(J["muscles"]):
        if skip.search(m["n"]): continue
        a,n,b,k=m["g"]; f=F[b:b+k]; f=f-(a if len(f) and f.min()>=a else 0); q=pt.get(i,{}); out.append(dict(n=m["n"],V=V[a:a+n],F=f,s=m["s"],L=m["L"],vol=m["v"]*1e-6,o=np.vstack(q["o"]) if "o" in q else None,e=np.vstack(q["e"]) if "e" in q else None,force=fo.get(m["n"],0),a=m["a"],b=m["b"]))
    return out
ATLAS=_atlas(); BN=list(MAN); _all=np.vstack([MAN[n].V for n in BN]+[MAN[n].V*FL for n in BN if SIDED[n]]); _id=np.concatenate([np.full(len(MAN[n].V),i) for i,n in enumerate(BN)]+[np.full(len(MAN[n].V),i+len(BN)) for i,n in enumerate(BN) if SIDED[n]]); _tree=cKDTree(_all)
_first=[int(np.argmax(_id==i)) for i in range(len(BN))]; WORDS={"Humerus":"umerus","Femur":"emur","Tibia":"ibia","Fibula":"ibula","Radius":"adius","Ulna":"lna","Scapula":"capula","Clavicle":"lavicle|ollarbone","Calcaneus":"alcane|eel bone"}
AXIAL=lambda n: n.startswith("Vertebra") or n in ("Axis (C2)","Atlas (C1)","Sacrum","Coccyx","Hip bone") or " rib" in n or "sternum" in n.lower() or "Xiphoid" in n
def rank(n):
    """how far out a bone is: a muscle belongs to the limb or trunk of the outermost bone it moves"""
    if "of foot" in n or n in TARSAL or "metatarsal" in n: return 9
    if n in ("Tibia","Fibula","Patella"): return 8
    if n=="Femur": return 7.5
    if "of hand" in n or n in CARPAL or "metacarpal" in n: return 7
    if n in ("Radius","Ulna"): return 6
    if n=="Humerus": return 5
    if n in ("Scapula","Clavicle"): return 4
    if n in SKULL or n in JAW: return 3.5
    if n.startswith("Vertebra C") or n in ("Axis (C2)","Atlas (C1)"): return 3
    if " rib" in n or "ternum" in n or "Xiph" in n: return 2
    return 1 if n.startswith("Vertebra") else 0
def _ready(m):
    """what each point of a muscle holds on to, worked out once in the standing human"""
    V,F=m["V"],m["F"]; n=len(V); E=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); E=np.unique(np.sort(E,1),axis=0); d,i=_tree.query(V); W=sp.coo_matrix((np.ones(len(E)),(E[:,0],E[:,1])),(n,n)); nc,lab=connected_components(W,directed=False); fix=np.zeros(n,bool); end_=np.zeros(n,int); tol=.0035
    if m["o"] is not None:
        a=cKDTree(m["o"]).query(V)[0]; b=cKDTree(m["e"]).query(V)[0] if m["e"] is not None else np.full(n,9.); fix=(np.minimum(a,b)<tol)&(d<.02); end_=np.where(a<b,1,2)*fix
    for c in range(nc):                                                 # every separate slip needs two holds
        k=np.where(lab==c)[0]
        if len(k)<4: fix[k]=True; continue
        if fix[k].sum()<4 or len(np.unique(end_[k][fix[k]]))<2:
            ax=np.linalg.svd(V[k]-V[k].mean(0),full_matrices=False)[2][0]; u=(V[k]-V[k].mean(0))@ax; q=max(3,len(k)//25)
            for g,o in ((1,np.argsort(-u*np.sign(ax@Y+1e-9))[:len(k)//4]),(2,np.argsort(u*np.sign(ax@Y+1e-9))[:len(k)//4])):
                if not (end_[k[o]]>0).any(): j=o[np.argsort(d[k[o]])[:q]]; fix[k[j]]=True; end_[k[j]]=g
    for c in range(nc):                                                 # all its holds drawn as one kind: the two halves pull against each other
        k=np.where((lab==c)&fix)[0]
        if len(k)>1 and len(np.unique(end_[k]))<2: a_=np.linalg.svd(V[k]-V[k].mean(0),full_matrices=False)[2][0]; u=(V[k]-V[k].mean(0))@a_; end_[k]=np.where(u*np.sign(a_@Y+1e-9)>=np.median(u*np.sign(a_@Y+1e-9)),1,2)
    far=[j for j in range(len(BN)) if BN[j] in WORDS and re.search(WORDS[BN[j]],(m["a"] or "")+" "+(m["b"] or ""))]+([BN.index("Humerus")] if re.search("pectoralis major|Latissimus|Teres major",m["n"]) else [])
    for j in far:
        if (_id[i][fix]%len(BN)==j).any(): continue
        dj=cKDTree(MAN[BN[j]].V).query(V)[0]; k=np.argsort(dj)[:max(4,n//40)]; k=k[dj[k]<.02]; j2=np.unique(_id[i][k]); i=i.copy(); i[k]=_first[j]
        if not len(k): continue
        g_=[np.linalg.norm(V[end_==e].mean(0)-V[k].mean(0)) if (end_==e).any() else 9. for e in (1,2)]; fix[k]=True; end_[k]=2 if g_[1]<=g_[0] else 1          # it belongs to the end it is nearest to
    m.update(E=E,near=_id[i],d=d,fix=fix,end=end_,lab=lab,nc=nc); lam=sp.coo_matrix((np.r_[np.ones(len(E)),np.ones(len(E))],(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),(n,n)).tocsr(); m["deg"]=np.asarray(lam.sum(1)).ravel(); m["L"+"ap"]=sp.diags(m["deg"])-lam
    # which way the fibres run: the slope of a value that is 0 at one end and 1 at the other
    w=np.where(fix,1e3,1e-6); t=splu((m["Lap"]+sp.diags(w)).tocsc()).solve(w*(end_==2)); m["u"]=t; g=np.zeros((n,3)); ev=V[E[:,1]]-V[E[:,0]]; dt=(t[E[:,1]]-t[E[:,0]])/np.maximum(1e-9,(ev**2).sum(1)); np.add.at(g,E[:,0],ev*dt[:,None]); np.add.at(g,E[:,1],ev*dt[:,None])
    S=splu((m["Lap"]*3+sp.eye(n)).tocsc()); g=S.solve(g/np.maximum(1e-9,np.linalg.norm(g,axis=1))[:,None]); m["dir"]=g/np.maximum(1e-9,np.linalg.norm(g,axis=1))[:,None]
    f=np.unique(m["near"][fix]); m["bones"]=[(BN[j%len(BN)],"l" if j>=len(BN) else "r") for j in f]; m["key"]=max(m["bones"],key=lambda b:rank(b[0]))[0]
    lo=min(rank(b[0]) for b in m["bones"]); hi=rank(m["key"]); held={BN.index(b[0])+(len(BN) if b[1]=="l" else 0) for b in m["bones"]}; ok=np.array([j in held or (j<len(BN) and lo<=rank(BN[j])<=hi and not (hi>=5 and rank(BN[j])<4) and not (hi>7 and 2<=rank(BN[j])<=7)) for j in range(2*len(BN))])
    q=np.where(ok[_id])[0][::2]; d2,i2=cKDTree(_all[q]).query(V); m["near"]=np.where(fix,m["near"],_id[q][i2]); m["guide"]=np.where(fix,0.,.2*np.exp(-(d2/.045)**2)+.02 if hi>=5 else .05*np.exp(-(d2/.03)**2)+.01); return m
for _m in ATLAS: _ready(_m)
unit_=lambda M: M/np.maximum(1e-12,np.linalg.norm(M,axis=1))[:,None]
GROW={                                                                  # thicker so that the walk in stride.py is within their strength: the smallest set of muscles that does it, counting the weight they add. (name, which copy): times as thick
 7:{("Sartorius",""):2.55,("Adductor brevis",""):2.3,("Clavicular part of deltoid",""):1.95,("Rectus femoris",""):1.9},
 13:{("vastus lateralis",""):2.,("vastus medialis",""):1.85,("Clavicular part of deltoid",""):1.9,("Infraspinatus",""):1.6},
 14:{("ambiens, second head",""):1.8,("fibularis longus",""):1.75},
 16:{(k,""):1.6 for k in ("Long head of biceps brachii","Brachialis","Superficial head of pronator teres","Humeral head of flexor carpi ulnaris","Humero-ulnar head of flexor digitorum superficialis","Flexor carpi radialis","Palmaris longus","Extensor carpi radialis longus","Brachioradialis")},
 20:{("Clavicular head of pectoralis major",""):2.5,("Abdominal part of pectoralis major",""):2.5,("Clavicular part of deltoid",""):2.5,("Infraspinatus",""):2.5,("Medial head of triceps brachii","two"):2.5,("Anconeus","two"):2.5,("Humeral head of flexor carpi ulnaris","two"):1.65,("Coracobrachialis",""):1.45,("Supraspinatus",""):1.15,("Subscapularis",""):1.15}}
STRONG="thicker, so that it can carry this body's walk"
class Flesh:
    def __init__(s,C):
        s.C=C; s.out=[]; s.lost=[]; s.idx={}; s.hum=[b for b in C.bones+C.ghosts if b.src=="human" and b.M is not None]
        for b in s.hum: s.idx.setdefault((b.name,b.side if SIDED[b.name] else "r"),[]).append(b)
        ax=[b for b in C.bones if (b.src=="human" and AXIAL(b.name)) or b.src=="new" and "artilage" not in b.name or (b.src in("ostrich","greyhound") and re.search("elvis|ribcage|neck",b.name)) or b.src=="alligator" and re.match("Neck bone|Back bone",b.name)]; s.axv=np.vstack([b.V for b in ax]) if ax else np.zeros((0,3)); s.axt=cKDTree(s.axv) if ax else None; s.axb=np.concatenate([np.full(len(b.V),i) for i,b in enumerate(ax)]) if ax else None; s.ax=ax
        for b in C.bones:                                              # a mirrored bone comes out inside out: turned back, or the muscles would be let into it
            if (np.cross(b.V[b.F[:,0]],b.V[b.F[:,1]])*b.V[b.F[:,2]]).sum()<0: b.F=b.F[:,::-1].copy()
        s.bv=np.vstack([b.V for b in C.bones]); N=[]
        for b in C.bones: f=np.cross(b.V[b.F[:,1]]-b.V[b.F[:,0]],b.V[b.F[:,2]]-b.V[b.F[:,0]]); n=np.zeros_like(b.V); [np.add.at(n,b.F[:,k],f) for k in range(3)]; N.append(n/np.maximum(1e-12,np.linalg.norm(n,axis=1))[:,None])
        s.bn=np.vstack(N); s.bt=cKDTree(s.bv)
        k=[b.V for b in C.bones if b.src=="human" or not re.search("femur|tibio|tarso|phalanx|Femur|TibFib|Tarsals|foreleg|cannon|thigh",b.name)]; s.kv=np.vstack(k) if k else s.bv; s.kin=cKDTree(s.kv)          # what a person's muscle may cling to: not an animal's leg that happens to stand beside it
    def tags(s,m,mir):
        k=m["key"]; sd=("l" if mir else "r") if SIDED[k] else "r"; return list(dict.fromkeys(b.tag for b in s.idx.get((k,sd),[])))
    def human(s,names=None,tags=None,skip=None,sides="rl",say="",grow=1.,prefer=(),rebase=(),ignore=None):
        """every human muscle whose outermost bone is there. names, skip: patterns; tags: only for these parts of the body"""
        for m in ATLAS:
            if (names and not re.search(names,m["n"])) or (skip and re.search(skip,m["n"])): continue
            for w in sides if m["s"] else "r":
                for g in s.tags(m,w=="l"):
                    if tags is None or g in tags: s.one(m,w,g,say,grow,prefer,g in rebase,ignore)
    def one(s,m,w,tag,say="",grow=1.,prefer=(),rebase=False,ignore=None):
        g_=GROW.get(s.C.n,{}).get((m["n"],tag),1.)
        if g_>1: grow*=g_; say=(say+"; " if say else "")+STRONG
        mir=w=="l"; f=FL if mir else A(1,1,1); V=m["V"]*f; n=len(V); T=np.zeros((n,3)); near=m["near"]; want=np.where(m["fix"],1.,m["guide"]); got=np.zeros(n,bool); size=[]; order=[tag,*prefer]; who=np.full(n,-1); hosts=[]
        for j in np.unique(near[want>0]):
            nm=BN[j%len(BN)]; L_=j>=len(BN); sd=("l" if L_!=mir else "r") if SIDED[nm] else "r"; I=s.idx.get((nm,sd)); k=np.where((near==j)&(want>0))[0]
            if not I or (ignore and re.search(ignore,nm)) or (rebase and AXIAL(nm) and not any(b.tag==tag for b in I)): continue
            q=[b for t in order for b in I if b.tag==t] or I; q=[b for b in q if b.tag==q[0].tag] if q[0].tag in order else q; P=[b.put(V[k]) for b in q]
            if len(q)>1:
                full=len(MAN[nm].V); ds=np.stack([cKDTree(b.S).query(V[k])[0] for b in q],1) if any(len(b.S)<full for b in q) else np.zeros((len(k),len(q))); ds=ds+(np.array([.05 if not SIDED[nm] and abs(b.S[:,0].mean())>.004 and (b.S[:,0].mean()<0)!=(w=='r') else 0. for b in q]) if m['s'] else 0); c=ds.argmin(1) if ds.max()>1e-6 else np.full(len(k),s.pick(m,V[k],P,T,got,mir,q))
            else: c=np.zeros(len(k),int)
            T[k]=np.stack(P,1)[np.arange(len(k)),c]; got[k]=True
            for a in np.unique(c): size.append((abs(np.linalg.det(q[a].M))**(1/3),(c==a).sum())); hosts.append(q[a]); who[k[c==a]]=len(hosts)-1
        fx=m["fix"]; mis=fx&~got; moved=False
        if mis.any():
            bad=[BN[j%len(BN)] for j in np.unique(near[mis])]; hard=[b for b in bad if not AXIAL(b) and not (ignore and re.search(ignore,b))]; fr=np.isin(near,[i for i,b in enumerate(BN*2) if b in hard])&mis
            ends_ok=all((got&fx&(m["end"]==e)).any() or not hard for e in (1,2))
            if not hosts or fr.sum()>.35*fx.sum() or not ends_ok or s.axt is None: s.lost.append((m["n"],w,tag,sorted(set(bad))[:3])); return
            mis2=mis&~fr; k=np.where(mis2)[0]
            if len(k):
                o=np.where(got&fx)[0]; _,i=cKDTree(V[o]).query(V[k]); g=np.zeros((len(k),3))
                for h_ in np.unique(who[o[i]]): z=who[o[i]]==h_; g[z]=hosts[h_].put(V[k[z]])
                dd,ii=s.axt.query(g); T[k]=s.axv[ii]; got[k]=True; moved=True; far=np.quantile(dd,.8)
                if far>.30: s.lost.append((m["n"],w,tag,f"nearest hold {far:.2f} m away")); return
        W=np.where(got,want,0.); z=np.average([a for a,_ in size],weights=[b for _,b in size]); X=s.solve(m,V,T,W*np.where(fx,1e3,1.),np.where(got,who,-1),hosts,z); F=m["F"][:,::-1] if mir else m["F"]; vt=volume(V,F)*z**3*grow; X=s.strap(m,X,z,fx&got); X=s.taut(m,X,V,z,fx&got); X=[X:=s.taut(m,X,V,z,fx&got) for _ in range(3)][-1] if s.C.n in (6,14) and m["n"].startswith("Abdominal part of pec") else X; X=s.swell(m,X,F,vt,fx&got); X=s.clear(m,X,fx&got); X=s.swell(m,X,F,vt,fx&got); v=volume(X,F); v0=max(1e-9,volume(V,F)); k=(m["vol"]*z**3*grow)
        u=m["u"]; B=np.linspace(0,1,9); ln=[]
        for a,b in zip(B,B[1:]): q=(u>=a)&(u<=b); ln.append(X[q].mean(0) if q.any() else ln[-1] if ln else X[u<=b].mean(0) if (u<=b).any() else X.mean(0))
        e1,e2=fx&(m["end"]==1)&got,fx&(m["end"]==2)&got;
        if re.match("Vastus|Rectus fem",m["n"]): cap=e2&(near%len(BN)==BN.index("Patella")); e2=cap if cap.any() else e2          # the pull ends on the kneecap: averaged with the holds on the shin it would run through a bent knee
        ln=[X[e1].mean(0) if e1.any() else ln[0]]+ln[1:-1]+[X[e2].mean(0) if e2.any() else ln[-1]]
        if s.C.n==6 and re.match("Vastus|Rectus fem",m["n"]):         # its knees are bent so far that the middle of the muscle cuts the corner behind the joint. It pulls on the top of the kneecap, over the front of the thigh bone
            pt=[b for b in s.C.bones if b.name=="Patella"]; c=min((b.V.mean(0) for b in pt),key=lambda c: np.linalg.norm(c-ln[-1])); ln=[p for p in ln[:-1] if np.linalg.norm(p-c)>.055]+[c]
        l0=[V[(u>=a)&(u<=b)].mean(0) for a,b in zip(B,B[1:]) if ((u>=a)&(u<=b)).any()]; e_=m["E"]; w_=np.abs(np.einsum('ij,ij->i',unit_(m["V"][e_[:,0]]-m["V"][e_[:,1]]),m["dir"][e_[:,0]])); w_=(w_>.8)*np.linalg.norm(m["V"][e_[:,0]]-m["V"][e_[:,1]],axis=1); L0=max(.004,np.linalg.norm(np.diff(l0,axis=0),axis=1).sum()*z); L1=L0*(np.linalg.norm(X[e_[:,0]]-X[e_[:,1]],axis=1)*(w_>0)).sum()/max(1e-9,w_.sum()*z); fo=(m["force"] or SIGMA*1e4*m["vol"]/max(.02,.6*L0/z))*z*z*grow
        st="moved" if moved else "as is" if abs(z-1)<.06 and grow==1 else "resized"; note=say+("; " if say and moved else "")+("holds on to the nearest bone in place of one that is not there" if moved else "")
        o=Muscle(X,F,m["n"],"human",st,note,m["L"],np.array(ln),fo,k,w); o.stretch=L1/L0; o.vr=v/(v0*z**3); o.tag=tag; o.off=float(np.quantile(s.bt.query(X)[0]-m["d"]*z,.95)); o.host=[b for b in hosts]; b1=[who[(who>=0)&fx&(m["end"]==e)] for e in (1,2)]; o.ends=[hosts[np.bincount(b).argmax()] if len(b) else None for b in b1]; o.ends[1]=next((h_ for h_ in hosts if h_.name in ("Patella","Tibia")),o.ends[1]) if re.match("Vastus|Rectus fem",m["n"]) else o.ends[1];          # part of its tendon lies on the thigh bone, but the kneecap is what it pulls
        s.out.append(o); return o
    def pick(s,m,P0,P,T,got,mir,q):
        """which of several copies of a bone: the one that keeps the muscle closest to its own length"""
        g=got&m["fix"]
        if not g.any(): return 0
        c0=(m["V"][g]*(FL if mir else A(1,1,1))).mean(0); c1=T[g].mean(0); d0=np.linalg.norm(P0.mean(0)-c0); return int(np.argmin([abs(np.linalg.norm(p.mean(0)-c1)-d0) for p in P]))
    def solve(s,m,V,T,W,who,hosts,z):
        """each point follows a smooth mix of the bones the muscle holds on to, turning about the joints between them; then what is left over is spread, and the volume put back"""
        n,L,k=len(V),m["Lap"],len(hosts); on=who>=0; lu=splu((L+sp.diags(np.where(on,W,0)+1e-9)).tocsc()); w=lu.solve(np.stack([np.where(on&(who==j),W,0) for j in range(k)],1)); w=np.clip(w,0,None); o=w.sum(1)<1e-6; w[o]=w[~o].mean(0); w/=np.maximum(1e-12,w.sum(1))[:,None]
        c=V.mean(0); e=1e-4; Q=np.zeros((n,k,4)); D=np.zeros((n,k,4)); S=np.zeros((n,3,3)); U=[]
        for j,b in enumerate(hosts):
            P=b.put(V); J_=np.stack([(b.put(V+e*np.eye(3)[i])-P)/e for i in range(3)],2); u,sg,vt=np.linalg.svd(J_); d=np.ones((n,3)); d[:,2]=np.sign(np.linalg.det(u@vt)); R=(u*d[:,None,:])@vt; s_=np.einsum("nij,nj,njk->nik",np.swapaxes(vt,1,2),sg*d,vt); S+=w[:,j,None,None]*s_; t=P-np.einsum("nij,nj->ni",R@s_,V-c); q=Rotation.from_matrix(R).as_quat(); Q[:,j]=q; U.append(t)
        r=Q[:,int(w.sum(0).argmax())]; f=np.where(np.einsum("nki,ni->nk",Q,r)<0,-1,1)[:,:,None]; Q*=f
        for j in range(k): t,q=U[j],Q[:,j]; D[:,j]=.5*np.c_[t*q[:,3:]+np.cross(t,q[:,:3]),-(t*q[:,:3]).sum(1)]
        q=(w[:,:,None]*Q).sum(1); d=(w[:,:,None]*D).sum(1); l=np.linalg.norm(q,axis=1)[:,None]; q/=l; d/=l; t=2*(d[:,:3]*q[:,3:]-q[:,:3]*d[:,3:]+np.cross(q[:,:3],d[:,:3])); X=Rotation.from_quat(q).apply(np.einsum("nij,nj->ni",S,V-c))+t
        h_=W>1; lu=splu((L+sp.diags(np.where(h_,W,1e-4))).tocsc()); return X+lu.solve(np.where(h_[:,None],(T-X)*W[:,None],0))
    def strap(s,m,X,z,hold,slack=.005,rounds=5):
        """tendons are strapped down: nothing lies further from bone than it does in a standing human"""
        S=splu((m["Lap"]*3+sp.eye(len(X))).tocsc())
        for _ in range(rounds):
            d,i=s.bt.query(X); x=d-(m["d"]*z+slack)*1.05; bad=(x>0)&~hold
            if not bad.any(): break
            X=X+np.where(hold[:,None],0,S.solve(np.where(bad[:,None],(s.bv[i]-X)*(x/np.maximum(d,1e-9))[:,None],0)))
        return X
    def taut(s,m,X,V,z,hold,k=15,free=.010):
        """a muscle pulls straight: one that has come to sag further than on a standing person is drawn tight between its ends, round the bones in its way, and its cross-section gathered back to size.
        Not for the hand and foot muscles, whose tendons really are tied down at wrist and ankle"""
        if rank(m["key"]) in (7,9): return X
        u=m["u"]; B=np.linspace(.03,.97,k); G=np.exp(-((u[:,None]-B)/.045)**2)+1e-9; G/=G.sum(0); C0,C=(G.T@V)*1.,G.T@X; r=lambda Q,c: np.sqrt((G*((Q[:,None]-c[None])**2).sum(2)).sum(0)); R0,R=r(V,C0)*z,r(X,C)
        def bow(c): t=unit(c[-1]-c[0]); d=c-c[0]; return np.linalg.norm(d-(d@t)[:,None]*t,axis=1).max()
        x=bow(C)-bow(C0)*z; a=1. if m["n"]=="Latissimus dorsi" and s.C.n in (6,14) else float(np.clip(x/free-1,0,1))          # there the arms are past the head and this muscle folds
        if a<=0: return X
        if m["n"]=="Gluteus maximus" or R0.max()>.17*np.linalg.norm(np.diff(C0,axis=0),axis=1).sum()*z: return X+a*(s.sheet(m,X,V,z,hold)-X)
        d0=_tree.query(C0)[0]*z; room=np.minimum(d0,R0)*.9; most=d0*1.15+.006+(m["n"].startswith("Abdominal part of pec") and s.C.n in (6,14)); P=C.copy(); L0=np.linalg.norm(np.diff(C0,axis=0),axis=1).sum()*z
        for _ in range(400):
            Q=P.copy(); Q[1:-1]=.5*P[1:-1]+.25*(P[:-2]+P[2:]); d,i=s.bt.query(Q); n=((Q-s.bv[i])*s.bn[i]).sum(1); bad=(n<room)&(d<.05); bad[[0,-1]]=False; Q[bad]+=s.bn[i[bad]]*(room-n)[bad][:,None]*.7; d,i=s.kin.query(Q); loose=d>most; loose[[0,-1]]=False; Q[loose]+=((s.kv[i]-Q)*((d-most)/np.maximum(d,1e-9))[:,None]*.5)[loose]
            if np.abs(Q-P).max()<2e-5: break
            P=Q
        L1=np.linalg.norm(np.diff(P,axis=0),axis=1).sum(); f=np.minimum(1,R0*np.sqrt(np.clip(L0/L1,.4,1.6))/np.maximum(R,1e-6)); W=np.exp(-((u[:,None]-B)/.045)**2)+1e-9; W/=W.sum(1)[:,None]; c,p,g=W@C,W@P,(W@f)[:,None]; D=a*(p+(X-c)*g-X); S=splu((m["Lap"]*1.5+sp.diags(np.where(hold,200.,1.))).tocsc()); return X+np.where(hold[:,None],0,S.solve(np.where(hold[:,None],0,D)))
    def sheet(s,m,X,V,z,hold):
        """the same for a broad muscle: every fibre by itself drawn straight between its ends where it hangs free; what lies on bone stays"""
        E=m["E"]; e=V[E[:,1]]-V[E[:,0]]; l=np.linalg.norm(e,axis=1); q=np.abs(np.einsum("ij,ij->i",e/np.maximum(l,1e-9)[:,None],m["dir"][E[:,0]]))**6+.03; q/=np.maximum(l,.002); n=len(V); W=sp.coo_matrix((np.r_[q,q],(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),(n,n)).tocsr(); A_=sp.diags(np.asarray(W.sum(1)).ravel())-W; k=q.mean()
        for _ in range(3):
            d,i=s.bt.query(X); stay=np.where(hold,1e3,np.where(((X-s.bv[i])*s.bn[i]).sum(1)<.004,5,.02+.6*(1-np.clip(d/.03,0,1))))*k; Y_=splu((A_+sp.diags(stay)).tocsc()).solve(stay[:,None]*X); D=splu((m["Lap"]*6+sp.eye(n)).tocsc()).solve(np.where(hold[:,None],0,Y_-X)); X=X+np.where(hold[:,None],0,D)
        if m["n"]=="Latissimus dorsi" and s.C.n in (6,14):                  # its free edge: only the ends count
            d,_=s.bt.query(X); o=hold*50.+np.exp(-(d/.012)**2)*.3+.002; Y_=splu((m["Lap"]+sp.diags(o)).tocsc()).solve(o[:,None]*X); X=np.where(hold[:,None],X,Y_)
        e_=np.linalg.norm(X[E[:,0]]-X[E[:,1]],axis=1)/np.maximum(l*z,1e-6); g=np.zeros(n); c=np.zeros(n); [(np.add.at(g,E[:,i],e_),np.add.at(c,E[:,i],1)) for i in (0,1)]; torn=np.clip((g/np.maximum(c,1)-1.25)/.5,0,1); L_=m["Lap"]          # where it is drawn out most it creases: smoothed, the holds too, all but the outermost
        torn=splu((L_*4+sp.eye(n)).tocsc()).solve(torn); keep=np.where(hold,3.,.12)/(1e-3+np.clip(torn,.02,1)); X=splu((L_+sp.diags(keep)).tocsc()).solve(keep[:,None]*X); return X
    def swell(s,m,X,F,vol,hold):
        """back to its own volume by thickening or thinning"""
        for _ in range(3):
            f=np.cross(X[F[:,1]]-X[F[:,0]],X[F[:,2]]-X[F[:,0]])*.5; g=np.einsum("ij,ij->i",X[F[:,0]],np.cross(X[F[:,1]],X[F[:,2]])).sum()/6; n=np.zeros_like(X); [np.add.at(n,F[:,k],f) for k in range(3)]; n=unit_(n)*np.sign(g); d=np.clip((vol-abs(g))/max(1e-9,np.linalg.norm(f,axis=1).sum()),-.004,.006); X=X+n*d*np.where(hold,.2,1)[:,None]
        return X
    def clear(s,m,X,hold,gap=.0015,rounds=4):
        """push the muscle out of the bones, smoothly"""
        n=len(X); S=splu((m["Lap"]*2+sp.eye(n)).tocsc())
        for _ in range(rounds):
            d,i=s.bt.query(X); p=((X-s.bv[i])*s.bn[i]).sum(1); bad=(p<gap)&(d<.022)&~hold
            if not bad.any(): break
            u=np.zeros((n,3)); u[bad]=s.bn[i[bad]]*(gap-p[bad])[:,None]; w=S.solve(u); X=X+np.where(hold[:,None],0,np.where(bad[:,None],.6*u+.4*w,w))
        return X
    # ---- spindles along a line
    def strand(s,P,vol=None,area=None,name="",src="new",state="new",note="",layer=1,force=None,flat=1.,wide=None,tendon=(.12,.12),fibre=None,n=12,side="r",ends=None,out=True,smooth=True):
        """P: places it runs through. vol in litres or area in square centimetres at the thickest place"""
        P=A([list(p) for p in P]); keep=[0]+[i for i in range(1,len(P)) if np.linalg.norm(P[i]-P[i-1])>.004]; P=P[keep]
        if len(P)<2: return
        from scipy.interpolate import PchipInterpolator; u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; t=np.linspace(0,1,max(14,min(60,int(u[-1]/.018)))); Q=PchipInterpolator(u,P)(t*u[-1]) if len(P)>2 else P[0]+(P[1]-P[0])*t[:,None]; L=np.linalg.norm(np.diff(Q,axis=0),axis=1).sum(); a,b=tendon; x=np.clip((t-a)/max(.05,1-a-b),0,1); belly=np.sin(np.pi*x)**.75; mean=np.trapezoid(belly,t)
        A0=area*1e-4 if area else vol*1e-3/(L*mean); v0=A0*L*mean; flat=max(flat,min(3.5,np.sqrt(A0/np.pi)/(.07*L))) if not area else flat; A0=min(A0,np.pi*(.15*L)**2) if not area else A0; r=np.sqrt(A0*np.maximum(belly,.035)/np.pi); q=np.sqrt(flat); T=np.gradient(Q,axis=0); w=A(wide if wide is not None else (1,0,0)); fr=None; V=[]
        for p,tt,rr in zip(Q,T,r):
            f=frame(tt,w if fr is None or wide is not None else fr); fr=f[:,1]; g=min(1,rr/np.sqrt(A0/np.pi)*1.6); q1=1+(q-1)*g; V+=[p+rr*(q1*np.cos(c)*f[:,1]+np.sin(c)*f[:,2]/q1) for c in 2*np.pi*np.arange(n)/n]
        k=len(Q); F=[(i*n+j,i*n+(j+1)%n,(i+1)*n+j) for i in range(k-1) for j in range(n)]+[(i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(k-1) for j in range(n)]+[(0,j+1,j) for j in range(1,n-1)]+[((k-1)*n,(k-1)*n+j,(k-1)*n+j+1) for j in range(1,n-1)]; V=A(V)
        if out: V=s.push(V,k,n)
        c=V.reshape(k,n,3).mean(1); v=v0; m=Muscle(V,F,name,src,state,note,layer,c,force if force else SIGMA*1e4*v/(fibre or .6*L*(1-a-b)),v,side,ends); m.stretch=1; m.vr=1; m.host=[]; m.tag=""; s.out.append(m); return m
    def push(s,V,k,n,gap=.002,rounds=5):
        R=V.reshape(k,n,3).copy(); w=np.clip(np.minimum(np.arange(k),np.arange(k)[::-1])/3.,0,1)[:,None]
        for _ in range(rounds):
            d,i=s.bt.query(R.reshape(-1,3)); p=((R.reshape(-1,3)-s.bv[i])*s.bn[i]).sum(1); u=(np.where((p<gap)&(d<.02),gap-p,0)[:,None]*s.bn[i]).reshape(k,n,3); c=u[np.arange(k),np.linalg.norm(u,axis=2).argmax(1)]*w; c=np.stack([np.convolve(np.pad(c[:,j],2,mode="edge"),[.1,.2,.4,.2,.1],"valid") for j in range(3)],1); R=R+c[:,None]*w[:,None]
            if np.abs(c).max()<5e-4: break
        return R.reshape(-1,3)
    # ---- the sheets between ribs, for cages that are not a person's
    def between(s,chain,lo=.10,hi=.97,skip=(),say="new: joins two ribs that are not neighbours in a person",only=None):
        R=[d for d in chain if "tip" in d]
        for a,b in zip(R,R[1:]):
            if only is not None and not only(a,b): continue
            for w in a["head"]:
                if w not in b["head"]: continue
                Pa,Pb=[ribat(d,w)+s.C.lift for d in (a,b)]; k=len(Pa); t=np.linspace(lo,hi,18); g=lambda P: np.stack([np.interp(t*(k-1),np.arange(k),P[:,i]) for i in range(3)],1); p,q=g(Pa),g(Pb); c=.5*(p+q); d=q-p; e=.004*d/np.maximum(1e-9,np.linalg.norm(d,axis=1))[:,None]; p,q=p+e,q-e; o=np.cross(np.gradient(c,axis=0),d); o/=np.maximum(1e-9,np.linalg.norm(o,axis=1))[:,None]; o*=.0022; G=np.stack([p+o,.5*(p+q)+o*1.2,q+o,q-o,.5*(p+q)-o*1.2,p-o],1); m,n=G.shape[:2]; V=G.reshape(-1,3); F=[(i*n+j,i*n+(j+1)%n,(i+1)*n+j) for i in range(m-1) for j in range(n)]+[(i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(m-1) for j in range(n)]+[(0,j+1,j) for j in range(1,n-1)]+[((m-1)*n,(m-1)*n+j,(m-1)*n+j+1) for j in range(1,n-1)]
                v=volume(V,np.array(F)); gap_=np.linalg.norm(d,axis=1).mean(); M=Muscle(V,F,"Sheet between ribs","new","new",say,3,A([p.mean(0),q.mean(0)]),SIGMA*1e4*v/max(.01,gap_),v,w); M.stretch=M.vr=1; M.host=[]; M.tag=""; s.out.append(M)
    def slips(s,chain,cols,step=2,say="new",size=None,src="new"):
        """overlapping slips along the back. cols: (name, first sideways, first back, last sideways, last back in metres at a person's size, how many bones long, square cm, layer)"""
        off=lambda d,x,b,w: d["p"]+s.C.lift+d["s"]*(np.cross(d["v"],d["t"])*(x*(1 if w=="r" else -1)*-1 if False else 0)+unit(np.cross(d["t"],d["v"]))*x*(-1 if w=="r" else 1)-d["v"]*b); n=len(chain)
        for nm,x0,b0,x1,b1,span,ar,lay in cols:
            for i in range(0,n-2,step):
                j=min(n-1,i+span)
                if j-i<2: continue
                for w in "rl":
                    ids=np.unique(np.linspace(i,j,max(3,(j-i)//2+1)).astype(int)); P=[off(chain[k],np.interp(k,[i,j],[x0,x1]),np.interp(k,[i,j],[b0,b1])+.004*np.sin(np.pi*(k-i)/(j-i)),w) for k in ids]; z=np.mean([chain[k]["s"] for k in ids]); s.strand(P,area=ar*z*z*(size(np.mean(ids)/n) if size else 1),name=nm,note=say,layer=lay,flat=1.6,wide=-chain[(i+j)//2]["v"],tendon=(.05,.25),side=w,src=src,n=8,out=False)
_RL={}
def ribline(no,w):
    """the middle line of a rib from its head to its tip, 24 places"""
    if no not in _RL:
        V=MAN[RIB(no)].V; h_,t_=MARK[f"rib{no}"],MARK[f"tip{no}"]; c=.5*(h_+t_); c=A(c[0]*.25,c[1],c[2]); a=np.arctan2(-(V[:,0]-c[0]),-(V[:,2]-c[2])); a0=np.arctan2(-(h_[0]-c[0]),-(h_[2]-c[2])); a1=np.arctan2(-(t_[0]-c[0]),-(t_[2]-c[2])); a1=a1 if a1>a0 else a1+2*np.pi; a=np.where(a<a0-.35,a+2*np.pi,a); B=np.linspace(a0,a1,24); L=[]
        for b in B: d=np.abs(a-b); k=d<max(.09,np.sort(d)[min(5,len(d)-1)]); L.append(V[k].mean(0))
        L=A(L); L[1:-1]=.25*L[:-2]+.5*L[1:-1]+.25*L[2:]; _RL[no]=L
    return _RL[no]*(FL if w=="l" else 1)
def ribat(d,w):
    """the middle line of the rib on this back bone, where it is now (before the body is lifted on to the floor)"""
    return d["line"][w] if "line" in d else (ribline(d["no"],w)-d["c"])@d["M"].T+d["p"]
# ---- lines of pull of the other animals
OMASS={}
def _ost():
    off={}; s=OSPEC
    for g in s["segments"]: off[g["name"]]=(off[g["parent"]] if g["parent"] else np.zeros(3))+A(g["pos_m"])
    v=lambda x: x["v"] if isinstance(x,dict) else x; cab={c:(m["name"],v(m["mass_kg"])*78.6/105,len(m["cables"])) for m in s["muscle_shapes"] for c in m["cables"]}; T=lambda p: A(p[1],p[2],p[0]); out=[]
    for m in s["muscles"]:
        P=[(p["segment"],T(off[p["segment"]]+A(p["pos_m"]))) for p in m["path"] if p.get("segment")]; out.append(dict(n=m["name"],full=m.get("anatomical_name",m["name"]),P=P,force=v(m.get("peak_force_N",0)) or 0,fib=v(m.get("fibre_length_m",0)) or 0,mass=(cab[m["name"]][1]/cab[m["name"]][2]) if m["name"] in cab else None))
    return out
OSTM=_ost()
def _greyhound():
    f=glob.glob(HERE+"/../godot/tmp/bones/greyhound/*/*Nominal.osim")[0]; r=ET.parse(f).getroot(); O=dict(Body=np.zeros(3)); O["Thigh"]=A(-.02179143,.03598182,-.0810486); O["Shank"]=O["Thigh"]+[.00167498,.01187438,-.1855383]; O["Foot"]=O["Shank"]+[.00196232,-.0151506,-.197942]; raw=O["Thigh"]; fl=np.sign(DOG[1]["hip"][0])*np.sign(raw[1]); T=lambda p: A(p[1]*fl,p[2],p[0]); full=dict(GMed="gluteus medius",GInt="gluteus minimus",GSup="gluteus superficialis",AddMag="adductor magnus",Pect="pectineus",Sart="sartorius, front part",Sart2="sartorius, back part",VL="vastus lateralis",VM="vastus medialis",RF="rectus femoris",TFL1="tensor fasciae latae",IP="iliopsoas",Gra="gracilis",ST="semitendinosus",SM="semimembranosus",BF1="biceps femoris, front part",BF2="biceps femoris, back part",FDS="superficial toe flexor",GasL="gastrocnemius, outer head",GasM="gastrocnemius, inner head",TibCran="tibialis cranialis",ExtDigLong="long toe extensor",FDP="deep toe flexor",PerLong="fibularis longus"); out=[]
    for m in r.iter():
        if not m.tag.endswith("Muscle") or not m.get("name") or m.get("name")=="default": continue
        P=[((p.findtext("body") or "").strip(),A([float(x) for x in p.findtext("location").split()])) for p in m.iter() if p.tag.endswith("PathPoint")]; F=float(m.findtext("max_isometric_force")); l=float(m.findtext("optimal_fiber_length")); out.append(dict(n=m.get("name"),full=full.get(m.get("name"),m.get("name")),P=[(b,T(O[b]+q)) for b,q in P],force=F,fib=l,vol=F/SIGMA*1e-4*max(l,.03)*1000))
    return out
DOGM=_greyhound()
def _horse():
    s=json.load(open(LIB+"/anatomy/species/horse_model/species.json",encoding="utf8")); v=lambda x: x["v"] if isinstance(x,dict) else x; off={}
    for g in s["segments"]: off[g["name"]]=(off[g["parent"]] if g["parent"] else np.zeros(3))+A(g["pos_m"])
    T=lambda p: A(-p[2],p[1],p[0]); return [dict(n=m["name"],full=(m.get("note") or "").split("drawn along ")[-1].rstrip(".") or m["name"],P=[(p["segment"],T(off[p["segment"]]+A(p["pos_m"]))) for p in m["path"]],force=m["peak_force_N"],fib=v(m["fibre_length_m"]),vol=v(m["mass_kg"])/1.06) for m in s["muscles"]],{k:T(p) for k,p in off.items()}
HORSEM,HJ=_horse()
