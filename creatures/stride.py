"""A first walk for each of the mixed bodies: python creatures/stride.py [numbers] writes lab/skeletons/wNN.js for the review sheet.
Planned, not yet done by muscles in the physics:
  1. the pattern: which hand or foot is in the air when, how fast, how long a step (GAIT);
  2. from that, where the floor pushes at each moment, and the one repeating sway of the weight that fits it (as in gait.py: a pendulum on top of the push);
  3. the limbs reach their marks with bones that keep their length, knees and elbows that only hinge, and feet that roll over heel and ball;
  4. what every joint must give at each moment, against the most its muscles can give in that very pose. Over 1 the walk is more than the body can do.
Coordinates as in bones.py: x its left, y up, z forwards. The body walks on the spot; the floor moves back under it."""
import sys,os,re,json,base64
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, muscles as U
from bones import A,unit
from flesh import rank
import scipy.sparse as sp
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation
K=36; G=9.81; TAU=2*np.pi
def rv(w):
    """turn about the vector w by its length (radians)"""
    a=np.linalg.norm(w); 
    if a<1e-12: return np.eye(3)
    x,y,z=np.asarray(w)/a; c,s=np.cos(a),np.sin(a); return np.array([[c+x*x*(1-c),x*y*(1-c)-z*s,x*z*(1-c)+y*s],[y*x*(1-c)+z*s,c+y*y*(1-c),y*z*(1-c)-x*s],[z*x*(1-c)-y*s,z*y*(1-c)+x*s,c+z*z*(1-c)]])
