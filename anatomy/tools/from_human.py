"""Write the simulated human (godot/data/demon.mjb, demon.json, bone_*.bin) as species/human.
Run from anywhere: python anatomy/tools/from_human.py . rebuild.py then proves nothing was lost."""
import sys,os,json,re,csv; H=os.path.dirname(os.path.abspath(__file__)); REPO=os.path.dirname(os.path.dirname(H)); sys.path[:0]=[H,REPO]
import mujoco,numpy as np,strengths; from fmt import save
G=os.path.join(REPO,"godot","data"); OUT=os.path.join(REPO,"anatomy","species","human"); os.makedirs(OUT+"/meshes",exist_ok=True)
m=mujoco.MjModel.from_binary_path(G+"/demon.mjb"); d=mujoco.MjData(m); D=json.load(open(G+"/demon.json"))
N=lambda t,i: mujoco.mj_id2name(m,t,int(i)); BODY,JNT,GEOM,SITE,ACT=(mujoco.mjtObj.mjOBJ_BODY,mujoco.mjtObj.mjOBJ_JOINT,mujoco.mjtObj.mjOBJ_GEOM,mujoco.mjtObj.mjOBJ_SITE,mujoco.mjtObj.mjOBJ_ACTUATOR)
def r(x,n=9):
    f=lambda v: float(f"{float(v):.{n}g}")
    return [f(v) for v in x] if np.ndim(x) else f(x)
# standing pose, with the joints that follow others worked out
for n,v in zip(D["joints"],D["stand"]): d.qpos[m.joint(n).qposadr[0]]=v
for i in range(m.neq):
    a,b=m.eq_obj1id[i],m.eq_obj2id[i]; x=d.qpos[m.jnt_qposadr[b]] if b>=0 else 0.; d.qpos[m.jnt_qposadr[a]]=sum(c*x**k for k,c in enumerate(m.eq_data[i][:5]))
mujoco.mj_forward(m,d)
PHANTOM=("phant","Abdomen","Full Body","_attach","Arm_attachment","chest_r","cervical_spine","_root","myolegs_root")
def family(n):
    if n=="Full Body": return "free"
    if "phant" in n or n=="Abdomen": return "helper"
    b=re.sub("_[rl]$","",n)
    if b.startswith("lumbar"): return "spinal"
    if b in ("clavicle","lunate","firstmc") or b.endswith("proxph"): return "saddle"
    return {"scapula":"sling","humerus":"ball","femur":"ball","radius":"pivot","tibia":"rolling_hinge","patella":"sesamoid"}.get(b,"hinge")
# bones
V=np.fromfile(G+"/bone_verts.bin","<f4").reshape(-1,8)[:,:3].astype(float); F=np.fromfile(G+"/bone_faces.bin","<u4").reshape(-1,3)
U=np.array([[1,0,0],[0,0,1],[0,-1,0.]])                                             # game axes (y up) from model axes (z up)
mesh={}
for b in D["bones"]:
    B=np.array(b["bind"]).reshape(3,4); v=(V[b["v"][0]:][:b["v"][1]]@B[:,:3].T+B[:,3])@U; f=F[b["f"][0]:][:b["f"][1]].astype("<i4")
    if np.linalg.det(B[:,:3])<0: f=f[:,::-1]
    assert f.min()>=0 and f.max()<len(v),b["n"]
    rec=np.zeros(len(f),[("n","u1"),("i","<i4",3)]); rec["n"]=3; rec["i"]=f
    open(f"{OUT}/meshes/{b['n']}.ply","wb").write((f"ply\nformat binary_little_endian 1.0\ncomment Z-Anatomy, CC BY-SA 4.0, fitted to the Muscle Lab skeleton\nelement vertex {len(v)}\nproperty float x\nproperty float y\nproperty float z\nelement face {len(f)}\nproperty list uchar int vertex_indices\nend_header\n").encode()+v.astype("<f4").tobytes()+rec.tobytes()); mesh[N(BODY,b["b"])]=b["n"]
