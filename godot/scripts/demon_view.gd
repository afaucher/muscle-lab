class_name DemonView
extends Node3D
## One demon: the physics body (Demon, in the native add-on) plus everything you see of it.

var body: Demon
var skel := Skeleton3D.new()
var hands: HandGrip      # shuts its hands on what it holds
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
## Recorded voices, if there are any in voices/: moan, rasp and hiss, each at a few speeds. Recorded by a friend.
static var recorded := {}
static func _record() -> void:
	if recorded.size(): return
	recorded = {moan = [], rasp = [], hiss = []}; var had := {}
	for f in DirAccess.get_files_at("res://voices"):      # in a packaged game only the .import beside each recording is listed
		var n := f.trim_suffix(".import"); var k := n.left(4)
		if n.ends_with(".wav") and recorded.has(k) and not had.has(n): had[n] = true; recorded[k].append(load("res://voices/" + n))
var _last_voice: AudioStream
## Make a noise: scream, growl, pain, bite, crack. A dead one keeps quiet. Which recording, its pitch, speed and loudness change every time; each demon has its own throat.
func say(what: String) -> void:
	if dead and what != "crack": return
	if what == "pain" and voice.playing: return
	_record(); var near := fighter.distance(mind.target) if fighter and mind else 5.0; var from: Array = []
	if what == "growl": from = recorded.moan if near > 3.0 or randf() < 0.3 else recorded.rasp + recorded.hiss
	elif what == "pain" and randf() < 0.45: from = recorded.rasp
	var pick: AudioStream = null
	if from.size():
		pick = from.pick_random()
		if pick == _last_voice: pick = from.pick_random()
	else:
		var f := "res://sound/%s%s.wav" % [what, str(randi() % VOICES[what]) if VOICES[what] > 1 else ""]; if not sounds.has(f): sounds[f] = load(f)
		pick = sounds[f]
	_last_voice = pick; voice.stream = pick; voice.pitch_scale = throat * randf_range(0.88, 1.13); voice.volume_db = -6.0 + randf_range(-2.0, 1.5) + (2.0 if what == "scream" else 0.0); voice.play(); if from.size(): face.snarl(1.0)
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
var posed_at := 0.0   # when it was last told how to hold itself, on its body's clock
var beat := 0.0   # so a row of them doesn't move in step
var ready_ok := false
static var home := _home()      # the usual body: a folder with demon.mjb and the rest
var kind := home      # and this one's, to be changed before setup()
const FOUR := "res://bodies/four_arms"
func four_arms() -> bool: return kind == FOUR
static func _home() -> String:      # body=four_arms on the command line, for trying one out in the range
	for a in OS.get_cmdline_user_args():
		if a.begins_with("body=") and FileAccess.file_exists("res://bodies/%s/demon.mjb" % a.substr(5)): return "res://bodies/" + a.substr(5)
	return "res://data"
const TICK := 0.01

static var kinds := {}   # for each kind of body its meshes, and the shaders, built once however many demons there are
var shared := {}         # its own kind's
const LOOKS := ["hurt", "merged", "bone", "merged_cut", "hurt_cut", "bone_cut"]      # the shaders, the same for all kinds

static func _mesh(a: Array, customs: int) -> ArrayMesh:   # with simpler versions for when it is small on screen
	var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT; var fmt := 0
	for i in customs: fmt |= fl << [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT][i]
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", fmt); im.generate_lods(25.0, 60.0, []); return im.get_mesh()

## The trained movements, as real files: the physics cannot read inside a packaged game, so there they are written out once to the player's own folder.
static func _unpack(dir: String) -> void:
	if kinds.has(dir) or not OS.has_feature("template"): return
	var to := "user://movements/" + ("" if dir == "res://data" else dir.get_file() + "/")
	for sub: String in ["", "gaits/"]:
		DirAccess.make_dir_recursive_absolute(to + sub)
		for n in DirAccess.get_files_at(dir + "/" + sub):
			if not n.ends_with(".txt") and n != "getup.bin": continue
			var b := FileAccess.get_file_as_bytes(dir + "/" + sub + n); var at := to + sub + n
			if FileAccess.file_exists(at) and FileAccess.get_file_as_bytes(at) == b: continue
			var f := FileAccess.open(at, FileAccess.WRITE)
			if f: f.store_buffer(b); f.close()
			else: push_error("could not write %s" % at)

