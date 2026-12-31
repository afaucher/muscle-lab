"""A body whose frame is a shell: one hard bone that does the work of pelvis and ribcage for as many limbs as hang on it.

What makes it a skeleton and not limbs stuck to a lid:
  - every limb has a bay of its own, with a socket held by three struts, up, down and inwards, as a hip socket is held by ilium, ischium and pubis;
  - inside, as in a crab, a long wall runs front to back on each side with walls between the bays branching off it. In crabs the leg muscles start on these
    inner walls and never reach the shell's roof (Glaessner 1960, in Klompmaker et al. 2019, Earth-Science Reviews 194, section 2.3), so that is the rule
    here: a muscle that has lost its pelvis or ribs takes hold of the nearest wall or the floor, and the drawn flesh is stretched to that same place;
  - the roof is held from below along two long grooves, which show on the outside just above the long walls (same paper, section 2.1);
  - in front, as in a crab, the shell has round openings with a thick lip: two sockets above for the necks and two below for the arms. The necks do not end at
    the shell: each is three human necks long, starts deep inside in the soft body, and bends at three places;
  - the legs face outwards, knees up. Walking sideways, as a crab does, is then the direction in which a human leg is strong and bends far.
The leg is thickest in the thigh and thins out below, because that is where a crab keeps its leg muscle: one big flexor and one big extensor in the long
segment, little beyond it (Vidal-Gadea and Belanger 2009, Arthropod Structure and Development 38, figure 2).
World axes as in MuJoCo here: z up, the crab looks along -y, its right is -x. Metres, kilograms."""
from beasts import *; from scipy.spatial import cKDTree; from scipy.interpolate import CubicSpline
OUT=os.path.join(HERE,"../lab/out"); U=np.array([[1,0,0],[0,0,1],[0,-1,0.]]); SHELL="shell"
PLAN=dict(shell=dict(width=1.34,length=1.08,rim=.055,rise=.27,under=.21,plate=.007,flesh=520.),      # flesh: kg per cubic metre of the space inside (gut, gills, air); leg muscles are counted with the legs
    legs=dict(yaw=[-40,-14,14,42],x=[.33,.42,.41,.31],y=[-.27,-.10,.13,.33],z=-.10,tilt=-12.,long=1.25,thick=1.55,shin=1.3,foot=1.5,up=22.),
    arms=dict(x=.325,y=-.405,z=-.045,hole=.112,pitch=62.,yaw=10.,size=1.3,thick=1.55,hand=1.9),heads=dict(x=.125,y=-.345,z=.0,yaw=13.,pitch=[64.,42.,4.],size=1.05,long=3.,hole=.086))      # x, y, z: where the neck starts, inside; pitch: of its three parts, from the bottom; long: against a human neck
def plan(spec):
    """the numbers of a body file on top of the usual ones"""
    return {k:v|(spec.get("build",{}).get(k) or {}) for k,v in PLAN.items()}