def deg(x,y,z): return rv(A(0,np.radians(y),0))@rv(A(np.radians(x),0,0))@rv(A(0,0,np.radians(z)))      # x: nose down, y: turn to its left, z: lean to its right side up
def ease(u): u=np.clip(u,0,1); return u*u*u*(10-15*u+6*u*u)
def wave(ph,amp,at=0.,n=1): return amp*np.cos(TAU*n*(ph-at))
# ---- the skeleton as stiff pieces and the joints between them
LEVEL=[(-1,"shoulder blade"),(0,r"^Femur|^femur_|thigh bone|upper foreleg|^Humerus"),(1,r"^Tibia$|^Fibula|^Patella|^Radius|^Ulna|^TibFib|^tibiotarsus|forearm|shin|kneecap"),(2,r"^tarsometa|^Tarsals|cannon|knee bones|hock bones"),(9,r"halanx of|^phalanx[234]"),(8,r"^phalanx1|^Toes|pastern|hoof|^Hand$")]
class Limb: pass
LIGHT=(2,15)          # these two keep the weight of their head's muscles alone, 0.5-0.6 kg: with 4.6 kg their long necks cannot hold it and they fall within two seconds (Alex's choice, 31 December)
class Rig:
    def __init__(s,n):
        s.n=n; s.C,s.fl=U.build(n); C=s.C; s.seg=[]; s.of=[None]*len(C.bones); s.limbs=[]
        for j in C.joints:
            nm=j["name"]; p=A(j["p"])
            if nm in ("hip","shoulder","foreleg shoulder"): L=Limb(); L.kind=dict(hip="leg",shoulder="arm")[nm] if nm!="foreleg shoulder" else "fore"; L.P=[p]; L.names=[nm]; s.limbs.append(L)
            elif re.fullmatch("(second |foreleg )?(knee|elbow|wrist|ankle)|hock|(hind )?fetlock|toe joint",nm):
                kind="arm" if nm.split()[-1] in ("elbow","wrist") and "foreleg" not in nm else None; L=[l for l in s.limbs if (l.kind=="arm")==(kind=="arm") and (len(l.P)<3 or "second" in nm or nm in ("fetlock","hind fetlock","toe joint","ankle","hock"))]; L=[l for l in L if l.P[0][0]*p[0]>-.004 or n in (18,)] or L; L=L[-1]
                if "second" in nm: L.P.insert(2,p); L.names.insert(2,nm)
                else: L.P.append(p); L.names.append(nm)
        s.limbs=[l for l in s.limbs if len(l.P)>=3]
        for L in s.limbs:                                             # a horse's shoulder blade swings on the ribs: the first stretch of its foreleg
            if L.kind=="fore": b=min((b for b in C.bones if b.name=="Horse shoulder blade"),key=lambda b: np.linalg.norm(b.V.mean(0)-L.P[0])); y=b.V[:,1]; L.P.insert(0,b.V[y>y.max()-.05].mean(0)); L.names.insert(0,"shoulder blade")
        s.root=s.new("root",-1,A(0,0,0)); s.parts()
    def new(s,name,parent,piv): s.seg.append(dict(name=name,up=parent,piv=A(piv))); return len(s.seg)-1
    def parts(s):
        C=s.C; n=s.n; mid=[b.V.mean(0) for b in C.bones]; axial={}; limb=[]
        for i,b in enumerate(C.bones):
            nm,t=b.name,b.tag; hu=b.src=="human"
            if b.src=="new" or b.src=="snake": continue
            if (hu and rank(nm)>=5) or (b.src in ("greyhound","chimpanzee") and "Pelvis" not in nm) or (b.src=="ostrich" and re.match("femur|tibio|tarso|phal",nm)) or (b.src=="horse" and re.search("foreleg bone|shoulder blade|forearm|knee|cannon|pastern|hoof|thigh|kneecap|shin|hock",nm)): limb.append(i); continue
            if n==16 and hu and rank(nm)<=2 or n==16 and nm in ("Scapula","Clavicle"): g="root"
            elif b.src in ("horse","greyhound") or b.src=="ostrich" and not nm.startswith("neck"): g="root"
            elif b.src=="ostrich" or nm.startswith("Neck bone") or hu and rank(nm)==3: g="neck"
            elif nm.startswith("Back bone"): g="tail"
            elif b.src=="alligator" or (hu and rank(nm)==0 and nm not in ("Hip bone","Sacrum","Coccyx")) or (hu and rank(nm)==3.5): g="head"
            elif nm.startswith("Vertebra L"): g="lum"
            elif nm in ("Hip bone","Sacrum","Coccyx"): g="root"
            else: g="chest"
            if t in ("low","in") and g in ("chest","neck","head"): g="chest" if n!=16 else "root"
            axial.setdefault((g,t if t in ("L","R") else ""),[]).append(i)
        for (g,t),I in axial.items():
            if g=="root":
                for i in I: s.of[i]=0
        s.chain={}; last={}; s.hub={}
        for g,ups in (("lum",("root",)),("chest",("lum","root")),("neck",("chest","root")),("head",("neck","chest")),("tail",("root",))):
            for (q,t),I in axial.items():
                if q!=g: continue
                up=next((last[(u,t)] for u in ups if (u,t) in last),0); at=s.seg[up]["end"] if up else np.mean([l.P[0] for l in s.limbs if l.kind!="arm"] or [mid[I[0]]],axis=0)
                if g in ("chest","head"):
                    k=s.new(g+t,up,at); s.hub[g+t]=k; s.seg[k]["end"]=np.mean([mid[i] for i in I if re.search("T[1-4]$",C.bones[i].name)] or [mid[i] for i in I],axis=0); last[(g,t)]=k; s.chain[g+t]=[k]
                    for i in I: s.of[i]=k
                    continue
                left=list(I); ids=[]; bird=[mid[i] for i in I if C.bones[i].src=="ostrich"]; bird.sort(key=lambda x: np.linalg.norm(x-at))
                if g=="neck" and len(bird)>1: at=bird[0]-(bird[1]-bird[0])/2; low=at          # a bird's neck turns where its first bone begins, however far off the piece below is
                else: low=None
                while left:
                    i=min(left,key=lambda i: np.linalg.norm(mid[i]-at)); left.remove(i); k=s.new(g+t,up,(mid[i]+at)/2 if ids else low if low is not None else mid[i]*.7+at*.3); s.seg[k]["end"]=mid[i]; s.of[i]=k; at=mid[i]; up=k; ids.append(k)
                last[(g,t)]=up; s.chain[g+t]=ids
        # limbs
        lv={i:next((l for l,r in LEVEL if re.search(r,C.bones[i].name)),8) for i in limb}
        for i in limb:
            if C.bones[i].tag=="two" and lv[i]==1: lv[i]=2
        for L in s.limbs:
            L.side="l" if L.P[0][0]>0 else "r"; L.bones={}
        for i in limb:
            b=C.bones[i]; k=lv[i]; arm=bool(re.search("Humerus|Radius|Ulna|Hand",b.name)) or rank(b.name)==7 and b.src=="human"
            def far(L):
                P=L.P[1:] if L.kind=="fore" else L.P; a=P[min(k,len(P)-1)] if k<8 else P[-1]; q=P[k+1] if k<len(P)-1 else P[-1]; return np.linalg.norm(mid[i]-(a+q)/2)+(9 if arm!=(L.kind=="arm") else 0)
            L=min([l for l in s.limbs if k>=0 or l.kind=="fore"],key=far); L.bones.setdefault(k+(L.kind=="fore")*(k<8),[]).append(i)
        for L in s.limbs:
            if 8 not in L.bones or 2 in L.bones and len(L.P)==3:          # greyhound: the toes hinge on the long foot
                pass
            q=L.bones
            if len(L.P)==3 and 2 in q: a=np.vstack([C.bones[i].V for i in q[2]]); b=np.vstack([C.bones[i].V for i in q[8]]); d,j=cKDTree(b).query(a); w=np.argsort(d)[:30]; L.P.append(a[w].mean(0)); L.names.append("toes")
            hub=[k for g,k in s.hub.items() if g.startswith("chest")]; L.up=0 if L.kind!="arm" or not hub else min(hub,key=lambda k: np.linalg.norm(s.seg[k]["end"]-L.P[0]))
            L.ids=[]; up=L.up; nm=len(L.P)-1
            for k in range(nm): up=s.new(f"{L.kind}{L.side}{k}",up,L.P[k]); L.ids.append(up); [s.of.__setitem__(i,up) for i in q.get(k,[])]
            L.end=s.new(f"{L.kind}{L.side}end",up,L.P[-1]); [s.of.__setitem__(i,L.end) for i in q.get(8,[])]; E=np.vstack([C.bones[i].V for i in q.get(8,[])+q.get(9,[])]); T=np.vstack([C.bones[i].V for i in q[9]]) if 9 in q else None; f=E[:,1]<E[:,1].min()+.03 if n!=16 else np.ones(len(E),bool)
            L.heel=A(L.P[-1][0],E[f,1].min(),max(E[f,2].min(),L.P[-1][2]-.09)); L.foot=E
            if T is not None: z=T[:,2].min(); a=T[T[:,2]<z+.02]; L.ball=A(L.P[-1][0]*.5+a[:,0].mean()*.5,a[:,1].mean(),z+.008); L.tip=s.new(f"{L.kind}{L.side}tip",L.end,L.ball); [s.of.__setitem__(i,L.tip) for i in q[9]]
            else: L.ball=A(L.P[-1][0],E[:,1].min(),np.quantile(E[f,2],.85)); L.tip=None
            if n==6 and L.kind=="leg": L.heel[2]=min(E[f,2].max(),L.P[-1][2]+.05)          # its feet point backwards, so the heel is on the other side of the ankle
            # hinges: each middle joint bends about the axis it is bent about at rest
            D=np.diff(np.array(L.P),axis=0); L.D=D; ax=[]
            for a,b in zip(D,D[1:]): c=np.cross(a,b); ax.append((np.linalg.norm(c)/(np.linalg.norm(a)*np.linalg.norm(b)),c))
            best=max(ax,key=lambda c:c[0])[1]; L.ax=[unit(c) if m>.12 else unit(best)*(1 if c@best>=0 else -1) for m,c in ax]; L.bent=[np.arcsin(min(1,m)) if a@b>0 else np.pi-np.arcsin(min(1,m)) for (m,c),a,b in zip(ax,D,D[1:])]; L.long=np.linalg.norm(D,axis=1).sum()
        for a in s.limbs:
            m=[b for b in s.limbs if b is not a and b.kind==a.kind and abs(b.P[0][0]+a.P[0][0])<.06 and np.linalg.norm((b.P[0]-a.P[0])*A(0,1,1))<.12]; a.mate=m[0] if m else None
        done=[i for i in range(len(C.bones)) if s.of[i] is not None]; t=cKDTree(np.vstack([C.bones[i].V[::3] for i in done])); own=np.concatenate([[i]*len(C.bones[i].V[::3]) for i in done])
        for i in range(len(C.bones)):
            if s.of[i] is None: s.of[i]=s.of[own[np.median(t.query(C.bones[i].V[::5])[1]).astype(int)]] if False else s.of[np.bincount(own[t.query(C.bones[i].V[::3])[1]]).argmax()]
        s.kids=[[] for _ in s.seg]; [s.kids[g["up"]].append(i) for i,g in enumerate(s.seg) if g["up"]>=0]
        B=np.zeros((len(s.seg),4))                                     # weight of each piece, from the muscle on it; bone and the rest go with it
        bt=cKDTree(np.vstack([b.V[::3] for b in C.bones])); bo=np.concatenate([[s.of[i]]*len(b.V[::3]) for i,b in enumerate(C.bones)]); s.bt,s.bo=bt,bo
        for m in s.fl.out:
            L=np.array(m.line); g=bo[bt.query(L[1:-1] if len(L)>3 else L)[1]]; w=1060*m.vol/.42/len(g)
            for k,p in zip(g,L[1:-1] if len(L)>3 else L): B[k]+=w*np.r_[p,1]
        for k in {s.of[i] for i,b in enumerate(C.bones) if b.src=="ostrich" and b.name.startswith("neck")}: B[k]*=.42/.6     # a bird's neck is light: 2-4% of the bird, where muscle/.42 made it 14%
        s.solid={}                                                     # a human head is mostly brain and bone, which its muscles know nothing of: 4.6 kg, its middle just in front of and above the ears. solid: piece -> spread of that weight about its middle (kg m2)
        for k in {s.of[i] for i,b in enumerate(C.bones) if b.src=="human" and b.name=="Sphenoid bone" and s.seg[s.of[i]]["name"][:4]=="head" and n not in LIGHT}:
            mid_=np.vstack([b.V for i,b in enumerate(C.bones) if s.of[i]==k and b.name=="Sphenoid bone"]).mean(0); B[k]=4.6*np.r_[mid_,1]; s.solid[k]=.022
        s.mass=B[:,3].sum(); s.w=B[:,3]; s.com=B[:,:3]/np.maximum(B[:,3:],1e-9)
    def fk(s,root,ax):
        """turns and places of the trunk pieces: root=(turn,shift), ax: chain name -> degrees shared out along it"""
        R=[None]*len(s.seg); t=[None]*len(s.seg); R[0],t[0]=root
        for name,ids in s.chain.items():
            d=A(ax.get(name,ax.get(re.sub("[LR]$","",name),(0,0,0)))); 
            if callable(ax.get(name+"*")): f=ax[name+"*"]
            else: f=lambda i,m: d/m
            for i,k in enumerate(ids): u=s.seg[k]["up"]; q=s.seg[k]["piv"]; r=R[u]@deg(*f(i,len(ids))); R[k]=r; t[k]=R[u]@q+t[u]-r@q
        return R,t
    def reach(s,L,R,t,goal,Rend,x,want):
        """bend one limb so that its last joint is at goal. x: start (three turns of the hip, one per hinge). want: the bend it likes"""
        Ru,p0=R[L.up],R[L.up]@L.P[0]+t[L.up]; m=len(L.ax)
        def go(x):
            r=Ru@rv(x[:3]); p=p0+r@L.D[0]; Q=[r]
            for i in range(m): r=r@rv(L.ax[i]*x[3+i]); p=p+r@L.D[i+1]; Q.append(r)
            return p,Q
        lo=np.array([-b+.06 for b in L.bent]); w=np.r_[.05,.10,.10,[.05]*m]
        def res(x): return np.r_[(go(x)[0]-goal)*30,w*(x-want),np.maximum(0,lo-x[3:])*8,np.maximum(0,x[3:]+L.bent-2.6)*8]
        mu=1e-3; r=res(x)
        for _ in range(60):
            J=np.stack([(res(x+e)-r)/1e-5 for e in np.eye(len(x))*1e-5],1); d=np.linalg.solve(J.T@J+mu*np.eye(len(x)),-J.T@r); r2=res(x+d)
            if r2@r2<r@r: x,r,mu=x+d,r2,max(1e-7,mu*.2)
            else: mu*=6
            if np.abs(d).max()<1e-5 or mu>1e6: break
        p,Q=go(x); s.put(L,R,t,p0,Q); return x,np.linalg.norm(p-goal)
    def put(s,L,R,t,p0,Q):
        p=p0
        for k,r,d,P in zip(L.ids,Q,L.D,L.P): R[k]=r; t[k]=p-r@P; p=p+r@d
        L.now=p