func setup() -> bool:
	_unpack(kind); body = Demon.new()
	if not body.setup(kind): return false
	parts = body.parts(); add_child(skel); add_child(head); var bl := body.bones()
	if kinds.has(kind): shared = kinds[kind]
	else:
		var skin := Skin.new()
		for i in bl.size(): skin.add_bind(i, body.bind(i))
		var src: Shader = load("res://shaders/muscle.gdshader"); var h := ShaderMaterial.new(); h.shader = src; var ms := Shader.new(); ms.code = src.code.replace("#define WOUNDS", "#define MERGED").replace("cull_disabled", "cull_back");
		var o := PackedInt32Array(); var n := PackedInt32Array()
		for i in parts.size(): (o if parts[i].x >= 0.03 else n).append(i)
		shared = {low = {}, names = {}, skin = skin, hurt = h, merged = ms, bone = load("res://shaders/bone.gdshader"), outer = _mesh(DemonFace.fit(body.merged_mesh(o), o, parts), 3), inner = _mesh(DemonFace.fit(body.merged_mesh(n), n, parts), 3), bones = _mesh(DemonFace.fit_bones(body.merged_bones(), bl.filter(func(b): return b.n == "head")[0].v[0]), 3), part = {}}
		for other in kinds.values(): for k in LOOKS: if other.has(k): shared[k] = other[k]
		kinds[kind] = shared
	hurt_mat = shared.hurt
	for i in bl.size(): skel.add_bone(bl[i].n); if bl[i].n == "head": head_bone = i
	state = ImageTexture.create_from_image(Image.create_from_data(parts.size(), 2, false, Image.FORMAT_RGBAF, body.state_bytes(false))); var mm := ShaderMaterial.new(); mm.shader = shared.merged; mm.set_shader_parameter("state", state); var bm := ShaderMaterial.new(); bm.shader = shared.bone
	for q in [[outer, shared.outer, mm], [inner, shared.inner, mm], [bone, shared.bones, bm]]: q[0].mesh = q[1]; q[0].material_override = q[2]; _hang(q[0])
	inner.visible = false; inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _eyes(); fighter = Fighter.new(self); add_child(fighter); mind = Mind.new(self, Mind.NATURES.keys().filter(func(n): return Mind.NATURES[n].comes > 0).pick_random()); add_child(mind); hands = HandGrip.new(self); refresh(1.0); ready_ok = true; return true

func _hang(o: MeshInstance3D) -> void: o.skin = shared.skin; skel.add_child(o); o.skeleton = o.get_path_to(skel); o.custom_aabb = AABB(Vector3(-12, -0.3, -12), Vector3(24, 2.8, 24))

func _open(i: int) -> MeshInstance3D:   # give a part its own mesh
	if not own.has(i):
		if not shared.part.has(i):
			var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, DemonFace.fit(body.part_mesh(i), [i], parts), [], {}, fl << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT); shared.part[i] = m
		var o := MeshInstance3D.new(); o.mesh = shared.part[i]; o.material_override = hurt_mat; _hang(o); o.visible = parts[i].L >= layer; own[i] = o; body.set_instance(i, o.get_instance())
	inner.visible = true; return own[i]

func chip_at(h: Dictionary, size: float) -> void:
	if h.has("neck") and twin: twin.necks[h.neck].chip(h.rest, size)
	else: chip(h.rest, size)
