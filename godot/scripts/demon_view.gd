class_name DemonView
extends Node3D
## One demon: the physics body (Demon, in the native add-on) plus everything you see of it.

var body: Demon
var skel := Skeleton3D.new()
var own := {}            # hurt parts get a mesh of their own, so they can have holes
var outer := MeshInstance3D.new()   # everything you can see on an unhurt body
var inner := MeshInstance3D.new()   # muscles completely covered by others; drawn once something is opened up
var bone := MeshInstance3D.new()
var head := Node3D.new()
var head_bone := -1
var eyes: DemonEyes
var face: DemonFace
var voice := AudioStreamPlayer3D.new(); var throat := 1.0; static var sounds := {}
const VOICES := {scream = 4, growl = 4, pain = 3, bite = 1, crack = 1}
## Make a noise: scream, growl, pain, bite, crack. A dead one keeps quiet.
func say(what: String) -> void:
	if dead and what != "crack": return
	if what == "pain" and voice.playing: return
	var f := "res://sound/%s%s.wav" % [what, str(randi() % VOICES[what]) if VOICES[what] > 1 else ""]; if not sounds.has(f): sounds[f] = load(f)
	voice.stream = sounds[f]; voice.pitch_scale = throat * randf_range(0.94, 1.06); voice.play()
	if what == "scream": face.scream(1.3)
var fighter: Fighter
var mind: Mind
var dead := false
var fallen := false
var state: ImageTexture
var chips := []
var layer := 1
var parts: Array
var wounded := {}
var glow := false
var acc := 0.0
var settled := 0.0
var manner := Menace.Gait.new()
var gait_mix := 0.0   # 0 standing about, 1 walking
var beat := 0.0   # so a row of them doesn't move in step
var ready_ok := false
const TICK := 0.01

static var shared := {}   # meshes and shaders, built once however many demons there are

static func _mesh(a: Array, customs: int) -> ArrayMesh:   # with simpler versions for when it is small on screen
	var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT; var fmt := 0
	for i in customs: fmt |= fl << [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT][i]
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", fmt); im.generate_lods(25.0, 60.0, []); return im.get_mesh()

func setup() -> bool:
	body = Demon.new()
	if not body.setup("res://data"): return false
	parts = body.parts(); add_child(skel); add_child(head); var bl := body.bones()
	if shared.is_empty():
		var skin := Skin.new()
		for i in bl.size(): skin.add_bind(i, body.bind(i))
		var src: Shader = load("res://shaders/muscle.gdshader"); var h := ShaderMaterial.new(); h.shader = src; var ms := Shader.new(); ms.code = src.code.replace("#define WOUNDS", "#define MERGED");
		var o := PackedInt32Array(); var n := PackedInt32Array()
		for i in parts.size(): (o if parts[i].x >= 0.03 else n).append(i)
		shared = {skin = skin, hurt = h, merged = ms, bone = load("res://shaders/bone.gdshader"), outer = _mesh(DemonFace.fit(body.merged_mesh(o), o, parts), 3), inner = _mesh(DemonFace.fit(body.merged_mesh(n), n, parts), 3), bones = _mesh(DemonFace.fit_bones(body.merged_bones()), 3), part = {}}
	for i in bl.size(): skel.add_bone(bl[i].n); if bl[i].n == "head": head_bone = i
	state = ImageTexture.create_from_image(Image.create_from_data(parts.size(), 2, false, Image.FORMAT_RGBAF, body.state_bytes(false))); var mm := ShaderMaterial.new(); mm.shader = shared.merged; mm.set_shader_parameter("state", state); var bm := ShaderMaterial.new(); bm.shader = shared.bone
	for q in [[outer, shared.outer, mm], [inner, shared.inner, mm], [bone, shared.bones, bm]]: q[0].mesh = q[1]; q[0].material_override = q[2]; _hang(q[0])
	inner.visible = false; inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _eyes(); fighter = Fighter.new(self); add_child(fighter); mind = Mind.new(self, Mind.NATURES.keys()[randi() % 3]); add_child(mind); refresh(1.0); ready_ok = true; return true

func _hang(o: MeshInstance3D) -> void: o.skin = shared.skin; skel.add_child(o); o.skeleton = o.get_path_to(skel); o.custom_aabb = AABB(Vector3(-12, -0.3, -12), Vector3(24, 2.8, 24))

func _open(i: int) -> MeshInstance3D:   # give a part its own mesh
	if not own.has(i):
		if not shared.part.has(i):
			var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, DemonFace.fit(body.part_mesh(i), [i], parts), [], {}, fl << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT); shared.part[i] = m
		var o := MeshInstance3D.new(); o.mesh = shared.part[i]; o.material_override = shared.hurt; _hang(o); o.visible = parts[i].L >= layer; own[i] = o; body.set_instance(i, o.get_instance())
	inner.visible = true; return own[i]

func chip(at: Vector3, size: float) -> void:
	chips.push_front(Vector4(at.x, at.y, at.z, size)); if chips.size() > 8: chips.pop_back()
	bone.material_override.set_shader_parameter("chips", chips + range(8 - chips.size()).map(func(_i): return Vector4.ZERO))

