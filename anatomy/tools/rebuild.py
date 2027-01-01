"""Build a MuJoCo model from a species file that has full geometry. With 'human' it is also compared with the
original demon.mjb: joint positions, masses, cable lengths, lever arms and muscle forces at random poses."""
import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import mujoco,numpy as np; from fmt import load,val
def plain(u):
    """Muscle settings from anatomy alone: full strength at the fibre's own length, working from half to one and a half of it. The rest is MuJoCo's default."""
    f,t=val(u["fibre_length_m"]),val(u["tendon_slack_m"]); g=[.5,1.5,val(u["peak_force_N"]),200,.5,1.6,1.5,1.3,1.2]
    return dict(gain=g,bias=g,activation=[.01,.04,0],length_range_m=[t+.5*f,t+1.5*f])
def build(S):
    s=mujoco.MjSpec(); s.compiler.degree=False; s.compiler.autolimits=False; body={None:s.worldbody}; J={}
    for j in S["joints"]: J[j["child"]]=j
    todo=list(S["segments"])
    while todo:
        rest=[]
        for g in todo:
            if g["parent"] not in body: rest.append(g); continue
            b=body[g["name"]]=body[g["parent"]].add_body(name=g["name"],pos=val(g["pos_m"]),quat=val(g["quat_wxyz"])); b.mass=val(g["mass_kg"]); b.ipos=val(g["com_m"]); b.iquat=val(g["inertia_quat_wxyz"]); b.inertia=val(g["inertia_kgm2"]); b.explicitinertial=True
            for f in J.get(g["name"],{}).get("dofs",[]):
                sl=f["type"]=="slide"; lim=val(f.get("range_m" if sl else "range_deg")); q=b.add_joint(name=f["name"],type=mujoco.mjtJoint.mjJNT_SLIDE if sl else mujoco.mjtJoint.mjJNT_HINGE,axis=val(f["axis"]),pos=val(f["centre_m"]),limited=int(lim is not None))
                if lim: q.range=lim if sl else np.radians(lim)
                q.damping=[f.get("sim",{}).get("damping",0),0,0]; q.armature=f.get("sim",{}).get("armature",0)
        assert len(rest)<len(todo),"segments with no path to the root"; todo=rest
    for c in S.get("couplings",[]):
        e=s.add_equality(type=mujoco.mjtEq.mjEQ_JOINT,objtype=mujoco.mjtObj.mjOBJ_JOINT,name1=c["dof"],active=True); e.data[:5]=val(c["poly"])
        if "follows" in c: e.name2=c["follows"]
    for w in S.get("wraps",[]):
        cyl=w["shape"]=="cylinder"; body[w["segment"]].add_geom(name=w["name"],type=mujoco.mjtGeom.mjGEOM_CYLINDER if cyl else mujoco.mjtGeom.mjGEOM_SPHERE,size=[w["radius_m"],w.get("half_length_m",0),0],pos=w["pos_m"],quat=w["quat_wxyz"],contype=0,conaffinity=0)
    n=0
    for u in S["muscles"]:
        t=s.add_tendon(name=u["name"]+"_cable")
        for p in u["path"]:
            if "wrap" in p:
                side=""
                if "side_pos_m" in p: side=f"s{n}"; n+=1; body[p["side_segment"]].add_site(name=side,pos=p["side_pos_m"])
                t.wrap_geom(p["wrap"],side)
            else: k=f"s{n}"; n+=1; body[p["segment"]].add_site(name=k,pos=p["pos_m"]); t.wrap_site(k)
        a=s.add_actuator(name=u["name"],trntype=mujoco.mjtTrn.mjTRN_TENDON,target=u["name"]+"_cable",dyntype=mujoco.mjtDyn.mjDYN_MUSCLE,gaintype=mujoco.mjtGain.mjGAIN_MUSCLE,biastype=mujoco.mjtBias.mjBIAS_MUSCLE); x=u.get("sim") or plain(u)
        a.gainprm[:9]=x["gain"]; a.biasprm[:9]=x["bias"]; a.dynprm[:3]=x["activation"]; a.lengthrange=x["length_range_m"]; a.ctrlrange=[0,1]; a.ctrllimited=1
    s.compiler.LRopt.mode=0
    return s.compile()
def compare(a,b,poses=40):
    N=lambda m,t,n:[mujoco.mj_id2name(m,t,i) for i in range(n)]
    assert N(a,1,a.nbody)==N(b,1,b.nbody) and N(a,3,a.njnt)==N(b,3,b.njnt) and N(a,mujoco.mjtObj.mjOBJ_ACTUATOR,a.nu)==N(b,mujoco.mjtObj.mjOBJ_ACTUATOR,b.nu),"names or order differ"
    A,B=mujoco.MjData(a),mujoco.MjData(b); rng=np.random.default_rng(0); worst=dict(position_m=0,length_m=0,force_N=0,joint_torque_Nm=0,mass_matrix=0)
    for _ in range(poses):
        lo,hi=a.jnt_range.T; q=np.where(a.jnt_limited,lo+rng.random(a.nq)*(hi-lo),0); act=rng.random(a.nu)
        for m,d in((a,A),(b,B)): d.qpos[:]=q; d.qvel[:]=0; d.act[:]=act; mujoco.mj_forward(m,d)
        MA,MB=np.zeros((a.nv,a.nv)),np.zeros((a.nv,a.nv)); mujoco.mj_fullM(a,MA,A.qM) if hasattr(A,"qM") else mujoco.mj_fullM(a,A,MA); mujoco.mj_fullM(b,MB,B.qM) if hasattr(B,"qM") else mujoco.mj_fullM(b,B,MB)
        for k,x,y in(("position_m",A.xpos,B.xpos),("length_m",A.actuator_length,B.actuator_length),("force_N",A.actuator_force,B.actuator_force),("joint_torque_Nm",A.qfrc_actuator,B.qfrc_actuator),("mass_matrix",MA,MB)): worst[k]=max(worst[k],float(abs(x-y).max()))
    e=max(float(abs(a.eq_data[:,:5]-b.eq_data[:,:5]).max()),float(abs(a.jnt_range-b.jnt_range).max())); worst["couplings_and_ranges"]=e; return worst
if __name__=="__main__":
    name=sys.argv[1] if len(sys.argv)>1 else "human"; S,_=load(name); m=build(S); print(name,"built:",m.nbody-1,"segments",m.njnt,"degrees of freedom",m.nu,"muscles",round(float(m.body_mass.sum()),2),"kg")
    if name=="human":
        w=compare(mujoco.MjModel.from_binary_path(os.path.join(H,"..","..","godot","data","demon.mjb")),m); print("largest difference from the original over 40 random poses:",{k:float(f"{v:.2g}") for k,v in w.items()})
        ok=w["position_m"]<1e-6 and w["length_m"]<1e-6 and w["force_N"]<.01 and w["joint_torque_Nm"]<.01 and w["mass_matrix"]<1e-5 and w["couplings_and_ranges"]<1e-6; print("SAME BODY" if ok else "DIFFERENT"); sys.exit(not ok)