func chip(at: Vector3, size: float) -> void:
	chips.push_front(Vector4(at.x, at.y, at.z, size)); if chips.size() > 8: chips.pop_back()
	bone.material_override.set_shader_parameter("chips", chips + range(8 - chips.size()).map(func(_i): return Vector4.ZERO))

func centre(i: int) -> Vector3: return shared.outer.get_aabb().get_center() if i < 0 else AABB(body.part_box(i)).get_center()

func _eyes() -> void:
	eyes = DemonEyes.new(); head.add_child(eyes); set_eyes("frantic"); face = DemonFace.new(); head.add_child(face); face.setup(self); face.bitten.connect(func(): fighter.teeth()); voice.bus = "SFX"; voice.unit_size = 4.0; voice.volume_db = -6.0; voice.pitch_scale = randf_range(0.8, 1.15); head.add_child(voice); throat = voice.pitch_scale

func set_eyes(style: String) -> void: eyes.style = style; _lids()

func _lids() -> void:   # the frantic stare has its eyelid muscle stripped away, so the white shows all the way round
	for i in parts.size(): if parts[i].n.begins_with("Palpebral part"): body.set_hidden(i, parts[i].L < layer or eyes.style == "frantic")

## Move everything you see to where the physics is; k blends between the last two physics ticks.
func refresh(k: float) -> void:
	body.show_on(skel, k); hands.close(skel)
	head.transform = body.bone_pose(head_bone) * body.bind(head_bone); state.update(Image.create_from_data(parts.size(), 2, false, Image.FORMAT_RGBAF, body.state_bytes(glow))); body.push_state(1.0, glow); face.push()

var born := 0.0; var clings := false      # flesh it came without; holds on to its gun when it goes down
var waited := 0.0   # milliseconds spent waiting for this demon's physics last frame
var due := 0

## Collect the finished physics and show it. Physics runs on its own thread between gather() and launch().
func gather(dt: float) -> void:
	var t := Time.get_ticks_usec(); body.sync(); waited = (Time.get_ticks_usec() - t) / 1000.0
	acc += dt; due = mini(int(acc / TICK), 5); acc = minf(acc - due * TICK, TICK); face.step(dt); refresh(clampf(acc / TICK, 0.0, 1.0)); if twin: twin.show_now(dt)
	if guts: guts.step(dt)

func launch(pose: Callable) -> void: if due > 0: pose.call(self, body.status().time); body.advance(due)

func shoot(from: Vector3, dir: Vector3) -> Dictionary:
	var o := to_local(from); var d := (global_basis.inverse() * dir).normalized(); var h: Dictionary = twin.ray(o, d) if twin else body.raycast(o, d); if h.has("distance"): h.distance *= scale.x      # they are not all the same height
	return h

## Everything on a bullet's line, nearest first, in my own space: Demon.through(). A second neck gives only the first thing it meets.
func pierce(o: Vector3, d: Vector3) -> Array:
	if twin == null: return body.through(o, d, PackedByteArray(), PackedByteArray())
	var a := body.through(o, d, TwoHeads.made.skip.all, TwoHeads.made.skip.b_all)
	for n in twin.necks: var h: Dictionary = n.ray(o, d); if not h.is_empty(): h.thick = 0.03; h.exit = h.point + d * 0.12; a.append(h)
	a.sort_custom(func(x, y): return x.distance < y.distance); return a

## What a face needs to know about the body it is on. TwoHeads.Neck answers the same questions for its own head.
func ray(o: Vector3, d: Vector3) -> Dictionary: return body.raycast(o, d)
func near(at: Vector3, r: float) -> Array: return twin.near(at, r) if twin else body.blast(at, r)
func face_at(h: Dictionary) -> DemonFace: return twin.necks[h.neck].face if h.has("neck") and twin else face
func eyes_at(h: Dictionary) -> DemonEyes: return twin.necks[h.neck].eyes if h.has("neck") and twin else eyes

