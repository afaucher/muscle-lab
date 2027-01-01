"""Real bones of several animals, loose, and the tools to set them up as one skeleton.
Axes: x to the creature's left, y up, z the way it faces; metres. Every bone remembers which animal it came from (src) and
what was done to it (state): as it is, resized or bent, or newly made because no animal we have has it."""
import numpy as np,json,re,os,glob,zipfile,io,xml.etree.ElementTree as ET
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.environ.get("MUSCLELAB_ROOT") or next(d for d in (HERE+"/..",HERE+"/../../../..") if os.path.exists(d+"/atlas/atlas.json")); LIB=os.environ.get("MUSCLELAB_ANATOMY",HERE+"/../../anatomy-library-33ada4")
A=lambda *a: np.array(a[0] if len(a)==1 else a,float); unit=lambda v: np.asarray(v,float)/max(1e-12,np.linalg.norm(v)); X,Y,Z=np.eye(3)
FL=A(-1,1,1)
def rot(ax,deg):
    a=unit(ax); t=np.radians(deg); K=A([[0,-a[2],a[1]],[a[2],0,-a[0]],[-a[1],a[0],0]]); return np.eye(3)+np.sin(t)*K+(1-np.cos(t))*K@K
def frame(along,pole):
    """axes: along, the part of pole square to it, and across"""
    a=unit(along); b=np.asarray(pole,float); b=b-a*(a@b); b=unit(b) if np.linalg.norm(b)>1e-6 else unit(np.cross(a,[.3,.5,.8])); return np.c_[a,b,np.cross(a,b)]
def ball(P):
    """centre and radius of the ball that best fits these points"""
    s=np.linalg.lstsq(np.c_[2*P,np.ones(len(P))],(P**2).sum(1),rcond=None)[0]; return s[:3],np.sqrt(s[3]+s[:3]@s[:3])
class Bone:
    side="r"; M=t=S=warp=None; tag=""                                   # M, t: how it was moved from its own place; S: its points there; warp: a twist on top
    def __init__(s,V,F,src,name,state="as is",note=""): s.V,s.F,s.src,s.name,s.state,s.note=np.asarray(V,float),np.asarray(F,int),src,name,state,note
    def put(s,P):
        """where something that sat at P beside this bone in its own animal is now"""
        q=np.atleast_2d(P)@s.M.T+s.t; return s.warp(q)+s.lift if s.warp else q+s.lift
    lift=np.zeros(3)
    def to(s,V,state=None,note=None,flip=False): o=Bone(V,s.F[:,::-1] if flip else s.F,s.src,s.name,state or s.state,s.note if note is None else note); o.side=s.side; return o
def thin(V,F,n):
    if len(F)<=n: return V,F
    import fast_simplification as fs; v,f=fs.simplify(np.asarray(V,"f4"),np.asarray(F,"i4"),1-n/len(F)); return v.astype(float),f
def ply(p):
    b=open(p,"rb").read(); i=b.index(b"end_header")+11; h=b[:i].decode("latin1"); assert "little" in h,p; nv=int(re.search(r"element vertex (\d+)",h)[1]); nf=int(re.search(r"element face (\d+)",h)[1]); vh=h.split("element vertex")[1].split("element")[0]; T=dict(float="f4",float32="f4",double="f8",uchar="u1",uint8="u1",int="i4",uint="u4",int32="i4",uint32="u4")
    d=np.dtype([(n,"<"+T[t]) for t,n in re.findall(r"property (\w+) (\w+)",vh)]); v=np.frombuffer(b,d,nv,i); q=re.search(r"property list (\w+) (\w+)",h); fd=np.dtype([("n",T[q[1]]),("i","<"+T[q[2]],3)]); f=np.frombuffer(b,fd,nf,i+nv*d.itemsize); return np.c_[v["x"],v["y"],v["z"]].astype(float),f["i"].astype(int)
def vtp(p):
    r=ET.parse(p).getroot(); g=lambda e: np.array(e.text.split(),float); pc=next(r.iter("Points")); v=g(next(pc.iter("DataArray"))).reshape(-1,3); po=next(r.iter("Polys")); d={a.get("Name"):g(a).astype(int) for a in po.iter("DataArray")}; F=[]; a=0
    for o in d["offsets"]: c=d["connectivity"][a:o]; F+=[(c[0],c[k],c[k+1]) for k in range(1,len(c)-1)]; a=o
    return v,np.array(F)
def obj(p):
    v,f=[],[]
    for l in open(p):
        if l.startswith("v "): v.append([float(x) for x in l.split()[1:4]])
        elif l.startswith("f "): c=[int(t.split("/")[0])-1 for t in l.split()[1:]]; f+=[(c[0],c[k],c[k+1]) for k in range(1,len(c)-1)]
    return A(v),np.array(f)