class Shell:
    def __init__(s,p):
        s.p=p; h=p["shell"]; s.a,s.b=h["width"]/2,h["length"]/2; s.rim,s.rise,s.under=h["rim"],h["rise"],h["under"]; L=p["legs"]; s.hips=np.array([(x,y,L["z"]) for x,y in zip(L["x"],L["y"])]); s.shoulder=np.array([p["arms"][k] for k in "xyz"]); s.mesh=[]; s.shape()
    # ---- its surfaces. th: angle from straight ahead, right round; r: 0 in the middle, 1 at the rim
    def outline(s,th,r=None):
        """the edge seen from above; its teeth fade out inwards"""
        c,q=np.cos(th),np.sin(th); r=1. if r is None else r; back=np.clip(-c,0,1); t=np.abs(np.angle(np.exp(1j*th))); x=s.a*np.sign(q)*np.abs(q)**.86*(1-.22*back**1.5); y=-s.b*np.sign(c)*np.abs(c)**.80
        k=np.clip((t-.66)/.85,0,1)*5; saw=(k%1)*(t>.66)*(t<1.50); g=1+.060*saw**1.4*np.power(r,16); return np.stack([x,y],-1)*g[...,None]
    def ways(s):
        """where the limbs pass the edge: (angle, half width in metres). Legs in order, then the arm"""
        o=[]
        for h,a in zip(s.hips,s.p["legs"]["yaw"]): q=h[:2]+.20*np.array([np.cos(np.radians(a)),np.sin(np.radians(a))]); o.append((float(np.arctan2(q[0]/s.a,-q[1]/s.b)),.104*s.p["legs"]["thick"]**.5))
        q=s.shoulder[:2]; return o,(float(np.arctan2(q[0]/s.a,-q[1]/s.b)),.085*s.p["arms"]["size"]**.5)
    def rimz(s,th):
        """the edge is lifted over every leg, so that the thigh can rise, and comes down between them"""
        t=np.abs(np.angle(np.exp(1j*th))); L,A=s.ways(); z=s.rim-.030*np.clip((t-2.6)/.5,0,1)+.02*np.exp(-(t/.6)**2)
        for a,w in L: z=z+.045*np.exp(-((t-a)/.15)**2)
        return z+.02*np.exp(-((t-A[0])/.14)**2)
    def dome(s,th,r,thick=0.):
        r=np.asarray(r,float); q=s.outline(th,r)*r[...,None]; z=s.rimz(th)*r**6+(1-r**6)*s.rim+s.rise*np.maximum(0,1-r**2.5)**.60; x,y=q[...,0]/s.a,q[...,1]/s.b; ax=np.abs(x); g=lambda d,w: np.exp(-(d/w)**2)
        neck=y-(-.10+.55*np.clip(ax-.16,0,1)**1.3*-1.0); z=z-.013*g(neck,.035)*(ax<.62)*np.clip((.62-ax)/.15,0,1)                    # the groove across, bending forwards at the sides
        z=z-.017*g(ax-s.keel(q[...,1])/s.a,.030)*np.clip((y+.13)/.1,0,1)*np.clip((.80-y)/.2,0,1)                                       # the two long grooves, over the inner walls
        z=z-.006*g(np.hypot(ax-.045,y+.02),.018)                                                                                       # a pair of small pits by the midline
        z=z+.020*g(np.hypot(ax-.56,(y-.12)*.8),.23)+.012*g(np.hypot(ax-.42,(y+.42)*1.2),.16)+.016*g(np.hypot(x*1.1,(y+.40)*.9),.18)+.010*g(np.hypot(x*1.2,(y-.32)*.8),.20); return np.concatenate([q,(z-thick)[...,None]],-1)
    def keel(s,y): return np.interp(np.asarray(y)/s.b,[-.75,-.35,.15,.60,.90],[.13,.185,.225,.17,.085])      # how far out the long inner wall runs
    def edge(s,th): """where the floor plate ends"""; return s.outline(th,0.)*s.ef(th)[...,None]
    def ef(s,th): """the floor reaches further forward in front, so that the face of the shell stands upright there"""; t=np.abs(np.angle(np.exp(1j*np.asarray(th,float)))); return .66+.17*np.exp(-(t/.82)**4)
    def plate(s,th,r,thick=0.):
        r=np.asarray(r,float); q=s.edge(th)*r[...,None]; z=-s.under+.050*r**3+.006*np.cos(np.pi*np.clip(q[...,1]/.105,-40,40))**8*(r>.25)*(1-r**10)+.008*np.exp(-(q[...,0]/.02)**2); return np.concatenate([q,(z+thick)[...,None]],-1)
    def inside(s,x,y): th=np.arctan2(x/s.a,-y/s.b); o=s.outline(th,0.); return th,np.hypot(x,y)/np.maximum(1e-6,np.hypot(o[...,0],o[...,1]))
    def walls(s):
        """ground plans: the long wall of each side, then the walls between its bays, inner end first"""
        A=[np.array([s.shoulder[0]+.10,s.shoulder[1]+.05])]+[h[:2]+.12*np.array([np.cos(np.radians(a)),np.sin(np.radians(a))]) for h,a in zip(s.hips,s.p["legs"]["yaw"])]; A.append(np.array([.08,s.b*.95])); o=[]
        y=np.linspace(-.36,.86,40)*s.b; o.append(np.stack([s.keel(y),y],1))
        for a,b in zip(A[:-1],A[1:]): m=(a+b)/2; i=np.array([0,m[1]*.80]); i[0]=s.keel(i[1]); th,r=s.inside(*m); e=s.outline(th,0.)*.80; o.append(i+(e-i)*np.linspace(0,1,24)[:,None])
        return [P*[k,1] for k in (1,-1) for P in o]
    def shape(s):
        th=np.linspace(0,2*np.pi,180,endpoint=False); T,Rr=np.meshgrid(th,np.linspace(.03,.95,16),indexing="ij"); C=[s.plate(T,Rr,.010).reshape(-1,3)]; s.wall=[]
        for k,P in enumerate(s.walls()):
            lo=[]; hi=[]
            for q in P: t,r=s.inside(*q); hi.append(s.dome(t,np.minimum(r,.97),.016)[2]); lo.append(s.plate(t,np.minimum(r/s.ef(t),1.),.005)[2])
            lo,hi=np.array(lo),np.array(hi)
            if k%6: u=np.linspace(0,1,len(P)); lo=lo+(hi-lo)*.75*np.clip((u-.55)/.45,0,1)**1.7
            s.wall.append((P,lo,hi)); C.append(np.concatenate([np.c_[P,lo+(hi-lo)*v] for v in np.linspace(0,.93,14)]))
        s.cloud=np.vstack(C); s.tree=cKDTree(s.cloud)
    def nearest(s,p): return s.cloud[s.tree.query(p)[1]]
    # ---- how heavy it is
    def body(s,sp):
        n=60; x,y=np.meshgrid(np.linspace(-s.a,s.a,n)*1.06,np.linspace(-s.b,s.b,n)*1.06); t,r=s.inside(x,y); ok=r<1; top=s.dome(t,np.minimum(r,.999))[...,2]; bot=np.where(r<s.ef(t),s.plate(t,np.minimum(1,r/s.ef(t)))[...,2],-s.under+.050+(r-s.ef(t))/(1-s.ef(t))*(s.rim+s.under-.050)); dA=(x[0,1]-x[0,0])*(y[1,0]-y[0,0]); hgt=np.where(ok,np.maximum(0,top-bot),0); V=hgt.sum()*dA
        area=2.4*ok.sum()*dA+sum(((h-l)*np.linalg.norm(P[-1]-P[0])/len(P)).sum() for P,l,h in s.wall); hard=area*s.p["shell"]["plate"]*1900; soft=V*s.p["shell"]["flesh"]; s.mass=hard+soft; w=hgt/hgt.sum(); c=np.array([0,(w*y).sum(),(w*(top+bot)/2).sum()]); s.com=c; s.parts=(hard,soft)
        b=sp.worldbody.add_body(); b.name=SHELL; b.pos=[0,0,1.]; b.explicitinertial=True; b.mass=s.mass; b.ipos=c; X2,Y2=(w*x*x).sum(),(w*(y-c[1])**2).sum(); Z2=(w*hgt**2/12).sum(); b.inertia=np.array([Y2+Z2,X2+Z2,X2+Y2])*s.mass
        g=b.add_geom(); g.name="shell_solid"; g.type=mujoco.mjtGeom.mjGEOM_ELLIPSOID; g.size=[s.a*.97,s.b*.97,(s.rim+s.rise+s.under)/2]; g.pos=[0,0,(s.rim+s.rise-s.under)/2]; g.mass=0; g.contype=1; g.conaffinity=0; g.group=4; g.friction=[.35,.005,.0001]; return SHELL,np.array([0,0,1.]),b
# The small deep muscles that turn a bent hip outwards. The human muscle model has only the piriformis, which stops doing it when the hip is bent; a person hardly notices, a body
# that stands with its hips bent does. Left side, from the hip joint in metres (forwards, up, to the right): where they start on the pelvis and end on the thigh bone, measured on the drawn
# body; cubic centimetres of the drawn muscle; share of its length that its fibres have (a judgement: long in a strap, short in a fan). Force: as many newtons per square centimetre as the piriformis has.
DEEP={"Quadratus femoris":((-.021,-.046,.020),(-.035,-.038,-.035),12.9,.054,.9),"Inferior gemellus":((-.043,-.029,.029),(-.014,-.010,-.037),4.6,.091,.5),"Superior gemellus":((-.041,.006,.039),(-.010,-.007,-.041),5.4,.098,.5),
    "Obturator internus":((-.043,-.020,.030),(-.013,-.009,-.038),19.2,.142,.3),"Obturator externus":((.028,-.028,.048),(-.021,-.019,-.036),19.9,.112,.4)}      # the internus bends round the edge of the pelvis: it pulls from there