## Still running, or getting its feet under it after a run: nothing else until it stands, if it has learned to stop at all.
func pulling_up() -> bool:
	var w := body.walking(); var t: float = body.status().time
	if (w.running or w.gathering) and mind.stops() or w.phase != "stand" and t >= _pulled and t - _pulled < 0.2: _pulled = t      # a last corrective step still belongs to it
	return t >= _pulled and t - _pulled < CALM      # and a moment to find its balance before it does anything else
var _pulled := -9.0; const CALM := 0.6

## A second head. Gone again at the next restore().
var twin: TwoHeads = null
func grow_head() -> void:
	if twin: return
	plan = BodyPlan.two; twin = TwoHeads.new(); add_child(twin); twin.setup(self); for n in twin.necks: n.eyes.style = eyes.style
## One of its heads has been shot out from beside it.
func enrage() -> void:
	mind.nature_name = "furious"; eyes.fear = 1.0; say("scream"); body.stun(_bone("torso"), 0.8, 0.5); mind.shaken = body.status().time + 0.9
	if fighter.weapon == "gun": fighter.let_go(); fighter.lost_kind = ""      # it wants its hands on you

## Share of its muscle, by volume, that is torn through.
func _below(i: int) -> bool:
	var low: Dictionary = shared.low; if not low.has(i): var c := centre(i); low[i] = c.y < WAIST and absf(c.x) < 0.2      # which parts lie below the waist
	return low[i]
func lost_flesh() -> float:
	var hp := body.health(); var all := 0.0; var gone := 0.0
	var half := halved()
	for i in parts.size():
		if parts[i].k != "muscle" or half and _below(i): continue
		all += parts[i].vol; gone += parts[i].vol * (1.0 - hp[i])
	return gone / maxf(all, 1.0)

## Reflex, not a decision: a hit on the arm that is busy spoils what it was doing. The tree hears about it as a failed action.
func flinch(i: int) -> void:
	var c := centre(i); if absf(c.x) < 0.17 or body.is_limp() or fighter.doing == "": return
	if parts[i].side == ("right" if fighter.side % 2 == 0 else "left"): fighter.spoil()

func tear(hit: Dictionary, radius: float) -> float:
	if hit.has("neck") and twin: return twin.necks[hit.neck].tear(hit, radius)
	var i: int = hit.part; _open(i); wounded[i] = true; flinch(i); return body.wound(i, hit.rest, hit.s, radius)

## The limbs as a bullet meets them: from joint to joint, how thick, how much the bone takes before it breaks, and how much ripping before the limb parts.
## Counted by where the bullet passes, so a second shot through the same hole still counts. The skull is DemonFace's business.
const LIMBS := [["humerus", "ulna", 0.052, 0.75, 0.8], ["ulna", "thirdmc", 0.043, 0.55, 0.6], ["femur", "tibia", 0.080, 1.0, 1.25], ["tibia", "talus", 0.054, 0.75, 0.8]]
var harm := {}; var ripped := {}; var broken := {}