# ---- man: every bone by itself (Z-Anatomy), standing. Kept: the right side; the left is its mirror image
NUM=["First","Second","Third","Fourth","Fifth","Sixth","Seventh","Eighth","Ninth","Tenth","Eleventh","Twelfth"]
def _man():
    R=ROOT+"/atlas/"; J=json.load(open(R+"atlas.json",encoding="utf8")); V=np.fromfile(R+"v.bin","<i2").reshape(-1,3)/16000; F=np.fromfile(R+"f.bin","<u4").reshape(-1,3); H={}; S={}
    for b in J["bones"]:
        a,n,f,k=b["g"]; v=V[a:a+n]; v=np.c_[v[:,0],v[:,2],-v[:,1]]; H[b["n"]]=Bone(v,F[f:f+k].astype(int)-(a if F[f:f+k].min()>=a else 0),"human",b["n"]); S[b["n"]]=b["s"]
    return H,S
MAN,SIDED=_man()
def h(n,side="r"):
    b=MAN[n]
    if side=="r" or not SIDED[n]: return b
    o=b.to(b.V*FL,flip=True); o.side="l"; return o
VERT=[f"Vertebra L{i}" for i in (5,4,3,2,1)]+[f"Vertebra T{i}" for i in range(12,0,-1)]+[f"Vertebra C{i}" for i in (7,6,5,4,3)]+["Axis (C2)","Atlas (C1)"]
RIB=lambda i: NUM[i-1]+" rib"; CART=lambda i: "Costal cartilage of "+NUM[i-1].lower()+" rib"
SKULL=[n for n in MAN if any(w in n for w in ("Parietal","Frontal","Occipital","Sphenoid","Temporal","Ethmoid","Nasal bone","Lacrimal","Maxilla","Palatine","Zygomatic","Upper","concha","Vomer"))]; JAW=["Mandible"]+[n for n in MAN if n.startswith("Lower ")]
CARPAL=[n+" bone" for n in ("Scaphoid","Lunate","Triquetrum","Pisiform","Trapezium","Trapezoid","Capitate","Hamate")]; TARSAL=["Talus","Calcaneus","Navicular bone","Cuboid bone","Medial cuneiform bone","Intermediate cuneiform bone","Lateral cuneiform bone"]
FING=[[f"{NUM[k]} metacarpal bone"]+[f"{p} phalanx of {NUM[k].lower()} finger of hand" for p in (("Proximal","Distal") if k==0 else ("Proximal","Middle","Distal"))] for k in range(5)]
TOE=[[f"{NUM[k]} metatarsal bone"]+[f"{p} phalanx of {NUM[k].lower()} finger of foot" for p in (("Proximal","Distal") if k==0 else ("Proximal","Middle","Distal"))] for k in range(5)]
end=lambda V,ax,q,far=True: V[(V@ax)>=np.quantile(V@ax,1-q)].mean(0) if far else V[(V@ax)<=np.quantile(V@ax,q)].mean(0)
def _marks():
    """joint centres of the right side, read off the bone surfaces"""
    M={}; f=MAN["Femur"].V; top=f[(f[:,1]>np.quantile(f[:,1],.80))]; c=top[top[:,0]>np.quantile(top[:,0],.55)]; M["hip"],M["hip_r"]=ball(c[c[:,1]>c[:,1].max()-.045]); lo=f[f[:,1]<f[:,1].min()+.045]; M["knee"]=.5*(lo.min(0)+lo.max(0)); t=MAN["Talus"].V; M["ankle"]=A(.5*(t[:,0].min()+t[:,0].max()),t[:,1].max()-.012,.5*(t[:,2].min()+t[:,2].max())-.004)
    u=MAN["Humerus"].V; top=u[u[:,1]>u[:,1].max()-.045]; c=top[top[:,0]>np.median(top[:,0])]; M["shoulder"],M["shoulder_r"]=ball(c); lo=u[u[:,1]<u[:,1].min()+.022]; M["elbow"]=.5*(lo.min(0)+lo.max(0)); w=np.vstack([MAN[CARPAL[0]].V,MAN[CARPAL[1]].V]); M["wrist"]=end(w,Y,.1)
    for k in range(5):
        P=[MAN[n].V for n in FING[k]]; ax=unit(P[-1].mean(0)-P[0].mean(0)); M[f"f{k}"]=[end(P[0],ax,.08,False)]+[.5*(end(a,ax,.08)+end(b,ax,.08,False)) for a,b in zip(P,P[1:])]+[end(P[-1],ax,.05)]
        P=[MAN[n].V for n in TOE[k]]; ax=unit(P[-1].mean(0)-P[0].mean(0)); M[f"t{k}"]=[end(P[0],ax,.08,False)]+[.5*(end(a,ax,.08)+end(b,ax,.08,False)) for a,b in zip(P,P[1:])]+[end(P[-1],ax,.05)]
    s=MAN["Clavicle"].V; M["sc"]=end(s,X,.05); M["ac"]=end(s,-X,.05); m=MAN["Mandible"].V; r=m[m[:,0]<-.03]; M["tmj"]=end(r,Y,.04); M["tmj"][0]=0
    for n in VERT:                                                     # the middle of the block of the vertebra: in front of the canal
        v=MAN[n].V; mid=v[np.abs(v[:,0])<.012]; z=mid[:,2]; front=z.max(); body=mid[z>front-(.030 if " L" in n else .024 if " T" in n else .014)]; M[n]=A(0,.5*(body[:,1].min()+body[:,1].max()),.5*(body[:,2].min()+body[:,2].max()))
    M["Atlas (C1)"]=A(0,M["Atlas (C1)"][1],M["Axis (C2)"][2]-.002); o=MAN["Occipital bone"].V; M["occiput"]=M["Atlas (C1)"]+[0,.012,.002]; M["sacrum"]=end(MAN["Sacrum"].V,Y,.12)+[0,0,.0]; M["sacrum"][0]=0
    for i in range(1,13): r=MAN[RIB(i)].V; M[f"rib{i}"]=r[np.argmin(np.abs(r[:,0])+.6*np.abs(r[:,1]-M[f"Vertebra T{i}"][1]))]; M[f"tip{i}"]=end(r,unit(A(.25,-.35,1)),.02)
    return M
