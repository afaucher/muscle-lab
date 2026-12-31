"""A walk as an animation first, muscles second.
  1. the pattern: which hand or foot is in the air when (GAITS);
  2. from that, where the floor pushes at each moment, and the one repeating sway of the weight that fits it (the body is a
     pendulum on top of that push; solved exactly, as a sum of waves);
  3. a whole-body animation by inverse kinematics: ends on their marks, weight on its sway, trunks level (anim);
  4. the muscles follow the animation; balance comes from pushing harder on one side, and from landing the next step a
     little further over when the body is drifting (Beast.stroll)."""
from run import *
GAITS=dict(                                                         # period s, share of it each end is in the air, when each one lifts (0-1), metres a second, lift m
    crawler=dict(P=1.0,air=.40,at={"a_hand_r":0,"b_hand_l":0,"c_hand_r":0,"a_hand_l":.5,"b_hand_r":.5,"c_hand_l":.5},v=.35,lift=.07),
    centaur=dict(P=1.2,air=.38,at={"a_foot_r":0,"b_foot_l":0,"a_foot_l":.5,"b_foot_r":.5},v=.45,lift=.07),
    brute=dict(P=1.1,air=.38,at={"a_foot_r":0,"a_hand_l":0,"a_foot_l":.5,"a_hand_r":.5},v=.35,lift=.07),
    ogre=dict(P=1.15,air=.40,at={"a_foot_r":0,"a_foot_l":.5},v=.45,lift=.06))