def deep(z):
    d=mujoco.MjData(M); mujoco.mj_kinematics(M,d); f,p=BI["femur_"+z],BI["pelvis"]; k=np.array([1,1,1 if z=="l" else -1]); R=d.xmat.reshape(-1,3,3); return [(n,"pelvis",R[p].T@(d.xpos[f]+R[f]@(np.array(a)*k)-d.xpos[p]),"femur_"+z,np.array(b)*k,"piri_"+z,142.*v/(100*l*s)) for n,(a,b,v,l,s) in DEEP.items()]
def build(p):
    """(shell, pieces). Right side R, left side L; legs 1 to 4 from the front. The front two on the right are left legs and the back two right legs: seen from outside, legs that reach forwards open away from
    each other, so all eight have their wide range towards the ends of the body"""
    S=Shell(p); L,A,H=(p[k] for k in ("legs","arms","heads")); O_=np.array([0,0,1.]); o=[]
    def grip(hip):
        def f(u,q,tip):
            """the end of a muscle goes to the shell; places it only bends over stay with the socket"""
            return S.nearest(q-O_)+O_ if tip else q
        return f
    for k,(w,sx) in enumerate((("R",-1),("L",1))):
        for i in range(len(L["yaw"])):
            front=L["yaw"][i]<0; z=("l" if front else "r") if w=="R" else ("r" if front else "l"); a=-(90+L["yaw"][i]) if w=="R" else 90+L["yaw"][i]      # which way it faces: 90 is straight out to the side
            t,g,f=L["thick"],L["long"],L["foot"]; o.append(Piece(f"{w}{i+1}_",under("femur_"+z),Rz(a)@Rx(L["tilt"]),"femur_"+z,O_+S.hips[i]*[sx,1,1],("",SHELL),size={"pelvis":t,"femur_"+z:(t,g),"tibia_"+z:(L["shin"],g),"talus_"+z:f},bend=None,anchor=grip(i))); o[-1].extra=deep(z)
    for w,sx,z in (("R",-1,"r"),("L",1,"l")): c=A["size"]; o.append(Piece(w+"A_",under("clavicle_"+z),Rz(sx*A["yaw"])@Rx(A["pitch"]),"humerus_"+z,O_+S.shoulder*[sx,1,1],("",SHELL),size={BN[1]:c,"chest_r":c,"chest_l":c,"torso":c,"humerus_"+z:(A["thick"],c),"lunate_"+z:A["hand"]}|{b+z:(c+A["thick"])/2 for b in ("clavicle_","scapula_")},bend=None,anchor=grip(-1),curl=.25))
    S.necks=[]
    for w,sx in (("R",-1),("L",1)):                               # three stacks of neck bones, one on the other; the top one carries the head
        g,l=H["size"],H["long"]/3; at=[Rz(sx*H["yaw"])@Rx(a) for a in H["pitch"]]; foot=[O_+np.array([sx*H["x"],H["y"],H["z"]])]; on=("",SHELL)
        for k,(t,a) in enumerate(zip("NMH",at)):
            P=Piece(f"{w}{t}_",HEAD if t=="H" else {"neck"},a,"neck",foot[-1]-a@(NECK[0]*[g,g,l*g]),on,size={BN[1]:g,"neck":(g,l*g),"head":g},bend=(28,20,32),stiff=90); P.hinge=foot[-1]; P.mirror=w=="L"; foot.append(foot[-1]+a@((NECK[1]-NECK[0])*[g,g,l*g])); on=(P.tag,"neck"); o.append(P)
        S.necks.append(Neck(w,o[-3:],foot,g))
    S.holes=[]                                                    # (middle, way out, half width, half height, whose)
    for n in S.necks: c,f=n.leaves(S); up=np.cross(np.cross(f,[0,0,1.]),f); S.holes.append((c-O_+up/np.linalg.norm(up)*.018,f,H["hole"],H["hole"]*.92,n))
    for sx in (-1,1): f=np.array([sx*.42,-.90,-.12]); S.holes.append((S.shoulder*[sx,1,1]+f/np.linalg.norm(f)*.03+[sx*.012,0,-.012],f/np.linalg.norm(f),A["hole"]*1.05,A["hole"]*.92,None))
    return S,o