MARK=_marks()
def mk(n,side="r"): m=MARK[n]; return (A(m)*FL if side=="l" else A(m))
# ---- the others, each limb's bones in one common place with the joints known
def _ostrich():
    D=LIB+"/anatomy/species/ostrich/"; s=json.load(open(D+"species.json",encoding="utf8")); P={}; O={}; T=lambda v: np.c_[v[:,1],v[:,2],v[:,0]]
    for g in s["segments"]:
        P[g["name"]]=(P[g["parent"]] if g["parent"] else np.zeros(3))+A(g["pos_m"]); lim=dict(skull=9000,ribcage=5000,pelvis=4000)
        for f in g["meshes"]:
            n=os.path.basename(f)[:-4]; v,t=ply(D+f); v,t=thin(v+P[g["name"]],t,lim.get(n,1300)); O[n]=Bone(T(v),t,"ostrich",n)
    return O,{k:A(v[1],v[2],v[0]) for k,v in P.items()},s
OST,OJ,OSPEC=_ostrich()
def _dog():
    D=glob.glob(HERE+"/../godot/tmp/bones/greyhound/*/Geometry/")[0]; J=dict(hip=A(-.02179143,.03598182,-.0810486)); J["knee"]=J["hip"]+[.00167498,.01187438,-.1855383]; J["ankle"]=J["knee"]+[.00196232,-.0151506,-.197942]; O={}
    for n,o,k in (("PelvisTail",A(0,0,0),.81),("Femur",J["hip"],1),("Patella",J["hip"],.89),("TibFib",J["knee"],.76),("Tarsals",J["ankle"],1),("Toes",J["ankle"],.78)): v,f=vtp(D+n+".vtp"); v,f=thin(v*k+o,f,3500 if n=="PelvisTail" else 1500); O[n]=(v,f)
    return O,J
def _set(src,parts,joints,limits={}):
    """a limb set: groups of bones and the joints between them, right side"""
    return dict(src=src,parts=parts,j=joints)
def _chimp():
    D=glob.glob(HERE+"/../godot/tmp/bones/sellers_chimp/**/Bone Segments/",recursive=True)[-1]; T=lambda v: np.c_[v[:,1],v[:,2],v[:,0]]; P={}
    for n in ("Arm","Forearm","Hand","Thigh","Shank","Foot"): v,f=obj(D+"Left"+n+".obj"); v,f=thin(v,f,2600 if n in("Hand","Foot") else 1500); P[n]=Bone(T(v)*FL,f[:,::-1],"chimpanzee",{"Arm":"Humerus","Forearm":"Radius and ulna","Hand":"Hand","Thigh":"Femur","Shank":"Tibia and fibula","Foot":"Foot"}[n])
    a,b,c=P["Arm"].V,P["Forearm"].V,P["Hand"].V; e=.5*(end(a,-Y,.05)+end(b,Y,.10)); w=.5*(end(b,-Y,.04)+end(c,Y,.05)); up=a[a[:,1]>a[:,1].max()-.035]; return P,dict(shoulder=ball(up[up[:,0]>np.median(up[:,0])])[0],elbow=e,wrist=w)
