"""The Lab's helper: Godot starts it, writes one JSON request a line and reads one JSON answer, its length in front. It knows where every bone goes,
how far every joint turns, and what a pose costs the muscles. It keeps nothing: the body file says everything.
  {"do":"open","body":{...}}            build the body (sizes, limits)  -> joints, drawn bones
  {"do":"pose","pose":{...}}            where everything is, and the load on every joint
  {"do":"pull","pose":{...},"bone":b,"to":[x,y,z]}    bend the limb so that this bone goes there -> the new pose
  {"do":"bake","motion":{...}}          a whole movement, frame by frame
  {"do":"clip","name":"Slam"}         a movement done in the physics by its own muscles, frame by frame
Angles in degrees, metres, Godot axes (x sideways, y up, z forwards) outside; radians and z up inside."""
import re,sys,os,json,time,contextlib,traceback
OUT=sys.stdout.buffer; sys.stdout=sys.stderr                                         # only answers go to stdout
HERE=os.path.dirname(os.path.abspath(__file__))
if "--log" in sys.argv: os.makedirs(HERE+"/out",exist_ok=True); sys.stdout=sys.stderr=open(HERE+"/out/brain.log","w",buffering=1,encoding="utf8")
sys.path.insert(0,os.path.join(HERE,"../creatures"))
import numpy as np,mujoco
from hold import Beast,Piece,ALLB,ALL,BI,quat,isfinger,M,JN,BN,par
from film import Film,SK,U,J,PARTS,DATA; 
from scipy.optimize import nnls,least_squares
UP=lambda p: (U@np.asarray(p)).round(4).tolist()
both=lambda **k: {f"{a}_{s}":v for a,v in k.items() for s in "rl"}
POSES={"Stand":{"hip_flexion_r":6,"hip_flexion_l":6,"knee_angle_r":10,"knee_angle_l":10,"ankle_angle_r":4,"ankle_angle_l":4,"shoulder_elv_r":12,"shoulder_elv_l":12,"elbow_flexion_r":18,"elbow_flexion_l":18},
 "Arms out":{"shoulder_elv_r":88,"shoulder_elv_l":88,"elbow_flexion_r":8,"elbow_flexion_l":8},
 "Reach forward":{"shoulder_elv_r":85,"shoulder_elv_l":85,"elv_angle_r":88,"elv_angle_l":88,"elbow_flexion_r":10,"elbow_flexion_l":10},
 "Overhead":{"shoulder_elv_r":150,"shoulder_elv_l":150,"elv_angle_r":45,"elv_angle_l":45,"elbow_flexion_r":15,"elbow_flexion_l":15},
 "Double biceps":{"shoulder_elv_r":88,"shoulder_elv_l":88,"elbow_flexion_r":115,"elbow_flexion_l":115,"shoulder_rot_r":-60,"shoulder_rot_l":-60,"pro_sup_r":-50,"pro_sup_l":-50},
 "Squat":{"hip_flexion_r":85.0,"hip_flexion_l":85.0,"knee_angle_r":88,"knee_angle_l":88,"ankle_angle_r":29.4,"ankle_angle_l":29.4,"shoulder_elv_r":70,"shoulder_elv_l":70,"elv_angle_r":80,"elv_angle_l":80,"elbow_flexion_r":15,"elbow_flexion_l":15,"flex_extension":-12.0,"root_rx":25.3},
 "High kick":{"hip_flexion_r":62,"knee_angle_r":20,"hip_flexion_l":-12.0,"shoulder_elv_l":70,"elv_angle_l":80,"shoulder_elv_r":45,"root_rx":-8.1,"ankle_angle_l":3.4,"root_ry":6.7,"subtalar_angle_l":-7.9},
 "On one leg":{"hip_flexion_r":80,"knee_angle_r":90,"hip_flexion_l":4.0,"knee_angle_l":8,"shoulder_elv_r":35,"shoulder_elv_l":35,"elbow_flexion_r":20,"elbow_flexion_l":20,"root_rx":0.2,"ankle_angle_l":3.6,"root_ry":5.8,"subtalar_angle_l":-7.3}}      # the first few are from ../muscle_pose.py; all of them stand