# ---- the walks. P seconds a cycle, v metres a second, air share of the cycle a foot is in the air, at when each limb lifts (0-1), lift metres, land and push: toes up on landing, heel up at the end, in degrees; wide: how far apart the feet, against the drawn pose; thigh: how much further forward the thighs of three-part hind legs are held, degrees
def G_(**k): return dict(dict(P=1.1,v=1.1,air=.38,at={},lift=.06,land=18,push=38,lean=(0,0,0),ax=lambda ph:{},free=lambda L,ph:(0,0,0,0),low=.0,yaw=lambda ph:0.,roll=lambda ph:0.,wide=1.,fore=0.,thigh=0.,say=""),**k)
def man(ph,s=1.): return dict(lum=(0,wave(ph,-5*s,.19),wave(ph,2*s,.19)),neck=(0,wave(ph,2.*s,.19),0),chest=(0,wave(ph,-3*s,.19),0))      # shoulders turn against the hips
def swing(a,b=18,out=0): return lambda L,ph: (lambda q: (-q*a,0,(out if L.side=="l" else -out),max(0,q)*b))(np.cos(TAU*(ph-(.19 if L.side=="l" else .69))))
BI=dict(legr=0.,legl=.5)
def four(d): return dict(legr=0.,armr=d,legl=.5,arml=.5+d,forer=d,forel=.5+d)
def sly(p,wide=30.,turn=28.):
    """the long neck of 15: over two double steps the head slides to its left, waits, slides to its right, waits. p runs 0-2; the neck's base leads, its top follows a little later and bends back, so the head keeps facing forwards"""
    side=lambda x: (lambda u: 1-2*ease((u-.30)/.20) if u<.5 else -1+2*ease((u-.80)/.20))((x/2)%1.)
    def neck(i,m):
        u=(i+.5)/m; a=side(p-.16*u)                                         # the lower half leans out, the upper half bends back
        return wave(p,8,.15,2)/m,(wave(p,5,.19)+turn*a*TAU*np.sin(TAU*(u-.5))*(u>.5))/m,-wide*a*np.pi*np.cos(np.pi*u)/m
    return {"neck*":neck,"head":(-wave(p,8,.15,2),0,0)}
