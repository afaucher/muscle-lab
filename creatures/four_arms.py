"""Four-armed man for the game's own engine: the game's body with a rib cage 10 cm taller and a second pair of arms below the first.
python creatures/four_arms.py writes godot/bodies/four_arms (same files as godot/data). Head, legs and first arms keep their names, so the game's
walks, blows, wounds and face work on it; everything of the second pair is called low_...
Drawn points stay where they are in the game's files. A bone of the physics may carry several drawn ones, each with its own shift: that is how the chest gets longer."""
import sys,os,json,re,shutil; HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=HERE+"/.."; sys.path[:0]=[ROOT,HERE]
import numpy as np, mujoco
from touching import apart
from scipy.spatial import cKDTree
IN=ROOT+"/godot/data"; OUT=ROOT+"/godot/bodies/four_arms"; UP=np.array([.0,.105,-.010]); LOW={"r":np.array([-.022,-.063,-.006]),"l":np.array([.022,-.063,-.006]),"m":np.array([0,-.063,-.006])}      # shifts against the human, in the drawn body's metres: x left, y up, z forwards. As in twenty.py
U=np.array([[1,0,0],[0,0,1],[0,-1,0.]]); TALLER=2.8; CURL=.55      # U: physics axes -> drawn axes. kilograms the longer cage weighs; how far the lower hands are closed (their fingers do not move)
smooth=lambda x,a,b: (lambda u: u*u*(3-2*u))(np.clip((np.asarray(x,float)-a)/(b-a),0,1))
def level(p): p=np.atleast_2d(p); return p[:,1]+.45*np.clip(p[:,2]+.06,0,.2)                                       # which rib a point of the chest belongs to: ribs slope down towards the front
def share(p): return smooth(level(p),1.17,1.34)                                                                   # 0: stays with the lower ribs, 1: goes up with the shoulders
def share_low(p): return smooth(level(p),1.06,1.24)                                                               # for the second pair's muscles: 0 stays, 1 goes with their shoulders
def model():
    import splice as P, myo_sim, gamemodel as G
    keep=[]; old=myo_sim.load_spec; 
    def catch(*a,**k): x=old(*a,**k); keep.append(x); return x
    myo_sim.load_spec=catch; G.slim(); myo_sim.load_spec=old; sp=keep[0]; M=P.M; N=P.N; BN=P.BN; BI=P.BI; D=json.load(open(IN+"/demon.json")); bind={b["n"]:np.array(b["bind"]).reshape(3,4) for b in D["bones"]}
    d=mujoco.MjData(M); mujoco.mj_forward(M,d); T=BI["torso"]; Rt=d.xmat[T].reshape(3,3); xt=d.xpos[T].copy(); B=bind["torso"]
    sim=lambda v: Rt@(U.T@(B[:,:3]@v))                                                                            # a shift of the drawn chest -> the same in the physics world
    drawn=lambda x: np.linalg.solve(B[:,:3],U@(Rt.T@(np.asarray(x)-xt))-B[:,3])                                    # a place in the physics world -> on the drawn body at rest
    E=sim(UP); L={k:sim(v) for k,v in LOW.items()}; t=sp.body("torso"); lu=BI["lumbar1"]; t.pos=np.array(t.pos)+d.xmat[lu].reshape(3,3).T@E; El=Rt.T@E
    # what sits low on the chest stays with the lower ribs
    for i in range(M.nsite):
        if M.site_bodyid[i]==T: f=share(drawn(d.site_xpos[i]))[0]; q=sp.site(N(6,i)); q.pos=np.array(q.pos)-(1-f)*El
    gs=[g for g in t.geoms]; ids=[g for g in range(M.ngeom) if M.geom_bodyid[g]==T]; assert len(gs)==len(ids)
    for q,g in zip(gs,ids): f=share(drawn(d.geom_xpos[g]))[0]; q.pos=np.array(q.pos)-(1-f)*El
    t.mass=float(M.body_mass[T]+TALLER); t.ipos=M.body_ipos[T]-.5*El; t.inertia=M.body_inertia[T]*(1+TALLER/M.body_mass[T])*1.12
    # the second pair of arms, bone by bone
    q0=P.fused_pose(CURL); d.qpos[:]=q0; mujoco.mj_kinematics(M,d); K=[i for i in range(M.nbody) if BN[i] in P.under("Arm_attachment")]; side=lambda i: "l" if BN[i] in LEFT else "r" if BN[i] in RIGHT else "m"
    LEFT,RIGHT=P.under("myoarm_l_root"),P.under("myoarm_r_root"); X={i:d.xpos[i]+L[side(i)] for i in K}; R={i:d.xmat[i].reshape(3,3).copy() for i in K}; X[T]=xt+E; R[T]=Rt; new={T:t}; wrapg=P.WRAPG
    for i in K:
        p=int(M.body_parentid[i]); b=new[p].add_body(); b.name="low_"+BN[i]; b.pos=R[p].T@(X[i]-X[p]); b.quat=P.quat(R[p].T@R[i]); b.explicitinertial=True; b.mass=max(float(M.body_mass[i]),1e-6); b.ipos=M.body_ipos[i]; b.iquat=M.body_iquat[i]; b.inertia=np.maximum(M.body_inertia[i],1e-9); new[i]=b
        for k in range(M.body_jntadr[i],M.body_jntadr[i]+M.body_jntnum[i]):
            if P.isfinger(k): continue
            j=b.add_joint(); a=M.jnt_dofadr[k]; j.name="low_"+P.JN[k]; j.type=mujoco.mjtJoint(int(M.jnt_type[k])); j.axis=M.jnt_axis[k]; j.pos=M.jnt_pos[k]; j.range=M.jnt_range[k]; j.limited=int(M.jnt_limited[k]); j.damping[0]=M.dof_damping[a]; j.armature=M.dof_armature[a]; j.stiffness[0]=M.jnt_stiffness[k]; j.springref=M.qpos_spring[k]
    def geom(g,body,shift):
        q=body.add_geom(); q.name="low_"+(N(5,g) or f"g{g}"); q.type=mujoco.mjtGeom(int(M.geom_type[g])); q.size=M.geom_size[g]; q.pos=M.geom_pos[g]+shift; q.quat=M.geom_quat[g]; q.mass=0; q.contype=int(M.geom_contype[g]); q.conaffinity=int(M.geom_conaffinity[g]); q.condim=int(M.geom_condim[g]); q.friction=M.geom_friction[g]; q.group=int(M.geom_group[g]); q.material=""; return q.name
    G_={g:geom(g,new[int(M.geom_bodyid[g])],0) for g in range(M.ngeom) if int(M.geom_bodyid[g]) in K and (M.geom_group[g]==4 or g in wrapg)}
    for e in range(M.neq):
        a,b=int(M.eq_obj1id[e]),int(M.eq_obj2id[e])
        if M.jnt_bodyid[a] in K and not P.isfinger(a):
            q=sp.add_equality(); q.type=mujoco.mjtEq.mjEQ_JOINT; q.name1="low_"+P.JN[a]; q.data=M.eq_data[e]; q.solref=M.eq_solref[e]; q.solimp=M.eq_solimp[e]
            if b>=0: q.name2="low_"+P.JN[b]
    d.qpos[:]=M.qpos0; mujoco.mj_forward(M,d); S_={}; made={}
    def moved(x,z): f=share_low(drawn(x))[0]; return Rt.T@(f*L[z]-E)                                               # against its old place on the chest, which has gone up
    def site(i,z):
        if (i,z) in S_: return S_[i,z]
        b=int(M.site_bodyid[i]); q=(new[b] if b in K or b==T else sp.body(BN[b])).add_site(); q.name=f"low_s{i}{z}"; q.pos=M.site_pos[i]+(moved(d.site_xpos[i],z) if b==T else 0); q.material=""; S_[i,z]=q.name; return q.name
    skip=[]; HN=[BI["head"],BI["neck"]]
    for u in range(M.nu):
        k0=int(M.actuator_trnid[u][0]); w=range(M.tendon_adr[k0],M.tendon_adr[k0]+M.tendon_num[k0]); sb=[int(M.site_bodyid[M.wrap_objid[k]]) for k in w if M.wrap_type[k]==3]; arm=[b for b in sb if b in K and side(b)!="m"]; n=N(int(mujoco.mjtObj.mjOBJ_ACTUATOR),u)
        if not arm: continue
        if any(b in HN for b in sb): skip.append(n); continue                                                      # from the skull or neck: the second pair has none of those
        z=side(arm[0]); J=np.zeros(M.nv); r=range(d.moment_rowadr[u],d.moment_rowadr[u]+d.moment_rownnz[u]); live=any(abs(d.actuator_moment[x])>1e-5 and not P.isfinger(int(M.dof_jntid[d.moment_colind[x]])) for x in r)
        if not live: skip.append(n); continue                                                                      # it only moves fingers
        tn=sp.add_tendon(); tn.name="low_"+n+"_t"; tn.material=""
        for k in w:
            o=int(M.wrap_objid[k])
            if M.wrap_type[k]==3: tn.wrap_site(site(o,z))
            elif M.wrap_type[k] in (4,5):
                gb=int(M.geom_bodyid[o]); sd=int(M.wrap_prm[k])
                if gb==T and (o,z) not in G_: s_=geom(o,t,moved(d.geom_xpos[o],z)); t.geoms[-1].name=s_+z; G_[o,z]=s_+z
                tn.wrap_geom(G_[o,z] if gb==T else G_[o] if o in G_ else N(5,o),site(sd,z) if sd>=0 else "")
        tn.stiffness[0]=M.tendon_stiffness[k0]; tn.damping[0]=M.tendon_damping[k0]; a=sp.add_actuator(); a.name="low_"+n; a.trntype=mujoco.mjtTrn.mjTRN_TENDON; a.target=tn.name; a.dyntype=mujoco.mjtDyn.mjDYN_MUSCLE; a.gaintype=mujoco.mjtGain.mjGAIN_MUSCLE; a.biastype=mujoco.mjtBias.mjBIAS_MUSCLE; a.dynprm=M.actuator_dynprm[u]; a.gainprm=M.actuator_gainprm[u]; a.biasprm=M.actuator_biasprm[u]; a.ctrlrange=[0,1]; a.ctrllimited=1; a.lengthrange=M.actuator_lengthrange[u]; a.gear=M.actuator_gear[u]; made["low_"+n]=u
    m=apart(sp,HANG); c=mujoco.MjData(m); mujoco.mj_forward(m,c); worst=[]; A=mujoco.mjtObj.mjOBJ_ACTUATOR; L0=d.actuator_length.copy(); d.qpos[:]=q0; mujoco.mj_forward(M,d); L1=d.actuator_length.copy()
    for k in range(m.nu):                                                                                          # a muscle that got longer or shorter works over a range that did too
        n=mujoco.mj_id2name(m,A,k); low=n in made; u=made[n] if low else mujoco.mj_name2id(M,A,n); r=c.actuator_length[k]/(L1 if low else L0)[u]; m.actuator_lengthrange[k]=M.actuator_lengthrange[u]*r; m.actuator_gainprm[k]=M.actuator_gainprm[u]; m.actuator_biasprm[k]=M.actuator_biasprm[u]; worst.append((abs(r-1),n,round(float(r),3)))
    print(f"{m.nbody-1} bones, {m.nv} joints, {m.nu} muscles, {m.body_mass.sum():.1f} kg (human {M.body_mass.sum():.1f}); left out: {len(skip)}; changed most in length:",[x[1:] for x in sorted(worst)[::-1][:6]]); print("finite",np.isfinite(c.qacc).all(),"head at",c.xpos[mujoco.mj_name2id(m,1,"head")].round(3),"low hands",c.xpos[mujoco.mj_name2id(m,1,"low_thirdmc_r")].round(3)); return m