segs=[]
for i in range(1,m.nbody):
    n=N(BODY,i); s=dict(name=n,parent=N(BODY,m.body_parentid[i]) if m.body_parentid[i] else None,pos_m=r(m.body_pos[i]),quat_wxyz=r(m.body_quat[i]),mass_kg=r(m.body_mass[i]),com_m=r(m.body_ipos[i]),inertia_kgm2=r(m.body_inertia[i]),inertia_quat_wxyz=r(m.body_iquat[i]),src="myosim",how="model")
    if n in mesh: s["meshes"]=[f"meshes/{n}.ply"]
    elif any(p in n for p in PHANTOM): s["helper"]=True
    segs.append(s)
joints=[]
for i in range(1,m.nbody):
    js=[j for j in range(m.njnt) if m.jnt_bodyid[j]==i]; n=N(BODY,i)
    if not js: continue
    dof=[]
    for j in js:
        slide=m.jnt_type[j]==mujoco.mjtJoint.mjJNT_SLIDE; a=m.jnt_dofadr[j]; o=dict(name=N(JNT,j),type="slide" if slide else "hinge",axis=r(m.jnt_axis[j]),centre_m=r(m.jnt_pos[j]))
        if m.jnt_limited[j]: o["range_m" if slide else "range_deg"]=r(m.jnt_range[j] if slide else np.degrees(m.jnt_range[j]),12)
        o["sim"]=dict(damping=r(m.dof_damping[a]),armature=r(m.dof_armature[a])); dof.append(o)
    joints.append(dict(name=n,child=n,parent=N(BODY,m.body_parentid[i]) or None,family=family(n),dofs=dof,src="myosim",how="model"))
    if not m.body_parentid[i]: joints[-1]["parent"]=None
coup=[]
for i in range(m.neq):
    c=dict(dof=N(JNT,m.eq_obj1id[i]),poly=r(m.eq_data[i][:5]),src="myosim",how="model")
    if m.eq_obj2id[i]>=0: c["follows"]=N(JNT,m.eq_obj2id[i])
    coup.append(c)
wraps=[];points={};seen=set(); mus=[]; nofib=0
adr=m.jnt_dofadr; hinge=[j for j in range(m.njnt) if m.jnt_type[j]==mujoco.mjtJoint.mjJNT_HINGE and not N(JNT,j).startswith("root_")]
M=np.zeros((m.nu,m.nv)); mujoco.mju_sparse2dense(M,d.actuator_moment,d.moment_rownnz,d.moment_rowadr,d.moment_colind)
UP=set("DELT1 DELT2 DELT3".split())|{k for k in strengths.REF if k.split("long")[0].isupper() or k in("TRIlong","TRIlat","TRImed","BIClong","BICshort")}
MURRAY={"BIClong","BICshort","BRA","BRD","TRIlong","TRIlat","PT","ECRL"}
for i in range(m.nu):
    n=N(ACT,i); b=re.sub("_[rl]$","",n); t=m.actuator_trnid[i,0]; path=[]
    for w in range(m.tendon_adr[t],m.tendon_adr[t]+m.tendon_num[t]):
        k,o=m.wrap_type[w],m.wrap_objid[w]
        if k==mujoco.mjtWrap.mjWRAP_SITE: path.append(dict(segment=N(BODY,m.site_bodyid[o]),pos_m=r(m.site_pos[o])))
        else:
            e=dict(wrap=N(GEOM,o)); s=int(round(m.wrap_prm[w])); 
            if s>=0: e["side_segment"]=N(BODY,m.site_bodyid[s]); e["side_pos_m"]=r(m.site_pos[s])
            path.append(e)
            if o not in seen:
                seen.add(o); g=dict(name=N(GEOM,o),segment=N(BODY,m.geom_bodyid[o]),shape="sphere" if k==mujoco.mjtWrap.mjWRAP_SPHERE else "cylinder",radius_m=r(m.geom_size[o][0]),pos_m=r(m.geom_pos[o]),quat_wxyz=r(m.geom_quat[o]),src="myosim",how="model")
                if g["shape"]=="cylinder": g["half_length_m"]=r(m.geom_size[o][1])
                wraps.append(g)
    p,q,lr=m.actuator_gainprm[i],m.actuator_biasprm[i],m.actuator_lengthrange[i]; L0=(lr[1]-lr[0])/(p[1]-p[0])
    side=n[-1] if n[-2:] in("_r","_l") else "mid"; u=dict(name=n,side=side,path=path)
    if lr[0]>p[0]*L0:                      # otherwise the settings imply a tendon shorter than nothing: a fitting number, not anatomy
        u["fibre_length_m"]={"v":r(L0,6),"src":"saul2015","how":"model"} if b in strengths.ARM_FIBRES else {"v":r(L0,6),"src":"myosim","how":"derived"}
        u["tendon_slack_m"]={"v":r(lr[0]-p[0]*L0,6),"src":"myosim","how":"derived"}
    else: nofib+=1
    u["peak_force_N"]={"v":r(p[2]),"src":"saul2015" if b in UP else "rajagopal2016","how":"model"} if b in strengths.REF else r(p[2])
    if b in strengths.CSA: u["pcsa_cm2"]={"v":strengths.CSA[b],"src":"murray2000" if b in MURRAY else "ward2009","how":"measured"}
    u["lever_arms"]=[dict(dof=N(JNT,j),arm_m=r(-M[i,adr[j]],4),pose="stand",src="musclelab",how="derived") for j in hinge if abs(M[i,adr[j]])>1e-3]
    u["sim"]=dict(gain=r(p[:9]),bias=r(q[:9]),length_range_m=r(lr),activation=r(m.actuator_dynprm[i][:3])); u.update(src="myosim",how="model"); mus.append(u)