## Which limb a bullet on this line goes through first: {bone, name, i, distance, at (on the bone, in my space), off (how far from its middle, 1 = the edge)} or {}
func limb_on(from: Vector3, dir: Vector3, far: float) -> Dictionary:
	var o := to_local(from); var d := (global_basis.inverse() * dir).normalized(); var best := {}
	for wz: Array in [["", "_r"], ["", "_l"], ["low_", "_r"], ["low_", "_l"]] if four_arms() else [["", "_r"], ["", "_l"]]:
		var w: String = wz[0]; var z: String = wz[1]
		for i in (LIMBS.size() if w == "" else 2):
			var l: Array = LIMBS[i]; var b := _bone(w + l[0] + z); var a := body.bone_pose(b).origin; var e := body.bone_pose(_bone(w + l[1] + z)).origin; var p := Geometry3D.get_closest_points_between_segments(o, o + d * far, a, e); var off := p[0].distance_to(p[1]) / float(l[2])
			if off < 1.0: _nearer(best, {bone = b, name = w + l[0] + z, i = i, distance = o.distance_to(p[0]), at = p[1], off = off})
	var h := body.bone_pose(head_bone).origin; var c := h - body.bone_pose(_bone("torso")).basis.y.normalized() * 0.11; var q := Geometry3D.get_closest_points_between_segments(o, o + d * far, c, h); var off2 := q[0].distance_to(q[1]) / 0.06
	if twin:
		for n in twin.necks:
			if not n.alive: continue
			var l := n.bone_line(); var p := Geometry3D.get_closest_points_between_segments(o, o + d * far, l[0], l[1]); var o3 := p[0].distance_to(p[1]) / 0.052; var g := o.distance_to(p[0])
			if o3 < 1.0 and (best.is_empty() or g < best.distance): best = {bone = _bone("neck"), name = "neck%d" % n.k, i = -1, distance = g, at = p[1], off = o3, neck = n.k, rest = Vector3(0, 1.48, -0.02)}
	elif off2 < 1.0: _nearer(best, {bone = _bone("neck"), name = "neck", i = -1, distance = o.distance_to(q[0]), at = q[1], off = off2})
	return best
func _nearer(best: Dictionary, h: Dictionary) -> void:
	var rest: Vector3 = body.bind(h.bone).affine_inverse() * (body.bone_pose(h.bone).affine_inverse() * h.at)
	if cuts.any(func(c): return c.limb == body.level(h.bone, rest).limb and (rest - c.at).dot(c.dir) > -0.01): return       # that part is gone
	if best.is_empty() or h.distance < best.distance: h.rest = rest; best.merge(h, true)

## What it can still do: the muscles' answer, less what broken bones and missing limbs take away.
func can() -> Dictionary:
	var c := body.abilities()
	for n in broken:
		var z: String = ("_low" if n.begins_with("low_") else "") + n.right(2); n = n.trim_prefix("low_")
		if n.begins_with("ulna"): c["grip" + z] = 0.0; c["swing" + z] *= 0.15; c["reach" + z] *= 0.4
		elif n.begins_with("humerus"): c["swing" + z] *= 0.1; c["reach" + z] *= 0.2; c["grip" + z] *= 0.4
		elif n.begins_with("femur") or n.begins_with("tibia"): c["leg" + z] *= 0.1; c["step" + z] *= 0.2
	for q in cuts:
		var z := "_r" if q.limb % 2 == 1 else "_l"
		if q.limb == 6: for y in ["_r", "_l"]: c["leg" + y] = 0.0; c["step" + y] = 0.0
		elif q.limb < 3 or q.limb > 6:
			if q.limb > 6: z = "_low" + z
			c["grip" + z] = 0.0; c["swing" + z] = 0.0; c["reach" + z] = 0.0
		elif q.limb < 5: c["leg" + z] = 0.0; c["step" + z] = 0.0
	return c

## A blast or a load of shot in the belly: enough of it and it comes in two.
func waist_shot(h: Dictionary, rip: float) -> void:
	if h.has("rest") and absf(h.rest.y - WAIST) < 0.12 and absf(h.rest.x) < 0.17: ripped["waist"] = ripped.get("waist", 0.0) + rip

## The bullet does its work on the limb. True if the bone breaks here: then its muscles pull on a loose end and the limb is nearly useless.
func limb_shot(h: Dictionary, dir: Vector3, bone_: float, rip: float) -> bool:
	var n: String = h.name; harm[n] = harm.get(n, 0.0) + bone_ * (1.0 if h.off < 0.55 else 0.55); ripped[n] = ripped.get(n, 0.0) + rip * (1.0 if h.off < 0.75 else 0.7)
	if broken.has(n) or harm[n] < (0.6 if h.i < 0 else LIMBS[h.i][3]): return false
	if h.has("neck"): harm[n] = -99.0; say("crack"); twin.lose(h.neck); return true
	var X := body.bone_pose(h.bone) * body.bind(h.bone); broken[n] = {bone = h.bone, at = h.rest, i = h.i}; face.hurt(1.0); say("crack")
	if h.i < 0: face.brain_gone.emit()
	else: face.gap(h.rest, 0.017 if n.begins_with("femur") else 0.014, X.basis.inverse() * dir); body.break_bone(h.bone, 0.12); for x in ({tibia = ["patella", "talus", "calcn"], ulna = ["radius", "thirdmc"]}.get(n.left(-2).trim_prefix("low_"), []) as Array): body.break_bone(_bone(("low_" if n.begins_with("low_") else "") + x + n.right(2)), 0.12)
	return true