NECK=np.array([[.002,.014,.407],[.002,.008,.508]])                       # foot and top of the human neck's column of bones, from the neck bone's origin; world axes
class Neck:
    """the line a long neck follows, and what is drawn along it: a human neck's flesh, stretched. s runs from 0 at its foot to 1 under the skull"""
    def __init__(s,w,pieces,foot,g):
        s.w,s.P,s.foot,s.g=w,pieces,np.array(foot),g; s.at=np.array([p.at for p in pieces]); s.ax=(NECK[1]-NECK[0])/np.linalg.norm(NECK[1]-NECK[0])
        u=np.linspace(0,1,121); k=np.clip(u*3-.5,0,2); i=np.minimum(k.astype(int),1); f=(k-i)[:,None,None]; f=f*f*(3-2*f); R=s.at[i]*(1-f)+s.at[i+1]*f; a,_,b=np.linalg.svd(R); s.u=u; s.R=a@b; L=np.linalg.norm(np.diff(s.foot,axis=0),axis=1).sum(); d=s.R@s.ax; q=np.vstack([[0,0,0],np.cumsum((d[1:]+d[:-1])/2,0)*L/120]); s.C=s.foot[0]+q+np.outer(u,s.foot[-1]-s.foot[0]-q[-1])      # a smooth curve through the kinks, ending exactly under the skull
        s.L=L
    def line(s,u):
        """(place, turn) at u; straight on below the foot"""
        v=np.clip(u,0,1); i=np.minimum((v*120).astype(int),119); f=(v*120-i)[:,None]; C=s.C[i]*(1-f)+s.C[i+1]*f; R=s.R[np.minimum(np.round(v*120).astype(int),120)]; return C+R@s.ax*((np.asarray(u)-v)*s.L)[:,None],R
    def leaves(s,S):
        """where it passes the shell, and which way it goes there"""
        p=s.C-[0,0,1.]; th,r=S.inside(p[:,0],p[:,1]); out=(r>.97)|(p[:,2]>S.dome(th,np.minimum(r,.97))[:,2]); i=int(np.argmax(out)) if out.any() else 80; f=s.R[i]@s.ax; f=f/np.linalg.norm(f); return s.C[i],f
    def flesh(s,q,hd,n,t,hn,ht):
        """a standing human's flesh -> along this neck. q: from the neck bone's origin; hd: where it would be if it all went with the head; n, t: normals and fibres of both.
        Returns places, normals, fibres and how much shell, low, middle, top and head each carry"""
        z0,z1=NECK[:,2]; top=z1-.003-.6*np.clip(.01-q[:,1],0,.10); a=(q[:,2]-z0)/(top-z0); low=np.clip(-a,0,None); mid=NECK[0]+(NECK[1]-NECK[0])*np.clip((q[:,2]-z0)/(z1-z0),0,1)[:,None]; off=(q-mid)*[1,1,0]; r=np.linalg.norm(off,axis=1)      # the chin hangs lower than the back of the skull
        lim=.062+.035*np.clip(low,0,1); off=off*(lim*np.tanh(r/lim)/np.maximum(r,1e-6))[:,None]; u=np.where(a<0,-.25*np.tanh(low/2),np.minimum(a,1)); C,T=s.line(u); o=C+np.einsum("nij,nj->ni",T,off*s.g)
        w=np.clip((a-.72)/.28,0,1); w=(w*w*(3-2*w))[:,None]; e=s.L/s.g/(z1-z0); unit=lambda v: v/np.maximum(1e-9,np.linalg.norm(v,axis=1,keepdims=True)); turn=lambda v,k,h: unit(unit(np.einsum("nij,nj->ni",T,v*[1,1,k]))*(1-w)+h*w)
        c=np.clip(u*3+.5,0,3); W=np.stack([np.clip(1-np.abs(c-k),0,1) for k in range(4)]+[0*c],1)*(1-w); W[:,4]=w[:,0]; return o*(1-w)+hd*w,turn(n,1/e,hn),turn(t,e,ht),W
# ---- the drawn body ------------------------------------------------------------------------------------------------------
LAYOUT=(("P",3),("N",3),("T",4),("C",4),("U",2),("c0",4),("c1",4),("c2",4),("W",4))
def stock(name):
    """the human as the game draws it, written out by the Lab window (figure.gd) the first time it opens"""
    b=open(f"{OUT}/{name}.mesh","rb").read(); n,k=np.frombuffer(b,"<i4",2); at=8; o={}
    for q,w in LAYOUT: o[q]=np.frombuffer(b,"<f4",n*w,at).reshape(n,w).copy(); at+=4*n*w
    o["B"]=np.frombuffer(b,"<i4",4*n,at).reshape(n,4).copy(); at+=16*n; o["I"]=np.frombuffer(b,"<i4",k,at).reshape(-1,3).copy(); return o
def normals(P,F):
    n=np.cross(P[F[:,2]]-P[F[:,0]],P[F[:,1]]-P[F[:,0]]); o=np.zeros_like(P)
    for k in range(3): np.add.at(o,F[:,k],n)
    return o/np.maximum(1e-12,np.linalg.norm(o,axis=1,keepdims=True))
