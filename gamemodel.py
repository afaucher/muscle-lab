"""Pack the tuned, free-standing body for the game: demon.mjb (no meshes) + demon.json (names, poses, targets)."""
from stand import *; import strengths, json, sys
from trials import LEG, squat
OUT=sys.argv[1] if len(sys.argv)>1 else "godot/data"
def slim(root=True):
    s=myo_sim.load_spec("myofullbody")
    for j in s.joints:
        if j.name=="root": s.delete(j); break
    for k in list(s.keys): s.delete(k)
    s.compile(); b=s.body("Full Body")
    for n,t,ax in (("root_x",0,(1,0,0)),("root_y",0,(0,1,0)),("root_z",0,(0,0,1)),("root_rz",1,(0,0,1)),("root_ry",1,(0,1,0)),("root_rx",1,(1,0,0))):
        j=b.add_joint(); j.name=n; j.type=mujoco.mjtJoint.mjJNT_SLIDE if t==0 else mujoco.mjtJoint.mjJNT_HINGE; j.axis=ax; j.pos=[0,0,0]; j.damping=[0,0,0]; j.armature=0; j.limited=0
    ref=s.compile()
    for i in range(1,ref.nbody):              # some bones get their weight from their mesh: write it down before the mesh goes
        q=s.body(mujoco.mj_id2name(ref,1,i)); q.mass=ref.body_mass[i]; q.ipos=ref.body_ipos[i]; q.iquat=ref.body_iquat[i]; q.inertia=ref.body_inertia[i]; q.fullinertia=[float('nan')]*6; q.explicitinertial=True
    for g in list(s.geoms):
        if g.type==mujoco.mjtGeom.mjGEOM_MESH: s.delete(g)
        else: g.material=''
    for x in s.sites: x.material=''
    for x in s.tendons: x.material=''
    for q in list(s.meshes): s.delete(q)
    for l in (s.textures,s.materials,s.sensors): 
        for q in list(l): s.delete(q)
    m=s.compile(); 
    # the engine worked out muscle ranges and masses with the meshes in place; copy them so nothing shifts
    N=lambda M,t,i: mujoco.mj_id2name(M,t,i)
    assert m.nv==ref.nv and m.nu==ref.nu and m.nbody==ref.nbody and [N(m,1,i) for i in range(m.nbody)]==[N(ref,1,i) for i in range(m.nbody)]
    print("mass change",abs(m.body_mass-ref.body_mass).max(),"inertia",abs(m.body_inertia-ref.body_inertia).max(),"range",abs(m.actuator_lengthrange-ref.actuator_lengthrange).max())
    return m,ref
if __name__=="__main__":
    import os; os.makedirs(OUT,exist_ok=True)
    m,ref=slim(); s=Stand(m); s0=Stand(model())
    q=s.start(s.pose(LEG)); q0=s0.start(s0.pose(LEG)); print("start pose diff",abs(q-q0).max())
    for k in range(100): s.tick(q); s0.tick(q0)
    print("after 1 s diff",abs(s.d.qpos-s0.d.qpos).max(),"effort",s.a.mean(),s0.a.mean())
    mujoco.mj_saveModel(m,OUT+"/demon.mjb"); 
    json.dump(dict(bodies=[mujoco.mj_id2name(m,1,i) for i in range(m.nbody)],joints=s.jn,muscles=s.mus,stand=q.tolist(),range=m.jnt_range[s.ind].tolist()),open(OUT+"/demon.json","w"))
    print(os.path.getsize(OUT+"/demon.mjb")/1e6,"MB",len(s.ind),"dofs")