NAMES={"hip":("Hip",dict(hip_flexion="Forward",hip_adduction="Inward",hip_rotation="Turn")),"knee":("Knee",dict(knee_angle="Bend")),"ankle":("Ankle",dict(ankle_angle="Toes up",subtalar_angle="Roll")),"toes":("Toes",dict(mtp_angle="Bend")),
 "shoulder":("Shoulder",dict(shoulder_elv="Raise",elv_angle="Direction",shoulder_rot="Turn")),"elbow":("Elbow",dict(elbow_flexion="Bend",pro_sup="Turn the hand")),"wrist":("Wrist",dict(flexion="Bend",deviation="Sideways")),"back":("Lower back",dict(flex_extension="Bend back",lat_bending="Sideways",axial_rotation="Twist"))}
def crab_poses(b):
    """stands for a body with a shell, worked out for its own legs"""
    legs=lambda i,**k: {f"{w}{i}_{a}_{('l' if i<3 else 'r') if w=='R' else ('r' if i<3 else 'l')}":v for w in "RL" for a,v in k.items()}; arms=lambda **k: {f"{w}A_{a}_{w.lower()}":v for w in "RL" for a,v in k.items()}
    stand={}
    for i in range(1,5): stand|=legs(i,hip_flexion=90,knee_angle=109)
    claws=arms(shoulder_elv=111,elv_angle=55,shoulder_rot=23,elbow_flexion=81,pro_sup=-46); up=arms(shoulder_elv=123,elv_angle=16,shoulder_rot=-60,elbow_flexion=73,pro_sup=-56)      # searched for: held out in front, and raised, with strength to spare
    low={j:v+12 if "knee" in j else v+10 for j,v in stand.items()}; tall={j:v-24 if "knee" in j else v-28 for j,v in stand.items()}
    lift=lambda S: {j:(v+13 if "hip" in j else v+20) for j,v in stand.items() if j[:2] in S}
    P=dict(Stand=stand|claws,Low=low|claws,Tall=tall|claws,**{"Claws up":stand|up,"Step, one four":stand|claws|lift(("R1","R3","L2","L4")),"Step, other four":stand|claws|lift(("R2","R4","L1","L3"))}); return {n:b.settle_many(p) for n,p in P.items()}
TAG=re.compile(r"^([RL])([1-4AHMN])_")
def called(j):
    """(joint it belongs to, its name, what this angle does). On a body with a shell every limb has a tag: R1_ the front right leg, LA_ the left arm, LH_ the left head"""
    t=TAG.match(j)
    if t:
        c=("neck","",dict(bend="Nod",sway="Sideways",twist="Turn")[j.split("_")[-1]]) if "join_" in j else called(j[3:])
        if not c: return None
        w={"R":"Right","L":"Left"}[t[1]]+(" leg "+t[2] if t[2].isdigit() else ""); n=c[0].split("_")[0]; return t[0]+n,f"{w}{',' if t[2].isdigit() else ''} {NAMES[n][0].lower() if n in NAMES else n}"+{"N":", low","M":", middle","H":", top"}.get(t[2],""),c[2]
    side=j[-1] if j[-2:] in ("_r","_l") else ""; stem=j[:-2] if side else j
    for k,(n,d) in NAMES.items():
        if stem in d: return k+("_"+side if side else ""),{"r":"Right ","l":"Left ","":""}[side]+(n.lower() if side else n),d[stem]
    return None
def twin(n):
    """the same joint or bone on the other side"""
    z={"_r":"_l","_l":"_r"}.get(n[-2:]); o=n[:-2]+z if z else n; return ("L" if n[0]=="R" else "R")+o[1:] if TAG.match(n) else o if z else ""
class Shot:
    """stands in for Film when the body is drawn from a mesh of its own: one row per moving bone, and how hard each drawn muscle works"""
    def __init__(s,B,S,info,bones,ids,head,flesh,rest,turn): s.B,s.S,s.info,s.bones,s.ids,s.mesh,s.flesh,s.rest,s.turn=B,S,info,bones,ids,head,flesh,rest,turn; s.links=[[mujoco.mj_name2id(B.m,int(mujoco.mjtObj.mjOBJ_ACTUATOR),c) for c in p["c"]] for p in info]; s.head=dict(pieces=[dict(parts=list(range(len(info))),scale=[1.]*len(bones))])
    def shot(s):
        d=s.B.d; mujoco.mj_kinematics(s.B.m,d); r=[]
        for i in s.ids: q=quat(U@d.xmat[i].reshape(3,3)@U.T); r+=[*(U@d.xpos[i]),q[1],q[2],q[3],q[0]]
        s.rows.append(r); s.act.append([int(255*min(1,d.act[l].mean())) if l else 0 for l in s.links])
    def hit(s,o,d,peel,gone):
        """which drawn muscle a line meets first"""
        r=np.array(s.rows[0]).reshape(-1,7); f=s.flesh; x,y,z,w=r[:,3:].T; Q=np.stack([1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w),2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w),2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)],1).reshape(-1,3,3)@s.turn.transpose(0,2,1); c=r[:,:3]-np.einsum("nij,nj->ni",Q,s.rest); P=np.zeros((len(f["P"]),3))
        for k in range(4): b=f["B"][:,k]; P+=f["W"][:,k:k+1]*(np.einsum("nij,nj->ni",Q[b],f["P"])+c[b])
        see=np.array([p["L"]>=peel and i not in gone for i,p in enumerate(s.info)]); return struck(P,f["I"].astype(int),f["U"][:,0].astype(int)[f["I"][:,0].astype(int)],see,o,d)
