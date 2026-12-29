class_name Beast extends Node3D
## A creature spliced together from copies of the demon's body (muscle-lab/creatures), playing back what its muscles did.
var info: Dictionary; var pose: PackedFloat32Array; var act: PackedByteArray; var skels := []; var states := []; var clock := 0.0; var bones := 0; var wide := 0; var glow := 0.0; var heads := []
static var kit: Demon
func setup(n: String) -> bool:
	if kit == null: kit = Demon.new(); kit.setup("res://data")
	var at := "res://creatures/" + n; info = JSON.parse_string(FileAccess.get_file_as_string(at + ".json")); pose = FileAccess.get_file_as_bytes(at + ".pose").to_float32_array(); act = FileAccess.get_file_as_bytes(at + ".act")
	var bl := kit.bones(); var parts := kit.parts(); bones = bl.size(); wide = info.pieces.size() * bones * 7; var src: Shader = load("res://shaders/muscle.gdshader"); var ms := Shader.new(); ms.code = src.code.replace("#define WOUNDS", "#define MERGED")
	for p in info.pieces:
		var sk := Skeleton3D.new(); add_child(sk); skels.append(sk); var flesh := Skin.new(); var hard := Skin.new()
		for i in bones: sk.add_bone(bl[i].n); flesh.add_bind(i, kit.bind(i)); hard.add_bind(i, kit.bind(i) if p.keep[i] else Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		var of := PackedInt32Array(); for q in p.parts: if not (p.head and parts[int(q)].n.begins_with("Palpebral part")): of.append(int(q))
		var st := ImageTexture.create_from_image(_state(p.parts, 0)); states.append(st); var mm := ShaderMaterial.new(); mm.shader = ms; mm.set_shader_parameter("state", st); var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/bone.gdshader")
		for z in [[DemonView._mesh(DemonFace.fit(kit.merged_mesh(of), of, parts), 3), mm, flesh], [DemonView._mesh(DemonFace.fit_bones(kit.merged_bones()), 3), bm, hard]]:
			var o := MeshInstance3D.new(); o.mesh = z[0]; o.material_override = z[1]; o.skin = z[2]; sk.add_child(o); o.skeleton = o.get_path_to(sk); o.custom_aabb = AABB(Vector3(-12, -0.3, -12), Vector3(24, 3.2, 24))
		if p.head: var h := Node3D.new(); add_child(h); var e := DemonEyes.new(); h.add_child(e); e.style = "frantic"; for i in bones: if bl[i].n == "head": heads.append([skels.size() - 1, i, h])
	show_at(0.0); return true
var _of := {}
func _state(p: Array, f: int) -> Image:
	var n := kit.parts().size(); var b := PackedFloat32Array(); b.resize(n * 8); var o := 0
	for q in info.pieces:
		if q.parts == p: break
		o += q.parts.size()
	var w := act.size() / int(info.frames)
	for i in p.size(): b[n * 4 + int(p[i]) * 4] = act[f * w + o + i] / 255.0
	return Image.create_from_data(n, 2, false, Image.FORMAT_RGBAF, b.to_byte_array())
func show_at(t: float) -> void:
	var f := fposmod(t * info.fps, maxf(1.0, info.frames - 1)); var a := int(f); var b := mini(a + 1, int(info.frames) - 1); var k := f - a
	for s in skels.size():
		for i in bones:
			var u := a * wide + (s * bones + i) * 7; var v := b * wide + (s * bones + i) * 7
			var q := Quaternion(pose[u + 3], pose[u + 4], pose[u + 5], pose[u + 6]).slerp(Quaternion(pose[v + 3], pose[v + 4], pose[v + 5], pose[v + 6]), k); var z: float = info.pieces[s].scale[i]
			skels[s].set_bone_global_pose(i, Transform3D(Basis(q).scaled_local(Vector3.ONE * z), Vector3(pose[u], pose[u + 1], pose[u + 2]).lerp(Vector3(pose[v], pose[v + 1], pose[v + 2]), k)))
		states[s].update(_state(info.pieces[s].parts, a))
	for h in heads: h[2].transform = skels[h[0]].get_bone_global_pose(h[1]) * kit.bind(h[1])
