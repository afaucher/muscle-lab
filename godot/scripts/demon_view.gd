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
var beat := 0.0   # so a row of them doesn't move in step
var ready_ok := false
const TICK := 0.01

static var shared := {}   # meshes and materials, built once however many demons there are

func setup() -> bool:
	body = Demon.new()
	if not body.setup("res://data"): return false
	parts = body.parts(); add_child(skel); var bl := body.bones()
	if shared.is_empty():
		var skin := Skin.new()
		for i in bl.size(): skin.add_bind(i, body.bind(i))
		var h := ShaderMaterial.new(); h.shader = load("res://shaders/muscle.gdshader"); var w := ShaderMaterial.new(); w.shader = Shader.new(); w.shader.code = h.shader.code.replace("#define WOUNDS", ""); var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/bone.gdshader"); var em := ShaderMaterial.new(); em.shader = load("res://shaders/eye.gdshader")
		var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT; var fmt := fl << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT; var fm := []; var bo := []
		for i in parts.size(): var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body.part_mesh(i), [], {}, fmt); fm.append(m)
		for i in bl.size(): var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body.bone_mesh(i)); bo.append(m)
		shared = {skin = skin, hurt = h, whole = w, bone = bm, eye = em, flesh = fm, bones = bo}
	hurt = shared.hurt; whole = shared.whole; var rids := []
	for i in bl.size(): skel.add_bone(bl[i].n)
	for i in parts.size():
		var o := MeshInstance3D.new(); o.mesh = shared.flesh[i]; o.skin = shared.skin; o.material_override = whole; skel.add_child(o); o.skeleton = o.get_path_to(skel); flesh.append(o); rids.append(o.get_instance())
	body.set_instances(rids)
	for i in bl.size(): var o := MeshInstance3D.new(); o.mesh = shared.bones[i]; o.material_override = shared.bone; add_child(o); bones.append(o)
	_eyes(); refresh(1.0); ready_ok = true; return true

func _eyes() -> void:
	var h := -1
	for i in bones.size(): if body.bones()[i].n == "head": h = i
	for i in parts.size():
		if parts[i].n != "Orbital part of orbicularis oculi": continue
		var c := flesh[i].mesh.get_aabb().get_center(); var s := MeshInstance3D.new(); var b := SphereMesh.new(); b.radius = 0.0125; b.height = 0.025; s.mesh = b
		s.material_override = shared.eye; s.position = c + Vector3(0, 0.0, -0.014); bones[h].add_child(s)

## Move everything you see to where the physics is; k blends between the last two physics ticks.
func refresh(k: float) -> void:
	body.show_on(skel, k)
	for i in bones.size(): bones[i].transform = body.bone_pose(i) * body.bind(i)
	body.push_state(1.0, glow)

var waited := 0.0   # milliseconds spent waiting for this demon's physics last frame
var due := 0

## Collect the finished physics and show it. Physics runs on its own thread between gather() and launch().
func gather(dt: float) -> void:
	var t := Time.get_ticks_usec(); body.sync(); waited = (Time.get_ticks_usec() - t) / 1000.0
	acc += dt; due = mini(int(acc / TICK), 5); acc = minf(acc - due * TICK, TICK); refresh(clampf(acc / TICK, 0.0, 1.0))

func launch(pose: Callable) -> void: if due > 0: pose.call(self, body.status().time); body.advance(due)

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