class Body:
    def __init__(s,spec):
        s.spec=spec; s.shell=spec.get("plan")=="shell"
        if s.shell: s.make_shell(spec)
        else: s.make_human(spec)
        B=s.B; m=B.m; s.mass=float(m.body_mass.sum()); B.d.qpos[:]=m.qpos0; mujoco.mj_forward(m,B.d)
        s.finish(spec)
    def make_shell(s,spec):
        import shell; p=shell.plan(spec); S,P=shell.build(p)
        for q in P:                                                   # a size set by hand comes on top of the plan's
            for k,v in spec.get("size",{}).items():
                if k.startswith(q.tag) and k[3:] in BI:
                    c=BI[k[3:]]
                    while c>0 and BN[c] not in q.size: c=int(par[c])
                    z=q.size[BN[c]] if c>0 else 1.; q.size[k[3:]]=tuple(np.array(z if np.ndim(z) else (z,z))*float(v))
        ALLB["lab"]=lambda: P
        s.B=B=Beast("lab",frame=S.body); head,info,flesh,bones,ids,rest,turn=shell.draw(re.sub(r"\W","_",spec.get("name","body")).lower(),B.m,B.pieces[0].world_at,S,P,PARTS) if s.draws() else ({},[],None,[],[],None,None); s.film=Shot(B,S,info,bones,ids,head,flesh,rest,turn); s.eyes=shell.eyes(P,bones,rest,turn) if bones else []
        for k,j in enumerate(B.jn):
            if "hip_flexion" in j: B.hi[k]=min(B.hi[k],np.radians(p["legs"]["up"]+90+p["legs"]["tilt"]))      # further up, the thigh meets the rim of the shell
    draws=staticmethod(lambda: True)                                  # creatures/crab.py needs no picture
    def make_human(s,spec):
        size={k:float(v) for k,v in spec.get("size",{}).items() if k in BI}
        ALLB["lab"]=lambda: [Piece("",ALL,size=size or None,curl=float(spec.get("curl",.15)))]
        s.B=B=Beast("lab"); m=B.m; s.film=Film(B,"lab"); s.eyes=[]
    def finish(s,spec):
        B=s.B; m=B.m
        for j,(lo,hi) in spec.get("limits",{}).items():
            if j in B.jn: k=B.jn.index(j); B.lo[k],B.hi[k]=np.radians([lo,hi])
        s.groups={}; s.moves=[]
        for k,j in enumerate(B.jn):
            c=called(j)
            if c is None: continue
            g=s.groups.setdefault(c[0],dict(id=c[0],name=c[1],angles=[],bone=B.nm(1,int(m.jnt_bodyid[B.ind[k]])))); g["angles"].append(dict(joint=j,name=c[2],lo=round(float(np.degrees(B.lo[k])),1),hi=round(float(np.degrees(B.hi[k])),1)))
        for g in s.groups.values(): g["bone"]=re.sub("(^|_)humphant_",r"\1humerus_",g["bone"])      # the shoulder is spread over several tiny bones; the upper arm is what one means
        s.zero=np.clip(np.zeros(B.n),B.lo,B.hi); s.ends=[(e,g) for e,gs in B.eg.items() for g in gs]; x=B.d; x.act[:]=0; mujoco.mj_forward(m,x)
    def q(s,pose):
        """a pose as joint angles, lowest point on the floor (or root_z metres above it)"""
        B=s.B; q=s.zero.copy()
        for j,v in pose.items():
            if j in B.jn: k=B.jn.index(j); q[k]=v if j in ("root_x","root_y","root_z") else np.clip(np.radians(v),B.lo[k],B.hi[k])
        z=B.jn.index("root_z"); lift=pose.get("root_z",0.); q[z]=0; s.put(q); q[z]=lift-s.lowest(); s.put(q); return q
    def put(s,q): B=s.B; B.d.qpos[:],s.G=B.full(q); mujoco.mj_kinematics(B.m,B.d); mujoco.mj_comPos(B.m,B.d)
    def lowest(s):
        """the lowest point of anything solid"""
        m,d=s.B.m,s.B.d; low=9.
        for g in range(1,m.ngeom):
            if not m.geom_contype[g]: continue
            R=d.geom_xmat[g].reshape(3,3)[2]; z=m.geom_size[g]; t=int(m.geom_type[g])
            r={2:z[0],3:z[0]+abs(R[2])*z[1],4:np.linalg.norm(R*z),6:np.abs(R)@z}.get(t,z[0]); low=min(low,d.geom_xpos[g][2]-r)
        return low
    def frame(s): s.film.rows=[]; s.film.act=[]; s.film.shot(); r=s.film.rows[0]; s.parts=s.film.act[0]; return [round(float(x),5) for x in r]
    def loads(s,q):
        """standing still like this: what each joint has to hold against what its muscles can do there, and how hard each muscle works"""
        B=s.B; m,d,x=B.m,B.d,B.x; d.qvel[:]=0; d.act[:]=0; d.ctrl[:]=0; mujoco.mj_forward(m,d); G=s.G; n=B.n; f0=d.actuator_force.copy(); passive=d.qfrc_passive.copy()
        x.qpos[:]=d.qpos; x.qvel[:]=0; x.act[:]=1; mujoco.mj_forward(m,x); g=x.actuator_force-f0
        mom=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); g[B.disabled]=0; R=(mom@G).T*g
        pts=[(p,i) for e in B.ends for p,i in B.pts(e) if p[2]<.02]; Jp=np.zeros((3,m.nv)); C=[]
        for p,i in pts: mujoco.mj_jac(m,d,Jp,None,np.asarray(p,float),i); C.append((Jp@G)[2])
        need=G.T@(d.qfrc_bias-passive)-(mom@G).T@f0; root=B.root; W=s.mass*9.81; push=np.zeros(len(pts)); held=0.
        if pts:                                                             # the floor's push that balances the body, shared out as evenly as it can be, the toes sparingly
            A=np.array(C).T; rows=[B.jn.index(j) for j in ("root_z","root_rx","root_ry")]; t=np.array([1.,.7,.7]); push,_=nnls(np.vstack([A[rows]*t[:,None],np.diag([.03 if 'toes' in B.nm(1,i) else .01 for _,i in pts])]),np.r_[need[rows]*t,np.zeros(len(pts))]); need=need-A@push; held=push.sum()/W
        off=float(np.hypot(need[B.jn.index("root_rx")],need[B.jn.index("root_ry")])/W)      # metres the weight is outside what stands on the floor
        free=np.array([c is not None and "neck" not in c[0] for c in map(called,B.jn)]); w=1/np.sqrt(np.diag(G.T@s.mass_matrix()@G)*20+1e-2); A=(R*w[:,None])[free]; b=(need*w)[free]; B.y=None
        a=B.solve(np.c_[A,np.zeros((len(b),1))],b,np.zeros(m.nu+1),np.r_[np.where(B.disabled,0.,1.),0.],1)[:m.nu]; d.act[:]=a; left=(R@a-need); o={}
        for k,j in enumerate(B.jn):
            if not free[k]: continue
            up,dn=R[k].clip(0).sum(),-R[k].clip(None,0).sum(); cap=up if need[k]>0 else dn; o[j]=dict(need=round(float(need[k]),1),can=[round(float(-dn),1),round(float(up),1)],use=round(float(min(9.,abs(need[k])/max(cap,1e-3))),3),short=round(float(abs(left[k])),1))
        com=d.subtree_com[0]; return dict(joints=o,floor=round(float(held),3),off=round(off,3),com=UP(com),push=[UP(p)+[round(float(f))] for (p,_),f in zip(pts,push) if f>1])
    def mass_matrix(s): B=s.B; F=np.zeros((B.m.nv,B.m.nv)); mujoco.mj_fullM(B.m,B.d,F); return F
    def marks(s,q):
        """for every angle: where its joint is, the axis it turns about, and which way the bone after it points"""
        B=s.B; m,d=B.m,B.d; o={}
        for k,j in enumerate(B.jn):
            if called(j) is None: continue
            i=B.ind[k]; b=int(m.jnt_bodyid[i]); kids=[c for c in range(m.nbody) if m.body_parentid[c]==b]; tip=d.xanchor[int(m.body_jntadr[kids[0]])] if B.nm(1,b).endswith("_neck") and m.body_jntnum[kids[0]] else d.xpos[max(kids,key=lambda c:m.body_subtreemass[c])] if kids else d.xipos[b]
            if np.linalg.norm(tip-d.xanchor[i])<.05: tip=d.subtree_com[b]
            o[j]=dict(at=UP(d.xanchor[i]),axis=UP(d.xaxis[i]),tip=UP(tip),now=round(float(np.degrees(q[k])),1))
        return o
    def show(s,pose,full=True):
        q=s.q(pose); r={}
        if full: r["loads"]=s.loads(q)
        else: s.B.d.act[:]=0
        r["marks"]=s.marks(q); r["bones"]=s.frame(); r["work"]=s.parts; r["root"]=[round(float(q[s.B.jn.index("root_z")]),4)]; return r
    def settle(s,pose):
        """the same pose with the feet it stands on flat and the weight well inside them. The lean of the whole body and the ankles do it; the hips and
        the back help only as far as those run out (a man in a deep squat has no ankle left, so he bends forward)"""
        if s.shell: return s.settle_many(pose)
        B=s.B; q=s.q(pose); s.put(q); low={e:min(p[2] for p,_ in B.pts(e)) for e in B.ends if "foot" in e}; feet=[e for e in low if low[e]<min(low.values())+.12]; one=len(feet)==1
        J=["root_rx"]+["ankle_angle_"+e[-1] for e in feet]+(["root_ry","subtalar_angle_"+feet[0][-1]] if one else []); main=len(J); J+=["hip_flexion_"+e[-1] for e in feet]+["flex_extension"]
        ix=[B.jn.index(j) for j in J]; lo,hi=B.lo[ix]+1e-4,B.hi[ix]-1e-4
        for k,j in enumerate(J):
            if j.startswith("root"): lo[k],hi[k]=-1.2,1.2
        v0=np.clip(q[ix],lo,hi)
        def off(v):
            q[ix]=v; s.put(q); mid=[]; o=[]
            for e in feet:
                P=np.array([p for p,_ in B.pts(e)]); c=P-P.mean(0); f=np.linalg.lstsq(c[:,:2],c[:,2],rcond=None)[0]; o+=[f[1]]+([f[0]] if one else []); mid.append((P[:,:2].min(0)+P[:,:2].max(0))/2)
            away=B.d.subtree_com[0][:2]-np.mean(mid,0); away[1]-=np.clip(away[1],-.04,.04)      # anywhere well inside the foot will do: no deeper bow than it takes
            return np.r_[o,3*(away if one else away[1:]),.03*(v-v0)[main:]]
        v=least_squares(off,v0,bounds=(lo,hi),x_scale=.3).x; return dict(pose)|{j:round(float(np.degrees(x)),1) for j,x in zip(J,v) if j in pose or abs(x)>1e-3}
    def settle_many(s,pose):
        """every foot near the floor flat on it, the shell staying as it is tilted: knees and ankles do it"""
        B=s.B; q=s.q(pose); feet=[e for e in B.ends if "foot" in e]; low={e:min(p[2] for p,_ in B.pts(e)) for e in feet}; feet=[e for e in feet if low[e]<.07]; J=[e[:3]+a+e[-2:] for e in feet for a in ("knee_angle","ankle_angle","subtalar_angle")]; ix=[B.jn.index(j) for j in J]; lo,hi=B.lo[ix]+1e-4,B.hi[ix]-1e-4; v0=np.clip(q[ix],lo,hi)
        def off(v):
            q[ix]=v; s.put(q); o=[]; z=[]
            for e in feet: P=np.array([p for p,_ in B.pts(e)]); c=P-P.mean(0); o+=list(np.linalg.lstsq(c[:,:2],c[:,2],rcond=None)[0]); z.append(P[:,2].mean())
            return np.r_[o,8*(np.array(z)-np.mean(z)),.02*(v-v0)]
        v=least_squares(off,v0,bounds=(lo,hi),x_scale=.3,max_nfev=12).x; return dict(pose)|{j:round(float(np.degrees(x)),1) for j,x in zip(J,v)}
    def pull(s,pose,bone,to):
        B=s.B; m,d=B.m,B.d; q=s.q(pose); i=B.bid(bone); goal=U.T@np.asarray(to,float); chain=set(); c=i
        while c>0: chain.add(c); c=int(m.body_parentid[c])
        use=[k for k,j in enumerate(B.jn) if called(j) and int(m.jnt_bodyid[B.ind[k]]) in chain]; limb=[k for k in use if not called(B.jn[k])[0].startswith("back")]; use=limb or use
        if not use: return pose
        Jp=np.zeros((3,m.nv)); q0=q.copy()
        for _ in range(25):
            s.put(q); at=d.xanchor[int(m.body_jntadr[i])].copy() if bone.endswith("_neck") else d.xpos[i].copy(); e=np.clip(goal-at,-.08,.08)      # a neck bone's own origin is far below it
            if np.linalg.norm(e)<.002: break
            mujoco.mj_jac(m,d,Jp,None,at,i); J=(Jp@s.G)[:,use]; A=J.T@J+4e-3*np.eye(len(use)); dq=np.linalg.solve(A,J.T@e+4e-4*(q0-q)[use]); q[use]=np.clip(q[use]+np.clip(dq,-.25,.25),B.lo[use],B.hi[use])
        p=dict(pose)
        for k in use: p[B.jn[k]]=round(float(np.degrees(q[k])),1)
        return p
