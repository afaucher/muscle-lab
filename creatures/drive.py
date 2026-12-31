"""The mixed bodies in the physics (MuJoCo), moved by their own muscles along the walks planned in stride.py.
  pack(n)   everything needed from stride.py and muscles.py, kept in godot/tmp/drive (building a body takes most of a minute)
  model(D)  one stiff body per piece, joints where the skeleton has them, every muscle that crosses a joint as a cord with its own strength
  Body      the muscles follow the walk: 100 times a second find the muscle efforts (0-1) and pushes on the floor that come nearest to what the walk wants
Nothing holds the body up but its feet. In the physics z is up and the creature faces -y; stride.py has y up and faces z: W turns one into the other."""
import sys,os,re,pickle
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE); TMP=HERE+"/../godot/tmp/drive"; os.makedirs(TMP,exist_ok=True)
import numpy as np, mujoco
from scipy.linalg import cho_factor,cho_solve
from scipy.spatial import ConvexHull,cKDTree
from scipy.spatial.transform import Rotation as Ro
W=np.array([[1,0,0],[0,0,-1],[0,1,0.]]); G=9.81; TAU=2*np.pi; FINE=720
WALK={"walk":dict(v=.3,P=1.2,push=12,land=6,air=.42)}; FOUR={11:dict(v=.8,P=1.4,air=.3,lift=.07,push=18,land=3),6:dict(v=.2,P=1.4,air=.25,lift=.03,push=8,land=2)}          # the walk asked of stride.py: slow, and gentle at both ends of a step
def pack(n,tag="walk",fresh=False,**over):
    over=over or (FOUR.get(n) or WALK["walk"] if tag=="walk" else {})
    f=f"{TMP}/rig{n:02d}{tag}.pkl"
    if os.path.exists(f) and not fresh: return pickle.load(open(f,"rb"))
    import stride as S; from flesh import A
    s=S.plan(n,**over); pa=S.paths(s); M=[]; first={L.ids[0] for L in s.limbs if L.kind!="fore"}; out_={k for L in s.limbs for k in L.ids+[L.end,L.tip]}; trunk=set(range(len(s.seg)))-out_
    for m,q in zip(s.fl.out,pa):
        L=np.array(m.line); q=[k for i,k in enumerate(q) if i==0 or k!=q[i-1]]
        hip=[l for l in s.walk if set(l.ids)&set(q) and set(q)&trunk]; drawn_=False
        if hip: L,own_=stood(s,L,q,hip[0]); drawn_=True
        elif m.src=="human" and len(set(q))>1 and set(q)-first<=trunk and not re.search("ntercost|Serratus",m.name): L=taut(s,L); drawn_=True
        d=np.stack([cKDTree(s.pts(k)).query(L)[0] for k in q],1)
        if hip: d=np.minimum(d,.03)+.1*(np.array(q)[None]!=own_[:,None])          # it is known which piece carries each point
        M.append(dict(name=m.name,side=m.side,src=m.src,layer=m.layer,force=float(m.force),vol=float(m.vol),line=L,path=q,dist=d,taut=drawn_))
    I=np.zeros((len(s.seg),3,3))                                   # spread of the weight of each piece about its middle
    for m in s.fl.out:
        L=np.array(m.line); L=L[1:-1] if len(L)>3 else L; g=s.bo[s.bt.query(L)[1]]; w=1060*m.vol/.42/len(g)
        for k,p in zip(g,L): r=p-s.com[k]; I[k]+=w*np.outer(r,r)
    limb=[dict(kind=L.kind,side=L.side,names=L.names,P=np.array(L.P),ids=L.ids,end=L.end,tip=L.tip,ax=np.array(L.ax),bent=np.array(L.bent),heel=L.heel,ball=L.ball,foot=L.foot,tips=s.pts(L.tip) if L.tip is not None else None,at=L.at,walk=any(L is x for x in s.walk),shift=getattr(L,"shift",None),long=L.long) for L in s.limbs]
    D=dict(n=n,name=s.C.name,seg=[dict(name=g["name"],up=g["up"],piv=g["piv"]) for g in s.seg],chain=s.chain,w=s.w,com=s.com,I=I,mass=s.mass,limbs=limb,muscles=M,g={k:s.g[k] for k in ("P","v","air","lift","land","push")},R=s.R,t=s.t,cm=s.cm,on=s.on,load=s.load,cop=s.cop,up=s.up,need={k:np.array(v) for k,v in s.need.items()},of=s.of,skin=drawn(n,len(s.of),len(M)))
    pickle.dump(D,open(f,"wb")); return D
def stood(s,L,q,limb):
    """a hip muscle's line, drawn tight round the bones as they are when that leg carries the body, then taken back to the resting pose (which may have one leg forward: lines bent for that pose lie wrong on the other leg)"""
    f=s.fl; L=np.array(L,float)
    if getattr(s,"stand",None) is None: s.stand={}; s.whose=s.bo[s.bt.query(f.bv)[1]]
    K=len(s.R); a=s.g["air"]; i=int(round(((limb.at+(1+a)/2)%1)*K))%K
    if limb.ids[0] not in s.stand:
        w=s.whose; P=np.einsum("nij,nj->ni",s.R[i][w],f.bv)+s.t[i][w]; N=np.einsum("nij,nj->ni",s.R[i][w],f.bn); s.stand[limb.ids[0]]=(cKDTree(P),P,N)
    bt,bv,bn=s.stand[limb.ids[0]]; own=lambda X: np.array(q)[np.stack([cKDTree(s.pts(k)).query(X)[0] for k in q],1).argmin(1)]; w=own(L); w[0],w[-1]=q[0],q[-1]
    X=np.einsum("nij,nj->ni",s.R[i][w],L)+s.t[i][w]; o=type("o",(),dict(fl=type("f",(),dict(bt=bt,bv=bv,bn=bn))))(); c=[]
    for Y in (X,np.linspace(X[0],X[-1],8)):                             # from the drawn line and from a straight one: the shorter way that keeps clear of the bones
        Y=taut(o,Y); h,j=bt.query(Y[2:-2]); deep=np.maximum(0,-((Y[2:-2]-bv[j])*bn[j]).sum(1))*(h<.03); c.append((np.linalg.norm(np.diff(Y,axis=0),axis=1).sum()+20*max(0,deep.max()-.003),Y))
    X=min(c,key=lambda z:z[0])[1]
    d=np.stack([cKDTree(s.pts(k)@s.R[i][k].T+s.t[i][k]).query(X)[0] for k in q],1); w=np.array(q)[d.argmin(1)]; order=[q.index(k) for k in w]; order=np.maximum.accumulate(order); order[0],order[-1]=0,len(q)-1; w=np.array(q)[order]
    return np.einsum("nji,nj->ni",s.R[i][w],X-s.t[i][w]),w
def taut(s,L,n=24,gap=.004):
    """the line of pull of a broad hip or shoulder muscle. The middle of a curved sheet sags in towards the joint and would leave the muscle hardly any leverage: drawn tight from end to end, round the bones in its way"""
    u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(L,axis=0),axis=1))]; P=np.stack([np.interp(np.linspace(0,u[-1],n),u,L[:,i]) for i in range(3)],1); f=s.fl
    for _ in range(500):
        Q=P.copy(); Q[1:-1]=.5*(P[:-2]+P[2:]); d,i=f.bt.query(Q); h=((Q-f.bv[i])*f.bn[i]).sum(1); bad=(h<gap)&(d<.03); bad[[0,-1]]=False; Q[bad]+=f.bn[i[bad]]*(gap-h[bad])[:,None]
        if np.abs(Q-P).max()<2e-5: break
        P=Q
    return P
def drawn(n,nb,nm):
    """the bones and muscles as the review sheet draws them: corners, triangles, and which pieces carry each corner"""
    import json,base64
    rd=lambda k: json.loads(re.sub(r"^\w+\(|\)\s*$","",open(f"{HERE}/../lab/skeletons/{k}{n:02d}.js",encoding="utf8").read())); u=lambda x,t: np.frombuffer(base64.b64decode(x),t); b,m,w=rd("b"),rd("m"),rd("w"); assert len(b["ids"])==nb and len(m["ids"])==nm,(n,"the sheet is older than the body")
    V=lambda d: u(d["v"],"<u2").reshape(-1,3)*d["s"]+d["lo"]; F=lambda d: u(d["f"],"<u4" if d["w"] else "<u2").reshape(-1,3); a=u(w["w"],"u1").reshape(-1,2)/255.; return dict(bv=V(b),bf=F(b),boff=b["off"],mv=V(m),mf=F(m),moff=m["off"],mi=u(w["i"],"u1").reshape(-1,3),mw=np.c_[a,np.clip(1-a.sum(1),0,1)])