shapes=[]; info={x["Muscle"]:x for x in csv.DictReader(open(REPO+"/muscles.csv",encoding="utf-8-sig"))}
for p in D["parts"]:
    if p["k"]!="muscle": continue
    s=dict(name=p["n"],side=p["side"],mass_kg=r(p["vol"]*1.06e-3,4) if p["vol"] else None,cables=[mus[c]["name"] for c in p["c"]],src="zanatomy",how="derived"); x=info.get(p["n"],{})
    if s["mass_kg"] is None: del s["mass_kg"]
    for a,c in(("origin","Starts on"),("insertion","Pulls on")):
        if x.get(c): s[a]=x[c]
    shapes.append(s)
pose={N(JNT,j):r(np.degrees(d.qpos[m.jnt_qposadr[j]]) if m.jnt_type[j]==3 else d.qpos[m.jnt_qposadr[j]],12) for j in range(m.njnt)}
save(dict(format="musclelab-anatomy",version=1,species="human",latin="Homo sapiens",group="mammal",skeleton="internal",licence="Numbers Apache-2.0 (MyoSim); meshes and muscle_shapes CC BY-SA 4.0 (Z-Anatomy)",reference_body=dict(mass_kg=r(m.body_mass.sum(),6),note="Total of the simulated body."),
 frame=dict(forward=[0,-1,0],left=[1,0,0],up=[0,0,1]),conventions="Every segment has its own axes. Positions are in the axes of the segment they name.",
 gaps=["Pennation is missing for every muscle: the simulated model folds it into the forces.",f"Fibre and tendon length are missing for {nofib} muscles: the simulation settings there imply a tendon of negative length, so they are fitting numbers, not anatomy. The settings themselves are kept under sim.","PCSA is entered only where it was measured in a cadaver.","Neck, head, ribs and shoulder blades: the neck does not move at all, and the ribcage is one block.","Carpal bones are fixed to each other.","Face, throat, hand and foot muscles in muscle_shapes have a shape and mass but mostly no cable.","Joint ranges are the model's limits, not a measured range per person.","Eight shoulder ligament cables in the model carry no force and are left out.",
  "Trunk and buttock muscles that attach to the pelvis sit up to 5 cm off the drawn bone, because the simulated pelvis and the drawn one are different people. Other attachments are within 2 cm on the limbs and hands and 3.5 cm on the trunk; half of all of them are within 6 mm.",
  "For about 16 muscles a side the published strength is 130 to 230 N per cm2 of the measured cross-section. Both numbers are published; they come from different people, young against old, and the checker warns about each."],
 segments=segs,joints=joints,couplings=coup,wraps=wraps,muscles=mus,muscle_shapes=shapes,poses=dict(stand=dict(values=pose,units="deg for hinges, m for slides",src="musclelab",how="derived"))),OUT+"/species.json")
print(len(segs),"segments",len(joints),"joints",len(mus),"muscles",len(wraps),"wraps",len(shapes),"shapes",round(os.path.getsize(OUT+"/species.json")/1e6,2),"MB; no usable fibre length:",nofib,"| shapes with attachments:",sum("origin" in s or "insertion" in s for s in shapes))