def between(keys,t,length,loop):
    """the pose at a moment: a smooth curve through the keys, never past them"""
    K=sorted(keys,key=lambda k:k["t"]); n=len(K)
    if n==1: return dict(K[0]["pose"])
    if loop: K=[dict(t=K[-1]["t"]-length,pose=K[-1]["pose"])]+K+[dict(t=K[0]["t"]+length,pose=K[0]["pose"])]
    T=[k["t"] for k in K]; i=int(np.clip(np.searchsorted(T,t,side="right")-1,0,len(K)-2)); u=float(np.clip((t-T[i])/max(1e-6,T[i+1]-T[i]),0,1)); u=u*u*(3-2*u); a,b=K[i]["pose"],K[i+1]["pose"]
    return {j:a.get(j,0.)*(1-u)+b.get(j,0.)*u for j in a.keys()|b.keys()}
def says(body):
    """muscles shot out, by part number: every pull they drive is gone"""
    B=body.B; B.disabled[:]=False
    for q in body.spec.get("cut",[]):
        if body.shell:
            if int(q)<len(body.film.links): B.disabled[body.film.links[int(q)]]=True
            continue
        for c in PARTS[int(q)]["c"]:
            if c in B.pieces[0].muscles: B.disabled[mujoco.mj_name2id(B.m,int(mujoco.mjtObj.mjOBJ_ACTUATOR),B.pieces[0].muscles[c])]=True