GAIT={
 1:G_(P=1.2,v=1.05,at=BI,ax=lambda p:man(p,.8),free=swing(9,8),yaw=lambda p:wave(p,5,.19),say="A heavy, even walk. The four arms hardly swing, so that whatever they hold stays level."),
 2:G_(P=1.05,v=1.5,wide=1.5,thigh=-12,at=BI,air=.40,lift=.06,land=0,push=42,ax=lambda p:dict(neck=(wave(p,7,.1,2),0,0),head=(-wave(p,7,.1,2),0,0)),yaw=lambda p:wave(p,3,.19),say="A bird's walk: the thigh stays almost level and the lower leg does the stepping. The head nods once a step."),
 3:G_(P=1.25,v=.95,at=BI,ax=lambda p:man(p,.7),free=swing(8,6,6),lean=(4,0,0),yaw=lambda p:wave(p,5,.19),say="Leans in a little, arms held wide, chest shut."),
 6:G_(P=.72,v=.75,at=four(.5),air=.42,lift=.05,land=6,push=25,yaw=lambda p:wave(p,3,.2),say="Scuttles: opposite hand and foot together, short quick steps, the belly level."),
 7:G_(P=1.3,v=.40,wide=.95,fore=-.08,low=-.03,at=four(.5),air=.36,lift=.05,land=6,push=30,yaw=lambda p:wave(p,9,.25),roll=lambda p:wave(p,3,.25),say="A crocodile's high walk: the back bends from side to side to lengthen each step, and the tail swings the other way.",
    ax=lambda p:{"lum":(0,wave(p,-14,.25),0),"chest":(0,wave(p,-4,.25),0),"neck":(0,wave(p,7,.25),0),"tail*":lambda i,m:(0,2.6*np.cos(TAU*(p-.25-.55*i/m))*(.4+i/m),0)}),
 11:G_(P=1.25,v=1.30,wide=1.6,thigh=24,at=four(.25),air=.36,lift=.05,land=4,push=32,ax=lambda p:dict(lum=(wave(p,2,.1,2),wave(p,-2,.2),0),neck=(-wave(p,2,.1,2),0,0)),free=swing(7,8),say="A horse's four-beat walk: hind foot, fore foot on the same side, then the other side. The human half gives at the waist and keeps its head still."),
 13:G_(P=.95,v=.50,fore=-.20,at=four(.25),air=.36,lift=.06,land=4,push=30,yaw=lambda p:wave(p,3,.2),ax=lambda p:dict(lum=(wave(p,4,.1,2),wave(p,-6,.2),0),neck=(-wave(p,4,.1,2)-8,0,0)),say="Stalks like a cat, one paw at a time, shoulders low."),
 14:G_(P=1.75,v=1.30,wide=1.15,at=BI,air=.38,lift=.22,land=0,push=40,ax=lambda p:dict(lum=(-12+wave(p,5,.0,2),0,wave(p,8,.84)),chest=(-5+wave(p,3,.0,2),0,wave(p,4,.84))),free=lambda L,p:(wave(p,9,.1,2),0,wave(p,6,.5),wave(p,6,.2,2)),say="Long slow bird steps. The human half hangs between them and sways away from each leg as it comes past, arms drawn in so the knees miss them."),
 15:G_(P=1.12,v=1.15,at=BI,laps=2,late=sly,ax=lambda p:man(p)|dict(neck=(wave(p,8,.15,2),wave(p,5,.19),0),head=(-wave(p,8,.15,2),0,0)),free=swing(20),yaw=lambda p:wave(p,6,.19),say="A person's walk below, a snake above: the head glides out to one side, holds still there for a step, then slides across to the other. The neck bends in an S and the eyes stay on you."),
 16:G_(P=1.7,v=.40,at=dict(arm0=0.,arm1=.5),air=.36,lift=-.13,land=0,push=0,yaw=lambda p:wave(p,34,.68),say="Hand over hand along two pipes. The body swings below and turns towards the reaching arm. The lower arms stay free.",free=lambda L,p:(wave(p,5,.3,2),0,0,wave(p,5,.3,2))),
 18:G_(P=1.35,v=.80,at=BI,air=.34,ax=lambda p:{"lumL":(0,wave(p,-3,.19),wave(p,3,.1)),"lumR":(0,wave(p,-3,.19),wave(p,3,.2))},free=swing(8,8),yaw=lambda p:wave(p,4,.19),say="Slow, and wide on its feet: two chests make it top-heavy, so it sways further over each foot."),
 20:G_(P=2.2,v=.35,wide=.75,fore=-.10,at=four(.25),air=.24,lift=.12,land=0,push=14,yaw=lambda p:wave(p,2,.2),say="One long limb at a time, three always on the floor. Its hips and elbows are still far too weak for this: no muscle a person has pulls the right way with the knees above the back."),
}
def plan(n,talk=1,**over):
    s=Rig(n); g=GAIT[n]|over; P,v,air=g["P"],g["v"],g["air"]; st=1-air; walk=[]; hang=n==16
    for i,L in enumerate(s.limbs): L.at=g["at"].get(f"{L.kind}{i}" if hang else L.kind+L.side) if not hang or i<2 else None; 
    if n in (1,2,3,14,15,18,11): 
        for L in s.limbs:
            if L.kind=="arm": L.at=None
    walk=[L for L in s.limbs if L.at is not None]; free=[L for L in s.limbs if L.at is None]; s.walk=walk; s.g=g
    com0=(s.com*s.w[:,None]).sum(0)/s.mass; half=v*st*P/2
    for L in walk:
        m=L.mate if L.mate in walk else None; q=(L.heel+L.ball)/2; h=q.copy()
        if m is not None: o=(m.heel+m.ball)/2; h[2]=(q[2]+o[2])/2; h[0]=(abs(q[0])+abs(o[0]))/2*np.sign(q[0]) if not hang else q[0]
        h[0]*=g["wide"]; h[2]+=g["fore"]*(L.kind=="arm"); L.shift=h-q; L.shift[1]=0; b=[(x+y)/2-x for x,y in zip(L.bent,m.bent)] if m is not None else [0]*len(L.bent); L.like=np.r_[0,0,0,b]; 
        if m is not None and len(L.ids)>2 and g["thigh"]: lean=lambda Q: np.arctan2(Q.P[1][2]-Q.P[0][2],Q.P[0][1]-Q.P[1][1]); L.like[0]=(lean(L)-lean(m))/2-np.radians(g["thigh"]*(L.kind=="leg"))          # a leg of three parts can reach the same spot in many ways: both of a pair want the same one, however the body was drawn
        L.x=np.r_[0,0,0,[0.]*len(L.bent)]; L.home=h
    if len(walk)==2 and not hang: dz=com0[2]-np.mean([L.home[2] for L in walk]); com_z=dz
    # share of the weight on each limb when all stand
    H=np.array([L.home for L in walk]); M=np.vstack([H[:,0]*3,H[:,2]*3,np.ones(len(H))*30]); from scipy.optimize import nnls
    sh=nnls(np.vstack([M,.3*np.eye(len(H))]),np.r_[com0[0]*0,com0[2]*3,30,np.full(len(H),.3/len(H))])[0] if len(walk)>2 else np.full(len(H),.5); sh/=sh.sum(); 
    for L,w in zip(walk,sh): L.share=w
    if len(walk)>2:
        for L in walk: L.share=(L.share+(L.mate.share if L.mate in walk else L.share))/2
    ph=np.arange(K)/K
    def foot(L,p):
        """what the foot does: (along, up, toes-up angle, how far the toes stay flat, on the floor?, load 0-1, push point heel 0 to ball 1)"""
        u=(p-L.at)%1.; a,b=np.radians(g["land"]),np.radians(g["push"])*(L.foot[:,2].mean()>L.P[-1][2]-.02)          # a foot that points backwards is set down and picked up flat
        a*=b>0 or g["push"]==0
        if u<air: q=u/air; return -half+2*half*ease(q),g["lift"]*np.sin(np.pi*q)**2*(1 if hang else (1+.5*np.sin(TAU*q))),(-b+(a+b)*ease(q*1.15)),1-ease(q*2.5) if q<.5 else 0.,False,0.,.5
        q=(u-air)/st; r=min(.45,.10/st); f=a*(1-ease(q/.16)) if q<.16 else -b*ease((q-.62)/.38)**1.0 if q>.62 else 0.; return half-2*half*q,0.,f,1. if f<=0 else 0.,True,min(1,q/r,(1-q)/r),ease(q/.8)
    Z=np.zeros((K,2)); load=np.zeros((K,len(walk))); cop=np.zeros((K,len(walk),3))
    for k,p in enumerate(ph):
        for i,L in enumerate(walk):
            z,y,f,fl,on,c,q=foot(L,p); load[k,i]=(c+1e-6)*L.share; pt=(L.heel*(1-q)+L.ball*q if not hang else L.home-L.shift)+L.shift; cop[k,i]=pt+A(0,0,z)
        if len(walk)>2:                                              # among the feet that are down, the weight is shared so that it stays as near the middle as it can
            e=load[k]/np.array([L.share for L in walk]); w=load[k]/load[k].sum(); q=.10/np.sqrt(e+1e-5); load[k]=nnls(np.vstack([cop[k][:,[0,2]].T,30*np.ones(len(walk)),np.diag(q)]),np.r_[com0[[0,2]],30,q*w])[0]
        load[k]/=load[k].sum(); Z[k]=(load[k][:,None]*cop[k][:,[0,2]]).sum(0)
    h=com0[1] if not hang else 1.6-com0[1]; w2=G/max(.2,h); om=TAU*np.fft.rfftfreq(K,1/K)[:,None]/P; F=np.fft.rfft(Z,axis=0); F[7:]=0; Ck=F*w2/(w2+om**2) if not hang else F*w2/(w2+om**2)*.6; Ck[0]=F[0]; c=np.fft.irfft(Ck,K,axis=0); acc=np.fft.irfft(-om**2*Ck,K,axis=0)
    off=np.zeros((K,3)); off[:,[0,2]]=c-com0[[0,2]]; Y=np.zeros(K); top=1e9
    def low(y,m=3): f=np.fft.rfft(y); f[m+1:]=0; return np.fft.irfft(f,K)
    T=None
    for turn in range(4):
        fr=[]; miss=0; room=np.full(K,1e9); cm=np.zeros((K,3))
        for lap in range(2 if turn<3 else 3):
            for k,p in enumerate(ph):
                Rr=deg(*g["lean"])@deg(0,g["yaw"](p),g["roll"](p)); pc=com0 if not hang else A(0,1.,0); root=(Rr,pc-Rr@pc+off[k]+A(0,Y[k],0)); R,t=s.fk(root,g["ax"](p)); er=0
                for i,L in enumerate(walk):
                    z,y,f,fl,on,_,_=foot(L,p); Rf=rv(A(-f,0,0)); pv=L.heel if f>0 else L.ball; e=pv+Rf@(L.P[-1]-pv)+L.shift+A(0,y,z); p0=R[L.up]@L.P[0]+t[L.up]
                    if on or not hang and False:
                        d=e-p0; r=(.985 if not hang else .97)*L.long; hz=d[0]**2+d[2]**2; up=np.sqrt(max(1e-6,r*r-hz)); room[k]=min(room[k],(up+d[1]) if not hang else up-d[1])      # how much higher the body may go before this limb is too short
                    L.x,m=s.reach(L,R,t,e,Rf,L.x,L.like); er=max(er,m); R[L.end]=Rf; t[L.end]=e-Rf@L.P[-1]
                    if L.tip is not None: Rt=rv(A(-f*(1-fl),0,0)); b=Rf@L.ball+t[L.end]; R[L.tip]=Rt; t[L.tip]=b-Rt@L.ball
                for L in free:
                    a=np.radians(A(g["free"](L,p))); Ru=R[L.up]; Q=[Ru@rv(A(a[0],0,0))@rv(A(0,a[1],a[2]))]
                    for i,x in enumerate(L.ax): Q.append(Q[-1]@rv(x*(a[3] if i==0 else 0)))
                    s.put(L,R,t,Ru@L.P[0]+t[L.up],Q); R[L.end]=Q[-1]; t[L.end]=L.now-Q[-1]@L.P[-1]
                    if L.tip is not None: R[L.tip],t[L.tip]=R[L.end],t[L.end]
                if lap==(1 if turn<3 else 2): fr.append((np.array(R),np.array(t))); miss=max(miss,er); cm[k]=(s.w[:,None]*(np.einsum("nij,nj->ni",fr[-1][0],s.com)+fr[-1][1])).sum(0)/s.mass
        if turn<3:
            off[:,0]+=c[:,0]-cm[:,0]; off[:,2]+=c[:,1]-cm[:,2]
            if not hang and len(walk)>2: Y=np.full(K,min(-g["low"],(Y+room).min()))
            elif not hang: y=np.minimum(Y+room,-g["low"]); q=low(y); q-=max(0,(q-Y-room).max()); Y=q
            else: y=np.maximum(Y-room,-.02); q=low(y); Y=q+max(0,(Y-room-q).max())      # hanging: the body rises when the arms spread
    s.R=np.array([f[0] for f in fr]); s.t=np.array([f[1] for f in fr]); s.miss=miss; s.Y=Y
    ay=np.fft.irfft(-(TAU*np.fft.rfftfreq(K,1/K)/P)**2*np.fft.rfft(low(cm[:,1])),K); s.off=off; s.com0=com0; s.room=room; s.up=s.mass*(ay+G); s.cm=cm; s.load,s.cop=load,cop; s.on=np.array([[foot(L,p)[4] for L in walk] for p in ph]); s.balls=balls(s)
    if g.get('clear',1): avoid(s)
    s.need=effort(s); return s