GAITS["centaur4"]=GAITS["centaur"]|dict(P=1.7,air=.24,at={"a_foot_r":0,"b_foot_r":.25,"a_foot_l":.5,"b_foot_l":.75},v=.3,lift=.05)
GAITS["brute4"]=GAITS["brute"]|dict(P=1.7,air=.24,at={"a_foot_r":0,"a_hand_r":.25,"a_foot_l":.5,"a_hand_l":.75},v=.25,lift=.05)
GAITS["crawler6"]=GAITS["crawler"]|dict(P=1.3,air=.28,at={"a_hand_r":0,"b_hand_r":.333,"c_hand_r":.667,"a_hand_l":.5,"b_hand_l":.833,"c_hand_l":.167},v=.3,lift=.06)
K=40
def smooth(u): u=np.clip(u,0,1); return u*u*u*(10-15*u+6*u*u)
class Walk:
    def __init__(s,B,**g):
        s.B=B; s.ease=.12; s.dir=(0,-1.); s.__dict__.update(g); s.dir=np.array(s.dir,float)      # dir: which way it goes, forwards unless said otherwise
        s.st=1-s.air; sup=B.support(); s.mid=B.com0[:2].copy(); L=B.loads(); s.home={}; s.share={}
        for e in B.plant:
            P=np.array([p for p,_ in B.pts(e)]); s.home[e]=B.hold[e][0].copy(); s.home[e][:2]-=s.mid; s.home[e]=s.home[e]; near=[b for b in L if np.linalg.norm(B.d.xpos[B.bid(b)][:2]-P[:,:2].mean(0))<.14 and b[:2]==e[:2] and b[-1]==e[-1]]; s.share[e]=max(20.,sum(L[b] for b in near)); setattr(s,"_",0)
            s.__dict__.setdefault("mark",{})[e]=P[:,:2].mean(0)-B.hold[e][0][:2]
        s.w=np.sqrt(9.81/B.com0[2])
    def end(s,e,ph,v):
        """where an end is, seen from the moving middle: (offset, height, on the floor?, how much it carries 0-1)"""
        u=(ph-s.at[e])%1.; half=v*s.st*s.P/2
        if u<s.air: q=u/s.air; return -half+2*half*smooth(q),s.lift*np.sin(np.pi*q)**2,False,0.
        q=(u-s.air)/s.st; r=min(.45,s.ease/s.st); return half-2*half*q,0.,True,min(1,q/r,(1-q)/r)
    def sway(s,v):
        """the push point and the weight over one cycle, relative to the moving middle"""
        z=np.zeros((K*4,2)); d=s.dir
        for k in range(K*4):
            W=0
            for e in s.at: o,_,_,c=s.end(e,k/(K*4),v); c=(c+1e-6)*s.share[e]; z[k]+=c*(s.home[e][:2]+s.mark[e]+d*o); W+=c
            z[k]/=W
        F=np.fft.rfft(z,axis=0); om=2*np.pi*np.arange(len(F))[:,None]/s.P; C=F*s.w**2/(s.w**2+om**2); n=K*4; return z,np.fft.irfft(C,n,axis=0),np.fft.irfft(1j*om*C,n,axis=0)
    def anim(s,v):
        """joint angles over one cycle at speed v"""
        B=s.B; m,d=B.m,B.d; z,c,cd=s.sway(v); q=B.qt.copy(); out=[]; f=np.r_[s.dir,0.]
        for k in list(range(K//2,K))+list(range(K)):
            goals=[]
            for e in s.at: o,h,_,_=s.end(e,k/K,v); x=s.home[e]+np.r_[s.mid,0]+f*o+[0,0,h]; goals.append((B.eb[e],np.zeros(3),x,B.hold[e][1],3.,.3))
            for i,(R0,w) in B.trunks.items(): goals.append((i,np.zeros(3),None,R0,0,.3))
            q=B.ik(q,goals,B.qt,s.mid+c[k*4],its=60 if not out else 10,w0=.004,high=B.com0[2]); out.append(q)
        Q=np.array(out[K//2:]); return Q,z,c,cd
    def prepare(s):
        s.B.goal=None; s.slow=s.anim(0.); s.fast=s.anim(s.v); 
        def der(Q): w=2*np.pi*np.fft.rfftfreq(K,1/K)[:,None]/s.P; F=np.fft.rfft(Q,axis=0); F[8:]=0; return np.fft.irfft(F,K,axis=0),np.fft.irfft(1j*w*F,K,axis=0),np.fft.irfft(-w*w*F,K,axis=0)
        s.q=[der(s.slow[0]),der(s.fast[0])]; return s
    def pose(s,ph,r):
        """joints, their speed and acceleration, push point, weight and its speed; r: 0 on the spot .. 1 full speed"""
        x=(ph%1)*K; a=int(x)%K; f=x-int(x); b=(a+1)%K; g=lambda A: A[a]*(1-f)+A[b]*f; J=[(1-r)*g(s.q[0][i])+r*g(s.q[1][i]) for i in range(3)]
        y=(ph%1)*K*4; a=int(y)%(4*K); f=y-int(y); b=(a+1)%(4*K); return J+[(1-r)*g(s.slow[i])+r*g(s.fast[i]) for i in (1,2,3)]
def stroll(B,W,secs,each=None,wait=.7,ramp=2.5,adjust=1.,talk=0,k_=1.,follow=3.,soft=.35,also=None):
    """the muscles follow the walk. also(t): called every tick before the muscles act, to lay something else over the walk"""
    d=B.d; f=W.dir; ref=W.mid.copy(); B.path=[]; first=min(W.at.values()); ph=first-.5*(W.st-W.air)*.5 if len(set(W.at.values()))==2 else first-.04; lift={}; land={}; q0=B.qt.copy(); rx=[B.jn.index("root_x"),B.jn.index("root_y")]; base=np.array([W.mid[0],W.mid[1]])
    ends=dict(B.hold); z0={e:B.hold[e][0][2] for e in ends}; stepped=0
    for k in range(int(secs/B.dt)):
        t=k*B.dt; going=t>=wait; r=np.clip((t-wait)/ramp,0,1); v=W.v*r
        if going: ph+=B.dt/W.P; ref=ref+f*v*B.dt
        q,qd,qdd,z,c,cd=W.pose(ph,r); mix=np.clip(t/wait,0,1)
        if not going: q=q0+(q-q0)*smooth(mix); qd=qd*0; qdd=qdd*0; cd=cd*0; z=c=c*smooth(mix)
        q=q.copy(); q[rx]+=ref-W.mid; qd=qd.copy(); qd[rx]+=f*v; B.qt,B.qv,B.qa=q,qd,qdd
        dev=np.zeros(2); wt=1e-9
        for e in W.at:                                              # hands and feet are where they are, not where the plan had them: the plan follows them
            o,_,on,ca=W.end(e,ph,v)
            if going and B.down[e] and on: ca=(ca+1e-6)*W.share[e]; wt+=ca; dev+=ca*(d.xpos[B.eb[e]][:2]-(ref+W.home[e][:2]+f*o))
        dev/=wt
        if going: ref=ref+dev*min(1,follow*B.dt)
        C=ref+c; V=cd+f*v*going; Z=ref+z+dev; B.ref=(C,V,Z,W.w,k_)
        com=d.subtree_com[0]; J=np.zeros((3,B.m.nv)); mujoco.mj_jacSubtreeCom(B.m,d,J,0); vc=J@d.qvel; drift=(com[:2]+vc[:2]/W.w)-(C+V/W.w)
        for e in W.at:
            if not going: continue
            u=(ph-W.at[e])%1.
            B.cap[e]=max(.004,W.end(e,ph,v)[3]*soft) if going else 1.
            if u<W.air:
                if B.down[e]: B.down[e]=False; lift[e]=d.xpos[B.eb[e]].copy()
                qn=u/W.air; left=(1-qn)*W.air*W.P; to=np.r_[ref+f*v*left+W.home[e][:2]+f*v*W.st*W.P/2+np.clip(adjust*drift,-.18,.18),z0[e]]
                if e in land: to=land[e]+np.clip(to-land[e],-.02,.02)
                land[e]=to; s_=smooth(qn); T=W.air*W.P; ds=30*qn**2*(1-qn)**2/T; p=lift[e]+(to-lift[e])*s_; p[2]+=W.lift*np.sin(np.pi*qn)**2; B.hold[e]=(p,B.hold[e][1]); B.vel[e]=np.r_[(to-lift[e])[:2]*ds,(z0[e]-lift[e][2])*ds+W.lift*np.pi/T*np.sin(2*np.pi*qn)]
                B.acc[e]=np.r_[(to-lift[e])[:2]*(60*qn-180*qn**2+120*qn**3)/T**2,W.lift*2*(np.pi/T)**2*np.cos(2*np.pi*qn)]
            elif not B.down[e]: B.down[e]=True; stepped+=1; land.pop(e,None); B.hold[e]=(np.r_[d.xpos[B.eb[e]][:2],z0[e]],B.hold[e][1]); B.vel[e]=B.acc[e]=np.zeros(3)
        if also: also(t)
        B.tick(sw=300); B.path.append(d.subtree_com[0].copy())
        if talk and k%talk==0: print("   %.2f drift cm %s height %.1f effort %.2f flat out %d short %.0f %s"%(B.t,(drift*100).round(1),(com[2]-B.com0[2])*100,B.effort[-1],(B.a>.98).sum(),np.abs(B.resid).max(),B.jn[np.abs(B.resid).argmax()]))
        if each: each(k)
        if d.subtree_com[0][2]<.65*B.com0[2] or not np.isfinite(d.qpos).all(): return False
    return True