def struck(P,F,of,see,o,d):
    """the part whose triangle a line from o along d meets first, or -1"""
    o,d=np.asarray(o,float),np.asarray(d,float); a,b,c=P[F[:,0]],P[F[:,1]],P[F[:,2]]; e,f=b-a,c-a; h=np.cross(d,f); q=(e*h).sum(1); ok=np.abs(q)>1e-12; q=np.where(ok,q,1); t=o-a; u=(t*h).sum(1)/q; g=np.cross(t,e); v=(g@d)/q; l=(f*g).sum(1)/q
    ok&=(u>=0)&(v>=0)&(u+v<=1)&(l>0)&see[of]; return int(of[np.where(ok,l,1e9).argmin()]) if ok.any() else -1
class Flesh:
    """the drawn muscles as triangles, to find which one the mouse is on"""
    def __init__(s):
        V=np.fromfile(DATA+"/muscle_verts.bin","<f4").reshape(-1,18)[:,:3]; F=np.fromfile(DATA+"/muscle_faces.bin","<u4").reshape(-1,3); S=np.fromfile(DATA+"/muscle_skin.bin","u1").reshape(-1,8); v,f,o,k=[],[],[],0; sk=[]
        for i,p in enumerate(PARTS):
            a,n=p["v"]; x=V[a:a+n].copy(); x[:,0]*=-1 if p["side"]=="left" else 1; t=F[p["f"][0]:p["f"][0]+p["f"][1]].astype(int); v.append(x); f.append(t+k); o.append(np.full(len(t),i)); sk.append(S[p["sk"]:p["sk"]+n]); k+=n
        s.V=np.vstack(v); s.F=np.vstack(f); s.of=np.concatenate(o); S=np.vstack(sk); s.b=S[:,:4].astype(int); s.w=S[:,4:]/np.maximum(1,S[:,4:].sum(1,keepdims=True)); s.bind=np.array([b["bind"] for b in J["bones"]]).reshape(-1,3,4)
    def hit(s,bones,scale,o,d,peel,gone):
        r=np.asarray(bones).reshape(-1,7); x,y,z,w=r[:,3:].T; R=np.stack([1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w),2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w),2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)],1).reshape(-1,3,3)*np.asarray(scale)[:,None,None]
        A=R@s.bind; A[:,:,3]+=r[:,:3]; P=np.zeros_like(s.V,dtype=float)
        for j in range(4): T=A[s.b[:,j]]; P+=s.w[:,j:j+1]*(np.einsum("nij,nj->ni",T[:,:,:3],s.V)+T[:,:,3])
        return struck(P,s.F,s.of,np.array([p["L"]>=peel and i not in gone and not p["n"].startswith("Palpebral") for i,p in enumerate(PARTS)]),o,d)