# ---- keeping a body out of itself
def balls(s):
    """the body as balls along its bones, each as thick as the flesh round it: (piece, middle, radius, limb number or -1 for the trunk)"""
    who={}
    for i,L in enumerate(s.limbs): who.update({k:i for k in [*L.ids,L.end]+([L.tip] if L.tip is not None else [])})
    c=[];k=[]
    for i,b in enumerate(s.C.bones):
        V=b.V; left=np.ones(len(V),bool)
        while left.any(): j=np.argmax(left); near=np.linalg.norm(V-V[j],axis=1)<.035; q=near&left; c.append(V[near].mean(0)); k.append(s.of[i]); left&=~q
    c,k=np.array(c),np.array(k); X=np.vstack([np.asarray(m.V)[::4] for m in s.fl.out]); d,j=cKDTree(c).query(X); r=np.array([np.quantile(d[j==i],.7) if (j==i).sum()>5 else .012 for i in range(len(c))]); return k,c,np.clip(r,.012,.12),np.array([who.get(i,-1) for i in k])
def gaps(s,R,t,I,J):
    """the room between balls I and balls J in every frame: below nought they are inside each other"""
    k,c,r,_=s.balls; P=lambda I: np.einsum("fnij,nj->fni",R[:,k[I]],c[I])+t[:,k[I]]; a,b=P(I),P(J); d=np.sqrt(np.maximum(0,(a**2).sum(-1)[:,:,None]+(b**2).sum(-1)[:,None]-2*a@b.transpose(0,2,1))); return d-r[I][None,:,None]-r[J][None,None]
