class_name DemonFace
extends Node3D
## Mouth and brain of one demon. Lives under DemonView.head, in rest space. DemonView calls push() and step(); the game calls the rest.
##   scream(sec)   snarl(0..1)   bite()   gasp()   hurt(0..1)   dead()   restore()
##   shot(hit, dir, radius)   everything a bullet does to a head, from the dictionary Demon.raycast() gives; false if it wasn't the braincase
##   crack(at, radius)        a hole in the skull       brain_hit(at, radius)   returns the share of the brain that is gone

signal bitten                 # the teeth come together
signal brain_gone             # it can't live through this
const OPEN := 0.61            # as far as the jaw goes, radians (35 degrees)
const ENOUGH := 0.11          # share of the brain it can't do without
const STEM := 8               # or this many sample points of the brainstem
const PIT := 0.42             # how wide the pit looks beside how far the damage reaches: narrower than the hole in the bone, so you see brain round it
const TONGUE_PARTS := ["Hyoglossus", "Genioglossus"]   # the new tongue takes their place

var view      # a DemonView, or one neck of TwoHeads
var jaw := Vector4.ZERO       # angle, forward, sideways, snarl: what the shaders get
var tongue := Vector4.ZERO
var alive := true
var lost := 0                 # one bit per missing tooth
var gone_share := 0.0
var holes: Array[Vector4] = []
var _in: Array[Vector3] = []
var _seed := 0.0; var _clock := 0.0; var _rng := RandomNumberGenerator.new()
var _snarl := 0.0; var _scream := 0.0; var _scream_len := 1.0; var _bite := -1.0; var _gasp := -1.0; var _pain := 0.0; var _pain_side := 1.0
var _strain := 0.0; var _strain_for := 0.0; var _twitch := 0.0; var _twitch_side := 0.0; var _next := 0.5; var _slack := 0.0; var _speed := 0.0
var _habit := {}              # what is this one's own: how it holds its mouth
var _mouth := MeshInstance3D.new(); var _brain: MeshInstance3D; var _broken: ShaderMaterial
var _craters: Array[Vector4] = []; var _paths: Array[Vector3] = []; var _gone := PackedByteArray(); var _stem := 0; var _over := false; var _scalp := {}; var _bits := []; var _told := false
static var _shared := {}; static var _splinter: StandardMaterial3D; const BLOOD := [Color(0.325, 0.13, 0.11), Color(0.18, 0.0065, 0.0065)]

# ---- data
static func _load() -> void:
	if not _shared.is_empty(): return
	var J: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/face.json")); var b := FileAccess.get_file_as_bytes("res://data/face.bin")
	var fl := func(k: String) -> PackedFloat32Array: return b.slice(J[k][0], J[k][0] + J[k][1] * 4).to_float32_array()
	var ix := func(k: String) -> PackedInt32Array:   # turned round: Godot draws clockwise triangles
		var o := PackedInt32Array(); var n: int = J[k][1]; o.resize(n); var at: int = J[k][0]
		for i in range(0, n, 3): o[i] = b.decode_u16(at + 2 * i); o[i + 1] = b.decode_u16(at + 2 * i + 4); o[i + 2] = b.decode_u16(at + 2 * i + 2)
		return o
	var w := {}; for r in J.weight_parts: w[int(r[0])] = int(r[1])
	var teeth := []; for t in J.teeth: teeth.append(Vector3(t[1], t[2], t[3]))
	var P := PackedVector3Array(); var K := PackedByteArray(); var p: PackedFloat32Array = fl.call("brain_points")
	for i in range(0, p.size(), 4): P.append(Vector3(p[i], p[i + 1], p[i + 2])); K.append(int(p[i + 3]))
	var mm := ShaderMaterial.new(); mm.shader = load("res://shaders/mouth.gdshader")
	_shared = {weights = b.slice(J.weights[0], J.weights[0] + J.weights[1]), at = w, jaw = J.jaw, teeth = teeth, mouth = _build(fl.call("mouth_v"), ix.call("mouth_f"), 12), brain = _build(fl.call("brain_v"), ix.call("brain_f"), 8), points = P, kind = K, wet = mm}