## A limb comes off where its bone is broken and most of the flesh passing that spot is torn. Returns the loose piece, or null.
const TORN_OFF := 0.7
var cuts := []   # {limb, at, dir}
func come_apart(dir: Vector3, force: float) -> RigidBody3D:
	if ripped.get("waist", 0.0) >= 2.2 and not halved() and cuts.size() < 4 and plan.legs.size() > 0:
		var at := (body.bone_pose(_bone("lumbar4")) * body.bind(_bone("lumbar4"))) * Vector3(0, WAIST, 0); var hips := body.bone_middle(_bone("pelvis")); halve(); return _loose(6, to_global(at), to_global(hips), dir, force)
	for n in broken:
		var b: Dictionary = broken[n]; if b.has("off") or cuts.size() >= 4: continue
		var l := body.level(b.bone, b.at); if l.limb == 0 or l.torn < TORN_OFF and ripped.get(n, 0.0) < (0.75 if b.i < 0 else LIMBS[b.i][4]): continue
		if cuts.any(func(c): return c.limb == l.limb and (b.at - c.at).dot(c.dir) > 0.0): b.off = true; continue     # that bit is gone already
		b.off = true; return _off(b.bone, b.at, l, dir, force)
	return null

## The shaders for bodies with something missing. Made once, before the first shot: making them takes a while.
static func ready_cuts() -> void:
	if kinds.is_empty() or kinds.values()[0].has("merged_cut"): return
	var one: Dictionary = kinds.values()[0]
	for q in [["merged_cut", one.merged.code, "#define MERGED"], ["hurt_cut", one.hurt.shader.code, "#define WOUNDS"]]: var sh := Shader.new(); sh.code = q[1].replace("cull_back", "cull_disabled").replace(q[2], q[2] + "\n#define SEVER"); for s in kinds.values(): s[q[0]] = sh
	var bs := Shader.new(); bs.code = one.bone.code.replace("shader_type spatial;", "shader_type spatial;\n#define CRACK\n#define SEVER\nrender_mode cull_disabled;"); for s in kinds.values(): s.bone_cut = bs

## Cut in two at the waist. Everything below is gone; what is left has a stump of spine and its guts hanging out.
const WAIST := 1.075
var plan := BodyPlan.human
var heads_gone := 0
func heads_left() -> int: return plan.heads - heads_gone
var guts: Guts = null
func halved() -> bool: return cuts.any(func(c): return c.limb == 6)
func halve() -> void:
	if halved(): return
	cuts.append({limb = 6, at = Vector3(0, WAIST, 0), dir = Vector3.DOWN}); body.halve(WAIST); plan = BodyPlan.half_two if twin else BodyPlan.half; if not body.is_limp(): body.limp(true)
	_show_cuts(); guts = Guts.new(); add_child(guts); guts.setup(self, WAIST)