class Hard:
    """collects surfaces made here: shell axes in, drawing axes out"""
    def __init__(s): s.P,s.F,s.O,s.n=[],[],[],0
    def add(s,P,F,occ=1.): P=np.asarray(P,float).reshape(-1,3); s.P.append(P); s.F.append(np.asarray(F)+s.n); s.O.append(np.broadcast_to(occ,len(P))); s.n+=len(P)
    def sheet(s,G,ring=False,out=None,occ=1.):
        """a grid of places as a surface. out: which way its outside faces, for every place"""
        a,b=G.shape[:2]; I=np.arange(a*b).reshape(a,b); i=I if not ring else np.vstack([I,I[:1]]); q=np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4); F=np.vstack([q[:,[0,1,2]],q[:,[0,2,3]]])
        if out is not None and (normals(np.asarray(G,float).reshape(-1,3),F[:,[0,2,1]])*np.asarray(out).reshape(-1,3)).sum()<0: F=F[:,::-1]
        s.add(G,F,np.asarray(occ).reshape(-1) if np.ndim(occ) else occ)
    def slab(s,A,B,ring=False):
        """two sheets, back to back, closed at the edge"""
        s.sheet(A,ring,A-B); s.sheet(B,ring,B-A); e=[(A[:,-1],B[:,-1],A[:,-1]-A[:,-2])]
        if not ring: e+=[(B[:,0],A[:,0],A[:,0]-A[:,1]),(B[-1],A[-1],A[-1]-A[-2]),(A[0],B[0],A[0]-A[1])]
        for k,(x,y,o) in enumerate(e): s.sheet(np.stack([x,y],1),ring and k==0,np.stack([o,o],1))
    def strut(s,a,b,r0,r1,mid=.55,wide=None,n=18,flat=.55):
        """a bony pillar, spread at both ends"""
        a,b=np.asarray(a,float),np.asarray(b,float); t=np.linspace(0,1,17); d=b-a; l=np.linalg.norm(d); d/=max(l,1e-9); w=np.asarray(wide if wide is not None else [0,0,1.],float); w=w-d*(w@d); w=w/np.linalg.norm(w) if np.linalg.norm(w)>1e-3 else np.cross(d,[1,0,.3])/np.linalg.norm(np.cross(d,[1,0,.3])); v=np.cross(d,w); r=(r0*(1-t)+r1*t)*(mid+(1-mid)*np.abs(2*t-1)**2.2); f=np.linspace(0,2*np.pi,n,endpoint=False)
        s.sheet((a+d*(t*l)[:,None])[None]+np.cos(f)[:,None,None]*(w*r[:,None])[None]+np.sin(f)[:,None,None]*(v*r[:,None]*flat)[None],True)
    def cup(s,c,out,r,thick,deep=.62):
        out=np.asarray(out,float)/np.linalg.norm(out); u=np.cross(out,[0,0,1.]); u/=np.linalg.norm(u); v=np.cross(out,u); f=np.linspace(0,2*np.pi,28,endpoint=False); a=np.linspace(np.pi,np.pi*(1-deep),12); g=lambda R: np.asarray(c)+R*(np.cos(a)[None,:,None]*out+np.sin(a)[None,:,None]*(np.cos(f)[:,None,None]*u+np.sin(f)[:,None,None]*v)); s.slab(g(r+thick),g(r),True)
    def opening(s,c,f,a,b):
        """cuts a round hole through everything near c, along f, and gives it a thick lip. Returns the inside edge of the lip, right round, and the hole's own directions"""
        c=np.asarray(c); u=np.cross(f,[0,0,1.]); u/=np.linalg.norm(u); v=np.cross(u,f); ang=np.linspace(0,2*np.pi,56,endpoint=False); ca,sa=np.cos(ang),np.sin(ang); n0=[0]+list(np.cumsum([len(p) for p in s.P])); T=[]
        for i,(P,F,k) in enumerate(zip(list(s.P),list(s.F),n0)):
            x=P-c; X=np.stack([x@u/a,x@v/b,x@f],1); r=np.hypot(X[:,0],X[:,1]); near=(X[:,2]>-.13)&(X[:,2]<.17); t=X[F-k]; T.append(t[(r[F-k].min(1)<1.6)&near[F-k].all(1)]); hit=(r<1)&near
            if hit.any(): keep=~hit[F-k].all(1); g=1/np.maximum(r[hit],.05); P[hit]=c+np.outer(X[hit,0]*g*a,u)+np.outer(X[hit,1]*g*b,v)+np.outer(X[hit,2],f); s.F[i]=F[keep]
        T=np.concatenate(T); A,B,C=T[:,0],T[:,1],T[:,2]; e,g=B-A,C-A; D=e[:,0]*g[:,1]-e[:,1]*g[:,0]; D=np.where(np.abs(D)<1e-9,1e9,D)
        def top(k):
            h=np.full(len(ang),np.nan)
            for i in range(len(ang)):
                q=np.array([ca[i],sa[i]])*k-A[:,:2]; l=(q[:,0]*g[:,1]-q[:,1]*g[:,0])/D; m=(e[:,0]*q[:,1]-e[:,1]*q[:,0])/D; ok=(l>=0)&(m>=0)&(l+m<=1)
                if ok.any(): h[i]=(A[ok,2]+l[ok]*e[ok,2]+m[ok]*g[ok,2]).max()
            ok=~np.isnan(h); h=np.interp(ang,ang[ok],h[ok],period=2*np.pi) if ok.any() else np.zeros(len(ang)); h=np.clip(h,np.median(h)-.08,np.median(h)+.08)
            for _ in range(4): h=(np.roll(h,1)+2*h+np.roll(h,-1))/4
            return h
        h=[top(k) for k in (1.02,1.10,1.18,1.27)]; at=lambda k,z: c+np.outer(ca*k*a,u)+np.outer(sa*k*b,v)+np.outer(z,f)
        G=np.stack([at(1.27,h[3]-.018),at(1.19,h[2]+.010),at(1.09,h[1]+.023),at(1.0,h[0]+.019),at(.945,h[0]+.002),at(.95,h[0]-.024),at(1.0,h[0]-.036),at(1.10,h[0]-.032),at(1.27,h[3]-.018)],1); k=np.linspace(0,8,41); G=CubicSpline(np.arange(9),G,axis=1,bc_type="periodic")(k); s.sheet(G,True,G-G.mean(1,keepdims=True)); return at(.97,h[0]-.026),(u,v,ang)
