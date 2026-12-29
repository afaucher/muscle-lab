"""Holds any creature up, and walks it, with its own muscles. The same idea as ../stand.py, for any number of hands and feet:
each tick choose joint accelerations that keep the planted ends where they are, the weight over them, the trunks at their
angle and the pose close to its target; then find the muscle efforts and floor pushes that produce them."""
from beasts import *; from scipy.linalg import cho_factor,cho_solve; from scipy.spatial import ConvexHull
def turn(R,R0): E=R0@R.T; return .5*np.array([E[2,1]-E[1,2],E[0,2]-E[2,0],E[1,0]-E[0,1]])
class Beast:
    def __init__(s,name,mu=.9,dt=.01,**how):
        s.pieces=ALLB[name](); s.m,s.ends=splice(s.pieces,name,**how); m=s.m; s.d=mujoco.MjData(m); s.x=mujoco.MjData(m); s.dt=dt; s.sub=round(dt/m.opt.timestep); s.mu=mu
        s.nm=lambda t,i: mujoco.mj_id2name(m,t,i) or ""; s.dep={int(m.eq_obj1id[e]):e for e in range(m.neq)}; s.ind=[j for j in range(m.njnt) if j not in s.dep]; s.jn=[s.nm(3,j) for j in s.ind]; s.col={j:k for k,j in enumerate(s.ind)}; s.n=len(s.ind)
        s.root=np.array([n.startswith("root") for n in s.jn]); s.free=(~s.root).astype(float); s.bid=lambda n:mujoco.mj_name2id(m,1,n); s.gid=lambda n:mujoco.mj_name2id(m,5,n)
        s.eg={e:[g for g in map(s.gid,gs) if m.geom_type[g] in (2,3)] for e,gs in s.ends.items()}; s.eb={e:int(m.geom_bodyid[gs[0]]) for e,gs in s.eg.items()}; s.lo=np.where(m.jnt_limited[s.ind]>0,m.jnt_range[s.ind,0],-1e9); s.hi=np.where(m.jnt_limited[s.ind]>0,m.jnt_range[s.ind,1],1e9)
        s.order=[]; left=set(s.dep)
        while left:
            go=[j for j in left if int(m.eq_obj2id[s.dep[j]]) not in left]; s.order+=go; left-=set(go)
        mujoco.mj_kinematics(m,s.d); s.R0={i:s.d.xmat[i].reshape(3,3).copy() for i in range(m.nbody)}; s.y=None; s.t=0.; s.ref=None; s.cap={}; s.qv=s.qa=0.; s.disabled=np.zeros(m.nu,bool); s.palm={P.tag+"hand_"+z:v for P in s.pieces for z,v in getattr(P,"palm",{}).items()}
    def full(s,qi):
        m=s.m; q=m.qpos0.copy(); G=np.zeros((m.nv,s.n)); q[s.ind]=qi; G[s.ind,range(s.n)]=1
        for j in s.order:
            e=s.dep[j]; b=int(m.eq_obj2id[e]); c=m.eq_data[e]
            if b<0: q[j]=m.qpos0[j]+c[0]; continue
            u=q[b]-m.qpos0[b]; q[j]=m.qpos0[j]+c[0]+u*(c[1]+u*(c[2]+u*(c[3]+u*c[4]))); G[j]=G[b]*(c[1]+u*(2*c[2]+u*(3*c[3]+u*4*c[4])))
        return q,G
    def pts(s,e,d=None):
        """the lowest points of a hand or foot"""
        d=d or s.d; o=[]
        for g in s.eg[e]:
            p=d.geom_xpos[g]; z=s.m.geom_size[g]; t=s.m.geom_type[g]
            for sg in ((-1,1) if t==3 else (0,)): o.append((p+sg*d.geom_xmat[g].reshape(3,3)[:,2]*z[1]*(t==3)-np.array([0,0,z[0]]),int(s.m.geom_bodyid[g])))
        return o
    def endR(s,e,yaw=0):
        """a foot flat, or a palm down with the fingers forward (yaw degrees outward)"""
        if e in s.palm:
            z="rl".index(e[-1]); h=s.eb[e]; pal=s.palm[e]; R0=s.R0[h]; k=R0.T@(-R0[:,2]*0+ s.fing[e]); k-=pal*(k@pal); k/=np.linalg.norm(k); w=Rz((-1 if z==0 else 1)*-yaw)@np.array([0,-1.,0]); A=np.c_[pal,k,np.cross(pal,k)]; dn=np.array([0,0,-1.]); B=np.c_[dn,w,np.cross(dn,w)]; return B@A.T
        z="rl".index(e[-1]); return Rz((-1 if z==0 else 1)*-yaw)@s.flat0[e]
    def ik(s,q,goals,rest,over=None,its=400,w0=.004,high=None):
        """goals: (body, point in it, where, turn, weights)"""
        m,d=s.m,s.d; rest=np.clip(rest,s.lo,s.hi); q=np.clip(q,s.lo,s.hi)
        for it in range(its):
            d.qpos[:],G=s.full(q); mujoco.mj_kinematics(m,d); mujoco.mj_comPos(m,d); A=[np.sqrt(w0)*np.diag(s.free+.0)]; b=[np.sqrt(w0)*s.free*(rest-q)]
            for i,p,x,R,wp,wr in goals:
                c=d.xpos[i]+d.xmat[i].reshape(3,3)@p; Jp=np.zeros((3,m.nv)); Jr=np.zeros((3,m.nv)); mujoco.mj_jac(m,d,Jp,Jr,c,i)
                if x is not None: ok=np.array([v is not None for v in x]); e=np.array([0 if v is None else v for v in x])-c; A.append(np.sqrt(wp)*(Jp@G)[ok]); b.append(np.sqrt(wp)*np.clip(e[ok],-.1,.1))
                if R is not None: A.append(np.sqrt(wr)*(Jr@G)); b.append(np.sqrt(wr)*np.clip(turn(d.xmat[i].reshape(3,3),R),-.3,.3))
            if over is not None: Jc=np.zeros((3,m.nv)); mujoco.mj_jacSubtreeCom(m,d,Jc,0); A.append((Jc@G)[:2]); b.append(np.clip(over-d.subtree_com[0][:2],-.1,.1)); A.append((Jc@G)[2:]*(high is not None)); b.append([0 if high is None else high-d.subtree_com[0][2]])
            A=np.vstack(A); b=np.concatenate(b); dq=np.linalg.solve(A.T@A+1e-3*np.eye(s.n),A.T@b); dq*=min(1,.12/np.abs(dq).max()); q=np.clip(q+dq,s.lo+.02*(s.hi<1e8),s.hi-.02*(s.hi<1e8))
        d.qpos[:]=s.full(q)[0]; mujoco.mj_forward(m,d); return q
    def begin(s,q,trunks):
        m,d=s.m,s.d; low=min(p[2] for e in s.plant for p,_ in s.pts(e)); q=q.copy(); q[s.jn.index("root_z")]-=low-.0005; d.qpos[:]=s.full(q)[0]; d.qvel[:]=0; d.act[:]=.05; mujoco.mj_forward(m,d); s.qt=q; s.com0=d.subtree_com[0].copy(); s.trunks={s.bid(b):(d.xmat[s.bid(b)].reshape(3,3).copy(),w) for b,w in trunks.items()}
        s.hold={e:(d.xpos[s.eb[e]].copy(),d.xmat[s.eb[e]].reshape(3,3).copy()) for e in s.plant}; s.down={e:True for e in s.plant}; s.vel={e:np.zeros(3) for e in s.plant}; s.acc={e:np.zeros(3) for e in s.plant}; s.goal=None; s.vgoal=np.zeros(2); s.tz=0; s.effort=[]; return q
    def support(s): return np.array([p[:2] for e in s.plant if s.down[e] for p,_ in s.pts(e)])
    def tick(s,sw=300):
        m,d,x=s.m,s.d,s.x; mujoco.mj_forward(m,d); qi=d.qpos[s.ind]; vi=d.qvel[s.ind]; _,G=s.full(qi); n=s.n; H=np.eye(n)*.03; h=np.zeros(n)
        def task(J,acc,w): nonlocal H,h; A=J@G; H+=w*A.T@A; h+=w*A.T@np.asarray(acc)
        Jp=np.zeros((3,m.nv)); Jr=np.zeros((3,m.nv))
        for e,(p0,R0) in s.hold.items():
            i=s.eb[e]; mujoco.mj_jacBody(m,d,Jp,Jr,i); v=Jp@d.qvel; w=Jr@d.qvel; k=1 if s.down[e] else 2.5
            task(Jp,s.acc[e]+k**.5*20*(s.vel[e]-v)+np.clip(k*100*(p0-d.xpos[i]),-30,30),sw if s.down[e] else 60); task(Jr,-20*w+np.clip(100*turn(d.xmat[i].reshape(3,3),R0),-20,20),30 if s.down[e] else 4)
        Jc=np.zeros((3,m.nv)); mujoco.mj_jacSubtreeCom(m,d,Jc,0); com=d.subtree_com[0]; vc=Jc@d.qvel; P=s.support(); mid=P.mean(0); hu=P[ConvexHull(P).vertices]; mid=.5*(hu.max(0)+hu.min(0)); tgt=mid if s.goal is None else s.goal; s.comerr=np.r_[com[:2]-tgt,com[2]-s.com0[2]]
        w2=9.81/max(.3,com[2]); cp=com[:2]+(vc[:2]-s.vgoal)/np.sqrt(w2); cop=cp+1.*(cp-tgt)
        if s.ref is not None: C,V,Z,w_,k_=s.ref; w2=w_*w_; cop=Z+(1+k_)*(com[:2]+vc[:2]/w_-C-V/w_); s.comerr[:2]=com[:2]-C
        hs=ConvexHull(hu).equations                                 # press only inside the ground covered by hands and feet
        for _ in range(8):
            z=hs[:,:2]@cop+hs[:,2]+.02; k=z.argmax()
            if z[k]<=0: break
            cop=cop-hs[k,:2]*z[k]
        task(Jc,np.r_[w2*(com[:2]-cop),np.clip(40*(s.com0[2]+s.tz-com[2])-12*vc[2],-5,8)],60)
        for i,(R0,w) in s.trunks.items(): mujoco.mj_jacBody(m,d,None,Jr,i); task(Jr,40*turn(d.xmat[i].reshape(3,3),R0)-12*(Jr@d.qvel),w)
        H+=np.diag(s.free); h+=s.free*(60*(s.qt-qi)+13*(s.qv-vi)+s.qa); qdd=np.linalg.solve(H,h); s.qdd=qdd
        Mf=np.zeros((m.nv,m.nv)); mujoco.mj_fullM(m,d,Mf); Mr=G.T@Mf@G; x.qpos[:]=d.qpos; x.qvel[:]=0; x.act[:]=0; mujoco.mj_forward(m,x); f0=x.actuator_force.copy(); x.act[:]=1; mujoco.mj_fwdActuation(m,x); g=x.actuator_force-f0
        mom=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(mom,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind); R=(mom@G).T; Dr=(G**2).T@m.dof_damping
        s.dbg=(Mr,R,g,f0,G); need=Mr@qdd+G.T@(d.qfrc_bias-x.qfrc_passive)-R@f0; C=[]; U=[]
        for e in s.plant:
            if not s.down[e]: continue
            for p,i in s.pts(e):
                if p[2]>.03: continue
                mujoco.mj_jac(m,d,Jp,None,p,i); JG=Jp@G
                U+=[30.*s.cap.get(e,1.)]*4
                for a in ((1,0),(-1,0),(0,1),(0,-1)): C.append(JG.T@np.array([a[0]*s.mu*.7,a[1]*s.mu*.7,1.])*100)
        if not C: C=[np.zeros(n)]; U=[0.]                                     # in the air
        A=np.c_[R*g,np.array(C).T]; nc=len(C); w=1/np.sqrt(np.diag(Mr)*20+.4*Dr+1e-3); w[s.root]=.6; ub=np.r_[np.where(s.disabled,0.,1.),np.array(U)]; A=A*w[:,None]; b=need*w
        a=s.solve(A,b,np.r_[d.act,np.zeros(nc)],ub,nc); s.resid=(A@a-b)/w; s.floor=100*a[m.nu:].sum(); a=a[:m.nu]; s.a=a; tau=np.where(a>d.act,.015,.05); d.ctrl[:]=np.clip(d.act+(a-d.act)*np.maximum(tau/s.dt,1),0,1)
        for _ in range(s.sub): mujoco.mj_step(m,d)
        s.t+=s.dt; s.effort.append(a.mean())
    def solve(s,A,b,prev,ub,nc,e0=1e-3,sm0=3e-3):
        e=np.full(A.shape[1],e0+sm0); sm=np.full(A.shape[1],sm0); e[-nc:]=4e-3; sm[-nc:]=0; off=sm*prev/e; y=s.y if s.y is not None else np.zeros_like(b); v=A.T@y/e+off
        for it in range(60):
            a=np.clip(v,0,ub); g=y-b+A@a
            if np.abs(g).max()<1e-5*(1+np.abs(b).max()): break
            F=(v>0)&(v<ub); AF=A[:,F]; dy=-cho_solve(cho_factor(np.eye(len(b))+(AF/e[F])@AF.T),g); u=A.T@dy/e; sl=lambda t: dy@(y+t*dy-b)+(A.T@dy)@np.clip(v+t*u,0,ub); t=1.
            if sl(1.)>0:
                lo,hi=0.,1.
                for _ in range(25): t=.5*(lo+hi); lo,hi=(t,hi) if sl(t)<0 else (lo,t)
            y=y+t*dy; v=v+t*u
        s.y=y; return np.clip(v,0,ub)
    def walk(s,groups,v,T=.45,both=.12,lift=.07,secs=6,each=None,start=.8,shift=.5,talk=0):
        """groups of ends that swing together, in turn; v: metres a second (x,y)"""
        v=np.asarray(v,float); d=s.d; home={e:s.hold[e][0]-np.r_[s.support().mean(0),0] for e in s.plant}; ref=s.support().mean(0); lean=s.d.subtree_com[0][:2]*0; g=0; ph=-start; sw=[]; per=len(groups)*(T+both); off=s.com0[:2]-ref; s.path=[]
        for k in range(int(secs/s.dt)):
            go=min(1,max(0,s.t/start-.0)); vv=v*np.clip((k*s.dt-start+.3)/1.5,0,1); ref=ref+vv*s.dt
            ph+=s.dt
            if ph>=0 and not sw:
                sw=groups[g%len(groups)]; frm={e:s.hold[e][0].copy() for e in sw}
                for e in sw: s.down[e]=False
            if sw:
                u=min(1,ph/T); r=.5-.5*np.cos(np.pi*u); rd=.5*np.pi*np.sin(np.pi*u)/T; rem=T-ph
                for e in sw:
                    to=np.r_[ref+vv*(rem+(per-T)/2)+home[e][:2],home[e][2]]; p=frm[e]+(to-frm[e])*r; p[2]=frm[e][2]+(home[e][2]-frm[e][2])*r+lift*np.sin(np.pi*u)**1.0*(1 if u<1 else 0); s.hold[e]=(p,s.hold[e][1]); s.vel[e]=np.r_[(to-frm[e])[:2]*rd,lift*np.pi/T*np.cos(np.pi*u)]
                if u>=1:
                    for e in sw: s.hold[e]=(np.r_[d.xpos[s.eb[e]][:2],home[e][2]],s.hold[e][1]); s.vel[e]=np.zeros(3); s.down[e]=True
                    sw=[]; g+=1; ph=-both
            P=s.support(); up=groups[g%len(groups)] if not sw else sw; Q=np.array([p[:2] for e in s.plant if e not in up for p,_ in s.pts(e)]); q=Q[ConvexHull(Q).vertices]; c=q.mean(0); want=ref+off; f=1.
            hs=ConvexHull(q).equations                              # the weight goes over the hands and feet that stay down
            while f>0 and (hs[:,:2]@(c+(want-c)*f)+hs[:,2]).max()>-.045: f-=.05
            t=c+(want-c)*max(f,0); o=s.d.subtree_com[0][:2].copy() if s.goal is None else s.goal; e_=t-o; l=np.linalg.norm(e_); s.goal=o+e_*min(1,shift*s.dt/max(l,1e-9)); s.vgoal=np.clip((s.goal-o)/s.dt,-1,1)
            s.tick(); s.path.append(s.d.subtree_com[0].copy())
            if talk and k%talk==0: print('   %.2f swing %s off cm %s effort %.2f flat out %d short %.0f %s'%(s.t,sw,(s.comerr*100).round(1),s.effort[-1],(s.a>.98).sum(),np.abs(s.resid).max(),s.jn[np.abs(s.resid).argmax()]))
            if each: each(k)
            if s.d.subtree_com[0][2]<.6*s.com0[2] or not np.isfinite(d.qpos).all(): print("  FELL",round(s.t,2),"after",np.round(s.path[-1][:2]-s.path[0][:2],2),"m"); return False
        return True
    def setup(s,plant,where,trunks,rest,yaw=0,guide=(),lean=0.):
        """plant: ends on the floor, where: {end: (x,y)}, rest: joint angles in degrees, trunks: {bone:(turn or None, weight)}"""
        m,d=s.m,s.d; s.plant=plant; d.qpos[:]=m.qpos0; mujoco.mj_kinematics(m,d); mujoco.mj_comPos(m,d); s.flat0={}; s.fing={}
        for e in s.ends:
            if "hand" in e: g=s.eg[e]; h=s.eb[e]; s.fing[e]=.5*(d.geom_xpos[g[2]]+d.geom_xpos[g[3]])-d.xpos[h]
            else:
                p=np.array([q for q,_ in s.pts(e)]); 
                up=[P for P in s.pieces if e.startswith(P.tag)][0].at.T; c=(p-p.mean(0)); nn=np.linalg.svd(c)[2][2]; R=s.R0[s.eb[e]]; Rs=up@R                # as in the standing body
                s.flat0[e]=Rs
        q=np.zeros(s.n); r=np.zeros(s.n)
        for k,v in rest.items():
            hit=[i for i,j in enumerate(s.jn) if re.fullmatch(k,j)]
            if not hit: print("no joint",k)
            for i in hit: r[i]=np.radians(v)
        goals=[]
        for e in plant:
            i=s.eb[e]; R=s.endR(e,yaw.get(e,0) if isinstance(yaw,dict) else yaw); P=np.array([d.xmat[i].reshape(3,3).T@(p-d.xpos[i]) for p,_ in s.pts(e)]); P=np.array([d.xmat[i].reshape(3,3).T@(d.geom_xpos[g]-d.xpos[i]) for g in s.eg[e]]); lowest=min((R@p)[2]-s.m.geom_size[g][0] for p,g in zip(P,s.eg[e])); goals.append((i,np.zeros(3),(*where[e],-lowest),R,1.,.3))
        for b,(R,w,x) in guide: goals.append((s.bid(b),np.zeros(3),x,None if R is None else R@s.R0[s.bid(b)],w,w))
        xy=np.array(list(where.values())); s.q0=s.ik(r.copy(),goals,r,.5*(xy.max(0)+xy.min(0))+[0,lean])
        s.err={s.nm(1,g[0]):(np.round(100*np.linalg.norm([0 if v is None else v-c for v,c in zip(g[2],d.xpos[g[0]])]),1) if g[2] is not None else None, None if g[3] is None else np.round(np.degrees(np.linalg.norm(turn(d.xmat[g[0]].reshape(3,3),g[3]))))) for g in goals}; return s.begin(s.q0,trunks)
    def loads(s):
        """newtons on each bone that touches the floor"""
        f=np.zeros(6); L={}
        for c in range(s.d.ncon): mujoco.mj_contactForce(s.m,s.d,c,f); b=s.nm(1,int(s.m.geom_bodyid[max(s.d.contact[c].geom1,s.d.contact[c].geom2)])); L[b]=L.get(b,0)+round(f[0])
        return L
    def report(s): d=s.d; mujoco.mj_forward(s.m,d); return {e:np.round(np.min([p[2] for p,_ in s.pts(e)]),3) for e in s.plant}