const FOLLOW := ["wound", "wound_2", "wound_3", "wound_age", "tear", "seized", "jaw", "head_x", "head_y", "head_z"]
func _off(which: int, at: Vector3, l: Dictionary, dir: Vector3, force: float) -> RigidBody3D:
	if hand_of(l.limb) >= 0: fighter.lose_hand(hand_of(l.limb))
	cuts.append({limb = l.limb, at = at, dir = l.dir}); body.sever(which, at, l.dir)
	_show_cuts()
	# the piece: the same meshes, frozen in the pose they were in, showing only what is past the cut
	var X := body.bone_pose(which) * body.bind(which); var tip: Vector3 = X * (at + l.dir * 0.2)
	if hand_of(l.limb) >= 0: tip = body.hand_pose(hand_of(l.limb)).origin
	elif l.limb < 5: tip = body.bone_middle(_bone("talus_r" if l.limb == 3 else "talus_l"))
	else: tip = body.bone_middle(head_bone)
	return _loose(l.limb, to_global(X * at), to_global(tip), dir, force)

## The hand at the end of a limb, as the arms count them (0 right, 1 left, 2 and 3 the lower pair), or -1: limbs 1 and 2 are the arms, 7 and 8 a lower pair.
static func hand_of(limb: int) -> int: return limb - 1 if limb in [1, 2] else limb - 5 if limb in [7, 8] else -1
## What has come off, as a thing of its own that falls and lies about.
func _loose(limb: int, a: Vector3, c: Vector3, dir: Vector3, force: float) -> RigidBody3D:
	var piece := RigidBody3D.new(); piece.mass = [0.0, 2.5, 2.5, 6.0, 6.0, 4.5, 28.0, 2.5, 2.5][limb]; get_parent().add_child(piece); piece.global_position = (a + c) * 0.5
	var shape := CollisionShape3D.new(); var long := a.distance_to(c)
	if limb == 5: var ball := SphereShape3D.new(); ball.radius = 0.1; shape.shape = ball; piece.add_child(shape); shape.global_position = c
	elif limb == 6:
		var ball := SphereShape3D.new(); ball.radius = 0.125; shape.shape = ball; piece.add_child(shape); shape.global_position = c
		for z in ["_r", "_l"]:
			for q in [["femur", "tibia", 0.07], ["tibia", "talus", 0.05], ["talus", "toes", 0.04]]:
				var p0 := to_global(body.bone_pose(_bone(q[0] + z)).origin); var p1 := to_global(body.bone_pose(_bone(q[1] + z)).origin); var k := CapsuleShape3D.new(); k.radius = q[2]; k.height = maxf(p0.distance_to(p1) + q[2], q[2] * 2.1); var s := CollisionShape3D.new(); s.shape = k; piece.add_child(s); s.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (p1 - p0).normalized())), (p0 + p1) * 0.5)
	else:
		var cap := CapsuleShape3D.new(); cap.radius = 0.04 if hand_of(limb) >= 0 else 0.055; cap.height = maxf(long, cap.radius * 2.1); shape.shape = cap; piece.add_child(shape); shape.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (c - a).normalized())), (a + c) * 0.5)
		if limb in [3, 4]: var foot := CollisionShape3D.new(); var ball := SphereShape3D.new(); ball.radius = 0.045; foot.shape = ball; piece.add_child(foot); foot.global_position = to_global(body.bone_middle(_bone("toes_r" if limb == 3 else "toes_l")))
	var sk := Skeleton3D.new(); piece.add_child(sk); sk.global_transform = skel.global_transform
	for i in body.bones().size(): sk.add_bone(body.bones()[i].n); sk.set_bone_global_pose(i, body.bone_pose(i))
	var still := ImageTexture.create_from_image(Image.create_from_data(parts.size(), 2, false, Image.FORMAT_RGBAF, body.state_bytes(false))); var keep := cuts.size() - 1; var mats := []
	for src in [outer, inner, bone]:
		if src == inner and not inner.visible: continue
		var m: ShaderMaterial = src.material_override.duplicate(); if src != bone: m.set_shader_parameter("state", still)
		mats.append(m); _copy(src, m, sk)
	var hm: ShaderMaterial = hurt_mat.duplicate(); mats.append(hm)
	for i in own: _copy(own[i], hm, sk)
	_tell_cuts(mats, keep)
	if limb == 5: head.reparent(piece); face.dead()
	piece.linear_velocity = dir * clampf(force * 0.12, 0.6, 3.5) + Vector3(0, 1.4, 0); piece.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5)); pieces.append(piece); return piece