def shell_mesh(S,pieces):
    h=Hard(); th=np.linspace(0,2*np.pi,300,endpoint=False); T,R=np.meshgrid(th,np.r_[np.linspace(.004,.90,58),np.linspace(.915,1.,10)],indexing="ij"); A=S.dome(T,R); rng=np.random.default_rng(7); q=rng.uniform(-1,1,(420,2))*[S.a,S.b]; k=cKDTree(q).query(A[...,:2].reshape(-1,2))[0].reshape(T.shape); A[...,2]+=.0035*np.exp(-(k/.009)**2)*(R<.97); B=S.dome(T,R*.992,.007+.010*R**8); h.slab(A,B,True)
    T,R=np.meshgrid(th[::2],np.linspace(.004,1.,34),indexing="ij"); h.slab(S.plate(T,R,.008),S.plate(T,R),True)
    for P,lo,hi in S.wall:
        d=np.gradient(P,axis=0); n=np.stack([-d[:,1],d[:,0]],1)/np.linalg.norm(d,axis=1)[:,None]; v=np.linspace(0,1,18); G=np.stack([np.c_[P,lo+(hi-lo)*k] for k in v],1); w=.0035+.014*np.abs(2*v-1)**6; O=np.c_[n,0*lo][:,None,:]*w[None,:,None]; h.slab(G+O,G-O)
    # the edge folds under and runs in to the floor plate, leaving an oval opening for every limb: what is left between them stands where a crab's side plates do
    L,A=S.ways(); W=[(0.,.0)]+L+[(np.pi,.0)]; v=np.linspace(0,1,26)
    for (a,wa),(b,wb) in zip(W[:-1],W[1:]):
        for sx in (1,-1):
            if sx<0 and (a==0 or b==np.pi): continue              # front and back are one piece right across
            hole=np.sqrt(np.maximum(0,1-((v-.47)/.47)**2))**.8; low=lambda t: S.edge(t); rad=lambda t: np.linalg.norm(S.outline(t),axis=-1)
            ta=a+hole*wa/(.62+0*v)*1.0/np.interp(v,[0,1],[1.,.80]); tb=b-hole*wb/(.62+0*v)/np.interp(v,[0,1],[1.,.80]); m=(ta+tb)/2; bad=tb-ta<.05; ta=np.where(bad,m-.025,ta); tb=np.where(bad,m+.025,tb); u=np.linspace(0,1,34); ta=-tb if a==0 else ta; tb=2*np.pi-ta if b==np.pi else tb; T=(ta[None]+(tb-ta)[None]*u[:,None])*sx; V=np.broadcast_to(v,T.shape)
            hi=S.dome(T,np.full(T.shape,.994),.006); lo=S.plate(T,np.ones(T.shape),.004); k=V[...,None]; G=hi*(1-k)+lo*k; G[...,2]-=.035*np.sin(np.pi*V)**1.0*(1-V); G[...,:2]*=(1+.05*np.sin(np.pi*V)*(1-V))[...,None]; up=.006*np.array([0,0,1.]); n=np.cross(np.gradient(G,axis=0),np.gradient(G,axis=1)); n/=np.maximum(1e-9,np.linalg.norm(n,axis=-1,keepdims=True)); lip=(.004+.007*np.abs(2*u-1)**8)[:,None,None]; (h.slab(G+n*lip,G-n*lip) if sx==1 else h.slab(G-n*lip,G+n*lip))
    S.rims=[h.opening(*q[:4]) for q in S.holes]
    # the sockets, each on three struts
    first=len(h.P)
    for P in pieces:
        if P.tag[1] in "1234":
            z="r" if BI["femur_r"] in [i for i in range(M.nbody) if P.K[i]] else "l"; c=P.X[BI["femur_"+z]]-[0,0,1.]; g=P.S[BI["pelvis"]]; sx=-1 if z=="r" else 1; out=P.at@np.array([sx*.80,-.30,-.52]); h.cup(c,out,.027*g,.007*g)
            back=lambda *v: c-out/np.linalg.norm(out)*.018*g+P.at@(np.array([v[0]*sx,v[1],v[2]])*g)
            for v,r0,r1,wide in (((-.015,.030,.13),.026,.060,(0,1,0)),((-.030,.045,-.075),.020,.034,(0,1,0)),((-.085,-.030,-.020),.018,.034,(0,0,1))):
                a=back(*(np.array(v)*.12)); e=S.nearest(back(*v)); h.strut(a,e,r0*g,r1*g,.62,P.at@np.array(wide,float))
        elif P.tag[1]=="A":
            z=P.tag[0].lower(); c=P.X[BI["clavicle_"+z]]-[0,0,1.]; e=S.nearest(c+[0,.02,-.05]); h.strut(c+(e-c)*.06,e,.017*1.1,.040,.7)
    for x in h.P[first:]: th,r=S.inside(x[:,0],x[:,1]); x[:,2]=np.where(r<1,np.clip(x[:,2],S.plate(th,np.minimum(r/S.ef(th),1.))[:,2]+.002,S.dome(th,np.minimum(r,.98))[:,2]-.004),x[:,2])      # the feet of the struts end inside the shell
    P=np.vstack(h.P)@U.T; F=np.vstack(h.F)[:,[0,2,1]]; return P,F
def soft(S,index):
    """what fills the middle of the shell, and the skins that close the openings round neck and shoulder, as in a crab's joints. A list of (name, layer, places in a grid, fibre direction along the
    second index?, weights by bone)"""
    o=[]; O_=np.array([0,0,1.]); y=np.linspace(-.385,.84*S.b,70); f=np.linspace(0,2*np.pi,96,endpoint=False); k=(y-y[0])/(y[-1]-y[0]); end=np.sqrt(np.clip(1-np.maximum((.16-k)/.16,0)**2,0,1))*np.sqrt(np.clip(1-np.maximum((k-.72)/.28,0)**2,0,1)); w=(np.interp(y,[-.385,-.24,.1,.4],[.23,.20,.20,.15]))*end
    top=[]; bot=[]
    for q in y: t,r=S.inside(np.array([.10]),np.array([q])); top.append(S.dome(t,np.minimum(r,.95))[0,2]-.055); bot.append(S.plate(t,np.minimum(r/S.ef(t),1.))[0,2]+.022)
    top=np.minimum(np.array(top),np.interp(y,[-.385,-.25,0],[.06,.09,.30])); bot=np.array(bot); m=(top+bot)/2; hh=(top-bot)/2*end; c,z=np.cos(f)[:,None],np.sin(f)[:,None]; g=1-.075*np.abs(np.cos(f*6.5+.5*np.sin(3*f)))[:,None]**8-.10*np.exp(-(np.angle(np.exp(1j*(f-np.pi/2)))/.16)**2)[:,None]
    G=np.stack([np.sign(c)*np.abs(c)**.8*w*g,np.broadcast_to(y,(96,70)),m+np.sign(z)*np.abs(z)**.85*hh*g],-1); o.append(("Soft body",5,G+O_,{index[SHELL]:np.ones(G.shape[:2])}))
    for (E,(u,v,a)),q in zip(S.rims,S.holes):
        t=np.linspace(0,1,14)[None,:,None]; n=q[4]; c0,f0=q[0],q[1]
        if n: i=int(np.argmin(np.linalg.norm(n.C-O_-c0,axis=1))); i=max(i-16,0); I=n.C[i]-O_+(np.cos(a)[:,None]*u+np.sin(a)[:,None]*v)*.050*n.g; own=index[n.P[min(2,int(n.u[i]*3))].tag+"neck"]
        else: I=E*.62+.38*E.mean(0)-f0*.055; own=index[SHELL]
        G=E[:,None]*(1-t)+I[:,None]*t-f0*(.022*np.sin(np.pi*t)); G=G+f0*(.0025*np.sin(np.pi*t*5)); s_=np.broadcast_to(t[...,0],G.shape[:2]); W={index[SHELL]:1-s_}; W[own]=W.get(own,0)+s_; o.append(("Joint skin",1,G+O_,W))
    return o
