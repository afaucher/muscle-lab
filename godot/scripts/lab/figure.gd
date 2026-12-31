extends Node3D
## The body on show: the game's own muscles and bones, put where the helper says. Bones can be of another size; muscles can be peeled away layer by layer.
var kit: Demon; var skel := Skeleton3D.new(); var flesh := MeshInstance3D.new(); var hard := MeshInstance3D.new(); var head := Node3D.new(); var eyes := DemonEyes.new(); var state: ImageTexture; var parts: Array; var order := []; var scales := []; var head_bone := 0; var peel := 0; var effort := true; var work := []; var gone := []
func setup() -> bool:
	kit = Demon.new(); if not kit.setup("res://data"): return false
	parts = kit.parts(); add_child(skel); add_child(head); var bl := kit.bones(); var skin := Skin.new(); var all := PackedInt32Array()
	for i in bl.size(): skel.add_bone(bl[i].n); skin.add_bind(i, kit.bind(i)); if bl[i].n == "head": head_bone = i
	for i in parts.size(): if not parts[i].n.begins_with("Palpebral part"): all.append(i)
	_write_stock(all); state = ImageTexture.create_from_image(_picture()); var ms := Shader.new(); ms.code = load("res://shaders/muscle.gdshader").code.replace("#define WOUNDS", "#define MERGED"); var mm := ShaderMaterial.new(); mm.shader = ms; mm.set_shader_parameter("state", state); var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/bone.gdshader")
	for z in [[flesh, DemonView._mesh(DemonFace.fit(kit.merged_mesh(all), all, parts), 3), mm], [hard, DemonView._mesh(DemonFace.fit_bones(kit.merged_bones()), 3), bm]]:
		var o: MeshInstance3D = z[0]; o.mesh = z[1]; o.material_override = z[2]; o.skin = skin; skel.add_child(o); o.skeleton = o.get_path_to(skel); o.custom_aabb = AABB(Vector3(-12, -0.3, -12), Vector3(24, 4, 24))
	head.add_child(eyes); eyes.style = "frantic"; return true
## The human's drawn mesh as plain numbers, for lab/brain.py: bodies of another build are cut and stretched out of it (creatures/shell.py reads it).
func _write_stock(all: PackedInt32Array) -> void:
	var to := ProjectSettings.globalize_path("res://").path_join("../lab/out").simplify_path(); if FileAccess.file_exists(to + "/bones.mesh"): return
	DirAccess.make_dir_recursive_absolute(to)
	for z in [["flesh", DemonFace.fit(kit.merged_mesh(all), all, parts)], ["bones", DemonFace.fit_bones(kit.merged_bones())]]:
		var a: Array = z[1]; var n: int = a[Mesh.ARRAY_VERTEX].size(); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var f := FileAccess.open("%s/%s.mesh" % [to, z[0]], FileAccess.WRITE); f.store_32(n); f.store_32(ix.size())
		for k: int in ORDER + [Mesh.ARRAY_BONES]: f.store_buffer(a[k].to_byte_array())
		f.store_buffer(ix.to_byte_array()); f.close()
const ORDER: Array[int] = [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_WEIGHTS]
const WIDE: Array[int] = [3, 3, 4, 4, 2, 4, 4, 4, 4]
var shell := MeshInstance3D.new(); var more_heads: Array[Node3D] = []; var heads := []; var own := false
## A body with a mesh of its own (head: what brain.py says about it), instead of the human.
func wear(mesh: Dictionary, flesh_parts: Array, eyes_at: Array) -> void:
	var f := FileAccess.open(mesh.file, FileAccess.READ); if f == null: return
	own = true; parts = flesh_parts; heads = eyes_at; skel.clear_bones(); var skin := Skin.new()
	for i in mesh.bind.size(): var b: Array = mesh.bind[i]; var t := Transform3D(Basis(Vector3(b[0], b[3], b[6]), Vector3(b[1], b[4], b[7]), Vector3(b[2], b[5], b[8])), Vector3(b[9], b[10], b[11])); skel.add_bone(str(i)); skin.add_bind(i, t.affine_inverse())
	if shell.get_parent() == null: skel.add_child(shell); var sm: ShaderMaterial = hard.material_override.duplicate(); sm.set_shader_parameter("pale", Color(0.50, 0.30, 0.19)); sm.set_shader_parameter("warm", Color(0.34, 0.12, 0.07)); sm.set_shader_parameter("gore", 0.12); shell.material_override = sm
	for z: Dictionary in mesh.surfaces:
		var n: int = z.verts; var a := []; a.resize(Mesh.ARRAY_MAX)
		for k in ORDER.size():
			var raw := f.get_buffer(4 * WIDE[k] * n); a[ORDER[k]] = raw.to_vector3_array() if WIDE[k] == 3 else raw.to_vector2_array() if WIDE[k] == 2 else raw.to_color_array() if ORDER[k] == Mesh.ARRAY_COLOR else raw.to_float32_array()
		a[Mesh.ARRAY_BONES] = f.get_buffer(16 * n).to_int32_array(); a[Mesh.ARRAY_INDEX] = f.get_buffer(12 * z.faces).to_int32_array(); var o: MeshInstance3D = {flesh = flesh, bones = hard, shell = shell}[z.name]; var me := ArrayMesh.new(); var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
		me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (fl << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (fl << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (fl << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)); o.mesh = me; o.skin = skin; o.skeleton = o.get_path_to(skel); o.custom_aabb = AABB(Vector3(-12, -0.3, -12), Vector3(24, 4, 24))
	state = ImageTexture.create_from_image(_picture()); flesh.material_override.set_shader_parameter("state", state)
	while more_heads.size() < heads.size() - 1: var h := Node3D.new(); add_child(h); var e := DemonEyes.new(); h.add_child(e); e.style = "frantic"; more_heads.append(h)
func _faces() -> void:
	for i in heads.size(): var q: Array = heads[i].at; var h: Node3D = head if i == 0 else more_heads[i - 1]; h.transform = skel.get_bone_global_pose(heads[i].bone) * Transform3D(Basis(Vector3(q[0], q[4], q[8]), Vector3(q[1], q[5], q[9]), Vector3(q[2], q[6], q[10])), Vector3(q[3], q[7], q[11])); h.visible = flesh.visible and peel < 3
func _picture() -> Image:
	var n := parts.size(); var b := PackedFloat32Array(); b.resize(n * 8)
	for i in n: if parts[i].L < peel: b[n * 4 + i * 4 + 2] = 1.0
	for i in gone: b[n * 4 + int(i) * 4 + 2] = 1.0
	if effort: for i in mini(order.size(), work.size()): b[n * 4 + int(order[i]) * 4] = minf(1.0, work[i] / 255.0 * 1.6)
	return Image.create_from_data(n, 2, false, Image.FORMAT_RGBAF, b.to_byte_array())
func paint() -> void: state.update(_picture())
func show_bones(p: Array, w: Array) -> void:
	for i in scales.size():
		var k := i * 7; skel.set_bone_global_pose(i, Transform3D(Basis(Quaternion(p[k + 3], p[k + 4], p[k + 5], p[k + 6]).normalized()).scaled_local(Vector3.ONE * scales[i]), Vector3(p[k], p[k + 1], p[k + 2])))
	work = w; paint()
	if own: _faces(); return
	head.transform = skel.get_bone_global_pose(head_bone) * kit.bind(head_bone); eyes.visible = flesh.visible and peel < 3
