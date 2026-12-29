"""Cut up copies of the muscled body and join them into something else.

A creature is a list of pieces. Each piece is a copy of the whole body of which some bones are kept, put somewhere in space,
optionally with bones of another size, and hung on a bone of an earlier piece. The rules that make the joins work:
  - a limb brings the ribcage or pelvis it is anchored to, so nearly all its muscles keep both ends;
  - a muscle that loses one end is tied, at the same place in space, to the bone that is there instead ("stand-in");
  - a muscle that loses both ends is dropped;
  - every muscle's working range is stretched as much as its resting length was, and its force goes with its cross-section."""
import mujoco,numpy as np,json,re,os
HERE=os.path.dirname(os.path.abspath(__file__)); DATA=os.path.join(HERE,"../godot/data")
M=mujoco.MjModel.from_binary_path(DATA+"/demon.mjb"); O=mujoco.mjtObj; N=lambda t,i: mujoco.mj_id2name(M,t,i) or ""
BN=[N(1,i) for i in range(M.nbody)]; BI={n:i for i,n in enumerate(BN)}; JN=[N(3,i) for i in range(M.njnt)]; par=M.body_parentid
def under(*names,but=()):
    """the named bones and everything that hangs on them, except what hangs on `but`"""
    k=set()
    for i in range(1,M.nbody):
        c=i; hit=False
        while c>0:
            if BN[c] in but: hit=False; break
            hit|=BN[c] in names; c=par[c]
        if hit: k.add(BN[i])
    return k
FINGER=re.compile(r"(mc|ph|thumb|trapez|cmc|ip_|mcp|pip|dip|abduction)",re.I)
def isfinger(j): b=BN[M.jnt_bodyid[j]]; return bool(re.search(r"mc_|ph\d|proxph|thumb|trapezium|distph|midph",b))
def rot(q): R=np.zeros(9); mujoco.mju_quat2Mat(R,q); return R.reshape(3,3)
def quat(R): q=np.zeros(4); mujoco.mju_mat2Quat(q,np.ascontiguousarray(R).ravel()); return q
def Rx(a): a=np.radians(a); c,s=np.cos(a),np.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def Rz(a): a=np.radians(a); c,s=np.cos(a),np.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]])
DEP={int(M.eq_obj1id[e]):e for e in range(M.neq)}
def fused_pose(curl):
    """joint angles with the fingers bent by `curl` (0-1 of their range): they are frozen there"""
    q=M.qpos0.copy()
    for j in range(M.njnt):
        if isfinger(j) and j not in DEP:
            lo,hi=M.jnt_range[j]; q[j]=np.clip(0,lo,hi)+ (curl*hi if re.search(r"flex|mcp.*2|pm|md|ip",JN[j]) and hi>.6 else 0)
    for e in range(M.neq):
        a,b=M.eq_obj1id[e],M.eq_obj2id[e]
        if not isfinger(a): continue                                # everything else starts at zero; its formula is applied when it moves
        c=M.eq_data[e][:5]; u=0 if b<0 else q[b]-M.qpos0[b]; q[a]=M.qpos0[a]+c[0]+u*(c[1]+u*(c[2]+u*(c[3]+u*c[4])))
    return q
class Piece:
    def __init__(s,tag,keep,at=np.eye(3),pivot=None,to=None,on=None,stand=None,size=None,bend=(25,15,20),curl=.15,stiff=6.,wrist=None,same=None):
        """tag: name; keep: set of bones; at: turned by this about the bone `pivot`, which is put at `to` (world, metres);
        same: tag of a copy whose own bones stand in for the missing ones, each in its proper place (a turned head on its old neck);
        on: (tag, bone) it hangs on; stand: {missing bone: (tag, bone)} stand-ins, `on` otherwise; size: {bone: scale}"""
        s.wrist=wrist; s.same=same; s.tag,s.keep,s.at,s.pivot,s.to,s.on,s.stand,s.size,s.bend,s.curl,s.stiff=tag,keep,at,pivot,to,on,stand or {},size or {},bend,curl,stiff