static func _build(v: PackedFloat32Array, f: PackedInt32Array, step: int) -> ArrayMesh:
	var n := v.size() / step; var P := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var U := PackedVector2Array(); P.resize(n); N.resize(n); C.resize(n); U.resize(n)
	for i in n:
		var k := i * step; P[i] = Vector3(v[k], v[k + 1], v[k + 2]); N[i] = Vector3(v[k + 3], v[k + 4], v[k + 5])
		C[i] = Color(v[k + 6], v[k + 7], v[k + 8], v[k + 9]) if step == 12 else Color(v[k + 6], v[k + 7], 0)
		if step == 12: U[i] = Vector2(v[k + 10], v[k + 11])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_INDEX] = f
	if step == 12: a[Mesh.ARRAY_TEX_UV] = U
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(25.0, 60.0, []); return im.get_mesh()

## Tell the muscle meshes which of their points follow the jaw. ids: the parts in the mesh, in order.
static func fit(a: Array, ids: PackedInt32Array, parts: Array) -> Array:
	_load(); var C: PackedColorArray = a[Mesh.ARRAY_COLOR]; var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var W: PackedByteArray = _shared.weights; var off := 0
	for i in ids:
		var p: Dictionary = parts[i]; var n: int = p.v[1]; var at: int = _shared.at.get(int(p.v[0]), -1)
		if at >= 0: for k in n: var c := C[off + k]; c.b = W[2 * (at + k)] / 255.0; c.a = 1.0 - W[2 * (at + k) + 1] / 255.0; C[off + k] = c
		if TONGUE_PARTS.any(func(t): return p.n.begins_with(t)): for k in n: P[off + k] = P[off]
		off += n
	a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_VERTEX] = P; return a

## The same for the bones: only the jawbone moves, as a whole.
static func fit_bones(a: Array, head := -1) -> Array:      # head: where the points of the skull begin, on a body of another make
	_load(); var c: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]; var j: int = _shared.jaw[0] if head < 0 else head      # the jawbone comes first
	for k in range(j, j + int(_shared.jaw[1])): c[4 * k + 3] = 1.0
	a[Mesh.ARRAY_CUSTOM0] = c; return a

# ---- life
func setup(v, own_seed := -1) -> void:
	view = v; _load(); _splinters(); _rng.seed = own_seed if own_seed >= 0 else randi(); _seed = _rng.randf(); _clock = _rng.randf() * 60.0
	_habit = {rest = _rng.randf_range(0.03, 0.11), breath = _rng.randf_range(1.5, 2.3), deep = _rng.randf_range(0.012, 0.03), lean = _rng.randf_range(-0.0016, 0.0016), sneer = _rng.randf_range(0.0, 0.35), wild = _rng.randf_range(0.6, 1.5), shiver = _rng.randf_range(7.0, 11.0)}
	for i in _rng.randi() % 4: lost |= 1 << (_rng.randi() % _shared.teeth.size())
	_mouth.mesh = _shared.mouth; _mouth.material_override = _shared.wet; _mouth.custom_aabb = AABB(Vector3(-0.08, 1.40, -0.04), Vector3(0.16, 0.2, 0.18)); add_child(_mouth)
	_mouth.set_instance_shader_parameter("seed", _seed); _mouth.set_instance_shader_parameter("lost", lost); step(0.0)

func scream(seconds := 1.4) -> void: if alive: _scream = seconds; _scream_len = maxf(seconds, 0.05); _bite = -1.0
func snarl(amount: float) -> void: _snarl = clampf(amount, 0.0, 1.0)
func bite() -> void: if alive: _bite = 0.0; _told = false; _scream = 0.0
func gasp() -> void: if alive and _gasp < 0.0: _gasp = 0.0
func strain(amount: float, seconds := 0.3) -> void: if alive and amount >= _strain: _strain = amount; _strain_for = seconds       # teeth bared with effort: a blow, hauling itself up
func hurt(amount: float) -> void: _pain = clampf(_pain + amount, 0.0, 1.0); _pain_side = -1.0 if _rng.randf() < 0.5 else 1.0
func dead() -> void: alive = false; _scream = 0.0; _bite = -1.0; _gasp = -1.0