def bumps(s):
    """the deepest that any limb goes into another limb, or further into the trunk than it stands at rest: (metres, limb, other)"""
    who=s.balls[3]; E,o=np.tile(np.eye(3),(1,len(s.seg),1,1)),np.zeros((1,len(s.seg),3)); out=[]
    for i,L in enumerate(s.limbs):
        for j in range(-1,i):
            I,J=np.where(who==i)[0],np.where(who==j)[0]
            if not len(I) or not len(J): continue
            g=gaps(s,s.R,s.t,I,J); g=g-np.minimum(0,gaps(s,E,o,I,J)); f=g.min((1,2)); out.append((round(float(f.min()),3),int((f<-.005).sum()),L.kind+L.side,"trunk" if j<0 else s.limbs[j].kind+s.limbs[j].side))
    return sorted(out)
def avoid(s,room=.015):
    """the free arms steer round the legs, the trunk and each other: a smooth change to their swing, as small as will do, the same for a left and a right arm to start from"""
    from scipy.optimize import least_squares
    who=s.balls[3]; ph=np.arange(len(s.R))/K; W=np.stack([np.ones(len(ph)),np.cos(TAU*ph),np.sin(TAU*ph),np.cos(2*TAU*ph),np.sin(2*TAU*ph)]); E,o=np.tile(np.eye(3),(1,len(s.seg),1,1)),np.zeros((1,len(s.seg),3)); arms=[]
    def pose(L,R0,t0,W,x):
        a=x.reshape(3,5)@W; R,t=R0.copy(),t0.copy(); Ru=R0[:,L.up]; S=Rotation.from_rotvec(np.c_[a[0],0*a[0],a[1]]).as_matrix(); p=np.einsum("fij,j->fi",Ru,L.P[0])+t0[:,L.up]; H=Rotation.from_rotvec(a[2][:,None]*L.ax[0]).as_matrix(); T=Ru@S@Ru.transpose(0,2,1); a0=R0[:,L.ids[0]]          # shoulder first, then the elbow, the rest follows
        for n_,k in enumerate([*L.ids,L.end]+([L.tip] if L.tip is not None else [])):
            loc=T@R0[:,k] if n_==0 else T@a0@H@a0.transpose(0,2,1)@R0[:,k]; pv,u=s.seg[k]["piv"],s.seg[k]["up"]; at=p if n_==0 else np.einsum("fij,j->fi",R[:,u],pv)+t[:,u]; R[:,k]=loc; t[:,k]=at-np.einsum("fij,j->fi",loc,pv)
        return R,t,a
    for i,L in enumerate(s.limbs):
        if L.at is not None or L.kind!="arm": continue
        I=np.where((who==i)&(np.linalg.norm(s.balls[1]-L.P[0],axis=1)>.07))[0]; J=np.where(who!=i)[0]; need=np.where(who[J][None]<0,np.minimum(room,gaps(s,E,o,I,J)),room)*np.ones((1,1,len(J))); g=gaps(s,s.R,s.t,I,J); hit=(g<need-.03).any(); near=g.min((0,1))<.22; J,need=J[near],need[...,near]
        def cost(x,L=L,I=I,J=J,need=need): R,t,a=pose(L,s.R[::2],s.t[::2],W[:,::2],x); g=np.maximum(0,need-gaps(s,R,t,I,J)); return np.r_[np.sqrt((g**2).sum((1,2))+1e-12)*200,x*np.tile([.25,.4,.4,.8,.8],3)*s.g.get("stiff",2),np.maximum(0,.06-L.bent[0]-a[2])*20]          # every second frame is enough to look
        arms.append((L,cost,hit))
    if not any(h for _,_,h in arms): return
    at=lambda L,y,z,b: np.r_[y,0,0,0,0,z*(1 if L.side=="l" else -1),0,0,0,0,b,0,0,0,0].astype(float); grid=min((sum(float((c(at(L,y,z,b))**2).sum()) for L,c,_ in arms),y,z,b) for y in np.arange(-.9,1,.3) for z in np.arange(-.75,.8,.25) for b in (0.,.5,1.))          # try them everywhere first, then let each one move
    best=[(L,least_squares(c,at(L,*grid[1:]),diff_step=1e-3,x_scale=.2,max_nfev=20).x) for L,c,_ in arms]
    for L,x in best: s.R,s.t,L.steer=pose(L,s.R,s.t,W,x)
def laps(s):
    """what the free upper body does over several cycles while the legs repeat: the frames, one lap after another"""
    N=s.g["laps"]; R,t=np.concatenate([s.R]*N),np.concatenate([s.t]*N); top=[k for g,I in s.chain.items() if g[:4] in ("neck","head") for k in I]
    for k in range(K*N):
        p=k/K; Q,u=s.fk((R[k,0],t[k,0]),s.g["ax"](p)|s.g["late"](p))
        d=Rotation.from_matrix(Q[top[-1]].T).as_rotvec(); m=min(9,len(top)-1); old=[(Q[i],u[i]) for i in top]          # the last nine joints together turn the face forwards again
        for x,i in enumerate(top):
            f=max(0,x-(len(top)-1-m))/m; q=s.seg[i]["piv"]; o=s.seg[i]["up"]; at=Q[o]@q+u[o]; Q[i]=rv(d*f)@old[x][0]; u[i]=at-Q[i]@q
            R[k,i],t[k,i]=Q[i],u[i]
    return R,t
def paths(s):
    """for each muscle: the pieces it runs over, from one end to the other"""
    up=lambda k: [k]+(up(s.seg[k]["up"]) if s.seg[k]["up"]>=0 else []); idx={id(b):i for i,b in enumerate(s.C.bones)}; out=[]
    for m in s.fl.out:
        E=getattr(m,"ends",None); L=np.array(m.line); e=[]
        for q in (0,1):
            if hasattr(m,"segs"):                                      # animal muscles say which bones they are measured on
                x=m.segs[q]; far=L[-1] if abs(L[-1][1])<abs(L[0][1]) else L[0]; z=next((v for u,v in (("scap",("fore",0)),("hume",("fore",1)),("forearm",("fore",2)),("fore_c",("fore",3)),("femur",("leg",0)),("Thigh",("leg",0)),("tibi",("leg",1)),("Shank",("leg",1)),("tarso",("leg",2)),("hind_c",("leg",2)),("Foot",("leg",2)),("toes",("leg",3)),("hind_d",("leg",3))) if x.startswith(u)),None)
                if z: cx=np.mean([p[0] for p in L]); l=min([l for l in s.limbs if l.kind==z[0]],key=lambda l: abs(l.P[1][0]-cx)+(9 if l.P[1][0]*cx<0 else 0)); e.append((l.ids+[l.end])[z[1]]); continue
            b=E[q] if E and E[q] is not None else None; e.append(s.of[idx[id(b)]] if b is not None and id(b) in idx else int(s.bo[s.bt.query(L[-q])[1]]))
        a,b=up(e[0]),up(e[1]); j=next(x for x in a if x in b); out.append(a[:a.index(j)+1]+b[:b.index(j)][::-1])
    return out
