class_name DemonView
extends Node3D
## One demon: the physics body (Demon, in the native add-on) plus everything you see of it.

var body: Demon
var skel := Skeleton3D.new()
var flesh: Array[MeshInstance3D] = []
var bones: Array[MeshInstance3D] = []
var parts: Array
var whole: ShaderMaterial
var hurt: ShaderMaterial
var wounded := {}
var glow := false
var acc := 0.0
var ready_ok := false
const TICK := 0.01

func setup() -> bool:
	body = Demon.new()
	if not body.setup("res://data"): return false
	parts = body.parts(); add_child(skel)
	var skin := Skin.new(); var bl := body.bones()
	for i in bl.size(): skel.add_bone(bl[i].n); skin.add_bind(i, body.bind(i))
	var sh: Shader = load("res://shaders/muscle.gdshader"); hurt = ShaderMaterial.new(); hurt.shader = sh
	var sw := Shader.new(); sw.code = sh.code.replace("#define WOUNDS", ""); whole = ShaderMaterial.new(); whole.shader = sw
	var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT; var fmt := fl << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
	var rids := []
	for i in parts.size():
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body.part_mesh(i), [], {}, fmt)
		var o := MeshInstance3D.new(); o.mesh = m; o.skin = skin; o.material_override = whole; skel.add_child(o); o.skeleton = o.get_path_to(skel); flesh.append(o); rids.append(o.get_instance())
	body.set_instances(rids)
	var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/bone.gdshader")
	for i in bl.size():
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body.bone_mesh(i))
		var o := MeshInstance3D.new(); o.mesh = m; o.material_override = bm; add_child(o); bones.append(o)
	_eyes(); refresh(1.0); ready_ok = true; return true

func _eyes() -> void:
	var h := -1
	for i in bones.size(): if body.bones()[i].n == "head": h = i
	for i in parts.size():
		if parts[i].n != "Orbital part of orbicularis oculi": continue
		var c := flesh[i].mesh.get_aabb().get_center(); var s := MeshInstance3D.new(); var b := SphereMesh.new(); b.radius = 0.0125; b.height = 0.025; s.mesh = b
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/eye.gdshader"); s.material_override = m; s.position = c + Vector3(0, 0.0, -0.014); bones[h].add_child(s)

## Move everything you see to where the physics is; k blends between the last two physics ticks.
func refresh(k: float) -> void:
	body.show_on(skel, k)
	for i in bones.size(): bones[i].transform = body.bone_pose(i) * body.bind(i)
	body.push_state(1.0, glow)

## Collect the finished physics, show it, then start the next batch on the other thread.
func step(dt: float, pose: Callable, between := Callable()) -> void:
	body.sync(); acc += dt; var n := mini(int(acc / TICK), 5); refresh(clampf(acc / TICK - n, 0.0, 1.0)); acc = fmod(acc, TICK) if n == 5 else acc - n * TICK
	if between.is_valid(): between.call()
	if n > 0: pose.call(body.status().time); body.advance(n)

func shoot(from: Vector3, dir: Vector3) -> Dictionary: return body.raycast(to_local(from), (global_basis.inverse() * dir).normalized())

func tear(hit: Dictionary, radius: float) -> float:
	var i: int = hit.part; flesh[i].material_override = hurt; wounded[i] = true; return body.wound(i, hit.rest, hit.s, radius)

func cramp(i: int) -> void: body.seize(i, true); wounded[i] = true

func restore() -> void:
	body.reset(); acc = 0.0
	for i in wounded: 
		flesh[i].material_override = whole
		for k in ["wound", "wound_2", "wound_3"]: flesh[i].set_instance_shader_parameter(k, Vector4.ZERO)
		flesh[i].set_instance_shader_parameter("tear", Vector3(0, -1, 0)); flesh[i].set_instance_shader_parameter("seized", 0.0)
	wounded.clear()
	for b in bones: b.set_instance_shader_parameter("chip", Vector4.ZERO)

func peel(layer: int) -> void:
	for i in parts.size(): var h: bool = parts[i].L < layer; flesh[i].visible = not h; body.set_hidden(i, h)

func title(i: int) -> String:
	var p = parts[i]; var n: String = p.n; return (p.side.capitalize() + " " + n[0].to_lower() + n.substr(1)) if p.side != "mid" else n