func restore() -> void:
	alive = true; _snarl = 0.0; _scream = 0.0; _bite = -1.0; _gasp = -1.0; _pain = 0.0; _slack = 0.0; gone_share = 0.0; _over = false; _stem = 0; _gone.clear(); holes.clear(); _in.clear(); _craters.clear(); _paths.clear(); _scalp.clear(); _mouth.set_instance_shader_parameter("life", 1.0)
	if _brain: _brain.queue_free(); _brain = null
	if _broken: _broken.shader = view.shared.bone; _broken = null
	for g in _bits: if is_instance_valid(g): g.queue_free()
	_bits.clear(); step(0.0)

## Once a frame with game time (0 while frozen).
func step(dt: float) -> void:
	_clock += dt; _pain = maxf(0.0, _pain - dt * 1.3); _next -= dt; var t := _clock; var lift := 0.0; var out := 0.0; var curl := 0.0; var show := maxf(_snarl, _habit.sneer * 0.5); var quick := 14.0; var side: float = _habit.lean
	_bits = _bits.filter(func(g): return is_instance_valid(g)); var pace := dt / maxf(get_process_delta_time(), 0.0005) if is_inside_tree() else 1.0
	for g in _bits: g.speed_scale = maxf(0.0001, pace)
	if _next <= 0.0 and alive: _next = _rng.randf_range(0.25, 2.6) / _habit.wild; _twitch = _rng.randf_range(0.03, 0.13); _twitch_side = _rng.randf_range(-0.0035, 0.0035)
	_twitch *= exp(-dt * 9.0); _twitch_side *= exp(-dt * 5.0)
	var want: float = _habit.rest + _habit.deep * sin(t * _habit.breath) + _twitch; side += _twitch_side; show += _twitch * 1.6; lift = 0.25 * sin(t * _habit.breath + 0.8) + 0.2 * sin(t * 0.7); curl = 0.15 * sin(t * 1.1)
	if _snarl > 0.0: want += 0.05 * _snarl + 0.012 * _snarl * sin(t * 31.0)
	_strain_for -= dt; if _strain_for <= 0.0: _strain = move_toward(_strain, 0.0, dt * 3.0)
	if _strain > 0.0: want += _strain * (0.13 + 0.02 * sin(t * 37.0)); show = maxf(show, _strain); quick = 20.0
	if _pain > 0.0: want += 0.20 * _pain; show = maxf(show, 0.9 * _pain); side += 0.006 * _pain * _pain_side; quick = 30.0
	if _gasp >= 0.0:
		_gasp += dt; var g := fposmod(_gasp, 0.95); var pull := smoothstep(0.0, 0.22, g) * (1.0 - smoothstep(0.32, 0.9, g)); want += 0.34 * pull; lift = -0.5 * pull; out = -0.15 * pull; quick = 24.0
		if _gasp > 2.8: _gasp = -1.0
	if _scream > 0.0:
		var k := smoothstep(0.0, 0.14, _scream_len - _scream) * smoothstep(0.0, 0.30, _scream); _scream -= dt; want = lerpf(want, OPEN * (0.94 + 0.05 * sin(t * TAU * _habit.shiver * 0.31)) + 0.014 * sin(t * TAU * _habit.shiver), k); show = lerpf(show, 1.0, k); lift = lerpf(lift, -0.35 + 0.18 * sin(t * TAU * _habit.shiver * 0.83), k); out = lerpf(out, 0.30, k); curl = lerpf(curl, 0.55, k); side += 0.0014 * sin(t * 23.0) * k; quick = 26.0
	if not alive: _slack = move_toward(_slack, 1.0, dt * 1.4); want = 0.40 * smoothstep(0.0, 1.0, _slack) + 0.03 * sin(_slack * 14.0) * (1.0 - _slack); show = 0.0; side = _habit.lean * 3.0 * _slack; lift = -0.7 * _slack; out = 0.12 * _slack; curl = -0.4 * _slack; quick = 12.0; _mouth.set_instance_shader_parameter("life", 1.0 - 0.8 * _slack)
	var k2 := 1.0 - exp(-dt * quick) if dt > 0.0 else (1.0 if _clock == t and jaw == Vector4.ZERO else 0.0)
	var a := lerpf(jaw.x, want, k2); var sn := lerpf(jaw.w, clampf(show, 0.0, 1.0), k2)
	if _bite >= 0.0:   # wide in a quarter of a second, shut in 0.08, then it hangs on
		_bite += dt
		if _bite < 0.25: a = lerpf(_habit.rest, OPEN * 0.95, smoothstep(0.0, 1.0, _bite / 0.25)); sn = lerpf(sn, 1.0, 1.0 - exp(-dt * 25.0)); lift = -0.6
		elif _bite < 0.33: var u := (_bite - 0.25) / 0.08; a = lerpf(OPEN * 0.95, -0.05, u * u); sn = 1.0
		elif _bite < 0.75: a = -0.05 - 0.012 * sin(_bite * 90.0); sn = 1.0; side += 0.0016 * sin(_bite * 26.0)
		else: _bite = -1.0
		if _bite >= 0.33 and not _told: _told = true; bitten.emit()
	var room := smoothstep(0.03, 0.30, a); jaw = Vector4(a, 0.0125 * clampf(a / OPEN, 0.0, 1.0), lerpf(jaw.z, side, k2), sn); tongue = tongue.lerp(Vector4(lift * (0.25 + 0.75 * room), out * room, curl * room, 0.35 * sin(t * 1.3) * room), 1.0 if dt <= 0.0 else 1.0 - exp(-dt * 16.0)); push()

