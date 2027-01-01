"""blender -b --factory-startup -P decimate_blender.py -- in.npz out.npz n1 n2 ...   (used by from_scans.py)"""
import bpy,bmesh,sys,numpy as np
i,o,*N=sys.argv[sys.argv.index("--")+1:]; d=np.load(i); R={}
def mesh(v,f):
    m=bpy.data.meshes.new("m"); m.from_pydata(v.tolist(),[],f.tolist()); b=bmesh.new(); b.from_mesh(m)
    # close the rims left where vessel holes led inside
    bmesh.ops.holes_fill(b,edges=[e for e in b.edges if e.is_boundary],sides=0)
    bmesh.ops.triangulate(b,faces=[q for q in b.faces if len(q.verts)>3]); b.to_mesh(m); b.free(); return m
M=mesh(d["v"],d["f"])
for n in map(int,N):
    ob=bpy.data.objects.new("o",M); bpy.context.collection.objects.link(ob); q=ob.modifiers.new("d","DECIMATE"); q.ratio=min(1,n/len(M.polygons)); q.use_collapse_triangulate=True
    g=ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); m=g.to_mesh(); m.calc_loop_triangles()
    v=np.empty(len(m.vertices)*3); m.vertices.foreach_get("co",v); f=np.empty(len(m.loop_triangles)*3,np.int32); m.loop_triangles.foreach_get("vertices",f); R[f"v{n}"]=v.reshape(-1,3); R[f"f{n}"]=f.reshape(-1,3); bpy.data.objects.remove(ob)
np.savez(o,**R)