# ---- the model
def lumps(D):
    """which stiff body each piece belongs to: backs and necks in a few stretches, the fingers of a free hand with the hand"""
    of=[None]*len(D["seg"]); of[0]=0; B=[[0]]; inn={k:(c,i,len(v)) for c,v in D["chain"].items() for i,k in enumerate(v)}; tips={L["tip"]:L["end"] for L in D["limbs"] if L["tip"] is not None and not L["walk"]}
    for k in range(1,len(D["seg"])):
        if k in tips: of[k]=of[tips[k]]; B[of[k]].append(k); continue
        if k in inn:
            c,i,m=inn[k]; want=4 if c.startswith("tail") else 2 if m<10 else 4; want=min(want,m)
            if i and i*want//m==(i-1)*want//m: of[k]=of[k-1]; B[of[k]].append(k); continue
        of[k]=len(B); B.append([k])
    return of,B
def soles(L,r):
    """where a foot can touch: (piece, place) with the lowest point of a ball of size r on the floor"""
    E=L["foot"]; y0=E[:,1].min(); low=E[E[:,1]<y0+.03]; o=[]; h,b=L["heel"],L["ball"]
    def pair(z,V,k,near):
        q=V[np.abs(V[:,2]-z)<near]; q=q if len(q)>5 else V; a,c=np.quantile(q[:,0],[.08,.92]); m,hw=(a+c)/2,max((c-a)/2-r*.5,.012); return [(k,np.array([m+u*hw,y0+r,z])) for u in (-1,1)]
    o+=pair(h[2]+r*.5,low,L["end"],.03); o+=pair(b[2]-(r*.5 if L["tip"] is None else 0),low,L["end"],.03)
    if L["tip"] is not None: T=L["tips"]; o+=pair(T[:,2].max()-r,T,L["tip"],.04)
    return o
def model(D,mu=1.,touch=True):
    """touch: True, the body's parts push each other away; 'watch', overlaps are seen but nothing pushes; False, no shapes at all"""
    of,B=lumps(D); M=D["mass"]; z=(M/70)**(1/3); v3=lambda p: "%.5f %.5f %.5f"%tuple(p); J={}; kids={i:[] for i in range(len(B))}; up=[-1]*len(B)
    for i,b in enumerate(B[1:],1): up[i]=of[D["seg"][b[0]]["up"]]; kids[up[i]].append(i)
    piv=[W@D["seg"][b[0]]["piv"] for b in B]; piv[0]=W@D["com"][0]; axis={}; role={}
    for l,L in enumerate(D["limbs"]):
        for j,k in enumerate(L["ids"]+[L["end"]]): role[of[k]]=(l,j,L["names"][j])
        for j,a in enumerate(L["ax"]): axis[of[L["ids"][j+1]]]=(W@a,L["bent"][j])
        if L["tip"] is not None and L["walk"]: role[of[L["tip"]]]=(l,99,"toes")
    ground={}; r=.011*z
    for l,L in enumerate(D["limbs"]):
        if L["walk"]:
            for k,p in soles(L,r): ground.setdefault(of[k],[]).append((l,W@p))
    D.update(of_=of,B=B,piv=np.array(piv),up_=up,role=role); caps=[]; pairs=""
    if touch:
        import drive_touch; caps=drive_touch.shapes(D); yes,D["left_out"]=drive_touch.sort_pairs(D,caps); D["caps"]=caps; soft='condim="3" friction=".5 .5 .005 .0001 .0001" solref=".01 1" solimp=".9 .97 .004"'
        pairs="<contact>"+"".join(f'<pair geom1="c{i}" geom2="c{j}" margin="{0 if touch!="watch" else -1}" gap="{.02 if touch!="watch" else 1.02}" {soft}/>' for i,j in yes)+"</contact>"
    def body(i):
        ks=B[i]; w=np.array([max(D["w"][k],0) for k in ks]); least=M*(.0025 if role.get(i,(0,0))[1]==99 else .0025); m=max(w.sum(),least); c=np.array([W@D["com"][k] for k in ks])
        if w.sum()>1e-6: cm=(w[:,None]*c).sum(0)/w.sum()
        else: L=D["limbs"][role[i][0]]; cm=W@((L["heel"]+L["ball"])/2)*.5+piv[i]*.5
        C=np.zeros((3,3))
        for k,wk,ck in zip(ks,w,c): C+=W@D["I"][k]@W.T+wk*np.outer(ck-cm,ck-cm)
        C+=np.eye(3)*m*.1*(m/1000)**(2/3); I=np.trace(C)*np.eye(3)-C; h=" "*(i>0); s=f'<body name="b{i}" pos="{v3(piv[i]-(piv[up[i]] if i else 0))}"><inertial pos="{v3(cm-piv[i])}" mass="{m:.5f}" fullinertia="{I[0,0]:.6g} {I[1,1]:.6g} {I[2,2]:.6g} {I[0,1]:.6g} {I[0,2]:.6g} {I[1,2]:.6g}"/>'; q=M*G*z
        if i==0: s+='<freejoint name="root"/>'
        elif i in axis: a,b=axis[i]; s+=f'<joint name="j{i}" type="hinge" axis="{v3(a)}" limited="true" range="{-b+.03:.4f} {max(.3,2.65-b):.4f}" damping="{.0012*q:.4f}" armature="{2e-5*q:.5f}"/>'
        elif role.get(i,(0,0))[1]==99: s+=f'<joint name="j{i}" type="hinge" axis="1 0 0" limited="true" range="-1.1 .5" stiffness="{.035*q:.3f}" damping="{.0008*q:.4f}" armature="{2e-5*q:.6f}"/>'      # toes: held flat by the springy sole
        else:
            nm=role[i][2] if i in role else "back"; lig=nm in ("fetlock","hind fetlock","toes","shoulder blade"); k,d,lim=(0,.012,1.6) if i in slings else (.35,.012,.9) if lig else (.06,.006,.6) if nm=="back" else (0,.0015,1.9) if nm in ("hip","shoulder","foreleg shoulder") else (.01,.0010,1.0)
            s+=f'<joint name="j{i}" type="ball" limited="true" range="0 {lim}" stiffness="{k*q:.4f}" damping="{d*q:.4f}" armature="{(1.5e-4 if nm=="back" else 2e-5)*q:.5f}"/>'
        if i in slings:
            up_=up[i]; e=.05*z; o=np.array([0,.03*z,0]); lo=[p-piv[i] for l,p in ground.get(i,[])]; lo=np.mean(lo,0) if lo else cm-piv[i]; hi=piv[up_]-piv[i]; hi=hi/np.linalg.norm(hi); lo=lo/np.linalg.norm(lo)
            s+=f'<site name="l{i}_2" pos="{v3(lo*e+o)}" size=".001" group="4"/>'
        for k_ in kids[i]:
            if k_ in slings: e=.05*z; o=np.array([0,.03*z,0]); hi=piv[i]-piv[k_]; hi=hi/np.linalg.norm(hi); s+="".join(f'<site name="l{k_}_{a}" pos="{v3(piv[k_]-piv[i]+hi*e*b+o)}" size=".001" group="4"/>' for a,b in ((0,2),(1,0)))
        for q_,(l,p) in enumerate(ground.get(i,[])): s+=f'<geom name="g{i}_{q_}" type="sphere" size="{r:.4f}" pos="{v3(p-piv[i])}" mass="0" group="3" contype="1" conaffinity="2" solimp=".97 .995 .001" solref=".008 1"/>'
        for q_,(b,A,E,k) in enumerate(caps):
            if b==i: s+=f'<geom name="c{q_}" type="capsule" size="{k:.4f}" fromto="{v3(A-piv[i])} {v3(E-piv[i])}" mass="0" group="3" contype="0" conaffinity="0"/>'
        for s_ in sites.get(i,[]): s+=s_
        return s+"".join(body(k) for k in kids[i])+"</body>"
    sites={}; ten=[]; keep=[]; slings=[i for i,(l,j,nm) in role.items() if nm in ("fetlock","hind fetlock")]          # a fetlock hangs in a ligament that runs behind it: it stops the joint sinking under the weight, and is slack when the foot folds up
    for a,m in enumerate(D["muscles"]):
        q=[of[k] for k in m["path"]]; L,d=m["line"],m["dist"]; g=[0]
        for i in range(1,len(q)): g.append(g[-1]+(q[i]!=q[i-1]))
        n_=g[-1]+1
        if n_<2 or m["force"]<2: continue
        c=np.stack([d[:,[i for i in range(len(q)) if g[i]==j]].min(1) for j in range(n_)],1)**2; b_=[q[g.index(j)] for j in range(n_)]; N=len(L); T=np.full((N,n_),1e9); Fm=np.zeros((N,n_),int); T[0,0]=0      # each corner of the line to the nearest piece, in order along the way
        for i in range(1,N):
            for j in range(n_):
                e=max(0,j-3); f=e+int(np.argmin(T[i-1,e:j+1]+1e-5*(j-np.arange(e,j+1)))); T[i,j]=T[i-1,f]+c[i,j]; Fm[i,j]=f
        w=[n_-1]; [w.append(Fm[i,w[-1]]) for i in range(N-1,0,-1)]; w=w[::-1]
        if T[N-1,n_-1]>1e8: w=list(np.round(np.linspace(0,n_-1,N)).astype(int))
        pts=[(b_[w[i]],L[i]) for i in range(N) if i in (0,N-1) or w[i]!=w[i-1] or w[i]!=w[i+1]]; o=[]
        for i,(b,p) in enumerate(pts): sites.setdefault(b,[]).append(f'<site name="s{a}_{i}" pos="{v3(W@p-piv[b])}" size=".001" group="4"/>'); o.append(f'<site site="s{a}_{i}"/>')
        ten.append((a,"".join(o))); keep.append(a)
    x=f'<mujoco><compiler angle="radian" balanceinertia="true" boundmass="1e-5" boundinertia="1e-8"/><option timestep=".002" gravity="0 0 {-G}" integrator="implicitfast" cone="elliptic" impratio="5"/><size memory="60M"/><visual><global offwidth="1280" offheight="960"/><quality shadowsize="4096"/></visual><worldbody><light pos="1 -3 5" dir="-.2 .5 -1" directional="true"/><geom name="floor" type="plane" size="60 60 .1" friction="{mu} .005 .0001" contype="2" conaffinity="1" solimp=".97 .995 .001" solref=".008 1"/>'
    x+=body(0)+'</worldbody><tendon>'+"".join(f'<spatial name="t{a}" width=".004" rgba=".7 .2 .2 1">{o}</spatial>' for a,o in ten)+"".join(f'<spatial name="l{i}" width=".006" stiffness="{.35*M*G*z/(.03*z)**2:.0f}" springlength="0 9">'+"".join(f'<site site="l{i}_{a}"/>' for a in range(3))+'</spatial>' for i in slings)+'</tendon><actuator>'+"".join(f'<muscle name="m{a}" tendon="t{a}" force="{D["muscles"][a]["force"]:.2f}" lengthrange="0 1" range=".5 1.5" lmin=".3" lmax="1.8" vmax="8" fpmax=".6" timeconst=".01 .04"/>' for a in keep)+'</actuator>'+pairs+'</mujoco>'
    m=mujoco.MjModel.from_xml_string(x); m.geom_friction[1:]=[mu,.005,.0001]; D.update(of_=of,B=B,piv=np.array(piv),up_=up,role=role,axis=axis,slings=slings,keep=keep,ground=ground,xml=x.replace(pairs,'')); aim(D,m); springs(D,m); sling(D,m); fibres(D,m); return m