## Hand the jaw to every mesh that needs it. Call after the head has moved.
func push() -> void:
	if view == null: return
	_mouth.set_instance_shader_parameter("jaw", jaw); _mouth.set_instance_shader_parameter("tongue", tongue)
	var b: Basis = view.head.transform.basis; var x := Vector4(b.x.x, b.y.x, b.z.x, 0.0); var y := Vector4(b.x.y, b.y.y, b.z.y, 0.0); var z := Vector4(b.x.z, b.y.z, b.z.z, 0.0)
	for o in [view.outer, view.inner, view.bone]: _tell(o, x, y, z)
	for i in view.own: if _shared.at.has(int(view.parts[i].v[0])): _tell(view.own[i], x, y, z)
	for i in _scalp: if view.own.has(i): var q: Array = _scalp[i]; for k in q.size(): view.own[i].set_instance_shader_parameter(["wound_3", "wound_2", "wound"][k], q[k])   # the add-on limits how big a hole a thin muscle can have; over a broken skull it has to be bigger

func _tell(o: MeshInstance3D, x: Vector4, y: Vector4, z: Vector4) -> void: o.set_instance_shader_parameter("jaw", jaw); o.set_instance_shader_parameter("head_x", x); o.set_instance_shader_parameter("head_y", y); o.set_instance_shader_parameter("head_z", z)

# ---- skull and brain
func in_braincase(at: Vector3) -> bool:   # is there brain just under this point of the skull?
	for p in _shared.points: if p.distance_squared_to(at) < 0.00034: return true
	return false

## Everything one bullet does. h: from Demon.raycast(); dir: which way it was going, in the demon's space; radius: of the hole in the bone.
func shot(h: Dictionary, dir: Vector3, radius := 0.011, through := true) -> bool:
	if h.is_empty() or h.bone != view.head_bone: return false
	var at: Vector3 = h.rest; var X: Transform3D = view.head.transform; var d := (X.basis.inverse() * dir).normalized(); knock_out(at, radius * 0.9)
	if not in_braincase(at): return false
	crack(at, radius, d); _spray(h.point, (h.normal * 0.8 - dir * 0.6).normalized(), true, radius / 0.011); _spray(h.point, (h.normal - dir * 0.4).normalized(), false, radius / 0.011)
	var far := at + d * 0.16
	if through and radius > 0.007:   # look back from the other side for where it comes out
		var o: Vector3 = h.point + dir * 0.45; var e: Dictionary = view.ray(o, -dir)
		if not e.is_empty() and e.bone == view.head_bone and in_braincase(e.rest) and at.distance_to(e.rest) > 0.05: far = e.rest; crack(far, radius * 1.45, -d); _spray(e.point, dir, true, 1.8 * radius / 0.011); _spray(e.point, dir, false, 2.4 * radius / 0.011)
	_bore(at, far, radius * 1.7, d); hurt(1.0); return true