def openness(V,N,tree,X,Q):
    v=np.zeros(len(V))
    for h,c in ((.006,.4),(.016,.35),(.04,.25)): d,i=tree.query(V+N*h); v+=c*np.where(((V+N*h-X[i])*Q[i]).sum(1)<-.1*h,0,np.clip(d/h*1.15-.15,0,1))
    return v
def normals(V,F):
    f=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); n=np.zeros_like(V); [np.add.at(n,F[:,i],f) for i in range(3)]; return n/np.maximum(1e-12,np.linalg.norm(n,axis=1,keepdims=True))
def drawn(m):
    import stride as S
    s=S.plan(1); lift=np.array([0,.0508125,0]); D=json.load(open(IN+"/demon.json")); rd=lambda n,t,k: np.fromfile(f"{IN}/{n}.bin",t).reshape(-1,k); V=rd("muscle_verts","<f4",18); F=rd("muscle_faces","<u4",3); SK=rd("muscle_skin","u1",8); O=np.fromfile(IN+"/muscle_out.bin","i1"); bV=rd("bone_verts","<f4",8); bF=rd("bone_faces","<u4",3)
    Nm=lambda t,i: mujoco.mj_id2name(m,t,i) or ""; body={Nm(1,i):i for i in range(m.nbody)}; act={Nm(int(mujoco.mjtObj.mjOBJ_ACTUATOR),i):i for i in range(m.nu)}; B=[dict(b,b=body[b["n"]]) for b in D["bones"]]; ix={b["n"]:i for i,b in enumerate(B)}; T=ix["torso"]; tb=np.array(B[T]["bind"]).reshape(3,4); Vb=[bV]; Fb=[]; nb=len(bV)
    def shifted(v): q=tb.copy(); q[:,3]+=tb[:,:3]@v; return [round(float(x),6) for x in q.ravel()]
    # bones: the longer cage in place of the old one, then the second arms
    cage=[(np.asarray(b.V,float)+lift-UP,np.asarray(b.F,int)) for b,k in zip(s.C.bones,s.of) if s.seg[k]["name"]=="chest" and b.name not in("Scapula","Clavicle")]; cv=np.vstack([v for v,_ in cage]); o=np.cumsum([0]+[len(v) for v,_ in cage]); cf=np.vstack([f+k for (_,f),k in zip(cage,o)]); cn=np.vstack([normals(v,f) for v,f in cage]); ao=openness(cv,cn,cKDTree(cv),cv,cn)
    for i,b in enumerate(B):
        if i==T: v,f=np.c_[cv,cn,.25+.75*ao,np.full(len(cv),.25)],cf; b["v"]=[nb,len(v)]; Vb.append(v); nb+=len(v)
        else: f=bF[b["f"][0]:sum(b["f"])]
        b["f"]=[sum(map(len,Fb)),len(f)]; Fb.append(f)
    P=__import__("splice"); armb=[b["n"] for b in B if b["n"] in P.under("Arm_attachment")]
    for n in armb: b=B[ix[n]]; v=bV[D["bones"][ix[n]]["v"][0]:sum(D["bones"][ix[n]]["v"])]; f=Fb[ix[n]]; ix["low_"+n]=len(B); B.append(dict(n="low_"+n,b=body["low_"+n],v=[nb,len(v)],f=[sum(map(len,Fb)),len(f)],bind=b["bind"])); Vb.append(v); Fb.append(f); nb+=len(v)
    for n,v in (("chest_down",-UP),("chest_low_r",LOW["r"]-UP),("chest_low_l",LOW["l"]-UP)): ix[n]=len(B); B.append(dict(n=n,b=body["torso"],v=[0,0],f=[0,0],bind=shifted(v)))
    # muscles
    def pack(rows):
        """rows: per point a list of (bone, weight) columns -> the four that count"""
        I=np.stack([r[0] for r in rows],1); W=np.stack([r[1] for r in rows],1).astype(float); o=np.argsort(-W,1)[:,:4]; I=np.take_along_axis(I,o,1); W=np.take_along_axis(W,o,1); W/=np.maximum(1e-9,W.sum(1,keepdims=True)); q=np.floor(W*255).astype(int); q[:,0]+=255-q.sum(1); return np.c_[I,q].astype("u1")
    armi={ix[n] for n in armb}; Vs=[V]; Fs=[F]; Ss=[]; Os=[O]; nv,nf,ns=len(V),len(F),0; parts=[]; twin={}; lows={(x.name,x.side) for x in s.fl.out if x.tag=="low"}; mine={}
    for x in s.fl.out:
        if not x.tag: mine.setdefault((x.name,x.side),x)
    new_=0; bad=[]
    for i,p in enumerate(D["parts"]):
        p=dict(p); a,n=p["v"]; q=SK[p["sk"]:p["sk"]+n]; I,W=q[:,:4].astype(int),q[:,4:].astype(float); z=-1. if p["side"]=="left" else 1.; pos=V[a:a+n,:3]*[z,1,1]; part=lambda b: (W*np.isin(I,list(b))).sum()/W.sum(); names=D["bones"]
        x=mine.get((p["n"],{"left":"l","right":"r"}.get(p["side"],"m"))) or mine.get((p["n"],"")) or mine.get((p["n"],None)); rows=[(np.where(I[:,k]==T,0,I[:,k]),np.where(I[:,k]==T,0,W[:,k])) for k in range(4)]; w=(W*(I==T)).sum(1)
        if w.sum()>0:
            if x is not None and len(x.V)==n and part([T])>.15 and part(armi)<.02 and part([ix["head"],ix["neck"]])<.05 and p["k"]=="muscle":      # between ribs, or along them: its own shape on the longer cage
                g=V[a:a+n].copy(); g[:,:3]=(np.asarray(x.V)+lift)*[z,1,1]; sg=1 if np.sign(np.einsum("ij,ij->",normals(g[:,:3],F[p["f"][0]:sum(p["f"])].astype(int)),V[a:a+n,3:6]))>0 else -1; g[:,3:6]=sg*normals(g[:,:3],F[p["f"][0]:sum(p["f"])].astype(int)); Vs.append(g.astype("<f4")); Os.append(O[a:a+n]); p["v"]=[nv,n]; nv+=n; rows.append((np.full(n,ix["chest_down"]),w)); new_+=1
            else: f=share(pos); rows+=[(np.full(n,T),w*f),(np.full(n,ix["chest_down"]),w*(1-f))]
        p["c"]=[act[Nm_] for Nm_ in (D["muscles"][c] for c in p["c"])]; p["sk"]=ns; Ss.append(pack(rows)); ns+=n; parts.append(p)
    for i,p0 in enumerate(D["parts"]):
        zz={"left":"l","right":"r"}.get(p0["side"]); a,n=p0["v"]; q=SK[p0["sk"]:p0["sk"]+n]; I,W=q[:,:4].astype(int),q[:,4:].astype(float); own=(W*np.isin(I,list(armi))).sum()/W.sum()
        if zz is None or own<.08 or not((p0["n"],zz) in lows or (p0["k"]=="soft" and own>.9)): continue
        z=-1. if zz=="l" else 1.; pos=V[a:a+n,:3]*[z,1,1]; low={k:ix["low_"+names[k]["n"]] for k in armi}; rows=[]; w=np.zeros(n)
        for k in range(4): isa=np.isin(I[:,k],list(armi)); rows.append((np.array([low.get(b,0) for b in I[:,k]]),np.where(isa,W[:,k],0))); w+=np.where(isa,0,W[:,k])      # what held on to neck, loins or hips holds on to the chest
        f=share_low(pos); rows+=[(np.full(n,ix["chest_low_"+zz]),w*f),(np.full(n,ix["chest_down"]),w*(1-f))]; p=dict(p0,low=1,sk=ns,c=[act["low_"+D["muscles"][c]] for c in p0["c"] if "low_"+D["muscles"][c] in act]); Ss.append(pack(rows)); ns+=n; twin[i]=len(parts); parts.append(p)
    for i,k in twin.items(): parts[k]["w"]=[[twin[j],w] for j,w in D["parts"][i].get("w",[]) if j in twin]
    # how open each point lies was baked for the human: what the longer cage and the second arms cover or lay bare changes by as much as the same measure does
    SA=np.vstack(Ss).astype(float); Va=np.vstack(Vs).astype(float); zero=np.zeros(3); up={"torso","neck","head"}|set(armb); sh=np.array([UP if b["n"] in up else zero if not b["n"].startswith(("low_","chest_low")) else LOW["l" if b["n"]=="chest_low_l" or b["n"] in lefts else "r"] for b in B for lefts in ({"low_"+x for x in P.under("myoarm_l_root")},)])
    def cloud(ps,moved_,bones):
        X=[];N_=[];at=[];k=0
        for p in ps:
            a,n=p["v"]; z=np.array([-1. if p["side"]=="left" else 1.,1,1]); x=Va[a:a+n,:3]*z; q=SA[p["sk"]:p["sk"]+n]
            if moved_: x=x+(q[:,4:,None]/255*sh[q[:,:4].astype(int)]).sum(1)
            X.append(x); N_.append(Va[a:a+n,3:6]*z); at.append((k,n)); k+=n
        nx=np.vstack(N_); nx/=np.maximum(1e-9,np.linalg.norm(nx,axis=1,keepdims=True)); m=len(nx); X=np.vstack(X); X_=np.vstack([X,bones[0]]); Q=np.vstack([nx,bones[1]]); return openness(X,nx,cKDTree(X_),X_,Q),at
    oldp=[dict(p) for p in D["parts"]]; k=np.vstack(Ss).shape[0]; SA=np.vstack([SA,np.zeros((sum(p["v"][1] for p in oldp),8))])
    for p in oldp: p["sk"]=k; k+=p["v"][1]
    was,wa=cloud(oldp,False,(bV[::3,:3],bV[::3,3:6])); hb=np.vstack([bV[b["v"][0]:sum(b["v"])]+np.r_[UP if b["n"] in up else zero,np.zeros(5)] for b in D["bones"] if b["n"]!="torso"]); now,no=cloud(parts,True,(np.vstack([hb[::3,:3],(cv+UP)[::3]]),np.vstack([hb[::3,3:6],cn[::3]])))
    back={v:k for k,v in twin.items()}; blocks={}; tot=0; flat=np.concatenate(Os); face=json.load(open(IN+"/face.json"))["weight_parts"]; face={int(x[0] if isinstance(x,(list,tuple)) else x) for x in face}      # the face's own data finds its parts by where their points start
    for i,p in enumerate(parts):
        a,n=p["v"]; o=wa[back.get(i,i)][0]; w=no[i][0]; dlt=now[w:w+n]-was[o:o+n]
        blocks.setdefault((a,n,p.get("low",0)),[]).append((dlt,p))
    for (a,n,l),bs in blocks.items():
        dlt=np.mean([d_ for d_,_ in bs],0); g=Va[a:a+n].copy(); q=np.floor(g[:,17]); ten=g[:,17]-q; new_ao=np.clip(q/255+dlt,.04,1)
        if np.abs(dlt).max()<.02 or a in face: continue
        g[:,17]=np.round(new_ao*255)+ten; Vs.append(g.astype("<f4")); Os.append(flat[a:a+n]); tot+=1
        for _,p in bs: p["v"]=[nv,n]
        nv+=n
    print("shading worked out again for",tot,"parts")
    os.makedirs(OUT,exist_ok=True); st=[]; vb=np.vstack(Vb); old_t=D["bones"][T]["v"][0]; Vb=[]; nb=0      # the points of the old chest go: nothing uses them, and the game took ten seconds over them while loading
    for b in sorted(B,key=lambda b: old_t if b["n"]=="torso" else b["v"][0]): Vb.append(vb[b["v"][0]:sum(b["v"])]); b["v"]=[nb,len(Vb[-1])]; nb+=len(Vb[-1])
    for n,x,t in (("muscle_verts",np.vstack(Vs),"<f4"),("muscle_faces",F,"<u4"),("muscle_skin",np.vstack(Ss),"u1"),("muscle_out",np.concatenate(Os),"i1"),("bone_verts",np.vstack(Vb),"<f4"),("bone_faces",np.vstack(Fb),"<u4")): x.astype(t).tofile(f"{OUT}/{n}.bin"); st.append(f"{n} {x.nbytes/1e6:.1f} MB")
    dep={int(m.eq_obj1id[e]) for e in range(m.neq)}; ind=[j for j in range(m.njnt) if j not in dep]; jn=[Nm(3,j) for j in ind]; old=dict(zip(D["joints"],D["stand"])); stand=[old.get(n,HANG.get(n[4:-2],0) if n.startswith("low_") else 0) for n in jn]
    json.dump(dict(bodies=[Nm(1,i) for i in range(m.nbody)],joints=jn,muscles=list(act),stand=stand,range=m.jnt_range[ind].tolist(),parts=parts,bones=B),open(OUT+"/demon.json","w"),separators=(",",":")); print(len(parts),"drawn parts,",len(twin),"of the second arms,",new_,"reshaped on the longer cage;",len(B),"drawn bones, cage",len(cv),"points |",", ".join(st))
HANG={k:np.radians(v) for k,v in dict(elbow_flexion=70,shoulder_elv=22,elv_angle=50,pro_sup=20).items()}
if __name__=="__main__":
    import warnings; warnings.filterwarnings("ignore"); os.makedirs(OUT,exist_ok=True); m=model(); mujoco.mj_saveModel(m,OUT+"/demon.mjb"); drawn(m)
    shutil.copy(IN+"/run_ref.txt",OUT); shutil.copytree(IN+"/gaits",OUT+"/gaits",dirs_exist_ok=True,copy_function=lambda a,b: b if os.path.exists(b) else shutil.copy2(a,b)); [shutil.copy(f"{IN}/{f}",OUT) for f in ("getup_fold.txt","getup_knee.txt")]; shutil.copy(HERE+"/four_arms_getup.bin",OUT+"/getup.bin")      # how he gets up, learned (lab/learn/getup.py); train again if his joints change, or the game refuses it