def waves(F,k,P=None):
    """smooth a cycle to its first k waves, and give it at FINE moments with its first two rates of change"""
    n=len(F); X=np.fft.rfft(F,axis=0); X[k+1:]=0; c=X*(FINE/n); w=TAU*np.arange(len(c)).reshape(-1,*[1]*(F.ndim-1))/P; c=c[:FINE//2]; w=w[:FINE//2]; return [np.fft.irfft(q,FINE,axis=0) for q in (c,1j*w*c,-w*w*c)]
def turns(R,P,k=7):
    """a cycle of rotations made smooth: matrices, and spin and its rate in the piece's own axes"""
    q0=Ro.from_matrix(R).mean(); r=(q0.inv()*Ro.from_matrix(R)).as_rotvec(); x=waves(r,k,P)[0]; Q=q0*Ro.from_rotvec(x); dt=P/FINE; w=(Q.inv()*Ro.from_quat(np.roll(Q.as_quat(),-1,0))).as_rotvec()/dt; w=.5*(w+np.roll(w,1,0)); a=(np.roll(w,-1,0)-np.roll(w,1,0))/(2*dt); return Q.as_matrix(),w,a
def aim(D,m):
    """the plan in the model's terms. Where the weight has to ride somewhere else over the feet than the drawn pose has it, two-legged bodies slant their legs to match, so that joints and footprints ask for the same thing"""
    D["slant"]=0.; aim_(D,m)
    for _ in range(3):
        if len(D["feet"])!=2 or not SWAY or not LEAN or abs(D["shift"][1])<.012: break
        D["slant"]+=D["shift"][1]; aim_(D,m)
LEAN=True
def aim_(D,m):
    """the planned walk in the model's terms: turns of every joint, places of the feet, the weight, the push point"""
    P=D["g"]["P"]; B=D["B"]; K=len(D["R"]); Rb=np.stack([W@D["R"][:,b[-1]]@W.T for b in B],1); up_c=carry(D,m,Rb) if CARRY else np.zeros(3); A={}
    if D["slant"]:
        for i,(l,j,nm) in D["role"].items():
            L=D["limbs"][l]
            if L["walk"] and B[i][0] in L["ids"]: h=sum(np.linalg.norm(L["P"][a+1]-L["P"][a]) for a in range(len(L["P"])-1)); Rb[:,i]=Ro.from_rotvec([-D["slant"]/h,0,0]).as_matrix()@Rb[:,i]
        up_c=up_c+[0,D["slant"],0]
    for i in range(1,len(B)):
        r=np.swapaxes(Rb[:,D["up_"][i]],1,2)@Rb[:,i]; j=mujoco.mj_name2id(m,3,f"j{i}")
        if m.jnt_type[j]==3: a=m.jnt_axis[j]; v=np.unwrap(Ro.from_matrix(r).as_rotvec()@a); A[j]=waves(v[:,None],7,P)
        else: A[j]=turns(r,P)
    D["joint"]=A; D["body"]={i:turns(Rb[:,i],P) for i in range(len(B)) if i==0 or i in [D["of_"][D["chain"][c][-1]] for c in D["chain"] if c.startswith(("chest","head"))]}
    v=D["g"]["v"]; ph=np.arange(K)/K; F=[]
    for l,L in enumerate(D["limbs"]):
        if not L["walk"]: continue
        k=L["end"]; R=W@D["R"][:,k]@W.T; p=(D["R"][:,k]@L["P"][-1]+D["t"][:,k])@W.T; f=dict(limb=l,body=mujoco.mj_name2id(m,1,f"b{D['of_'][k]}"),at=L["at"],R=R,p=p); F.append(f)
    D["feet"]=F; c=D["cm"]@W.T+up_c; D["c"]=waves(c,5,P)
    cop=(D["load"][:,:,None]*D["cop"]).sum(1)@W.T; w=np.sqrt(G/c[:,2].mean()); D["w2"]=w*w; D["z"]=D["c"][0][:,:2]-D["c"][2][:,:2]/w**2      # the push point that goes with this sway
    if SWAY: sway(D,m,w)
    if LEVEL: level(D,m)
CARRY=True
def carry(D,m,Rb):
    """a neck too heavy for its muscles at the slant it was drawn in is carried more upright, its weight over its own foot, the head still level. Changes the turns in Rb; gives how far that moves the weight of the whole body"""
    B=D["B"]; nk=[i for i in range(len(B)) if D["seg"][B[i][0]]["name"].startswith("neck")]; hd=[i for i in range(len(B)) if D["seg"][B[i][0]]["name"].startswith("head")]; D["neck_"]=None
    if not nk or len({D["up_"][i] in nk for i in nk})>2 or sum(D["up_"][i] not in nk for i in nk)>1: return np.zeros(3)
    from scipy.optimize import least_squares
    d=mujoco.MjData(m); bid=[mujoco.mj_name2id(m,1,f"b{i}") for i in range(len(B))]; jn=[mujoco.mj_name2id(m,3,f"j{i}") for i in range(len(B))]; R0=[Ro.from_matrix(Rb[:,i]).mean() for i in range(len(B))]; F=np.array([D["muscles"][a]["force"] for a in D["keep"]]); n=len(F)
    def put(phi):
        R=list(R0)
        for i,x in zip(nk,phi): R[i]=Ro.from_rotvec([x,0,0])*R0[i]
        d.qpos[:]=m.qpos0; d.qpos[:3]=0; d.qpos[3:7]=R[0].as_quat()[[3,0,1,2]]
        for i in range(1,len(B)):
            q=R[D["up_"][i]].inv()*R[i]; k=m.jnt_qposadr[jn[i]]
            if m.jnt_type[jn[i]]==3: d.qpos[k]=q.as_rotvec()@m.jnt_axis[jn[i]]
            else: d.qpos[k:k+4]=q.as_quat()[[3,0,1,2]]
        mujoco.mj_forward(m,d); return np.array([m.body_subtreemass[bid[i]]*G*(d.subtree_com[bid[i]]-d.xanchor[jn[i]])[1] for i in nk])
    M0=put(np.zeros(len(nk))); c0=d.subtree_com[0].copy(); T=np.zeros((m.ntendon,m.nv)); mujoco.mju_sparse2dense(T,d.ten_J,m.ten_J_rownnz,m.ten_J_rowadr,m.ten_J_colind); have=[]
    for i,q in zip(nk,M0): o=m.jnt_dofadr[jn[i]]; a=-(T[:n,o:o+3]*F[:,None])@d.xmat[bid[i]].reshape(3,3).T[:,0]; have.append(max(np.maximum(a*s_,0).sum() for s_ in [1 if q>0 else -1]))
    have=np.array(have); use=np.abs(M0)/np.maximum(have,1e-6); D["neck_"]=dict(needs=M0.round(1),has=have.round(1))
    if use.max()<.4: return np.zeros(3)
    x=least_squares(lambda p: np.r_[put(p)/have,.12*p,.25*np.diff(np.r_[0,p,0])],np.zeros(len(nk)),bounds=(-.8,.8)).x; M1=put(x); D["neck_"]|=dict(turned=np.degrees(x).round(0),then=M1.round(1))
    for i,a in zip(nk,x): Rb[:,i]=Ro.from_rotvec([a,0,0]).as_matrix()@Rb[:,i]
    return d.subtree_com[0]-c0
LEVEL=True
def level(D,m):
    """where the plan has a standing foot hovering over the floor or sunk in it, its places are moved by that much"""
    d=mujoco.MjData(m); a=D["g"]["air"]; H=[[] for _ in D["feet"]]; D["hover"]=[]
    for u in np.arange(24)/24:
        d.qpos[:]=pose(D,m,u); mujoco.mj_kinematics(m,d)
        for f,h in zip(D["feet"],H):
            if a+.1<(u-f["at"])%1<.8: g=[mujoco.mj_name2id(m,5,f"g{i}_{q}") for i,G_ in D["ground"].items() for q,(l,_) in enumerate(G_) if l==f["limb"]]; h.append((d.geom_xpos[g][:,2]-m.geom_size[g,0]).min())
    for f,h in zip(D["feet"],H):
        x=float(np.median(h)); D["hover"].append(round(x*100,2))
        if len(D["feet"])==2: f["p"]=f["p"]-[0,0,x]; continue
        d.qpos[:]=pose(D,m,(f["at"]+(1+a)/2)%1); mujoco.mj_kinematics(m,d)          # with four feet the leg is not asked to reach: the pad under the bones is that much thicker
        for i,G_ in D["ground"].items():
            for q,(l,_) in enumerate(G_):
                if l==f["limb"]: g=mujoco.mj_name2id(m,5,f"g{i}_{q}"); m.geom_pos[g]-=d.xmat[m.geom_bodyid[g]].reshape(3,3).T@[0,0,x]
SWAY=True
def ramps(u,d): return np.clip(np.minimum(u/d,(1-u)/d),0,1)
def sway(D,m,w):
    """the plan lets the weight glide at an even speed, and to do that the push on the floor would have to wander off the ends of the foot. Here the push goes from near the heel to near the toes of each foot in turn, and the weight sways the way that makes it"""
    P,v,air=(D["g"][k] for k in ("P","v","air")); ph=np.arange(FINE)/FINE; Z=np.zeros((FINE,2)); T=np.zeros(FINE); n=len(D["feet"]); D["ds"]=ds=max(.12,(1-2*air)/2/(1-air)) if n==2 else .2; share=D["load"].mean(0)/D["load"].mean(0).sum()
    for f in D["feet"]:
        um=(f["at"]+(1+air)/2)%1; i=int(round(um*FINE))%FINE; d=mujoco.MjData(m); D["c"][0]; q=pose(D,m,um); d.qpos[:]=q; mujoco.mj_kinematics(m,d); L=D["limbs"][f["limb"]]; g=[mujoco.mj_name2id(m,5,f"g{a}_{b}") for a,G_ in D["ground"].items() for b,(l,_) in enumerate(G_) if l==f["limb"]]; X=d.geom_xpos[g][:,:2]; x=X[:,0].mean(); toe,heel=X[:,1].min(),X[:,1].max()
        u=((ph-f["at"])%1-air)/(1-air); on=u>=0; c=np.where(on,ramps(u,ds),0)*(share[f["limb"]] if n>2 and len(share)>f["limb"] else 1); y=heel+(toe-heel)*np.interp(u,[ds,1-ds],ROLL)+v*P*(1-air)*(u-.5); Z+=c[:,None]*np.c_[np.full(FINE,x),y]; T+=c
    Z/=np.maximum(T,1e-9)[:,None]; z=waves(Z,12,P)[0]; F=np.fft.rfft(z,axis=0); k=np.arange(len(F))[:,None]*TAU/P; F/=1+(k/w)**2; c=np.fft.irfft(F,FINE,axis=0); old=D["c"]; D["shift"]=c.mean(0)-old[0][:,:2].mean(0); D["shift"][0]=0; D["swing"]=np.ptp(c,axis=0),np.ptp(old[0][:,:2],axis=0)
    new=waves(c,12,P); D["c"]=[np.c_[a,b[:,2]] for a,b in zip(new,old)]; D["z"]=z
ROLL=[.3,.62]
def pose(D,m,u,off=(0,0,0)):
    """the model placed as planned at moment u (0-1)"""
    i=int(round(u*FINE))%FINE; q=m.qpos0.copy(); R0=D["body"][0][0][i]
    for j,(a,_,_) in D["joint"].items():
        k=m.jnt_qposadr[j]
        if m.jnt_type[j]==3: q[k]=a[i][0]
        else: x=Ro.from_matrix(a[i]).as_quat(); q[k:k+4]=x[[3,0,1,2]]
    x=Ro.from_matrix(R0).as_quat(); q[3:7]=x[[3,0,1,2]]; q[:3]=0; d=mujoco.MjData(m); d.qpos[:]=q; mujoco.mj_kinematics(m,d); mujoco.mj_comPos(m,d); q[:3]+=D["c"][0][i]-d.subtree_com[0]+off; return q
def known():
    """measured fibre lengths of the human muscles, from the anatomy library (kept in godot/tmp/drive, not in the repository)"""
    f=TMP+"/fibres.pkl"
    if os.path.exists(f): return pickle.load(open(f,"rb"))
    import json; from flesh import LIB
    J=json.load(open(LIB+"/anatomy/species/human/species.json",encoding="utf8")); v=lambda x: x["v"] if isinstance(x,dict) else x; q={}; o={}
    for x in J["muscles"]:
        l=(x.get("sim") or {}).get("fibre_length_m",x.get("fibre_length_m"))
        if l: q[x["name"]]=(v(l),v(x.get("peak_force_N",0)) or 1.)
    for x in J["muscle_shapes"]:
        c=[q[k] for k in x["cables"] or [] if k in q]
        if c and x["side"]!="left": o[x["name"]]=sum(a*b for a,b in c)/sum(b for a,b in c)
    pickle.dump(o,open(f,"wb")); return o
def springs(D,m):
    """ligaments are slack in the middle of the walk, not in the pose the skeleton was drawn in"""
    for j,(a,_,_) in D["joint"].items():
        k=m.jnt_qposadr[j]
        if m.jnt_type[j]==3: m.qpos_spring[k]=a.mean()
        else: m.qpos_spring[k:k+4]=Ro.from_matrix(a[::20]).mean().as_quat()[[3,0,1,2]]
def sling(D,m):
    """the ligament behind each fetlock is as long as makes it carry that foot's usual share of the weight in the middle of its stand"""
    d=mujoco.MjData(m); W_=m.body_mass.sum()*G; a=D["g"]["air"]; J=np.zeros((3,m.nv)); share=D["load"].mean(0)/D["load"].mean(0).sum()
    for i in D["slings"]:
        l=D["role"][i][0]; t=mujoco.mj_name2id(m,mujoco.mjtObj.mjOBJ_TENDON,f"l{i}"); d.qpos[:]=pose(D,m,(D["limbs"][l]["at"]+(1+a)/2)%1); mujoco.mj_forward(m,d); g=[mujoco.mj_name2id(m,5,f"g{b}_{q}") for b,G_ in D["ground"].items() for q,(x,_) in enumerate(G_) if x==l]; p=d.geom_xpos[g].mean(0); mujoco.mj_jac(m,d,J,None,p,int(m.geom_bodyid[g[0]])); o=m.jnt_dofadr[mujoco.mj_name2id(m,3,f"j{i}")]
        f=J[2,o:o+3]*W_*share[l]/(1-a); T=np.zeros((m.ntendon,m.nv)); mujoco.mju_sparse2dense(T,d.ten_J,m.ten_J_rownnz,m.ten_J_rowadr,m.ten_J_colind); r=T[t,o:o+3]; pull=max(0,(f@r)/(r@r)); m.tendon_lengthspring[t]=[0,d.ten_length[t]-pull/m.tendon_stiffness[t]]
        D.setdefault("sling_",{})[i]=dict(arm=float(np.linalg.norm(r)),pull=float(pull),stretch=float(pull/m.tendon_stiffness[t]))
def fibres(D,m):
    """how long each muscle's fibres are: its volume over its cross-section, and never so short that the walk would take it out of the lengths it works at"""
    d=mujoco.MjData(m); Z=[]
    for u in np.arange(24)/24: d.qpos[:]=pose(D,m,u); mujoco.mj_fwdPosition(m,d); Z.append(d.ten_length[:len(D['keep'])].copy())
    Z=np.array(Z); lo,hi=Z.min(0),Z.max(0); n=0; F=np.array([D["muscles"][a]["force"] for a in D["keep"]]); vol=np.array([D["muscles"][a]["vol"] for a in D["keep"]]); L=vol/(F/3e5); K=known(); L=np.array([K.get(D['muscles'][a]['name'],l) if D['muscles'][a]['src']=='human' else l for a,l in zip(D['keep'],L)]); L1=np.minimum(L,.9*Z.mean(0)); L2=np.maximum(np.maximum(L1,(hi-lo)/.6),.03); D["longer"]=int((L2>L1*1.2).sum()); mid=(lo+hi)/2
    beast=np.array([D['muscles'][a]['src']!='human' for a in D['keep']]); L2=np.where(beast,np.maximum(L2,(hi-lo)/.45),L2); mid=np.where(beast,np.maximum(mid,hi-.15*L2),mid)          # animal fibre lengths are only worked out from size: too short, and the resting muscles act as stiff springs that throw a heavy body in the air. None is drawn out beyond 1.15 of its best length in the walk
    m.actuator_lengthrange[:,0]=mid-.5*L2; m.actuator_lengthrange[:,1]=mid+.5*L2; m.tendon_lengthspring[:len(D['keep'])]=0
# ---- the muscles follow the walk
def turn(R,R0): return Ro.from_matrix(R0@R.T).as_rotvec()          # from R to R0, in the world's axes
def ease(u): u=np.clip(u,0,1); return u*u*u*(10-15*u+6*u*u)
SET=dict(dt=.005,kq=120.,dq=18.,wq=1.,wleg=.3,warm=3.,wcom=5000.,wup=1000.,wtrunk=12.,amax=25.,wfoot=30.,wturn=10.,wswing=60.,kfoot=250.,k_=1.,adjust=1.,most=.20,follow=2.,ea=.6,sm=.6,half=.8,soft=1.,clear=.0,early=.75,think=.03,seek=.4,wait=.2,slip=30.,reach=2.,lead=.0,mean=0,wstand=1000.,wflat=100.,kroll=120.,calm=15.,quiet=60.,strong=1.,slow=1.,hand=0.,heel=.006,ready=.04,eready=2.,guard=.03,wguard=30.,kguard=500.,start=.0,touch=True,room=.004,wtouch=40.,ktouch=400.,wneck=.1,learn=1.2,brake=.15,tip=0.,tipmost=100.)      # how hard each wish counts
class Body:
    def __init__(s,n,mu=1.,D=None,tag="walk",**k):
        s.k=SET|k; s.D=D or pack(n,tag); s.m=model(s.D,mu,s.k['touch']); s.d=mujoco.MjData(s.m); s.deep={}; s.felt=0; s.mu=mu; m,D=s.m,s.D; s.P=D["g"]["P"]; s.v=D["g"]["v"]; s.air=D["g"]["air"]; s.sub=round(s.k["dt"]/m.opt.timestep)*1; s.sub=max(1,s.sub); m.opt.timestep=s.k["dt"]/max(2,s.sub); s.sub=max(2,s.sub); s.dt=s.k["dt"]
        s.weight=m.body_mass.sum()*G; s.J=np.zeros((3,m.nv)); s.Jr=np.zeros((3,m.nv)); s.mom=np.zeros((m.nu,m.nv)); s.M=np.zeros((m.nv,m.nv)); s.a=np.zeros(m.nu); s.bid={i:mujoco.mj_name2id(m,1,f"b{i}") for i in range(len(D["B"]))}
        s.feet=[]; s.pre=s.want=None; s.first=False; m.actuator_gainprm[:,2]*=s.k['strong']; m.actuator_dynprm[:,:2]*=s.k['slow']          # 1 and 1: real muscle. Anything else is only for finding out what goes wrong
        for f in D["feet"]:
            g=[mujoco.mj_name2id(m,5,f"g{i}_{q}") for i,L in D["ground"].items() for q,(l,p) in enumerate(L) if l==f["limb"]]; tip=[x for x in g if m.geom_bodyid[x]!=f["body"]]; s.feet.append(f|dict(g=g,tip=tip,off=np.zeros(3),down=True,to=None,p3=waves(f["p"],14,s.P)[0],R3=turns(f["R"],s.P,14)))
        s.stiff=np.array([m.jnt_stiffness[j] for j in m.dof_jntid]).reshape(m.nv,-1)[:,0]; s.wj=np.ones(m.nv)*s.k["wq"]; s.wj[:6]=0
        for i,(l,j,nm) in D["role"].items():
            L=D["limbs"][l]; a=mujoco.mj_name2id(m,3,f"j{i}"); a0=m.jnt_dofadr[a]; e=3 if m.jnt_type[a]==1 else 1
            s.wj[a0:a0+e]*=s.k["wleg"] if L["walk"] and j!=99 else 1 if L["walk"] else s.k["warm"]
        for i in range(len(D["B"])):                                    # a heavy neck may sway: held tight, it would throw the trunk about
            if "turned" in (D.get("neck_") or {}) and D["seg"][D["B"][i][0]]["name"].startswith("neck"): a0=m.jnt_dofadr[mujoco.mj_name2id(m,3,f"j{i}")]; s.wj[a0:a0+3]*=s.k["wneck"]; s.neck=getattr(s,"neck",[])+[(i,a0)]
        mujoco.mj_forward(m,s.d); mujoco.mj_fullM(m,s.d,s.M); q=np.diag(s.M); s.wj*=np.clip(q/(s.weight/G*.012*(s.weight/G/70)**(2/3)),1e-3,3); s.wj=np.sqrt(s.wj)
    def begin(s,u=None,seed=None,push=.03):
        """standing in the walk at moment u, already moving with it. seed: a small random push on every joint and on the whole body"""
        if s.pre is None and s.k["eready"] and not s.first: s.prep()
        D,m,d=s.D,s.m,s.d; f0=s.feet[0]; s.ph=(f0["at"]+s.air+.02 if u is None else u); s.ref=np.zeros(2); s.t=0.; mujoco.mj_resetData(m,d); d.qpos[:]=pose(D,m,s.ph); mujoco.mj_forward(m,d); s.log=[]
        q1=pose(D,m,s.ph+1/FINE); v=np.zeros(m.nv); mujoco.mj_differentiatePos(m,v,s.P/FINE,d.qpos.copy(),q1); v[1]-=s.v; d.qvel[:]=v; low=min(d.geom_xpos[g][2]-m.geom_size[g][0] for f in s.feet for g in f["g"]); d.qpos[2]-=low+.0005
        if seed is not None: r=np.random.default_rng(seed); d.qvel[6:]+=r.normal(0,push,m.nv-6)*3; d.qvel[:3]+=r.normal(0,push,3); d.qvel[3:6]+=r.normal(0,push*2,3)
        d.act[:]=.05; mujoco.mj_forward(m,d); s.h0=D["c"][0][:,2].mean(); s.hip=d.subtree_com[0].copy(); s.deep={}; s.felt=0; s.brake=np.array([0,1.])*s.k['brake']
        s.d2=mujoco.MjData(m); s.ph+=s.k["lead"]/s.P; s.ref=np.array([0,-1.])*s.v*s.k["lead"]
        for f in s.feet: f["down"]=((s.ph-f["at"])%1.)>=s.air; f["early"]=False; f["met"]=True; f["late"]=False; f["sink"]=0.; f["off"]=np.zeros(3); f["to"]=np.zeros(2); f["from"]=np.zeros(3)
        return s
    def at(s,A,ph): i=(ph%1.)*FINE; a=int(i); f=i-a; return A[a%FINE]*(1-f)+A[(a+1)%FINE]*f
    def jac(s,b,p=None):
        mujoco.mj_jac(s.m,s.d,s.J,s.Jr,s.d.xpos[b] if p is None else p,b); return s.J.copy(),s.Jr.copy()
    def prep(s,N=48):
        """the efforts the planned walk itself asks for, all round the cycle, as if muscles answered at once. While walking, the efforts lean towards what will be needed a moment later"""
        s.pre=None; s.first=True; T=[]; Z=[]
        for i in range(N): s.begin(i/N); T.append(s.tick(only=True)); Z.append(np.abs(s.dbg["pred"]-s.dbg["acc"]).max())
        s.first=False; s.short=np.array(Z); s.pre=.25*np.roll(T,1,0)+.5*np.array(T)+.25*np.roll(T,-1,0); return s
    def tick(s,quiet=False,only=False):
        D,m,d,k,ph=s.D,s.m,s.d,s.k,s.ph; nv=m.nv; mujoco.mj_forward(m,d); act0=d.act.copy(); n_=int(round(k["lead"]/m.opt.timestep))
        if n_:                                                          # muscles are slow to answer: look a few hundredths of a second ahead, with the efforts as they are, and choose for that moment
            real=d; d=s.d2; mujoco.mj_copyData(d,m,real)
            for _ in range(n_): mujoco.mj_step(m,d)
            mujoco.mj_forward(m,d)
        fw=np.array([0,-1.]); A=[]; b=[]; v=d.qvel
        def want(J,acc,w,Jd=None): A.append(J*np.sqrt(w)); b.append((np.asarray(acc)-(0 if Jd is None else Jd))*np.sqrt(w))
        # where the weight is, against where the walk has it
        Jc=np.zeros((3,nv)); mujoco.mj_jacSubtreeCom(m,d,Jc,0); com=d.subtree_com[0].copy(); vc=Jc@v; w2=D["w2"]; w=np.sqrt(w2); C,Cd,Cdd=[s.at(x,ph) for x in D["c"]]; go=fw*s.v
        load=np.zeros(len(s.feet)); cf_=np.zeros(6)
        for q in range(d.ncon):
            mujoco.mj_contactForce(m,d,q,cf_)
            for i,f in enumerate(s.feet): load[i]+=cf_[0]*(d.contact[q].geom2 in f["g"] or d.contact[q].geom1 in f["g"])
        for f,l in zip(s.feet,load):                                  # a foot that meets the floor early stays there
            u=(ph-f["at"])%1.; f["touch"]=l
            if u<s.air and not f["down"] and u>k['early']*s.air and l>.05*s.weight: f["down"]=True; f["early"]=True; f["hold"]=d.xpos[f["body"]].copy(); e1=s.near(f["p3"],f["at"]+s.air); f["off"]=np.r_[(f["hold"][:2]-e1[:2]-s.ref-go*(s.air-u)*s.P),0]; s.steps=getattr(s,"steps",0)+1
            if u>=s.air: f["early"]=False
            if l>.05*s.weight and f["down"]: f["met"]=True
            f["late"]=f["down"] and not f["met"] and u>=s.air          # the plan has it down but it has not met the floor: reach for it
            if f["late"]: f["sink"]=min(.08,f["sink"]+k["seek"]*s.dt)
            elif f["down"] and u>s.air: f["sink"]*=1-min(1,4*s.dt)
            if f["down"] and k["slip"]:                                 # a foot slides on a little after it touches: the plan goes by where it really is
                g=min(1,k["slip"]*s.dt); x=d.xpos[f["body"]]
                if f["early"]: q=(x-f["hold"])*g; f["hold"][:2]+=q[:2]; f["off"][:2]+=q[:2]
                else: f["off"][:2]+=g*(x-s.smooth(f["p3"],ph))[:2]-g*(s.ref+f["off"][:2])
        dev=np.zeros(2); wt=1e-9
        for f in s.feet:
            if f["down"]: u=((ph-f["at"])%1.-s.air)/(1-s.air); c=float(ramps(u,D['ds']))+1e-3; dev+=c*f["off"][:2]; wt+=c
        dev/=wt; cr=C[:2]+s.ref; xi=com[:2]+vc[:2]/w; xr=cr+(Cd[:2]+go)/w; s.drift=xi-xr; z=s.at(D["z"],ph)+s.ref+dev
        # feet that are off their planned places want a lean that goes with it, and beforehand: dl is that lean. A foot in the air gets a place that takes its share of the lean there is
        dl=dev.copy(); far=1e-3; Td=D["ds"]*(1-s.air)*s.P
        if len(s.feet)==2:
            nx=min(s.feet,key=lambda f:(f["at"]+s.air-ph+D["ds"]*(1-s.air))%1.); t=((nx["at"]+s.air-ph+D["ds"]*(1-s.air))%1.)*s.P; t0=max(0,t-Td); Tr=min(Td,t); fr=np.exp(-w*t0)*(1-np.exp(-w*Tr))/max(1e-6,w*Tr) if Tr>1e-6 else 1.
            fr=max(fr,far)
            u=(ph-nx["at"])%1.
            if u<s.air and not nx["early"]:
                to=np.clip(dev+k["adjust"]*(s.drift-dev)/fr,-k["most"],k["most"]); q=1-np.exp(-s.dt/k["think"]); nx["to"]=nx["from"][:2].copy() if nx["to"] is None or nx["down"] else nx["to"]; nx["to"]=nx["to"]+(to-nx["to"])*q; tg=nx["to"]
            else: tg=nx["off"][:2]
            if t<(s.air*s.P+Td): dl=dev+(tg-dev)*fr
        s.lean=dl; cop=z+(1+k["k_"])*(xi-xr-dl)+s.brake/w2
        pts=[]
        for f in s.feet:
            if f["down"]:
                for g in f["g"]:
                    p=d.geom_xpos[g]-[0,0,m.geom_size[g][0]]
                    if p[2]<.012: pts.append((g,p))
        if len(pts)>=3:
            Q=np.array([p[:2] for _,p in pts])
            try:
                hs=ConvexHull(Q).equations
                for _ in range(6):
                    q=hs[:,:2]@cop+hs[:,2]; i=q.argmax()
                    if q[i]<=0: break
                    cop=cop-hs[i,:2]*q[i]
            except Exception: pass
        acc=np.r_[w2*(com[:2]-cop),Cdd[2]+60*(C[2]-com[2])+14*(Cd[2]-vc[2])]; want(Jc[:2],acc[:2],k["wcom"]); want(Jc[2:],np.clip(acc[2:],-8,10),k["wup"])
        for i,(R,wr,al) in D["body"].items():
            R0=s.near(R,ph); X=d.xmat[s.bid[i]].reshape(3,3); _,Jr=s.jac(s.bid[i]); want(Jr,np.clip(90*turn(X,R0)+17*(R0@s.at(wr,ph)-Jr@v),-k['calm'],k['calm'])+R0@s.at(al,ph),k["wtrunk"]*(1 if i==0 else .6))
        # feet: down ones stay where they landed and roll as planned; the others are on their way to the next place
        Jd=np.zeros((3,nv)); Jdr=np.zeros((3,nv))
        for f in s.feet:
            u=(ph-f["at"])%1.; air=u<s.air and not f["early"]; bd=f["body"]
            if air and f["down"]: f["down"]=False; f["met"]=False; f["sink"]=0.; f["t0"]=s.t; f["from"]=f["off"].copy(); f["to"]=f["to"] if len(s.feet)==2 else None; f["early"]=False
            if not air and not f["down"]:
                f["down"]=True; p=s.near(f["p3"],ph)+np.r_[s.ref,0]; f["off"]=np.r_[(d.xpos[bd]-p)[:2],0]; s.steps=getattr(s,"steps",0)+1
            if air:
                q=u/s.air; f["to"]=dev.copy() if f["to"] is None else f["to"]; e=ease(q); f["off"]=np.r_[f["from"][:2]*(1-e)+f["to"]*e,0]
            i0=lambda A,x: s.near(A,x); h=.004; p0=i0(f["p3"],ph); pa,pb=s.smooth(f["p3"],ph-h/s.P),s.smooth(f["p3"],ph+h/s.P); p0=s.smooth(f["p3"],ph); pv=(pb-pa)/(2*h); pc=(pa+pb-2*p0)/h**2*air; pv[:2]+=go; R0=s.near(f["R3"][0],ph); wr=R0@s.at(f["R3"][1],ph)
            if not air: pc=pc*0
            if air: q=u/s.air; h1=k["clear"]; p0=p0+np.r_[0,0,h1*np.sin(np.pi*q)**2]; pv=pv+np.r_[0,0,h1*np.pi/(s.air*s.P)*np.sin(TAU*q)]
            if f["early"]: e1=f["at"]+s.air; p0=np.r_[f["hold"][:2]-s.ref-f["off"][:2],s.near(f["p3"],e1)[2]]; pv=pc=np.zeros(3); R0=s.near(f["R3"][0],e1); wr=np.zeros(3)
            J,Jr=s.jac(bd); mujoco.mj_jacDot(m,d,Jd,Jdr,d.xpos[bd],bd); K=k["kfoot"]; goal=p0+np.r_[s.ref,-f["sink"]]+f["off"]
            wf=k["wfoot"] if not air else k["wswing"]; af=pc+np.clip(K*(goal-d.xpos[bd]),-40,40)+2*np.sqrt(K)*.9*(pv-J@v)
            if air:                                                     # on its way: from where it is now, the gentlest way to the landing place in the time left
                left=max(.05,(s.air-u)*s.P); e1=s.near(f["p3"],f["at"]+s.air); end=e1[:2]+s.ref+go*left+f["to"]; af[:2]=np.clip(6*(end-d.xpos[bd][:2])/left**2-4*(J@v)[:2]/left,-k["amax"],k["amax"])
            f['af']=af; f['goal']=np.r_[end,goal[2]] if air else goal
            ar=np.clip(K*.6*turn(d.xmat[bd].reshape(3,3),R0),-60,60)+2*np.sqrt(K*.6)*.9*(wr-Jr@v); wt_=k["wturn"]*(1 if not air else .5); on=sum(g in f["g"] for g,_ in pts)
            if not air and on>=3 and k["wstand"]:                       # a foot that stands is stopped by the floor: it can stay or roll up on its toes, not go down through it
                mine=[(g,p) for g,p in pts if g in f["g"]]; hi={g:(R0@m.geom_pos[g])[2] for g in f["g"] if g not in f["tip"]}; lo=min(hi.values())          # only what the plan keeps on the floor is held there: the heel is free to come up
                for g,p in mine:
                    if g in f["tip"] or hi[g]<lo+k["heel"]:
                        mujoco.mj_jac(m,d,s.J,None,p,int(m.geom_bodyid[g])); want(s.J.copy(),-25*(s.J@v),k["wstand"]/len(mine))
                wf=1e-9; ar=np.clip(k["kroll"]*turn(d.xmat[bd].reshape(3,3),R0),-20,20)+25*(wr-Jr@v); wt_=k["wflat"]
            want(J,af,wf,Jd@v); want(Jr,ar,wt_,Jdr@v)
            if air and k["guard"]:                                      # and no part of the sole may drag on the way
                q=u/s.air; hg=k["guard"]*np.clip(min(q/.35,(1-q)/.3),0,1); hv=k["guard"]/(s.air*s.P)*(1/.35 if q<.35 else -1/.3 if q>.7 else 0)
                for g in f["g"]:
                    x=d.geom_xpos[g]; low=x[2]-m.geom_size[g][0]
                    if low<hg+.005: mujoco.mj_jac(m,d,s.J,None,x,int(m.geom_bodyid[g])); K=k["kguard"]; want(s.J[2:].copy(),[np.clip(K*(hg-low)+2*np.sqrt(K)*(hv-s.J[2]@v),-20,40)],k["wguard"]*np.clip((hg+.005-low)/.01,0,1)+1e-9)
        # its own parts: what already presses is felt, and what comes near is steered apart before it touches
        press=np.zeros(nv); hits=[]
        if k["touch"]:
            for q in range(d.ncon):
                c=d.contact[q]; g1_,g2_=int(c.geom1),int(c.geom2)
                if g1_ and g2_: hits.append((float(c.dist),q,int(m.geom_bodyid[g1_]),int(m.geom_bodyid[g2_])))
            hits.sort(); s.felt+=any(h[0]<0 for h in hits)
            for dist,q,b1,b2 in hits:
                if dist>=0: break
                key=(b1,b2); s.deep[key]=min(s.deep.get(key,(0,0)),(dist,round(s.t,2)))
            if k["touch"]!="watch":
                for dist,q,b1,b2 in hits[:24]:
                    c=d.contact[q]; mujoco.mj_jac(m,d,s.J,None,c.pos,b2); J=s.J.copy(); mujoco.mj_jac(m,d,s.J,None,c.pos,b1); J-=s.J; fr_=c.frame.reshape(3,3)
                    if dist<0: mujoco.mj_contactForce(m,d,q,cf_); press+=J.T@(fr_.T@cf_[:3])
                    n_=fr_[0]@J; a_=k["ktouch"]*(k["room"]-dist)-2*np.sqrt(k["ktouch"])*(n_@v)
                    if a_>0: want(n_[None],[min(a_,30.)],k["wtouch"]*np.clip((.02-dist)/.01,0,1)+1e-9)
        # every joint, weakly, as planned
        aj=np.zeros(nv)
        for j,(a,av,aa) in D["joint"].items():
            q=m.jnt_qposadr[j]; o=m.jnt_dofadr[j]
            if m.jnt_type[j]==3: aj[o]=k["kq"]*(s.at(a,ph)[0]-d.qpos[q])+k["dq"]*(s.at(av,ph)[0]-v[o])+s.at(aa,ph)[0]
            else: X=Ro.from_quat(d.qpos[q:q+4][[1,2,3,0]]); aj[o:o+3]=k["kq"]*(X.inv()*Ro.from_matrix(s.near(a,ph))).as_rotvec()+k["dq"]*(s.at(av,ph)-v[o:o+3])+s.at(aa,ph)
        wj=s.wj
        if getattr(s,"neck",None) and k["tip"]:                         # and the further it tips, the more it matters to bring it back: past some 20 degrees its muscles cannot
            s.d2.qpos[:]=pose(D,m,ph); mujoco.mj_kinematics(m,s.d2); wj=s.wj.copy()
            for i,a0 in s.neck: x=np.linalg.norm(turn(d.xmat[s.bid[i]].reshape(3,3),s.d2.xmat[s.bid[i]].reshape(3,3))); wj[a0:a0+3]*=np.sqrt(1+min((x/k["tip"])**2,k["tipmost"]))
        aj=np.clip(aj,-k['quiet'],k['quiet']); A.append(np.diag(wj)[6:]); b.append((aj*wj)[6:])
        # what each muscle can do at this moment, and what the floor can
        act=d.act.copy(); d.act[:]=0; mujoco.mj_fwdActuation(m,d); f0=d.actuator_force.copy(); d.act[:]=1; mujoco.mj_fwdActuation(m,d); g1=d.actuator_force-f0; d.act[:]=act; mujoco.mj_fwdActuation(m,d); mujoco.mju_sparse2dense(s.mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); mujoco.mj_fullM(m,d,s.M); h=k['soft']*s.dt; v1=d.actuator_velocity.copy(); f1=d.actuator_force.copy(); d.actuator_velocity[:]=v1+.02; mujoco.mj_fwdActuation(m,d); sl=np.maximum(0,(d.actuator_force-f1)/.02); d.actuator_velocity[:]=v1; mujoco.mj_fwdActuation(m,d)
        cf=cho_factor(s.M+np.diag(m.dof_damping*h+s.stiff*h*h+1e-9)+h*(s.mom.T*sl)@s.mom+s.held(h))          # joints with much damping and little weight, and muscles that give way as they are drawn out, soften what a push does within one tick
        T=s.mom.T*g1; Fl=[]; unit_=s.weight/8; cap=[]
        for g,p in pts:
            f=next(f for f in s.feet if g in f["g"]); u=((ph-f["at"])%1.-s.air)/(1-s.air); left=(1-u)/D["ds"]; many=sum(q in f["g"] for q,_ in pts); cap+=[8. if left>=1 or not k["hand"] or f["early"] or any(o["late"] for o in s.feet) else max(.02,k["hand"]*left*2/many)]*4          # a foot hands its load over before it lifts
            mujoco.mj_jac(m,d,s.J,None,p,int(m.geom_bodyid[g]))
            for x,y in ((1,0),(-1,0),(0,1),(0,-1)): Fl.append(s.J.T@np.array([x*s.mu*.7,y*s.mu*.7,1.])*unit_)
        nc=len(Fl) or 1; Fl=np.array(Fl).T if Fl else np.zeros((nv,1)); free=cho_solve(cf,d.qfrc_passive-d.qfrc_bias+s.mom.T@f0+press); X=cho_solve(cf,np.c_[T,Fl]); A=np.vstack(A); b=np.concatenate(b)-A@free; Q=A@X; t1,t2=m.actuator_dynprm[:,0],m.actuator_dynprm[:,1]; H=k['reach']*s.dt+k['lead']; T1,T2=t1*(.5+1.5*act0),t2/(.5+1.5*act0); up=1-np.exp(-H/T1); dn=1-np.exp(-H/T2)
        if k["mean"]: up,dn=1-T1/H*up,1-T2/H*dn                         # what it gives on average over that time, rather than at the end of it
        eta=k["half"]; ub=np.r_[act0+eta*(1-act0)*up+1e-3,np.array(cap or [8.])]; lb=np.r_[act0-eta*act0*dn-1e-3,np.zeros(nc)]          # an effort cannot jump: how far it can get in one tick, and what the muscle gives on the way there
        if only: ub[:m.nu]=1; lb[:m.nu]=0
        if s.pre is None: s.want=None
        else: i=((ph+k["ready"]/s.P)%1)*len(s.pre); j=int(i); s.want=s.pre[j%len(s.pre)]*(1-i+j)+s.pre[(j+1)%len(s.pre)]*(i-j)
        x=s.solve(Q,b,np.r_[act,np.zeros(nc)],ub,nc,lb); s.a=a=x[:m.nu]; s.miss=Q@x-b; to=act0+(a-act0)/eta; s.guess=free+X@x; s.free=free; d=s.d; d.ctrl[:]=np.clip(act0+(to-act0)/np.where(to>act0,up,dn),0,1)
        push=x[m.nu:m.nu+4*len(pts)].reshape(-1,4).sum(1) if pts else np.zeros(1); s.dbg=dict(push=push*unit_,cop2=(np.array([p[:2] for _,p in pts])*push[:,None]).sum(0)/max(push.sum(),1e-9) if pts else np.zeros(2),cop=cop,z=z,dev=dev,pts=pts,acc=acc,pred=Jc@s.guess,vc=vc,Jc=Jc,com=com)
        if only: return a
        for _ in range(s.sub): mujoco.mj_step(m,d)
        if k["learn"]:                                                  # what it felt against what it expected: steps brake it a little, always the same way, and it learns to lean into that
            mujoco.mj_comPos(m,d); Jn=np.zeros((3,nv)); mujoco.mj_comVel(m,d); mujoco.mj_jacSubtreeCom(m,d,Jn,0); s.brake=np.clip(s.brake+((Jn@d.qvel-vc)[:2]/s.dt-s.dbg["pred"][:2]-s.brake)*s.dt/k["learn"],-.6,.6)
        s.t+=s.dt; rate=k["wait"] if any(f["late"] for f in s.feet) else 1.; s.ph+=rate*s.dt/s.P; s.ref=s.ref+go*rate*s.dt+dev*min(1,k["follow"]*s.dt)
        for f in s.feet:
            g=dev*min(1,k["follow"]*s.dt); f["off"][:2]-=g*f["down"]
            if not f["down"] and f["to"] is not None: f["to"]=f["to"]-g; f["from"][:2]-=g
        com=d.subtree_com[0]; s.log.append((s.t,*com,*vc,(a>.97).sum(),a.mean(),*s.drift,np.degrees(np.arccos(np.clip(d.xmat[1][8],-1,1)))))
    def held(s,h):
        """how much the ligaments that are taut stiffen it within one tick"""
        m,d=s.m,s.d; n=m.nu
        if m.ntendon==n: return 0
        T=np.zeros((m.ntendon,m.nv)); mujoco.mju_sparse2dense(T,d.ten_J,m.ten_J_rownnz,m.ten_J_rowadr,m.ten_J_colind); T=T[n:]; on=d.ten_length[n:]>m.tendon_lengthspring[n:,1]; return h*h*(T.T*(m.tendon_stiffness[n:]*on))@T
    def near(s,A,ph): return A[int(round((ph%1.)*FINE))%FINE]
    def smooth(s,A,ph): return s.at(A,ph)
    def solve(s,A,b,prev,ub,nc,lb=0.):
        """efforts between 0 and 1 (and pushes above 0) that come nearest to every wish, no more effort than needed, and no jumps"""
        n=A.shape[1]; sm=np.full(n,s.k["sm"]); r_=0 if s.want is None else s.k['eready']; e=np.full(n,s.k["ea"]*(s.want is None or not r_)+r_)+sm*(s.want is not None or not s.first); sm=sm*(s.want is not None or not s.first); e[-nc:]=.05; sm[-nc:]=0; c=A.T@b+sm*prev+(0 if s.want is None else np.r_[r_*s.want,np.zeros(nc)]); lb=np.broadcast_to(lb,(n,)); w=ub-lb; x=lb+w*.5; l=np.full(n,1.)*max(1.,np.abs(c).mean()*.1); u=l.copy(); one=np.eye(len(b))
        for it in range(30):                                          # interior point: stays inside the limits and closes in on them
            a_,b_=x-lb,ub-x; g=A.T@(A@x)+e*x-c; rd=g-l+u; gap=(a_@l+b_@u)/(2*n)
            if gap<1e-4 and np.abs(rd).max()<1e-3*(1+np.abs(c).max()): break
            d=1/(e+l/a_+u/b_); cf=cho_factor(one+(A*d)@A.T,check_finite=False)
            def step(ra,rb): r=-rd+(ra/a_)-(rb/b_); y=d*r; dx=y-d*(A.T@cho_solve(cf,A@y,check_finite=False)); return dx,(ra-l*dx)/a_,(rb+u*dx)/b_
            most=lambda v,dv: min(1.,1/max(1e-9,(-dv/v).max())) if (dv<0).any() else 1.
            dx,dl,du=step(-l*a_,-u*b_); p=min(most(a_,dx),most(b_,-dx)); q=min(most(l,dl),most(u,du)); after=((a_+p*dx)@(l+q*dl)+(b_-p*dx)@(u+q*du))/(2*n); m_=gap*(after/gap)**3
            dx,dl,du=step(m_-l*a_-dx*dl,m_-u*b_+dx*du); p=.995*min(most(a_,dx),most(b_,-dx)); q=.995*min(most(l,dl),most(u,du)); x=x+p*dx; l=l+q*dl; u=u+q*du
        s.its=it; s.gap=gap; return x
    def up(s): d=s.d; return np.isfinite(d.qpos).all() and d.subtree_com[0][2]>.75*s.h0 and s.log[-1][-1]<50
    def go(s,secs,each=None,talk=0):
        for i in range(int(round(secs/s.dt))):
            s.tick()
            if each: each(i)
            if talk and i%talk==0: l=s.log[-1]; print("  %.2f ph %.2f at %.2f,%.2f h %.3f drift cm %5.1f %5.1f tilt %.0f flat out %d effort %.2f"%(l[0],s.ph%1,l[1],l[2],l[3],l[9]*100,l[10]*100,l[11],l[7],l[8]),"feet off",[f["off"][:2].round(2).tolist() for f in s.feet],flush=True)
            if not s.up(): return False
        return True
    def deepest(s):
        """the furthest its parts went into each other: (metres, moment, one, other) for limb in limb, and for limb in trunk, neck or head"""
        import drive_touch; of={mujoco.mj_name2id(s.m,1,f"b{i}"):i for i in range(len(s.D["B"]))}; o={"limb":(0,0,"",""),"trunk":(0,0,"","")}
        for (a,b),(x,t) in s.deep.items(): a,b=of[a],of[b]; w="limb" if a in s.D["role"] and b in s.D["role"] else "trunk"; o[w]=min(o[w],(x,t,drive_touch.title(s.D,a),drive_touch.title(s.D,b)))
        return o
    def told(s,ok):
        L=np.array(s.log); n=max(1,int(1/s.dt)); a=L[min(n,len(L)-2)]; z=L[-1]; T=max(z[0]-a[0],.01); return dict(n=s.D["n"],name=s.D["name"],ok=bool(ok),secs=round(float(z[0]),2),steps=getattr(s,"steps",0),metres=round(float(-(z[2]-L[0][2])),2),speed=round(float(-(z[2]-a[2])/T),2),side=round(float(z[1]-L[0][1]),2),flat=round(float(L[:,7].mean()),1),worst=int(L[:,7].max()),effort=round(float(L[:,8].mean()),3),tilt=round(float(L[:,11].max()),1),touching=round(s.felt/len(L),3),**{'in_'+w:(round(-x*100,2),t,a_,b_) for w,(x,t,a_,b_) in (s.deepest().items() if s.k['touch'] else ())})
def slowed(D,P=None,v=None,air=None):
    """the same steps at another beat or speed (the poses stay as they were planned)"""
    D=dict(D); D["g"]=D["g"]|{k:x for k,x in (("P",P),("v",v),("air",air)) if x is not None}; return D
def run(j):
    """one try: (body number, seconds, seed, settings)"""
    n,secs,seed,k=j; k=dict(k); mu=k.pop("mu",1.); push=k.pop("push",.03); tag=k.pop("tag","walk"); B=Body(n,mu=mu,D=slowed(pack(n,tag),k.pop("P",None),k.pop("v",None)),**k); B.begin(seed=seed,push=push); return dict(seed=seed)|B.told(B.go(secs))
def pack_(n): return pack(*n[:2],fresh=True,**n[2]) if isinstance(n,tuple) else pack(n,fresh=True)
if __name__=="__main__":
    # python creatures/drive.py 1 3 18                  works out these walks again and keeps them
    # python creatures/drive.py try 20 10 1 3 18        20 seconds, 10 different small pushes each, one line a body. touch='watch' (in double quotes) sees overlaps without pushing, touch=False has no shapes
    from multiprocessing import Pool; a=sys.argv[1:]
    if a[0]=="try":
        secs,k,N,K=float(a[1]),int(a[2]),[int(x) for x in a[3:] if "=" not in x],{x.split("=")[0]:eval(x.split("=")[1]) for x in a[3:] if "=" in x}
        with Pool(20) as P_: R=list(P_.imap(run,[(n,secs,300+i,K) for n in N for i in range(k)],chunksize=1))
        for i,n in enumerate(N): q=R[i*k:i*k+k]; f=lambda x: np.mean([z[x] for z in q]); print("%2d %-26s stayed up %d of %d | seconds %.1f to %.1f, mean %.1f | %.2f m/s | %.1f steps | muscles flat out %.0f of %d, worst %d | mean effort %.2f | body tilt up to %.0f"%(n,q[0]["name"],sum(z["ok"] for z in q),k,min(z["secs"] for z in q),max(z["secs"] for z in q),f("secs"),f("speed"),f("steps"),f("flat"),len(pack(n)["muscles"]),max(z["worst"] for z in q),f("effort"),max(z["tilt"] for z in q))+("" if "in_limb" not in q[0] else " | touching itself %.1f%% of the time, deepest limb in limb %s, limb in trunk %s"%(100*f("touching"),*["%.1f cm (%s, %s)"%(x[0],x[2],x[3]) if x[0] else "never" for x in (max((z[w] for z in q),key=lambda y:y[0]) for w in ("in_limb","in_trunk"))])),flush=True)
    else:
        N=[int(x) for x in a]
        with Pool(min(7,len(N))) as P_:
            for D in P_.imap(pack_,N): print(D["n"],D["name"],round(D["mass"]),"kg",len(D["muscles"]),"muscles",flush=True)