MOVES={"Walk left":"walk left","Walk right":"walk right","Slam":"slam","Claw":"claw","Left + slam":"slam walking left","Right + slam":"slam walking right","Left + claw":"claw walking left","Right + claw":"claw walking right"}
def clip(b,name):
    """a movement the body did with its own muscles in the physics (creatures/crab.py), worked out once for every design and kept in lab/out/clips"""
    import hashlib,subprocess
    C=HERE+"/../creatures/"; h=hashlib.sha1(json.dumps([b.spec.get(k) for k in ("size","limits","curl","plan","build")],sort_keys=True).encode()+name.encode())
    for f in [C+n+".py" for n in ("crab","gait","run","hold","shell","beasts","splice")]+[__file__,DATA+"/demon.mjb"]: h.update(open(f,"rb").read())
    D=HERE+"/out/clips"; os.makedirs(D,exist_ok=True); p=f"{D}/{name.replace(' ','_')}-{h.hexdigest()[:12]}.npz"
    if not os.path.exists(p):
        json.dump(b.spec,open(p+".json","w",encoding="utf8")); r=subprocess.run([sys.executable,C+"crab.py","record",name,p[:-4]+".new.npz",p+".json"],stdin=subprocess.DEVNULL,capture_output=True,text=True); os.remove(p+".json")
        if r.returncode: print(r.stderr); raise RuntimeError("it could not be worked out for this body; lab/out/brain.log says why")
        os.replace(p[:-4]+".new.npz",p)
    z=np.load(p); Q,V,A,F=(z[k].astype(float) for k in "qvaf"); loop=int(z["loop"]); ok=bool(z["ok"]); B=b.B; m,d,x=B.m,B.d,B.x; rx=[B.ind[B.jn.index(j)] for j in ("root_x","root_y")]; T=(len(Q)-1)*.01; fps=60; N=round(T*fps); go=np.zeros(2)
    base=Q[0,rx].copy()
    if loop:                                                            # one round that joins up with itself, on a floor that slides by
        go=(Q[-1]-Q[0])[rx]/T; u=np.linspace(0,1,len(Q))[:,None]; Q[:,rx]-=go*T*u; F[:,:,:2]-=go*T*u[:,:,None]; Q-=(Q[-1]-Q[0])*(u-.5); A-=(A[-1]-A[0])*(u-.5); A=A.clip(0,1); base=Q[:,rx].mean(0)
    Q[:,rx]-=base; F[:,:,:2]-=base; out=[]; worst=(0.,"",0.); free=[c is not None and "neck" not in c[0] for c in map(called,B.jn)]; mom=np.zeros((m.nu,m.nv)); at=np.linspace(0,len(Q)-1,N+1)[:N if loop else N+1]
    for t in at:
        i=min(int(t),len(Q)-2); u=t-i; mix=lambda X: X[i]*(1-u)+X[i+1]*u; q=mix(Q); near=F[i if u<.5 else i+1]
        b.G=s_=B.full(q[B.ind])[1]; d.qpos[:]=q; d.qvel[:]=mix(V); d.act[:]=mix(A); mujoco.mj_forward(m,d); x.qpos[:]=q; x.qvel[:]=d.qvel; x.act[:]=1; mujoco.mj_forward(m,x)
        mujoco.mju_sparse2dense(mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); M_=(mom@s_).T; now=M_@d.actuator_force; R=M_*x.actuator_force; J_={}
        for k,j in enumerate(B.jn):
            if free[k]: dn,up=R[k].clip(None,0).sum(),R[k].clip(0).sum(); J_[j]=dict(need=round(float(now[k]),1),can=[round(float(dn),1),round(float(up),1)],use=round(float(min(1.,abs(now[k])/max(1e-3,up if now[k]>0 else -dn))),3)); w=J_[j]["use"] if abs(now[k])>1 else 0; worst=max(worst,(w,j,len(out)/fps))
        L=dict(joints=J_,off=0.,floor=round(float(near[:,3].sum()/(b.mass*9.81)),3),com=UP(d.subtree_com[0]),push=[UP(g[:3])+[round(float(g[3]))] for g in near if g[3]>1],moving=True); marks=b.marks(q[B.ind]); out.append(dict(loads=L,marks=marks,bones=b.frame(),work=b.parts))
    speed=float(np.hypot(*go)); say="" if not ok else f"Walking{' and striking' if 'walking' in name else ''}, {speed:.2f} m/s." if loop else "Striking."
    return dict(frames=out,fps=fps,worst=worst,length=T,loop=bool(loop),go=[float(go[0]),float(-go[1])],stands=ok,about=say or f"With this body it falls after {T:.1f} s.")