def effort(s):
    """share of what the muscles can give that each walking joint needs, at every moment. Estimates, every muscle at full force"""
    pa=paths(s); O={}
    W=[]; JJ=[]
    for m,q in zip(s.fl.out,pa):                                       # the muscle's line moves with the pieces it runs over
        L=np.array(m.line); bs=[(s.bt.query_ball_point(p,.25)) for p in ()]; d=np.stack([np.min(np.linalg.norm(s.pts(k)[None]-L[:,None],axis=2),axis=1) for k in q],1); w=1/(d+.004)**3; W.append((L,q,w/w.sum(1)[:,None]))
    for i,L in enumerate(s.walk):
        J=[]
        for j,k in enumerate(L.ids+[L.end]):
            if L.names[j] in ("toes","fetlock","hind fetlock","shoulder blade"): continue          # held by ligaments, not by muscle
            use=[]
            for mi,(m,(ln,q,w)) in enumerate(zip(s.fl.out,W)):
                if k in q and s.seg[k]["up"] in q:
                    l=ln if q.index(k)>q.index(s.seg[k]["up"]) else ln[::-1]; b=int(np.argmin(np.linalg.norm(l-L.P[j],axis=1))); use.append((m.force,l[b]-L.P[j],unit(l[max(0,b-1)]-l[min(len(l)-1,b+1)]),mi))
            J.append((j,k,use))
        for j,_,_ in J: s.__dict__.setdefault("_need",{})[(i,j)]=np.zeros((2,K))
        JJ.append(J)
    r=[np.zeros((len(J),K)) for J in JJ]
    for f in range(K):
        on=[i for i in range(len(s.walk)) if s.on[f,i]]; arms={}
        for i in on:
            L=s.walk[i]; arms[i]=[]
            for j,k,use in JJ[i]:
                p=s.R[f][k]@L.P[j]+s.t[f][k]; h=rv(Rotation.from_matrix(s.R[f][s.seg[k]["up"]].T@s.R[f][k]).as_rotvec()/2) if use else None; H_=s.R[f][s.seg[k]["up"]]@h if use else None      # the tendons turn half as far as the joint does
                a=[np.cross(H_@d0,H_@T0)*fo for fo,d0,T0,_ in use]
                arms[i].append((j,k,p,np.array(a) if a else np.zeros((1,3)),[x[3] for x in use]))
        H=s.up[f]*sum(s.load[f,i]*(s.cm[f]-s.cop[f,i])/(s.cm[f][1]-s.cop[f,i][1]) for i in range(len(s.walk))); top=None      # what all feet together have to push
        for inward in (0.,.25,.5,.75,1.,-.25):                          # each foot straight along with the others, or partly in towards the weight; that part cancels between the feet
            all_={}
            for i in on:
                L=s.walk[i]; best=None
                for dz in (0.,-1.,1.,-.5,.5):                              # the push may sit anywhere under the foot: the body puts it where it is easiest to bear
                    c0=s.cop[f,i]; F=s.load[f,i]*(H+inward*(s.up[f]*(s.cm[f]-c0)/(s.cm[f][1]-c0[1])-H)); at=c0+A(0,0,dz*(L.ball[2]-L.heel[2])*.5); o=[]
                    for j,k,p,a,mi in arms[i]:
                        n_=np.cross(at-p,F); d=k if j else None
                        if 0<L.ids.index(k) if k in L.ids else False:
                            if j>(L.kind=="fore"): ax=s.R[f][k]@L.ax[j-1]; n_=ax*(n_@ax)
                        N=np.linalg.norm(n_); cap=np.maximum(0,a@(-n_/max(N,1e-9))).sum(); o.append((max(0,N-.02*s.mass*G*L.long)/max(cap,1e-6),N,cap,L.names[j],mi,np.maximum(0,a@(-n_/max(N,1e-9)))))
                    if best is None or max(x[0] for x in o)<max(x[0] for x in best): best=o
                all_[i]=best
            w=max((x[0] for o in all_.values() for x in o),default=0)
            if top is None or w<top[0]-.01: top=(w,all_)
        for i,o in top[1].items():
            for q,(j,k,_) in enumerate(JJ[i]): r[i][q,f]=o[q][0]; s._need[(i,j)][:,f]=o[q][1:3]; s.__dict__.setdefault('work',[]).append((f,)+o[q])          # work: what each muscle could give at that moment
    for i,L in enumerate(s.walk):
        for q,(j,k,_) in enumerate(JJ[i]): O[L.names[j]]=np.maximum(O.get(L.names[j],0),r[i][q])
    return O