func centre(i: int) -> Vector3: return shared.outer.get_aabb().get_center() if i < 0 else AABB(body.part_box(i)).get_center()

func _eyes() -> void:
	eyes = DemonEyes.new(); head.add_child(eyes); set_eyes("frantic"); face = DemonFace.new(); head.add_child(face); face.setup(self); face.bitten.connect(func(): fighter.teeth()); voice.unit_size = 4.0; voice.volume_db = -6.0; voice.pitch_scale = randf_range(0.8, 1.15); head.add_child(voice); throat = voice.pitch_scale

func set_eyes(style: String) -> void: eyes.style = style; _lids()

func _lids() -> void:   # the frantic stare has its eyelid muscle stripped away, so the white shows all the way round
	for i in parts.size(): if parts[i].n.begins_with("Palpebral part"): body.set_hidden(i, parts[i].L < layer or eyes.style == "frantic")

## Move everything you see to where the physics is; k blends between the last two physics ticks.
func refresh(k: float) -> void:
	body.show_on(skel, k)
	head.transform = body.bone_pose(head_bone) * body.bind(head_bone); state.update(Image.create_from_data(parts.size(), 2, false, Image.FORMAT_RGBAF, body.state_bytes(glow))); body.push_state(1.0, glow); face.push()

var waited := 0.0   # milliseconds spent waiting for this demon's physics last frame
var due := 0

## Collect the finished physics and show it. Physics runs on its own thread between gather() and launch().
func gather(dt: float) -> void:
	var t := Time.get_ticks_usec(); body.sync(); waited = (Time.get_ticks_usec() - t) / 1000.0
	acc += dt; due = mini(int(acc / TICK), 5); acc = minf(acc - due * TICK, TICK); face.step(dt); refresh(clampf(acc / TICK, 0.0, 1.0))

func launch(pose: Callable) -> void: if due > 0: pose.call(self, body.status().time); body.advance(due)

func shoot(from: Vector3, dir: Vector3) -> Dictionary: return body.raycast(to_local(from), (global_basis.inverse() * dir).normalized())

## Share of its muscle, by volume, that is torn through.
func lost_flesh() -> float:
	var hp := body.health(); var all := 0.0; var gone := 0.0
	for i in parts.size(): if parts[i].k == "muscle": all += parts[i].vol; gone += parts[i].vol * (1.0 - hp[i])
	return gone / maxf(all, 1.0)

## Reflex, not a decision: a hit on the arm that is busy spoils what it was doing. The tree hears about it as a failed action.
func flinch(i: int) -> void:
	var c := centre(i); if absf(c.x) < 0.17 or body.is_limp() or fighter.doing == "": return
	if parts[i].side == ("right" if fighter.side == 0 else "left"): fighter.spoil()

func tear(hit: Dictionary, radius: float) -> float:
	var i: int = hit.part; _open(i); wounded[i] = true; flinch(i); return body.wound(i, hit.rest, hit.s, radius)

## How much a limb bone takes before it breaks. The trunk's bones only chip: there is always another rib. The skull is DemonFace's business.
const TOUGH := {femur = 1.0, tibia = 0.8, humerus = 0.75, ulna = 0.6, radius = 0.6}
var harm := {}; var broken := {}

## A bullet reached a bone. True if it breaks here: then its muscles pull on a loose end and the limb is nearly useless.
func hit_bone(h: Dictionary, dir: Vector3, much: float) -> bool:
	var n: String = body.bones()[h.bone].n; var kind := n.split("_")[0]
	if not TOUGH.has(kind) or broken.has(n): return false
	harm[n] = harm.get(n, 0.0) + much
	if harm[n] < TOUGH[kind]: return false
	broken[n] = true; var X := body.bone_pose(h.bone) * body.bind(h.bone); face.gap(h.rest, 0.017 if kind == "femur" else 0.014, X.basis.inverse() * dir); body.break_bone(h.bone, 0.12); face.hurt(1.0); say("crack"); return true

func cramp(i: int) -> void: flinch(i); body.seize(i, true); wounded[i] = true

func restore() -> void:
	dead = false; fallen = false; mind.forget(); fighter.hold("bare"); fighter.doing = ""; body.reset(); acc = 0.0; wounded.clear(); chips.clear(); chip(Vector3.ZERO, 0.0); chips.clear(); inner.visible = layer > 1
	for i in own: body.set_instance(i, RID()); own[i].queue_free()
	own.clear(); harm.clear(); broken.clear(); face.restore()

func peel(l: int) -> void:
	layer = l; inner.visible = l > 1 or own.size() > 0
	for i in parts.size(): var h: bool = parts[i].L < l; body.set_hidden(i, h); if own.has(i): own[i].visible = not h
	_lids()

func is_seized(i: int) -> bool: return body.seized()[i] > 0.0

func title(i: int) -> String:
	var p = parts[i]; var n: String = p.n; return (p.side.capitalize() + " " + n[0].to_lower() + n.substr(1)) if p.side != "mid" else n