FLESH=None; BODY=None
def answer(r):
    global BODY,FLESH
    w=r["do"]
    if w=="open":
        b=r["body"]; same=BODY and all(BODY.spec.get(k)==b.get(k) for k in ("size","limits","curl","plan","build"))
        if same: BODY.spec=b
        else: BODY=Body(b)
        says(BODY); names=[a["joint"] for g in BODY.groups.values() for a in g["angles"]]+[g["bone"] for g in BODY.groups.values()]
        more=dict(mesh=BODY.film.mesh,flesh=[dict(n=p["n"],side=p["side"],c=p["c"],L=p["L"]) for p in BODY.film.info],eyes=BODY.eyes,drawn=BODY.film.bones) if BODY.shell else {}
        if BODY.shell: more["moves"]=list(MOVES)
        return dict(poses=crab_poses(BODY) if BODY.shell else POSES,twin={n:twin(n) for n in names if twin(n) in names},joints=list(BODY.groups.values()),drawn=SK,mass=round(BODY.mass,1),muscles=int(BODY.B.m.nu),parts=BODY.film.head["pieces"][0]["parts"],scale=BODY.film.head["pieces"][0]["scale"])|more
    if w=="pose": return BODY.show(r["pose"],r.get("full",True))
    if w=="pull":
        p=BODY.pull(r["pose"],r["bone"],r["to"])
        if r.get("both"): p|={twin(j):v for j,v in p.items() if twin(j) and v!=r["pose"].get(j) and twin(j) in BODY.B.jn}
        return dict(pose=p,**BODY.show(p))
    if w=="settle": p=BODY.settle(r["pose"]); return dict(pose=p,**BODY.show(p))
    if w=="pick":
        if BODY.shell: BODY.show(r["pose"],False); return dict(part=BODY.film.hit(r["from"],r["dir"],r.get("peel",0),set(map(int,BODY.spec.get("cut",[])))))
        FLESH=FLESH or Flesh(); BODY.show(r["pose"],False); i=FLESH.hit(BODY.film.rows[0],BODY.film.head["pieces"][0]["scale"],r["from"],r["dir"],r.get("peel",0),set(map(int,BODY.spec.get("cut",[])))); return dict(part=i)
    if w=="clip": return clip(BODY,MOVES[r["name"]])
    if w=="bake":
        m=r["motion"]; L=float(m["length"]); fps=30; N=max(2,round(L*fps)); F=[]; worst=(0.,"",0.)
        for k in range(N):
            o=BODY.show(between(m["keys"],k/fps,L,m.get("loop",True))); F.append(dict(bones=o["bones"],work=o["work"],marks=o["marks"],loads=o["loads"]))
            if o["loads"]["off"]<.03:      # off balance, the sums for standing still mean nothing
                for j,l in o["loads"]["joints"].items(): worst=max(worst,(l["use"] if abs(l["need"])>1 else 0.,j,k/fps))
        return dict(frames=F,fps=fps,worst=worst)
    raise ValueError("no such request: "+w)
if __name__=="__main__":
    for line in sys.stdin:
        if not line.strip(): continue
        r=json.loads(line); t=time.time()
        try: o=answer(r); o["ok"]=True
        except Exception as e: traceback.print_exc(); o=dict(ok=False,why=f"{type(e).__name__}: {e}")
        o["id"]=r.get("id",0); o["ms"]=round(1e3*(time.time()-t),1); b=json.dumps(o,separators=(",",":")).encode(); OUT.write(b"%010d"%len(b)+b); OUT.flush()      # ten digits: how long the answer is