CH,CHJ=_chimp()
def _gorilla(n,man_):
    """one gorilla bone turned to lie as the human one does: same shape, own size"""
    f=LIB+"/anatomy/bones/mountain_gorilla/"+n+"_r.ply"; v,t=ply(f); v=v*(1 if np.ptp(v,axis=0).max()<3 else .001); G=MAN[man_].V; from scipy.spatial import cKDTree
    c=v.mean(0); g=G.mean(0); a=np.linalg.svd(v-c,full_matrices=False)[2]; b=np.linalg.svd(G-g,full_matrices=False)[2]; s0=np.ptp((v-c)@a[0])/np.ptp((G-g)@b[0]); best=None; tr=cKDTree((G-g)*s0); p=(v-c)[::max(1,len(v)//900)]; B=b.copy(); B[2]*=np.sign(np.linalg.det(B)); a[2]*=np.sign(np.linalg.det(a))
    for flip in (0,1):
        for r in range(0,360,20):
            R=B.T@(np.diag([1,1,1.]) if not flip else np.diag([-1,-1,1.]))@rot(X,r)@a; o=np.zeros(3)
            for _ in range(12): q=p@R.T+o; d,i=tr.query(q); y=((G-g)*s0)[i]; U,_,W=np.linalg.svd((p-p.mean(0)).T@(y-y.mean(0))); D=np.diag([1,1,np.sign(np.linalg.det(W.T@U.T))]); R=W.T@D@U.T; o=y.mean(0)-R@p.mean(0)
            e=np.mean(d**2)
            if best is None or e<best[0]: best=(e,R,o)
    _,R,o=best; v,t=thin(v,t,2200); return Bone((v-c)@R.T+o,t,"gorilla",man_),s0,g
def gorilla_arm():
    """humerus, radius and ulna with joints at the matching places of the human bones"""
    B={}; J={}
    for n,m in (("humerus","Humerus"),("radius","Radius"),("ulna","Ulna")): B[n],s,g=_gorilla(n,m); J[n]=lambda p,s=s,g=g: (A(p)-g)*s
    return B,J
def tube(P,r,flat=1.,wide=(1,0,0),n=10,name="",note="",smooth_=True):
    """a new piece: a rod along these points"""
    P=A([list(p) for p in P])
    if smooth_ and len(P)>2: from scipy.interpolate import CubicSpline; u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; t=np.linspace(0,u[-1],max(8,3*len(P))); r=np.interp(t,u,np.broadcast_to(r,len(P))); P=CubicSpline(u,P)(t)
    r=np.broadcast_to(r,len(P)); T=np.gradient(P,axis=0); V=[]; w=A(wide)
    for p,t,q in zip(P,T,r): f=frame(t,w); V+=[p+q*(np.cos(a)*f[:,1]+flat*np.sin(a)*f[:,2]) for a in 2*np.pi*np.arange(n)/n]
    k=len(P); F=[(i*n+j,i*n+(j+1)%n,(i+1)*n+j) for i in range(k-1) for j in range(n)]+[(i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(k-1) for j in range(n)]+[(0,j+1,j) for j in range(1,n-1)]+[((k-1)*n,(k-1)*n+j,(k-1)*n+j+1) for j in range(1,n-1)]
    return Bone(V,F,"new",name,"new",note)
def cut(b,keep):
    """only the faces whose middle is on the kept side"""
    c=b.V[b.F].mean(1); k=keep(c); F=b.F[k]
    if k.all(): return b
    u,i=np.unique(F,return_inverse=True); o=Bone(b.V[u],i.reshape(-1,3),b.src,b.name,"reshaped",b.note or "cut"); o.side=b.side; return o
# ---- one creature --------------------------------------------------------------------------------------------------------
class Body:
    def __init__(s,name,**k): s.name=name; s.tag=""; s.ghosts=[]; s.chains=[]; s.bones=[]; s.joints=[]; s.warn=[]; s.__dict__.update(k)
    def add(s,b,M=None,t=(0,0,0),say="",size=None,stretch=None):
        """M: turn and size together. The change is worked out from it, so it can't be forgotten"""
        M=np.eye(3) if M is None else M; sv=np.linalg.svd(M)[1]; mean=np.prod(sv)**(1/3); st=b.state; n=b.note
        if st!="new":
            if sv.max()/sv.min()>1.06: st="reshaped"; n=(n+"; " if n else "")+"stretched "+(f"{sv.max()/np.median(sv):.2f}×" if sv.max()/np.median(sv)>np.median(sv)/sv.min() else f"flattened to {sv.min()/np.median(sv):.2f}")
            elif st=="as is" and abs(mean-1)>.06: st="resized"
            if abs(mean-1)>.06: n=(n+"; " if n else "")+f"{100*mean:.0f}% size"
        o=b.to(b.V@M.T+A(t),st,(say+"; " if say and n else say)+n,flip=np.linalg.det(M)<0); o.M,o.t,o.S,o.tag=M,A(t),b.V,s.tag; s.bones.append(o); return o
    def ghost(s,b,M,t): """a human bone that is not there: only says where its muscles go on the bone of another animal"""; o=b.to(b.V@M.T+A(t)); o.M,o.t,o.S,o.tag=M,A(t),b.V,s.tag; s.ghosts.append(o); return o
    def j(s,p,kind,name,note=""): s.joints.append(dict(p=[round(float(x),4) for x in p],kind=kind,name=name,note=note)); return A(p)
    # rigid pieces of the human
    def man(s,names,M,t,both=True,say=""):
        for n in names:
            s.add(h(n),M,t,say)
            if both and SIDED[n]: s.add(h(n,"l"),M,t,say)
    def chain(s,names,start,R=np.eye(3),size=1.,ribs=True,rib=lambda i,n:(1,1,1),carts=False,skip=()):
        """back bones stacked as in a standing human, from the lowest up; some may appear twice. Ribs ride on them. Returns where each one is"""
        out=[]; p=A(start); prev=None; idx={n:i for i,n in enumerate(VERT)}
        for k,n in enumerate(names):
            i=idx[n]; c=mk(n); hi=mk(VERT[min(i+1,len(VERT)-1)]); lo=mk(VERT[max(i-1,0)]) if i else mk("sacrum"); 
            if prev is not None: p=p+R@(.5*(prev+(c-lo)))*size
            prev=hi-c; z=size(k) if callable(size) else size; s.add(h(n),R*z,p-R@c*z); d=dict(n=n,p=p,R=R,s=z,k=k,t=R@Y,v=R@Z); out.append(d)
            if ribs and " T" in n and k not in skip: s.ribs(d,rib(k,n),carts)
        s.chains.append(out); return out
    def ribs(s,d,scale=(1,1,1),carts=False,sides="rl",no=None,say="",tilt=0):
        """the pair of ribs of this back bone. scale: along the body, forwards, sideways"""
        no=no or int(d["n"].split("T")[1]); c=mk(f"Vertebra T{no}"); M=d["R"]@rot(X,-tilt)@np.diag([scale[2],scale[0],scale[1]])*d["s"]; d["tip"]={}; d["head"]={}; d["M"]=M; d["c"]=c; d["no"]=no
        for w in sides:
            s.add(h(RIB(no),w),M,d["p"]-M@c,say); d["tip"][w]=M@(mk(f"tip{no}",w)-c)+d["p"]; d["head"][w]=M@(mk(f"rib{no}",w)-c)+d["p"]
            if carts and no<=10: s.add(h(CART(no),w),M,d["p"]-M@c)
    def spine(s,pts,names,ventral,size=1.,fit=True,lib=None,ribs=None,add=True,twist=0,thick=1.):
        """back bones along a curve given from the tail end to the head end. ventral: which way the belly faces, one direction or one per point. size: number or one per bone"""
        from scipy.interpolate import CubicSpline
        P=A([list(p) for p in pts]); u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; cs=CubicSpline(u,P) if len(P)>2 else (lambda x: P[0]+(P[-1]-P[0])*np.asarray(x)[...,None]/u[-1]); t=np.linspace(0,u[-1],600); Q=cs(t); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]; vv=np.atleast_2d(A(ventral)); vv=vv if len(vv)==len(P) else np.repeat(vv[:1],len(P),0); Vn=np.c_[[np.interp(t,u,vv[:,i]) for i in range(3)]].T
        nat=[]; 
        for n in names:
            i=VERT.index(n) if n in VERT else None; hi=mk(VERT[min(i+1,len(VERT)-1)]); lo=mk(VERT[i-1]) if i else mk("sacrum"); c=mk(n); nat.append((c,unit(hi-lo),.5*np.linalg.norm(c-lo) if i else np.linalg.norm(c-lo)*.5,.5*np.linalg.norm(hi-c) if i<len(VERT)-1 else .009))
        z=np.broadcast_to(np.asarray(size,float),len(names)).copy(); step=np.array([(a[2]+a[3]) for a in nat])*z; k=L[-1]/step.sum() if fit else 1.; at=np.cumsum(step*k)-step*k/2; s.fit=k; out=[]
        for m,(n,(c,up,_,_),zz,a) in enumerate(zip(names,nat,z,at)):
            i=min(np.searchsorted(L,a),598); p=Q[i]; tan=unit(Q[min(i+4,599)]-Q[max(i-4,0)]); G=frame(tan,Vn[i]); N=frame(up,Z); R=G@N.T; M=G@np.diag([k*zz if fit else zz,zz*thick,zz*thick])@N.T; d=dict(n=n,p=p,t=tan,v=G[:,1],R=R,s=zz,k=m,u=m/max(1,len(names)-1)); out.append(d)
            if add: s.add(h(n),M,p-M@c)
            if ribs:
                q=ribs(m,n,d["u"])
                if q: s.ribs(d,q[1],no=q[0],tilt=q[2] if len(q)>2 else 0)
        s.chains.append(out); return out
    def curve(s,p0,p1,*mid): return [p0,*mid,p1]
    def head(s,p,up=Y,fwd=Z,size=1.,jaw=0,only_jaw=False,squash=(1,1,1),say="",jaws=True,skull=True,snout=1.):
        """a human skull with its joint on the top of the neck at p"""
        R=frame(up,fwd)@np.array([[0,1,0],[0,0,1],[1,0,0]],float); M=R@np.diag(squash)*size; c=mk("occiput"); 
        if snout!=1.:                                                  # only the face is drawn out, not the brain case
            def long(b): v=b.V.copy(); y0=mk("tmj")[1]; low=np.clip((y0+.062-v[:,1])/.045,0,1); f=np.maximum(0,v[:,2]-.018)*low; v[:,2]+=f*(snout-1); u=np.clip(f/.08,0,1); v[:,1]+=(y0-.028-v[:,1])*u*.42; v[:,0]*=1-.25*u; return b.to(v,"reshaped","face drawn out")
            q=mk("tmj"); J=rot(X,jaw)
            for n in SKULL+JAW:
                for w in ("r","l") if SIDED[n] else ("r",): j=n in JAW; s.add(long(h(n,w)),M@J if j else M,A(p)+M@(q-J@q-c) if j else A(p)-M@c,say)
            return lambda x: A(p)+M@(A(x)-c)
        if skull: s.man(SKULL,M,A(p)-M@c,say=say)
        if jaws: J=rot(X,jaw); q=mk("tmj"); s.man(JAW,M@J,A(p)+M@(q-J@q-c),say=say)
        s.tmj=A(p)+M@(mk("tmj")-c); s.HM=M; return lambda x: A(p)+M@(A(x)-c)
    def girdle(s,w,M=np.eye(3),t=(0,0,0),clav=True,say=""):
        """shoulder blade and collar bone of one side, where they lie on a standing human, then moved. Returns the shoulder joint"""
        t=A(t); s.add(h("Scapula",w),M,t,say)
        if clav: s.add(h("Clavicle",w),M,t,say)
        return M@mk("shoulder",w)+t
    def seg(s,b,a0,a1,p0,P0,P1,p1,size=1.,say="",thick=None):
        """bones from joint a0 to a1 laid between P0 and P1; p0 and p1: which way their front faces, there and here"""
        Fa=frame(a1-a0,p0); Fb=frame(P1-P0,p1); l=np.linalg.norm(P1-P0)/np.linalg.norm(a1-a0); q=thick or (size if abs(l/size-1)>.02 else l); M=Fb@np.diag([l,q,q])@Fa.T; o=[s.add(x,M,P0-M@a0,say) for x in b]; return M,o
    def two(s,a,b,l1,l2,pole,what=""):
        d=np.linalg.norm(b-a); 
        if d>(l1+l2)*.999 or d<abs(l1-l2)*1.001: s.warn.append(f"{what}: {d:.3f} m asked, bones reach {l1+l2:.3f}"); b=a+(b-a)*np.clip(d,abs(l1-l2)*1.002,(l1+l2)*.998)/d; d=np.linalg.norm(b-a)
        x=(l1*l1-l2*l2+d*d)/(2*d); G=frame(b-a,pole); return a+G[:,0]*x+G[:,1]*np.sqrt(max(0,l1*l1-x*x)),b
    def arm(s,w,sh,wrist,elbow=(0,-.3,-1),along=None,palm=(0,0,1),curl=0,size=1.,kind="human",long=(1,1),hand=True,hsize=None,names=("shoulder","elbow","wrist"),thumb=None,spread=0,fl=1.):
        """arm from the shoulder joint to the wrist; elbow: which way it points; along, palm: the hand"""
        f=FL if w=="l" else A(1,1,1); J={k:mk(k,w) for k in ("shoulder","elbow","wrist")}; hum=[h("Humerus",w)]; fore=[h("Radius",w),h("Ulna",w)]; k0=size
        if kind=="gorilla":
            B,JJ=GOR; J=dict(shoulder=JJ["humerus"](mk("shoulder"))*f,elbow=JJ["humerus"](mk("elbow"))*f); m=lambda b: b if w=="r" else b.to(b.V*FL,flip=True); hum=[m(B["humerus"])]
        if kind=="chimp": m=lambda b: b if w=="r" else b.to(b.V*FL,flip=True); J={k:CHJ[k]*f for k in CHJ}; hum=[m(CH["Arm"])]; fore=[m(CH["Forearm"])]
        l1=np.linalg.norm(J["elbow"]-J["shoulder"])*size*long[0]
        if kind=="gorilla": e2=[JJ[n](mk("elbow"))*f for n in ("radius","ulna")]; w2=[JJ[n](mk("wrist"))*f for n in ("radius","ulna")]; l2=np.mean([np.linalg.norm(a-b) for a,b in zip(e2,w2)])*size*long[1]
        else: l2=np.linalg.norm(J["wrist"]-J["elbow"])*size*long[1]
        sh,wrist=A(sh),A(wrist); el,wrist=s.two(sh,wrist,l1,l2,elbow,f"{names[0]} {w}"); front=-unit(A(elbow)); s.seg(hum,J["shoulder"],J["elbow"],Z,sh,el,front,size)
        # the forearm twists along its length to turn the palm
        H=s.handframe(w); al=unit(A(along)) if along is not None else unit(wrist-el); pf=unit(sh-el) if np.linalg.norm(np.cross(unit(sh-el),unit(wrist-el)))>.12 else front
        if kind=="gorilla":
            for b,a0,a1 in zip([m(B["radius"]),m(B["ulna"])],e2,w2): M,_=s.seg([b],a0,a1,Z,el,wrist,pf,size)
            o=s.bones[-2:]; Fa=frame(mk("wrist",w)-mk("elbow",w),Z); M=frame(wrist-el,pf)@Fa.T; 
        else: M,o=s.seg(fore,J["elbow"],J["wrist"],Z,el,wrist,pf,size)
        ax=unit(wrist-el); flat=lambda v: unit(v-ax*(ax@v)); p0=flat(M@H[2]); p1=flat(A(palm)); tw=np.degrees(np.arctan2(ax@np.cross(p0,p1),p0@p1)) if np.linalg.norm(A(palm)-ax*(ax@A(palm)))>.2 else 0
        tw=tw-360 if w=='r' and tw>40 else tw+360 if w=='l' and tw<-40 else tw      # palms turn inwards past the body, never the other way round
        if abs(tw)>200: s.warn.append(f"{names[2]} {w}: forearm twisted {tw:.0f}°")
        def twist(P): r=P-el; u=np.clip((r@ax)/np.linalg.norm(wrist-el),0,1); a=np.radians(tw)*np.clip((u-.1)/.85,0,1); c,q=np.cos(a)[:,None],np.sin(a)[:,None]; return el+r*c+np.cross(np.tile(ax,(len(r),1)),r)*q+ax*(r@ax)[:,None]*(1-c)
        if kind!="human":                                              # where the human bones would be, for their muscles
            q0,q1,q2=[mk(k,w) for k in ("shoulder","elbow","wrist")]
            for bb,a0,a1,P0,P1,pp in (([h("Humerus",w)],q0,q1,sh,el,front),([h("Radius",w),h("Ulna",w)],q1,q2,el,wrist,pf)): l=np.linalg.norm(P1-P0)/np.linalg.norm(a1-a0); G_=frame(P1-P0,pp)@np.diag([l,l,l])@frame(a1-a0,Z).T; gs=[s.ghost(x,G_,P0-G_@a0) for x in bb]
            for x in gs: x.warp=twist
        for b in o: b.V=twist(b.V); b.warp=twist
        for p,n in zip((sh,el,wrist),names):
            if n: s.j(p,"known",n)
        if hand: s.hand(w,wrist,al,palm,curl,hsize or size,kind,thumb,spread,fl)
        return el,wrist
    def handframe(s,w): m=mk; W=m("wrist",w); K=mk("f2",w)[1]; a=unit(K-W); q=mk("f1",w)[1]-mk("f4",w)[1]; t=mk("f2",w)[-1]-K; n=t-a*(a@t); lat=unit(q-a*(a@q)); n=unit(n-lat*(lat@n)); return a,lat,n
    def hand(s,w,W,along,palm,curl=0,size=1.,kind="human",thumb=None,spread=0,fl=1.):
        a,lat,n=s.handframe(w); G=frame(along,palm); N=np.c_[a,n,np.cross(a,n)]; M=G@N.T*size
        if kind=="chimp" or kind=="gorilla":
            c=CH["Hand"].V; f=FL if w=="l" else A(1,1,1); aa=unit(end(c,-Y,.03)-CHJ["wrist"]); d=c-CHJ["wrist"]; d=d-(d@aa)[:,None]*aa; q=np.linalg.svd(d,full_matrices=False)[2][0]; nn=np.cross(aa,q); nn*=np.sign(nn@A(0,0,1)) or 1; aa,nn=aa*f,nn*f; M=G@np.c_[aa,nn,np.cross(aa,nn)].T*size; a2,_,n2=s.handframe(w); G2=G@np.c_[a2,n2,np.cross(a2,n2)].T*size; [s.ghost(h(x,w),G2,A(W)-G2@mk("wrist",w)) for x in CARPAL+sum(FING,[])]; b=CH["Hand"]; b=b if w=="r" else b.to(b.V*FL,flip=True); s.add(b,M,A(W)-M@(CHJ["wrist"]*f)); return
        W0=mk("wrist",w); T=lambda p: M@(A(p)-W0)+A(W); ax=np.cross(G[:,0],G[:,1])
        for c in CARPAL: s.add(h(c,w),M,A(W)-M@W0)
        for k in range(5):
            q=[T(x) for x in mk(f"f{k}",w)]; R=np.eye(3); o=q[0]; o0=q[0]; cc=(thumb if thumb is not None else np.mean(curl)*.5) if k==0 else curl; cs=np.broadcast_to(cc,3)
            for i,nm in enumerate(FING[k]):
                if i: 
                    j0=q[i]; o=o+R@(j0-o0)*(fl if i>1 else 1); o0=j0; R=rot(ax if k else unit(ax*.6+G[:,0]*.3),cs[min(i-1,2)])@(rot(G[:,1],spread*(k-2)*(1 if w=="r" else -1)) if i==1 else np.eye(3))@R
                Q=R@M
                if fl!=1 and i: e=unit(R@(q[i+1]-q[i])); Q=(np.eye(3)+(fl-1)*np.outer(e,e))@Q
                s.add(h(nm,w),Q,o-Q@(np.linalg.inv(M)@(o0-A(W))+W0))
    def leg(s,w,hip,ankle,knee=(0,0,1),toe=(0,0,1),size=1.,long=(1,1),foot=True,pitch=0,names=("hip","knee","ankle"),up=Y,fsize=None,shin=None):
        J={k:mk(k,w) for k in ("hip","knee","ankle")}; hip,ankle=A(hip),A(ankle); l1=np.linalg.norm(J["knee"]-J["hip"])*size*long[0]; l2=np.linalg.norm(J["ankle"]-J["knee"])*size*long[1]; kn,ankle=s.two(hip,ankle,l1,l2,knee,f"{names[0]} {w}"); k=A(knee); s.seg([h("Femur",w)],J["hip"],J["knee"],Z,hip,kn,k,size); s.seg([h("Tibia",w),h("Fibula",w)],J["knee"],J["ankle"],Z,kn,ankle,k if shin is None else A(shin),size)      # shin: which way its front faces, for a leg whose knee points nearly along it
        d=unit(unit(hip-kn)+unit(kn-ankle)) if True else Y; G=frame(d,k); s.add(h("Patella",w),G@frame(Y,Z).T*size,kn-G@frame(Y,Z).T*size@J["knee"])
        for p,n in zip((hip,kn,ankle),names):
            if n: s.j(p,"known",n)
        if foot: s.foot(w,ankle,toe,fsize or size,pitch,up)
        return kn,ankle
    def foot(s,w,ankle,toe=Z,size=1.,pitch=0,up=Y,keep=None):
        t=A(toe); G=frame(up,t); R=G@rot(Z,-pitch)@frame(Y,Z).T; M=R*size; c=mk("ankle",w)
        for n in TARSAL+sum(TOE,[]): b=h(n,w); b=cut(b,keep) if keep else b; (len(b.F) and s.add(b,M,A(ankle)-M@c))
    def pelvis(s,M=np.eye(3),t=(0,0,0),sac=True,say=""):
        """hip bones and sacrum of a standing human, moved. Returns the two hip joints and the top of the sacrum"""
        s.man(["Hip bone"]+(["Sacrum","Coccyx"] if sac else []),M,t,say=say); return {w:M@mk("hip",w)+A(t) for w in "rl"},M@mk("sacrum")+A(t)
    def bird_leg(s,w,hip,toe,thigh,size=1.,head=Z,long=(1,1,1),names=("hip","knee","ankle","toe joint"),ank=(0,0,-1),toes=True):
        """ostrich leg: thigh gives the direction of the short thigh bone, the rest follows to the toe joint"""
        q=lambda n: OJ[f"{n}_{w}"]; H,K,N,T=q("femur"),q("tibiotarsus"),q("tarsometatarsus"),q("toes"); hip,toe=A(hip),A(toe); l=[np.linalg.norm(b-a)*size*g for a,b,g in zip((H,K,N),(K,N,T),long)]; kn=hip+unit(A(thigh))*l[0]; an,toe=s.two(kn,toe,l[1],l[2],ank,"bird leg "+w); b=lambda n: OST[f"{n}_{w}"]
        s.seg([b("femur")],H,K,Z,hip,kn,A(head)*.2+[0,1,0],size); s.seg([b("tibiotarsus")],K,N,Z,kn,an,-A(ank),size); s.seg([b("tarsometatarsus")],N,T,Z,an,toe,-A(ank),size); R=frame(Y,A(head))@frame(Y,Z).T*size
        if toes: [s.add(b(f"phalanx{i}"),R,toe-R@T) for i in (1,2,3,4)]
        for p,n in zip((hip,kn,an,toe),names): s.j(p,"known",n)
        return kn,an,toe
    def dog_leg(s,w,hip,toe,thigh,size=1.,head=Z,ank=(0,0,-1),toes=True,long=(1,1),names=("hip","knee","hock")):
        P,J=DOG; f=A(1,1,1) if w=="r" else FL; m=lambda n: Bone(P[n][0]*f,P[n][1] if w=="r" else P[n][1][:,::-1],"greyhound",n); H,K,N=[J[k]*f for k in ("hip","knee","ankle")]; T=TOEJ*f; hip,toe=A(hip),A(toe); l1,l2,l3=[np.linalg.norm(b-a)*size for a,b in ((H,K),(K,N),(N,T))]; kn=hip+unit(A(thigh))*l1*long[0]; an,toe=s.two(kn,toe,l2*long[1],l3,ank,"dog leg "+w)
        s.seg([m("Femur"),m("Patella")],H,K,Z,hip,kn,kn-an,size); s.seg([m("TibFib")],K+unit(N-K)*.010,N,Z,kn,an,-A(ank),size); toes and s.seg([m("Tarsals"),m("Toes")],N,T,Z,an,toe,-A(ank),size)
        for p,n in zip((hip,kn,an),names): s.j(p,"known",n)
        return kn,an,toe
    def bird_neck(s,pts,size,ventral,first=1,last=17):
        """the ostrich's neck bones along a curve from the body up"""
        n=last-first+1; from scipy.interpolate import CubicSpline; P=A([list(p) for p in pts]); u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; t=np.linspace(0,u[-1],600); Q=CubicSpline(u,P)(t); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]; J=[OJ[f"neck_{i}"] for i in range(1,18)]+[OJ["skull"]]; z=np.broadcast_to(size,n); st=A([np.linalg.norm(J[first+i]-J[first+i-1]) for i in range(n)])*z; k=L[-1]/st.sum(); s.fit=k; a=np.r_[0,np.cumsum(st*k)]; out=[]; V=A([list(x) for x in ventral]) if np.ndim(ventral)>1 else np.tile(A(ventral),(len(P),1))
        for i in range(n):
            g=lambda x: A([np.interp(x,L,Q[:,c]) for c in range(3)]); p,q=g(a[i]),g(a[i+1]); v=A([np.interp(np.interp(a[i],L,t),u,V[:,c]) for c in range(3)]); m=first+i; j0,j1=J[m-1],J[m]; s.seg([OST[f"neck_{m}"]],j0,j1,np.cross(X,unit(j1-j0)),p,q,v,z[i]); out.append(p)
        return out+[Q[-1]]
    def save(s):
        lo=min(b.V[:,1].min() for b in s.bones); return lo
_d,_j=_dog(); _t=lambda v: np.c_[v[:,1],v[:,2],v[:,0]] if np.ndim(v)>1 else A(v[1],v[2],v[0]); DOG=({k:(_t(v)*(FL if _t(_d["Femur"][0]).mean(0)[0]>0 else 1),f[:,::-1] if _t(_d["Femur"][0]).mean(0)[0]>0 else f) for k,(v,f) in _d.items()},{k:_t(v)*(FL if _t(_d["Femur"][0]).mean(0)[0]>0 else 1) for k,v in _j.items()})
TOEJ=end(DOG[0]["Toes"][0],-Y,.06); GOR=gorilla_arm()