## In through the face, where there is no brain under the bone: if it goes on far enough on its way it still gets there, from inside.
func shot_through(h: Dictionary, dir: Vector3, radius := 0.011) -> bool:
	var a: Vector3 = h.rest; var X: Transform3D = view.head.transform; var d := (X.basis.inverse() * dir).normalized(); var long := a.distance_to(h.get("last", a + d * 0.16))
	for i in 20:
		var at := a + d * long * (i + 1) / 20.0; if not in_braincase(at): continue
		_spray(h.point, (h.normal * 0.8 - dir * 0.6).normalized(), true, radius / 0.011); _spray(h.point, (h.normal - dir * 0.4).normalized(), false, radius / 0.011); _bore(at, at + d * 0.14, radius * 1.5, d); hurt(1.0); return true
	return false

## A hole in the skull. Also opens the scalp over it. False if this isn't the braincase or there is already a hole there (that one gets a bit wider).
func crack(at_rest: Vector3, radius: float, along := Vector3.ZERO) -> bool:
	if not in_braincase(at_rest): return false
	for i in holes.size():
		if Vector3(holes[i].x, holes[i].y, holes[i].z).distance_to(at_rest) < holes[i].w * 0.8: holes[i].w = minf(holes[i].w + radius * 0.25, 0.032); _send_holes(); return false
	var to_mid := (Vector3(0, 1.635, -0.01) - at_rest).normalized(); holes.push_front(Vector4(at_rest.x, at_rest.y, at_rest.z, radius)); _in.push_front((to_mid + along * 0.35).normalized())
	if holes.size() > 8: holes.pop_back(); _in.pop_back()
	_crackable()
	if _brain == null:
		_brain = MeshInstance3D.new(); _brain.mesh = _shared.brain; var m := ShaderMaterial.new(); m.shader = _brain_look(); _brain.material_override = m; _brain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_brain)
	_send_holes()
	for q in view.near(view.head.transform * at_rest, radius + 0.004):   # open the scalp over it, without cutting the whole muscle through
		var i: int = q.part; view._open(i); view.wounded[i] = true; if not _scalp.has(i): _scalp[i] = []
		_scalp[i].push_front(Vector4(at_rest.x, at_rest.y, at_rest.z, radius * 2.7)); view.own[i].set_instance_shader_parameter("wound_age", 1.0); _scalp[i].resize(mini(_scalp[i].size(), 3))
	push(); return true

static func _brain_look() -> Shader:      # kept, or it goes with the last brain and the next head shot waits 0.25 s for it to be made again
	if not _shared.has("look"): _shared.look = load("res://shaders/brain.gdshader")
	return _shared.look
func _crackable() -> void:
	if _broken == null:   # only a broken skull pays for the version of the bone shader that can have holes
		if not _shared.has("broken"): var s := Shader.new(); s.code = view.shared.bone.code.replace("shader_type spatial;", "shader_type spatial;\n#define CRACK\nrender_mode cull_disabled;"); _shared.broken = s
		_broken = view.bone.material_override
		if view.cuts.is_empty(): _broken.shader = _shared.broken

## A gap shot clean out of a limb bone, with jagged ends.
func gap(at_rest: Vector3, radius: float, along: Vector3) -> void:
	holes.push_front(Vector4(at_rest.x, at_rest.y, at_rest.z, radius)); _in.push_front(along.normalized())
	if holes.size() > 8: holes.pop_back(); _in.pop_back()
	_crackable(); _send_holes()

func _send_holes() -> void:
	for m in ([_broken, _brain.material_override] if _brain else [_broken]): m.set_shader_parameter("holes", holes + _fill(8 - holes.size(), Vector4.ZERO)); m.set_shader_parameter("inward", _in + _fill(8 - _in.size(), Vector3.FORWARD))