def draw(name,m,world,S,pieces,parts):
    """writes the whole body as one skinned mesh for the window. Returns (header, flesh for picking)"""
    fl,bo=stock("flesh"),stock("bones"); J=json.load(open(DATA+"/demon.json")); SK=[b["n"] for b in J["bones"]]; bind=np.array([b["bind"] for b in J["bones"]]).reshape(-1,3,4); bones=[SHELL]; index={SHELL:0}; info=[]; out={}
    fp=fl["U"][:,0].astype(int)
    def tr(P):
        Rb=np.array([U@P.R[BI[n]]@U.T for n in SK]); xb=np.array([U@P.X[BI[n]] for n in SK]); s3=np.array([P.S3[BI[n]] for n in SK])[:,[0,2,1]]; A=Rb@(s3[:,:,None]*bind); A[:,:,3]+=xb; Q=Rb@((1/s3)[:,:,None]*bind[:,:,:3]); return A,Q
    def skin(o,sel,A,Q):
        b,w=o["B"][sel],o["W"][sel]; w=w/np.maximum(1e-6,w.sum(1,keepdims=True)); P=np.zeros((len(sel),3)); N=np.zeros_like(P); T=np.zeros_like(P)
        for k in range(4):
            a=A[b[:,k]]; P+=w[:,k:k+1]*(np.einsum("nij,nj->ni",a[:,:,:3],o["P"][sel])+a[:,:,3]); N+=w[:,k:k+1]*np.einsum("nij,nj->ni",Q[b[:,k]],o["N"][sel]); T+=w[:,k:k+1]*np.einsum("nij,nj->ni",a[:,:,:3],o["T"][sel][:,:3])
        z=lambda v: v/np.maximum(1e-9,np.linalg.norm(v,axis=1,keepdims=True)); return P,z(N),z(T),b,w
    acc={"flesh":[],"bones":[]}; O_=np.array([0,0,1.]); d0=mujoco.MjData(M); mujoco.mj_kinematics(M,d0)
    for P in pieces:
        A,Q=tr(P); keep=np.array([n in P.keep for n in SK]); host=np.zeros(len(SK),int)
        for i,n in enumerate(SK):
            if keep[i]:
                t=P.tag+n
                if t not in index: index[t]=len(bones); bones.append(t)
                host[i]=index[t]
        side={"R":"right","L":"left"}[P.tag[0]]+(" leg "+P.tag[1] if P.tag[1].isdigit() else "")
        neck=next((n for n in S.necks if P in n.P),None)
        for q,e in enumerate(parts):
            if neck and P.tag[1]!="H": break                          # the whole neck's flesh is drawn with its top
            sel=np.flatnonzero(fp==q)
            if not len(sel): continue
            w=fl["W"][sel]; own=(keep[fl["B"][sel]]*w).sum(1)/np.maximum(1e-6,w.sum(1)); k=own.mean(); cab=[c for c in e["c"] if c in P.muscles]; own_=e["n"] if e["n"] in getattr(P,"more",{}) else None; other={"r":"left","l":"right"}.get(next((n[-1] for n in P.keep if n.startswith(("femur","humerus"))),""),"")
            if e["n"]=="Palmar aponeurosis": continue      # the sheet in the palm webs the thumb when it is stretched over an open hand
            if e["side"]==other or k<(.18 if neck else .12 if cab or own_ else .55) or neck and e["n"] in ("Platysma","Iliocostalis colli","Serratus posterior superior"): continue
            p,n,t,b,w=skin(fl,sel,A,Q); mv=[(np.asarray(a),np.asarray(c)) for u in cab+[own_] for a,c in getattr(P,"moved",{}).get(u,[]) if np.linalg.norm(np.subtract(a,c))>1e-6]; lost=1-own
            if mv:                                                  # stretched to where the muscle takes hold now: all of it at that end, nothing at the other
                F=np.array([a for a,_ in mv])@U.T; D=np.array([c-a for a,c in mv])@U.T; g=np.linalg.norm(p[:,None]-F[None],axis=2); near=g.min(1); fix=[]
                for u in cab:
                    tt=int(M.actuator_trnid[u][0]); ks=[x for x in range(M.tendon_adr[tt],M.tendon_adr[tt]+M.tendon_num[tt]) if M.wrap_type[x]==3 and P.K[M.site_bodyid[M.wrap_objid[x]]]]
                    for x in (ks[0],ks[-1]): i=int(M.wrap_objid[x]); bb=M.site_bodyid[i]; fix.append(U@(P.X[bb]+P.R[bb]@(M.site_pos[i]*P.S3[bb])))
                if own_: n0,_,_,b1,p1,_,_=next(x for x in P.extra if x[0]==own_); fix.append(U@(P.X[BI[b1]]+P.R[BI[b1]]@(p1*P.S3[BI[b1]])))
                far=np.linalg.norm(p[:,None]-np.array(fix)[None],axis=2).min(1); f=np.clip(far/(far+near+1e-6),0,1); f=f*f*(3-2*f); ww=np.exp(-((g-near[:,None])/.03)); ww/=ww.sum(1,keepdims=True); p=p+(ww@D)*f[:,None]
            if neck:
                nb=BI["neck"]; ib=SK.index("neck"); B0=(U@d0.xmat[nb].reshape(3,3)@U.T)@bind[ib]; hb=SK.index("head"); at_=lambda v: (lambda z: z/np.maximum(1e-9,np.linalg.norm(z,axis=1,keepdims=True)))(v@B0[:,:3].T)@U
                hd=fl["P"][sel]@A[hb][:,:3].T+A[hb][:,3]; hn=(lambda z: z/np.maximum(1e-9,np.linalg.norm(z,axis=1,keepdims=True)))(fl["N"][sel]@Q[hb].T); ht=(lambda z: z/np.maximum(1e-9,np.linalg.norm(z,axis=1,keepdims=True)))(fl["T"][sel][:,:3]@A[hb][:,:3].T)
                p,n,t,wn=neck.flesh((fl["P"][sel]@B0[:,:3].T+B0[:,3])@U,hd@U,at_(fl["N"][sel]),at_(fl["T"][sel][:,:3]),hn@U,ht@U); p,n,t=p@U.T,n@U.T,t@U.T; ids_=np.array([0]+[index[z.tag+"neck"] for z in neck.P]+[index[P.tag+"head"]]); o4=np.argsort(-wn,axis=1)[:,:4]; w=np.take_along_axis(wn,o4,1); w=w/w.sum(1,keepdims=True); mine=ids_[o4]
            loose=lost>.5
            if loose.any() and mv and not neck:                 # what lies against the lost bone goes with the shell, just inside it
                x=p@U-O_; th,r=S.inside(x[:,0],x[:,1]); top=S.dome(th,np.minimum(r,.97),.014)[:,2]; x[:,2]=np.where(loose&(r<1),np.minimum(x[:,2],top),x[:,2]); low=S.plate(th,np.minimum(r/S.ef(th),1.),.012)[:,2]; x[:,2]=np.where(loose&(r<S.ef(th)),np.maximum(x[:,2],low),x[:,2]); p=(x+O_)@U.T
            i=len(info); info.append(dict(n=e["n"],side=side,c=[P.muscles[c] for c in cab]+([P.more[own_]] if own_ else []),L=e["L"])); I=fl["I"][np.isin(fl["I"][:,0],sel)]; 
            acc["flesh"].append(dict(P=p,N=n,T=np.c_[t,np.ones(len(p))],C=fl["C"][sel],U=np.c_[np.full(len(p),i),fl["U"][sel,1]],c0=fl["c0"][sel],c1=fl["c1"][sel],c2=fl["c2"][sel],W=w,B=mine if neck else host[b],I=np.searchsorted(sel,I)))
        for i in np.flatnonzero(keep):
            sel=np.flatnonzero(bo["B"][:,0]==i); p,n,t,b,w=skin(bo,sel,A,Q); I=bo["I"][np.isin(bo["I"][:,0],sel)]; acc["bones"].append(dict(P=p,N=n,T=np.c_[t,np.ones(len(p))],C=bo["C"][sel],U=np.zeros((len(p),2)),c0=bo["c0"][sel],c1=bo["c1"][sel],c2=bo["c2"][sel],W=w,B=host[b],I=np.searchsorted(sel,I)))
    hard_=shell_mesh(S,pieces)
    for k,(nm,L,G,W) in enumerate(soft(S,index)):
        a,b=G.shape[:2]; h=Hard(); h.sheet(G,True); p=h.P[0]@U.T; F=h.F[0][:,[0,2,1]]; n=normals(p,F); t=np.gradient(G,axis=1).reshape(-1,3)@U.T; t-=n*(t*n).sum(1,keepdims=True); t/=np.maximum(1e-9,np.linalg.norm(t,axis=1,keepdims=True)); one=np.ones((a*b,1)); ln=np.cumsum(np.linalg.norm(np.diff(G,axis=1,prepend=G[:,:1]),axis=2),1).reshape(-1,1); rd=np.linalg.norm(G-G.mean(0),axis=2).max(1).mean(); ac=np.repeat(np.linspace(0,2*np.pi*rd,a,endpoint=False),b)[:,None]
        ks=list(W)[:4]; w=np.zeros((a*b,4)); bb=np.zeros((a*b,4),int)
        for q,z in enumerate(ks): w[:,q]=np.ravel(W[z]); bb[:,q]=z
        i=len(info); info.append(dict(n=nm,side="",c=[],L=L)); acc["flesh"].append(dict(P=p,N=n,T=np.c_[t,one],C=np.tile([.0 if L>1 else .45,1.,0,1.],(a*b,1)),U=np.c_[i*one,0*one],c0=np.c_[t,one],c1=np.c_[p,0*one],c2=np.c_[ac,0*one,ln,one*(31.7+17*k)],W=w,B=bb,I=F))
    p,F=hard_; p=p+U@O_; n=normals(p,F); a=np.where(np.abs(n[:,:1])<.7,[[1.,0,0]],[[0,1.,0]]); t=np.cross(n,a); t/=np.maximum(1e-9,np.linalg.norm(t,axis=1,keepdims=True)); one=np.ones((len(p),1)); hold=np.zeros((len(p),4)); hold[:,0]=1
    acc["shell"]=[dict(P=p,N=n,T=np.c_[t,one],C=np.tile([1.,1.,0,1.],(len(p),1)),U=np.zeros((len(p),2)),c0=np.c_[p,0*one],c1=np.c_[t,0*one],c2=np.c_[n,0*one],W=hold,B=np.zeros((len(p),4),int),I=F)]
    rest=np.array([U@world[b][0] for b in bones]); Rr=np.array([U@world[b][1]@U.T for b in bones]); path=f"{OUT}/{name}.body"; head=dict(file=os.path.abspath(path).replace("\\","/"),surfaces=[],bind=[]); os.makedirs(OUT,exist_ok=True)
    for x,R in zip(rest,Rr): head["bind"].append([*R.ravel().round(6).tolist(),*x.round(6).tolist()])
    with open(path,"wb") as f:
        for k,L in acc.items():
            off=np.r_[0,np.cumsum([len(q["P"]) for q in L])]; d={q:np.vstack([z[q] for z in L]) for q,_ in LAYOUT}; d["B"]=np.vstack([z["B"] for z in L]); d["I"]=np.vstack([z["I"]+o for z,o in zip(L,off)]); out[k]=d; head["surfaces"].append(dict(name=k,verts=int(off[-1]),faces=len(d["I"])))
            for q,_ in LAYOUT: f.write(d[q].astype("<f4").tobytes())
            f.write(d["B"].astype("<i4").tobytes()); f.write(d["I"].astype("<i4").tobytes())
    ids=[mujoco.mj_name2id(m,1,b) for b in bones]; return head,info,out["flesh"],bones,ids,rest,Rr
def eyes(pieces,bones,rest,turn):
    """for each head: the bone it moves with, and where the drawn human head sits on that bone (3x4, by rows)"""
    J=json.load(open(DATA+"/demon.json")); b=np.array(next(q["bind"] for q in J["bones"] if q["n"]=="head")).reshape(3,4); o=[]
    for P in pieces:
        if "head" not in P.keep: continue
        i=bones.index(P.tag+"head"); h=BI["head"]; A=U@P.R[h]@U.T@(P.S[h]*b); A[:,3]+=U@P.X[h]; o.append(dict(bone=i,at=np.c_[turn[i].T@A[:,:3],turn[i].T@(A[:,3]-rest[i])].ravel().round(6).tolist()))
    return o