def splice(pieces,name,palms=True,power=1.,seam=1.,spine=0.):
    """power: muscle strength against a person's; seam: how firm the joins between copies are; spine: extra stiffness of every lower back, Nm/rad (discs and ligaments)"""
    sp=mujoco.MjSpec(); sp.compiler.autolimits=False; sp.compiler.degree=False; sp.option.timestep=M.opt.timestep; sp.option.integrator=M.opt.integrator; sp.option.impratio=M.opt.impratio; sp.option.cone=M.opt.cone
    f=sp.worldbody.add_geom(); f.name="floor"; f.type=mujoco.mjtGeom.mjGEOM_PLANE; f.size=[20,20,.1]; f.contype=0; f.conaffinity=1; f.friction=[.35,.005,.0001]
    world={}; sbody={}; info=[]; d=mujoco.MjData(M); ends={}
    for P in pieces:
        d.qpos[:]=fused_pose(P.curl); mujoco.mj_kinematics(M,d); S=np.ones(M.nbody)
        for i in range(1,M.nbody): S[i]=P.size.get(BN[i],S[par[i]] if P.size else 1.)
        X=np.zeros((M.nbody,3)); R=d.xmat.reshape(-1,3,3).copy()
        for i in range(1,M.nbody): X[i]=X[par[i]]+S[par[i]]*(d.xpos[i]-d.xpos[par[i]])
        if P.pivot: X=(X-X[BI[P.pivot]])@P.at.T+np.asarray(P.to)
        R=P.at@R; K=np.array([n in P.keep for n in BN])
        if P.same:
            o=next(q for q in pieces if q.tag==P.same); X[~K]=o.X[~K]; R[~K]=o.R[~K]
        P.X,P.R,P.S,P.K=X,R,S,K; host=None
        P.world=world
        def key(i,P=P): return P.tag+BN[i]
        def standin(i,P=P,K=K,key=key):
            """(bone in the creature) that takes over from bone i of this copy"""
            if K[i]: return key(i)
            if P.same: return P.same+BN[i] if P.same+BN[i] in world else P.on[0]+P.on[1]
            h=P.stand.get(BN[i],P.on)
            if h: return h[0]+h[1]
            c=i                                                    # first piece: the nearest kept bone up the tree, else its root
            while c>0 and not K[c]: c=par[c]
            return key(c) if c>0 else key(int(np.argmax(K)))
        P.standin=standin
        for i in range(1,M.nbody):
            if not K[i]: continue
            c=par[i]
            while c>0 and not K[c]: c=par[c]
            up=key(c) if c>0 else (P.on[0]+P.on[1] if P.on else None)
            pb=sbody[up] if up else sp.worldbody; px,pr=world[up] if up else (np.zeros(3),np.eye(3))
            b=pb.add_body(); b.name=key(i); b.pos=pr.T@(X[i]-px); b.quat=quat(pr.T@R[i]); s=S[i]; b.explicitinertial=True; b.mass=max(M.body_mass[i]*s**3,1e-4); b.ipos=M.body_ipos[i]*s; b.iquat=M.body_iquat[i]; b.inertia=np.maximum(M.body_inertia[i]*s**5,1e-7); world[key(i)]=(X[i],R[i]); sbody[key(i)]=b
            if c==0:                                                # this copy's topmost bone
                Q=R[i].T
                if not P.on:
                    for n,t,ax in (("root_x",0,0),("root_y",0,1),("root_z",0,2),("root_rz",1,2),("root_ry",1,1),("root_rx",1,0)):
                        j=b.add_joint(); j.name=n; j.type=mujoco.mjtJoint.mjJNT_SLIDE if t==0 else mujoco.mjtJoint.mjJNT_HINGE; j.axis=Q@np.eye(3)[ax]; j.armature=.15 if t else 0; j.limited=0
                elif P.bend:
                    for n,ax,l in zip(("bend","sway","twist"),(0,1,2),P.bend): j=b.add_joint(); j.name=P.tag+"join_"+n; j.type=mujoco.mjtJoint.mjJNT_HINGE; j.axis=(P.at.T@R[i]).T@np.eye(3)[ax]; j.range=np.radians([-l,l]); j.limited=1; j.stiffness[0]=P.stiff*seam; j.damping[0]=max(2.,.05*P.stiff*seam); j.armature=.02
            for k in range(M.body_jntadr[i],M.body_jntadr[i]+M.body_jntnum[i]):
                if JN[k].startswith("root") or isfinger(k): continue
                j=b.add_joint(); j.name=P.tag+JN[k]; j.type=mujoco.mjtJoint(int(M.jnt_type[k])); sl=M.jnt_type[k]==2; j.axis=M.jnt_axis[k]; j.pos=M.jnt_pos[k]*s; j.range=M.jnt_range[k]*(s if sl else 1); j.limited=int(M.jnt_limited[k]); j.range=np.radians([-P.wrist,P.wrist]) if P.wrist and re.match('flexion_',JN[k]) else j.range; a=M.jnt_dofadr[k]; j.damping[0]=M.dof_damping[a]*s**3; j.armature=M.dof_armature[a]*s**3; j.stiffness[0]=M.jnt_stiffness[k]*s**3; j.springref=M.qpos_spring[k]
                if spine and JN[k] in ('flex_extension','lat_bending','axial_rotation'): j.stiffness[0]+=spine; j.damping[0]+=.05*spine
        for g in range(M.ngeom):
            i=M.geom_bodyid[g]; gn=N(5,g)
            if i==0 or not K[i]: continue
            foot=bool(re.match("(foot_col|bofoot_col)",gn)); solid=M.geom_group[g]==4; wrap=g in WRAPG
            if not (foot or solid or wrap): continue
            q=sbody[key(i)].add_geom(); q.name=P.tag+(gn or f"g{g}"); q.type=mujoco.mjtGeom(int(M.geom_type[g])); q.size=M.geom_size[g]*S[i]; q.pos=M.geom_pos[g]*S[i]; q.quat=M.geom_quat[g]; q.mass=0; q.contype=int(bool(foot or solid) and not (P.wrist and re.match('(radius|ulna)_coll',gn))); q.conaffinity=0; q.condim=3; q.friction=[.9 if foot else .35,.005,.0001]; q.group=int(M.geom_group[g])
            if foot: ends.setdefault(P.tag+"foot"+gn[-2:],[]).append(q.name)
        for z in "rl":                                              # hands to stand on: heel of the hand, knuckles and fingertips
            if palms and K[BI["lunate_"+z]]:
                h=BI["capitate_"+z]; n_=P.tag+"hand_"+z
                kn=[X[BI[f"{a}proxph_{z}"]] for a in (2,3,5)]; tips=[X[BI[f"distph{a}_{z}"]] for a in (2,3,4)]; wr=X[BI["lunate_"+z]]; pi=X[BI["pisiform_"+z]]; tr=X[BI["trapezium_"+z]]
                a,b_,c_=kn[0]-wr,kn[2]-wr,0; nor=np.cross(kn[0]-wr,kn[2]-wr); nor/=np.linalg.norm(nor); 
                if nor@(X[BI["distph3_"+z]]-kn[1])<0: nor=-nor      # the palm side is where the fingers curl to
                P.palm=getattr(P,"palm",{}); P.palm[z]=R[h].T@nor
                for u,p in enumerate([pi,tr,kn[0],kn[2]]):
                    q=sbody[key(h)].add_geom(); q.name=f"{n_}_{u}"; q.type=mujoco.mjtGeom.mjGEOM_SPHERE; r=.011*S[h]; q.size=[r,0,0]; q.pos=R[h].T@(p+nor*.012*S[h]-X[h]); q.mass=0; q.contype=1; q.conaffinity=0; q.condim=3; q.friction=[.9,.005,.0001]; ends.setdefault(n_,[]).append(q.name)
        for e in range(M.neq):                                      # joints that follow another joint (knee, spine, shoulder blade)
            a,b=int(M.eq_obj1id[e]),int(M.eq_obj2id[e])
            if isfinger(a) or not K[M.jnt_bodyid[a]]: continue
            q=sp.add_equality(); q.type=mujoco.mjtEq.mjEQ_JOINT; q.name1=P.tag+JN[a]; c=M.eq_data[e].copy(); slave=S[M.jnt_bodyid[a]] if M.jnt_type[a]==2 else 1.; c[:5]*=slave
            if b>=0:
                if not K[M.jnt_bodyid[b]]: c[1:5]=0
                else: q.name2=P.tag+JN[b]
            q.data=c; q.solref=M.eq_solref[e]; q.solimp=M.eq_solimp[e]
        P.muscles={}; done={}
        def site(i):
            if i in done: return done[i]
            b=M.site_bodyid[i]; p=X[b]+R[b]@(M.site_pos[i]*S[b]); h=standin(b); q=sbody[h].add_site(); q.name=f"{P.tag}s{i}"; q.pos=world[h][1].T@(p-world[h][0]); done[i]=q.name; return q.name
        for u in range(M.nu):
            t=int(M.actuator_trnid[u][0]); w=range(M.tendon_adr[t],M.tendon_adr[t]+M.tendon_num[t]); bs=[(M.site_bodyid if M.wrap_type[k]==3 else M.geom_bodyid)[M.wrap_objid[k]] for k in w]
            sb=[b for k,b in zip(w,bs) if M.wrap_type[k]==3]; own=[b for b in sb if K[b]]
            if not own or len({standin(b) for b in sb})<2: continue
            if not (K[sb[0]] or K[sb[-1]]): continue
            tn=sp.add_tendon(); tn.name=P.tag+N(int(O.mjOBJ_ACTUATOR),u)+"_t"
            for k,b in zip(w,bs):
                o=int(M.wrap_objid[k])
                if M.wrap_type[k]==3: tn.wrap_site(site(o))
                elif K[b]: sd=int(M.wrap_prm[k]); tn.wrap_geom(P.tag+(N(5,o) or f"g{o}"),site(sd) if sd>=0 else "")
            tn.stiffness[0]=M.tendon_stiffness[t]; tn.damping[0]=M.tendon_damping[t]; ss=float(np.mean([S[b] for b in own]))
            a=sp.add_actuator(); a.name=P.tag+N(int(O.mjOBJ_ACTUATOR),u); a.trntype=mujoco.mjtTrn.mjTRN_TENDON; a.target=tn.name; a.dyntype=mujoco.mjtDyn.mjDYN_MUSCLE; a.gaintype=mujoco.mjtGain.mjGAIN_MUSCLE; a.biastype=mujoco.mjtBias.mjBIAS_MUSCLE; a.dynprm=M.actuator_dynprm[u]; g=M.actuator_gainprm[u].copy(); g[2]*=ss*ss*power; a.gainprm=g; g=M.actuator_biasprm[u].copy(); g[2]*=ss*ss*power; a.biasprm=g; a.ctrlrange=[0,1]; a.ctrllimited=1; a.lengthrange=M.actuator_lengthrange[u]; a.gear=M.actuator_gear[u]; P.muscles[u]=a.name; info.append((P,u,a,a.name))
    m=sp.compile(); c=mujoco.MjData(m); mujoco.mj_forward(m,c); d.qpos[:]=M.qpos0; mujoco.mj_forward(M,d); dq=[]
    for P in pieces:                                                # resting length of each muscle in the original, fingers as frozen here
        d.qpos[:]=fused_pose(P.curl); mujoco.mj_forward(M,d); P.L0=d.actuator_length.copy()
    J=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(J,c.actuator_moment,c.moment_rownnz,c.moment_rowadr,c.moment_colind); idle=0
    for P,u,a,n in info:
        k=mujoco.mj_name2id(m,int(O.mjOBJ_ACTUATOR),n); r=c.actuator_length[k]/P.L0[u]; m.actuator_lengthrange[k]=M.actuator_lengthrange[u]*r
        if np.abs(J[k]).max()<1e-5: idle+=1; m.actuator_gainprm[k][2]=m.actuator_biasprm[k][2]=1e-6
    print(f"{name}: {m.nbody-1} bones, {m.body_mass.sum():.0f} kg, {m.nu} muscles ({idle} of them only moved fingers), {m.nv} joints, ends: {list(ends)}")
    return m,ends
WRAPG={int(M.wrap_objid[k]) for k in range(M.nwrap) if M.wrap_type[k] in (4,5)}
