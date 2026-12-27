"""Pull muscle bellies, fascia and marked attachment areas out of Z-Anatomy as plain arrays (world space, metres)."""
import bpy,json,numpy as np,pickle
bpy.ops.wm.open_mainfile(filepath="/home/claude/dl/zx/Z-Anatomy/Startup.blend",use_scripts=False,load_ui=False)
D=bpy.data; out={}
def grab(o):
    me=o.data; me.calc_loop_triangles(); v=np.empty(len(me.vertices)*3); me.vertices.foreach_get("co",v); f=np.empty(len(me.loop_triangles)*3,int); me.loop_triangles.foreach_get("vertices",f); mi=np.empty(len(me.loop_triangles),int); me.loop_triangles.foreach_get("material_index",mi)
    M=np.array(o.matrix_world); v=v.reshape(-1,3)@M[:3,:3].T+M[:3,3]; return dict(v=v,f=f.reshape(-1,3),mi=mi,mats=[m.name if m else "" for m in me.materials],parent=o.parent.name if o.parent else None)
for c in ("2: Muscular insertions","4: Muscular system","1: Skeletal system"):
    out[c]={o.name:grab(o) for o in D.collections[c].all_objects if o.type=="MESH" and len(o.data.polygons)}
    # parent chain gives the compartment grouping
par={o.name:(o.parent.name if o.parent else None) for o in D.objects}
pickle.dump((out,par),open("z.pkl","wb")); print({k:len(v) for k,v in out.items()})