static func _fill(n: int, v: Variant) -> Array: var a := []; a.resize(maxi(n, 0)); a.fill(v); return a

func brain_hit(at_rest: Vector3, radius: float) -> float: return _bore(at_rest, at_rest, radius, (Vector3(0, 1.635, -0.01) - at_rest).normalized())

func _bore(a: Vector3, b: Vector3, radius: float, d: Vector3) -> float:   # everything within reach of the line from a to b
	var P: PackedVector3Array = _shared.points; var K: PackedByteArray = _shared.kind; var r2 := radius * radius; var ab := b - a; var L := maxf(ab.length_squared(), 1e-9); var n := 0; if _gone.is_empty(): _gone.resize(P.size())
	for i in P.size():
		var q := P[i] - a
		if (q - ab * clampf(q.dot(ab) / L, 0.0, 1.0)).length_squared() < r2 and _gone[i] == 0:
			_gone[i] = 1; n += 1
			if K[i] == 2: _stem += 1
	gone_share += float(n) / P.size(); var steps := 1 if L < 1e-6 else 3
	for i in steps: var c := a + ab * (float(i) / 5.0); _craters.append(Vector4(c.x, c.y, c.z, radius * PIT * (1.0 - 0.12 * i))); _paths.append(d)
	if steps > 1: _craters.append(Vector4(b.x, b.y, b.z, radius * PIT * 1.4)); _paths.append(-d)
	while _craters.size() > 24: _craters.pop_front(); _paths.pop_front()
	if _brain: var m: ShaderMaterial = _brain.material_override; m.set_shader_parameter("craters", _craters + _fill(24 - _craters.size(), Vector4.ZERO)); m.set_shader_parameter("paths", _paths + _fill(24 - _paths.size(), Vector3.UP)); m.set_shader_parameter("count", _craters.size()); m.set_shader_parameter("ruin", smoothstep(0.10, 0.45, gone_share))
	if not _over and (gone_share > ENOUGH or _stem >= STEM): _over = true; brain_gone.emit()
	return gone_share

## Teeth near this point (at rest) are broken off. Returns how many.
func knock_out(at_rest: Vector3, radius: float) -> int:
	var n := 0
	for i in _shared.teeth.size(): if _shared.teeth[i].distance_to(at_rest) < radius + 0.004 and not lost >> i & 1: lost |= 1 << i; n += 1
	if n > 0: _mouth.set_instance_shader_parameter("lost", lost)
	return n

static func _splinters() -> void:      # what a head shot throws, made while loading
	if _splinter == null: _splinter = StandardMaterial3D.new(); _splinter.roughness = 0.25; _splinter.albedo_color = Color(0.72, 0.60, 0.48)
	for i in 8: Impact.shard(BIT, _splinter, i)
	for c in BLOOD: Impact.drop_of(c)
const BIT := Vector3(0.0018, 0.0028, 0.0012)

func _spray(at: Vector3, dir: Vector3, bony: bool, size: float) -> void:   # at, dir: in the demon's space. Same style as _burst in range.gd
	if not is_inside_tree(): return
	var g := GPUParticles3D.new(); var m := ParticleProcessMaterial.new(); m.direction = (view.global_basis * dir).normalized(); m.spread = 26 if bony else 34; m.initial_velocity_min = 0.5; m.initial_velocity_max = 2.6 + size; m.gravity = Vector3(0, -9.8, 0); m.scale_min = 0.35 if bony else 0.2; m.scale_max = 1.5 if bony else 0.85; m.damping_min = 0.2; m.damping_max = 1.2; m.particle_flag_align_y = true; g.process_material = m
	g.draw_pass_1 = Impact.shard(BIT, _splinter, _rng.randi()) if bony else Impact.drop_of(BLOOD[0 if _rng.randf() < 0.6 else 1])
	g.amount = maxi(5, int((14 if bony else 40) * size)); g.lifetime = 1.0; g.one_shot = true; g.explosiveness = 0.95; g.top_level = true; add_child(g); g.global_position = view.to_global(at); g.emitting = true; g.finished.connect(g.queue_free); _bits.append(g)