func _show_cuts() -> void:
	ready_cuts(); if hurt_mat == shared.hurt: hurt_mat = ShaderMaterial.new(); hurt_mat.shader = shared.hurt_cut; for i in own: own[i].material_override = hurt_mat
	outer.material_override.shader = shared.merged_cut; bone.material_override.shader = shared.bone_cut; _tell_cuts([outer.material_override, hurt_mat, bone.material_override], -1)
var pieces := []; var hurt_mat: ShaderMaterial
func _bone(n: String) -> int:
	var names: Dictionary = shared.names; if names.is_empty(): var bl := body.bones(); for i in bl.size(): names[bl[i].n] = i
	return names.get(n, 0)
func _copy(src: MeshInstance3D, m: Material, sk: Skeleton3D) -> void:
	var o := MeshInstance3D.new(); o.mesh = src.mesh; o.skin = shared.skin; o.material_override = m; sk.add_child(o); o.skeleton = o.get_path_to(sk); o.custom_aabb = src.custom_aabb; o.layers = src.layers
	for k in FOLLOW: var v = src.get_instance_shader_parameter(k); if v != null: o.set_instance_shader_parameter(k, v)
func _tell_cuts(mats: Array, keep: int) -> void:
	var at := []; var to := []
	for i in 4: at.append(Vector4(cuts[i].at.x, cuts[i].at.y, cuts[i].at.z, cuts[i].limb) if i < cuts.size() else Vector4.ZERO); to.append(Vector4(cuts[i].dir.x, cuts[i].dir.y, cuts[i].dir.z, 0) if i < cuts.size() else Vector4.ZERO)
	for m in mats: m.set_shader_parameter("sever_stub", 0.06 if m.shader == shared.bone_cut else 0.0); m.set_shader_parameter("sever_at", at); m.set_shader_parameter("sever_dir", to); m.set_shader_parameter("sever_keep", keep)
func _rejoin() -> void:
	if twin: twin.leave()
	if head.get_parent() != self: head.reparent(self)
	for q in pieces: if is_instance_valid(q): q.queue_free()
	pieces.clear(); if guts: guts.queue_free(); guts = null
	if cuts.is_empty(): return
	cuts.clear(); hurt_mat = shared.hurt; outer.material_override.shader = shared.merged; bone.material_override.shader = shared.bone

func cramp(i: int) -> void: flinch(i); body.seize(i, true); wounded[i] = true

## Gone from sight: get everything ready for its next entrance now, on its own thread.
func rest() -> void: fighter.hold("bare"); body.reset_soon()

func restore() -> void:
	dead = false; fallen = false; plan = BodyPlan.human; heads_gone = 0; settled = 0.0; mind.forget(); fighter.hold("bare"); fighter.forget(); body.reset(); acc = 0.0; wounded.clear(); chips.clear(); chip(Vector3.ZERO, 0.0); chips.clear(); inner.visible = layer > 1
	for i in own: body.set_instance(i, RID()); own[i].queue_free()
	own.clear(); harm.clear(); ripped.clear(); broken.clear(); _rejoin(); face.restore()

func peel(l: int) -> void:
	layer = l; inner.visible = l > 1 or own.size() > 0
	for i in parts.size(): var h: bool = parts[i].L < l; body.set_hidden(i, h); if own.has(i): own[i].visible = not h
	_lids()

func is_seized(i: int) -> bool: return body.seized()[i] > 0.0

func title(i: int) -> String:
	var p = parts[i]; var n: String = p.n; return (p.side.capitalize() + " " + n[0].to_lower() + n.substr(1)) if p.side != "mid" else n

func drop_pieces() -> void:
	if head.get_parent() != self: head.reparent(self)
	for q in pieces: if is_instance_valid(q): q.queue_free()
	pieces.clear()