def pts(s,k,_c={}):
    c=s.__dict__.setdefault("_p",{})
    if k not in c: I=[i for i,x in enumerate(s.of) if x==k]; V=np.vstack([s.C.bones[i].V for i in I]) if I else s.seg[k]["piv"][None]; c[k]=V[::max(1,len(V)//400)]
    return c[k]
Rig.pts=pts
def told(s): g=s.g; return dict(n=s.n,name=s.C.name,mass=round(s.mass),v=g["v"],step=round(g["v"]*g["P"]/2,2),miss_mm=round(s.miss*1000,1),bob_cm=round(float(np.ptp(s.Y))*100,1),drop_cm=round(float(-s.Y.mean())*100,1),need={k:round(float(x.max()),2) for k,x in s.need.items()})
class Slither(Rig):
    """the snake has no feet: every part of it that lies on the floor follows the part in front along one winding track"""
    def __init__(s,n=4,P=2.2):
        s.n=n; s.C,s.fl=U.build(n); C=s.C; B=C.bones; ch=C.chains[0]; q=A([d["p"] for d in ch]); m=len(q); s.seg=[]; s.of=[]; s.limbs=s.walk=[]; j=-1
        for b in B: j+=bool(re.match("Vertebra|Axis|Atlas",b.name)); s.of.append(j)
        for k in range(m): s.seg.append(dict(up=k-1,piv=q[k],name=f"back{k}",end=q[k]))
        s.bt=cKDTree(np.vstack([b.V[::3] for b in B])); s.bo=np.concatenate([[s.of[i]]*len(b.V[::3]) for i,b in enumerate(B)]); s.mass=1060*sum(x.vol for x in s.fl.out)/.42
        step=np.diff(q,axis=0); hz=np.hypot(step[:,0],step[:,2]); flat=hz/np.linalg.norm(step,axis=1); up=int(np.argmax(flat<.8)); sg=np.r_[0,np.cumsum(hz)]; rest=np.unwrap(np.arctan2(step[:,0],step[:,2])); w=1-ease((np.arange(m-1)-up+8)/12.)
        c=sg[:-1]+hz/2; best=min(((np.sum((rest[:up]-a*np.cos(TAU*c[:up]/l+f))**2),a,l,f) for a in np.arange(.7,1.35,.05) for l in np.arange(.8,1.6,.05) for f in np.arange(0,TAU,.2)),key=lambda x:x[0]); _,al,l,f=best
        psi=lambda u: al*np.cos(TAU*u/l+f); u=np.linspace(0,2*l,4001); trk=lambda x: A([np.interp(x,u,np.r_[0,np.cumsum(fn(psi((u[1:]+u[:-1])/2))*np.diff(u))]) for fn in (np.sin,np.cos)]); lam=trk(l)[1]; s.R=np.zeros((K,m,3,3)); s.t=np.zeros((K,m,3)); X=np.zeros((K,m,3))
        for k in range(K):
            go=l*k/K; d=(psi(c+go)-rest)*w; T=np.stack([rv(A(0,a,0)) for a in np.r_[d,d[-1]]]); x,z=trk(go); p=[A(x,q[0][1],z-lam*k/K)]
            for i in range(m-1): p.append(p[-1]+T[i]@step[i])
            s.R[k]=T; X[k]=p
        X-=(X.mean((0,1))-q.mean(0))*A(1,0,1); base=X[:,up,0]-X[:,up,0].mean(); tall=q[-1][1]-q[up][1]                   # the raised neck leans against the sway, which keeps the head steadier
        for k in range(K):
            a=-.6*base[k]/tall
            for i in range(up,m): e=float(ease((i-up)/6.)); X[k,i,0]+=a*(q[i][1]-q[up][1])*e; s.R[k,i]=rv(A(0,0,-a*e))@s.R[k,i]
        s.t=X-np.einsum("knij,nj->kni",s.R,q); s.g=dict(P=P,v=round(float(lam/P),2),say="Slithers: every rib and back bone passes over the same winding track as the one before it, pushing sideways against the floor. The raised neck leans against the sway to keep the head steady."); s.need={}; s.miss=0; s.Y=np.zeros(K); s.up=None; s.lam=lam
def export(n):
    """one walk -> lab/skeletons/wNN.js: how every piece turns and moves over the cycle, and for every corner of a muscle the three pieces that carry it"""
    s=Slither() if n==4 else plan(n); N_=s.g.get("laps",1); s.R,s.t=laps(s) if N_>1 else (s.R,s.t); B64=lambda a: base64.b64encode(a.tobytes()).decode(); rd=lambda f: json.loads(re.sub(r"^\w+\(|\)\s*$","",open(f,encoding="utf8").read())); b=rd(f"lab/skeletons/b{n:02d}.js"); d=rd(f"lab/skeletons/m{n:02d}.js")
    assert len(b["ids"])==len(s.of) and len(d["ids"])==len(s.fl.out),(n,"bones or muscles on the sheet are older than the walk: run twenty.py and muscles.py first")
    V=np.frombuffer(base64.b64decode(d["v"]),"<u2").reshape(-1,3)*d["s"]+d["lo"]; F=np.frombuffer(base64.b64decode(d["f"]),"<u4" if d["w"] else "<u2").reshape(-1,3); L=sorted(range(len(s.fl.out)),key=lambda i:-s.fl.out[i].layer); pa=paths(s); tree={}; I=np.zeros((len(V),3),"u1"); W=np.zeros((len(V),3))
    for o,(i,a,e) in enumerate(zip(L,d["off"],d["off"][1:])):
        q=list(dict.fromkeys(pa[i])); v=V[a:e]; D=np.stack([(tree.get(k) or tree.setdefault(k,cKDTree(s.pts(k)))).query(v)[0] for k in q],1); w=1/(D+.006)**3; w/=w.sum(1)[:,None]
        f=F[(F[:,0]>=a)&(F[:,0]<e)]-a; E=np.unique(np.sort(np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),1),axis=0); M=sp.coo_matrix((np.ones(len(E)*2),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),shape=(e-a,e-a)).tocsr(); g=np.maximum(1,np.asarray(M.sum(1)))
        for _ in range(6): w=.5*w+.5*np.asarray(M@w)/g if len(E) else w
        z=np.argsort(-w,axis=1)[:,:3]; h=np.take_along_axis(w,z,1); h/=h.sum(1)[:,None]; m_=z.shape[1]; I[a:e,:m_]=np.array(q)[z]; W[a:e,:m_]=h
    J=[s.of[i] for i in range(len(s.of))]; own=np.concatenate([[J[i]]*len(x.V) for i,x in enumerate(s.C.bones)]); jt=[int(own[s_]) for s_ in cKDTree(np.vstack([x.V for x in s.C.bones])).query(A([j["p"] for j in b["joints"]]))[1]]
    X=np.concatenate([np.einsum("kij,vj->kvi",s.R[:,J[i]],x.V[::9])+s.t[:,J[i]][:,None] for i,x in enumerate(s.C.bones)],1); lo,hi=np.minimum(X.min((0,1)),V.min(0)),np.maximum(X.max((0,1)),V.max(0)); low=float(X[...,1].min())
    out=dict(n=n,K=K*N_,P=s.g["P"]*N_,v=s.g["v"],N=len(s.seg),of=J,joint=jt,lo=lo.round(3).tolist(),hi=hi.round(3).tolist(),need={k:round(float(x.max()),2) for k,x in s.need.items()},say=s.g["say"],R=B64(np.round(s.R*32000).astype("<i2")),t=B64(s.t.astype("<f4")),i=B64(I),w=B64(np.round(W[:,:2]*255).astype("u1")))
    if n==16: out["pipe"]=[[round(float(L_.home[0]),3),round(float(L_.home[1])+.06,3)] for L_ in s.walk]
    p=f"lab/skeletons/w{n:02d}.js"; open(p,"w",encoding="utf8",newline="\n").write("WALK("+json.dumps(out,separators=(",",":"),ensure_ascii=False)+")\n"); return n,s.C.name,os.path.getsize(p)//1024,"KB",s.g["v"],"m/s, misses by",round(s.miss*1000,1),"mm, lowest point",round(low,3),out["need"]
if __name__=="__main__":
    from multiprocessing import Pool; N=[int(a) for a in sys.argv[1:]] or sorted([*GAIT,4])
    with Pool(min(7,len(N))) as P_: [print(*r,flush=True) for r in P_.imap(export,N,1)]
