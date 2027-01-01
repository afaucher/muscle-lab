class_name TwoHeads extends Node3D
## Two heads on one body. The spine forks high in the back, each neck curves out from the fork, and the muscles between them run down into the cleft.
## Made from the demon's own head and neck, bent; nothing is modelled separately. Lives under the DemonView, in its space. The view calls show_now().

const FROM := 1.30       # where the spine starts to part (T5)
const TO := 1.50         # and where the bend is done (C3): above this the whole head goes along stiffly
## How each one is carried: lean outwards, how far apart at the root, forward tilt, turn, size. The two are never mirror images.
const CARRY := [{side = -1.0, lean = 0.42, root = 0.034, nod = 0.02, turn = -0.10, size = 1.0, bare = []}, {side = 1.0, lean = 0.60, root = 0.040, nod = 0.16, turn = 0.16, size = 0.95, bare = [["Frontalis", ""], ["Temporoparietalis", "left"], ["Epicranial", ""], ["Zygomaticus", ""], ["Levator labii", ""], ["Levator nasolabialis", ""], ["Risorius", ""], ["Procerus", ""], ["Nasalis", ""], ["Orbicularis oris", ""], ["Depressor", ""], ["Mentalis", ""]]}]

const NECK := 1.47      # a height in the middle of the neck
var view: DemonView; var necks: Array[Neck] = []; var web: Web; var clock := 0.0
static var made := {}
signal lost_one(k: int)      # a head is out, and there is another

static func _q(c: Dictionary) -> PackedFloat32Array: return PackedFloat32Array([c.side, c.lean, c.root, c.nod, c.size, FROM, TO])
## Where a point of the body at rest goes when its neck is bent out to one side: the middle line curves away from the fork, far out on the
## shoulder nothing moves, and what faces the other neck is gathered into the cleft (unless gather is false). The sums are in the add-on, demon.cpp.
static func bend(p: Vector3, c: Dictionary, gather := true) -> Vector3: return Demon.bend_point(p, _q(c), 0 if gather else 1)
## The bend near one spot as one stiff movement, rest -> bent. The whole head goes along like this.
static func stiff(c: Dictionary, y := 1.56) -> Transform3D:
	var o := Vector3(0, y, 0); var a := bend(o, c, false); var e := 0.01
	return Transform3D(Basis((bend(o + Vector3(e, 0, 0), c, false) - a) / e, (bend(o + Vector3(0, e, 0), c, false) - a) / e, (bend(o + Vector3(0, 0, e), c, false) - a) / e), a) * Transform3D(Basis(), -o)

## Everything that has to be made once, however many of them there are. Muscles that reach up past the collar go with the necks; the flesh of the back
## stays, but each half leans with its own neck. Bones: the skull, the neck and the top few vertebrae go, the rest stays.
static func build(v: DemonView) -> void:
	if made.size(): return
	var b := v.body; var parts := v.parts; var bl := b.bones(); var skip := {all = PackedByteArray(), heads = PackedByteArray(), necks = PackedByteArray(), b_all = PackedByteArray(), b_heads = PackedByteArray(), b_necks = PackedByteArray()}; var mine := {}
	var sets := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for i in parts.size():
		var x := AABB(b.part_box(i)); var up: bool = x.end.y > 1.485 and not (parts[i].side == "right" and parts[i].n.begins_with("Iliocostalis colli") and x.position.x > 0.0); var top := up and x.position.y > 1.488; if up: mine[i] = top
		sets[(0 if parts[i].x >= 0.03 else 1) + (2 if up else 0)].append(i); skip.all.append(1 if up else 0); skip.heads.append(0 if top else 1); skip.necks.append(0 if up and not top else 1)
	for q in bl: skip.b_all.append(1 if q.n in ["head", "neck"] else 0); skip.b_heads.append(0 if q.n == "head" else 1); skip.b_necks.append(0 if q.n == "neck" else 1)
	var bones := DemonFace.fit_bones(b.merged_bones()); var of := Demon.pieces_of_mesh(bones, 1.25); var ix: PackedInt32Array = bones[Mesh.ARRAY_INDEX]; var P: PackedVector3Array = bones[Mesh.ARRAY_VERTEX]; var B: PackedInt32Array = bones[Mesh.ARRAY_BONES]; var lo := {}; var hi := {}; var side := PackedByteArray(); side.resize(of.size())
	for t in of.size():
		if of[t] < 0: continue
		var p := P[ix[3 * t]]; if lo.has(of[t]): lo[of[t]] = lo[of[t]].min(p); hi[of[t]] = hi[of[t]].max(p) 
		else: lo[of[t]] = p; hi[of[t]] = p
	for t in of.size():
		if of[t] < 0: continue
		var l: Vector3 = lo[of[t]]; var h: Vector3 = hi[of[t]]; side[t] = 1 if skip.b_all[B[4 * ix[3 * t]]] or l.y > 1.27 and h.x < 0.055 and l.x > -0.055 and h.z < 0.03 and h.y > 1.33 else 0
	var up_bones := Demon.part_of_mesh(bones, side, 1); made = {mine = mine, skip = skip, bone = DemonView._mesh(Demon.part_of_mesh(bones, side, 0), 3), outer = DemonView._mesh(_opened(DemonFace.fit(b.merged_mesh(sets[0]), sets[0], parts), sets[0], parts), 3), inner = DemonView._mesh(_opened(DemonFace.fit(b.merged_mesh(sets[1]), sets[1], parts), sets[1], parts), 3), necks = []}
	for c in CARRY: made.necks.append({outer = DemonView._mesh(Demon.bend_mesh(DemonFace.fit(b.merged_mesh(sets[2]), sets[2], parts), _q(c), 0, 0, -1), 3), inner = DemonView._mesh(Demon.bend_mesh(DemonFace.fit(b.merged_mesh(sets[3]), sets[3], parts), _q(c), 0, 0, -1), 3), bone = DemonView._mesh(Demon.bend_mesh(up_bones, _q(c), 0, 0, -1), 3), part = {}})
static func _opened(a: Array, ids: PackedInt32Array, parts: Array) -> Array:      # one stretch of the mesh for each side
	var off := 0; var runs := []
	for i in ids:
		var n: int = parts[i].v[1]; var k := 0 if parts[i].side == "right" else 1 if parts[i].side == "left" else -1
		if runs.size() and runs[-1][0] == k: runs[-1][2] = off + n
		else: runs.append([k, off, off + n])
		off += n
	for r in runs: if r[0] >= 0: a = Demon.bend_mesh(a, _q(CARRY[r[0]]), 2, r[1], r[2])
	return a

func setup(v: DemonView) -> void:
	view = v; build(v); v.outer.mesh = made.outer; v.inner.mesh = made.inner; v.bone.mesh = made.bone; v.eyes.visible = false; v.face.visible = false
	for k in 2: var n := Neck.new(); add_child(n); n.setup(self, k); necks.append(n)
	web = Web.new(); add_child(web); web.setup(self); show_now(0.0)
## Give the body back its one head.
func leave() -> void:
	view.outer.mesh = view.shared.outer; view.inner.mesh = view.shared.inner; view.bone.mesh = view.shared.bones; view.eyes.visible = true; view.face.visible = true; view.twin = null; queue_free()

## Once a frame, after the body has moved. dt: game time.
func show_now(dt: float) -> void:
	clock += dt
	for n in necks:
		if n.alive: n.copy_from(view)
		if view.dead and n.alive: n.die()
		n.show_now(dt)
	web.stretch()

## One head is out: it hangs, its eyes go dark, its mouth falls open. The other one feels it, and a moment later it is furious.
func lose(k: int) -> void:
	if not necks[k].alive: return
	necks[k].die(); view.heads_gone += 1
	if view.heads_left() <= 0 or view.dead: view.face.brain_gone.emit(); return
	view.enrage(); necks[1 - k].enrage(); lost_one.emit(k)

## The first thing a bullet meets, as Demon.raycast(), with "neck" for which one if it is above the fork. from, dir: in the demon's space.
func ray(o: Vector3, d: Vector3) -> Dictionary:
	var best: Dictionary = view.body.raycast_but(o, d, made.skip.all, made.skip.b_all)
	for n in necks: var h := n.ray(o, d); if not h.is_empty() and (best.is_empty() or h.distance < best.distance): best = h
	return best
## Everything with flesh within reach of this point.
func near(at: Vector3, r: float) -> Array:
	var a := view.body.blast(at, r).filter(func(q): return not made.mine.has(q.part))
	for n in necks: a.append_array(n.near(at, r))
	return a

## One neck and its head. Looks enough like a DemonView for DemonFace to work with it.
class Neck extends Node3D:
	var shared: Dictionary:
		get: return up.view.shared
	var up: TwoHeads; var k := 0; var carry: Dictionary; var skel := Skeleton3D.new(); var outer := MeshInstance3D.new(); var inner := MeshInstance3D.new(); var bone := MeshInstance3D.new(); var head := Node3D.new(); var eyes := DemonEyes.new(); var face := DemonFace.new()
	var own := {}; var wounded := {}; var cuts := []; var parts: Array; var body: Demon; var head_bone := 0; var state: ImageTexture; var S: Transform3D
	var alive := true; var turn := Vector3.ZERO; var bow := Vector3.ZERO      # head on neck and neck on shoulders: nod, turn, tilt
	var look := Vector3(0, 1.5, 3); var rage := 0.0; var gone := 0.0; var clock := 0.0; var flesh: ShaderMaterial; var bare := {}; var T := Transform3D(); var N := Transform3D(); var _swing := Vector3.ZERO; var _speed := Vector3.ZERO; var H := Transform3D(); var hurt := {}; var chips := []; var blind := []; var was := Vector3.ZERO; var went := Vector3.ZERO; var nape := Vector3.ZERO; var base := Vector3.ZERO; var few := PackedInt32Array()
	func setup(u: TwoHeads, i: int) -> void:
		face.brain_gone.connect(func(): up.lose(k)); up = u; k = i; carry = TwoHeads.CARRY[i]; S = TwoHeads.stiff(carry); var v := u.view; parts = v.parts; body = v.body; head_bone = v.head_bone; add_child(skel); add_child(head); var bl := body.bones(); for b in bl: skel.add_bone(b.n)
		state = ImageTexture.create_from_image(Image.create_from_data(parts.size(), 2, false, Image.FORMAT_RGBAF, body.state_bytes(false))); var mm := ShaderMaterial.new(); mm.shader = up.view.shared.merged; mm.set_shader_parameter("state", state); flesh = mm; var bm := ShaderMaterial.new(); bm.shader = up.view.shared.bone
		var m: Dictionary = TwoHeads.made.necks[i]
		for q in [[outer, m.outer, mm], [inner, m.inner, mm], [bone, m.bone, bm]]: q[0].mesh = q[1]; q[0].material_override = q[2]; _hang(q[0])
		head.add_child(eyes); eyes.style = "frantic"; head.add_child(face); face.setup(self, 11 + 7 * i + 31 * (up.view.get_index() % 50)); inner.visible = false; inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; base = TwoHeads.bend(Vector3(0, 1.40, -0.02), carry); nape = S * Vector3(0, 1.545, -0.005)
		for q in bl.size(): if not (bl[q].n.get_slice("_", 0) in ["femur", "tibia", "patella", "talus", "calcn", "toes", "ulna", "radius", "lunate", "thirdmc"]): few.append(q)
		for j in parts.size(): if parts[j].n.begins_with("Palpebral part") or carry.bare.any(func(w): return parts[j].n.begins_with(w[0]) and (w[1] == "" or parts[j].side == w[1])): bare[j] = true
		blind = [TwoHeads.made.skip.heads.duplicate(), TwoHeads.made.skip.necks.duplicate()]; for j in bare: blind[0][j] = 1; blind[1][j] = 1
	func _hang(o: MeshInstance3D) -> void: o.skin = up.view.shared.skin; skel.add_child(o); o.skeleton = o.get_path_to(skel); o.custom_aabb = AABB(Vector3(-12, -0.3, -12), Vector3(24, 2.8, 24))
	func _open(i: int) -> MeshInstance3D:
		if not own.has(i):
			var pm: Dictionary = TwoHeads.made.necks[k].part; if not pm.has(i): var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Demon.bend_mesh(DemonFace.fit(body.part_mesh(i), [i], parts), TwoHeads._q(carry), 0, 0, -1), [], {}, fl << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT); pm[i] = m
			var o := MeshInstance3D.new(); o.mesh = pm[i]; o.material_override = up.view.shared.hurt; _hang(o); own[i] = o
		inner.visible = true; return own[i]
	# ---- being shot. The physics has one head, in the middle; a shot at one of these is looked up there, as if this head were in its place
	func _to(b: int, S_: Transform3D, H_: Transform3D) -> Transform3D: return body.bone_pose(b) * body.bind(b) * (H_ * S_).affine_inverse()
	func ray(o: Vector3, d: Vector3) -> Dictionary:
		var best := {}; var sk: Dictionary = TwoHeads.made.skip; var nb: int = up.view._bone("neck")
		for q in [[_to(head_bone, S, H), blind[0], sk.b_heads, head_bone], [_to(nb, TwoHeads.stiff(carry, TwoHeads.NECK), N), blind[1], sk.b_necks, nb]]:
			var A: Transform3D = q[0]; var h: Dictionary = body.raycast_but(A * o, (A.basis * d).normalized(), q[1], q[2]); if h.is_empty(): continue
			var back := A.affine_inverse(); h.point = back * h.point; h.normal = (back.basis * h.normal).normalized(); h.distance = o.distance_to(h.point); h.bone = q[3]; h.neck = k
			if best.is_empty() or h.distance < best.distance: best = h
		return best
	func near(at: Vector3, r: float) -> Array:
		var a := body.blast(_to(head_bone, S, H) * at, r).filter(func(q): return TwoHeads.made.mine.get(q.part, false)); a.append_array(body.blast(_to(up.view._bone("neck"), TwoHeads.stiff(carry, TwoHeads.NECK), N) * at, r).filter(func(q): return TwoHeads.made.mine.has(q.part) and not TwoHeads.made.mine[q.part]))
		a = a.filter(func(q): return not bare.has(q.part)); for q in a: q.neck = k
		return a
	## A hole in a muscle of this neck or face. The other one keeps its own. Returns how much is left of it.
	func tear(h: Dictionary, radius: float) -> float:
		var i: int = h.part; var o := _open(i); var w: Dictionary = hurt.get(i, {holes = [], left = 1.0}); hurt[i] = w; wounded[i] = true; var R: float = maxf(0.006, parts[i].r); w.holes.push_back(Vector4(h.rest.x, h.rest.y, h.rest.z, minf(radius, maxf(0.008, R * 0.8 + 0.004)))); if w.holes.size() > 3: w.holes.pop_front()
		w.left = maxf(0.0, w.left - radius * radius / (R * R) * 0.85)
		for j in w.holes.size(): o.set_instance_shader_parameter(["wound", "wound_2", "wound_3"][j], w.holes[j])
		if w.left < 0.25: w.left = 0.0; o.set_instance_shader_parameter("tear", Vector3(h.s, minf(0.016, 0.005 + 0.35 * R), minf(0.02, 0.006 + 0.3 * R)))
		return w.left
	func chip(at: Vector3, size: float) -> void:
		chips.push_front(Vector4(at.x, at.y, at.z, size)); if chips.size() > 8: chips.pop_back()
		bone.material_override.set_shader_parameter("chips", chips + range(8 - chips.size()).map(func(_i): return Vector4.ZERO))
	## The bone in it, as a bullet meets it: from the root to under the skull.
	func bone_line() -> PackedVector3Array: return PackedVector3Array([N * TwoHeads.bend(Vector3(0, 1.43, -0.02), carry, false), H * (S * Vector3(0, 1.54, -0.015))])
	## It minds what the whole demon does: the same scream, the same bite, looking at the same thing.
	func copy_from(v: DemonView) -> void:
		var f := v.face; look = v.eyes.look; eyes.aiming = v.eyes.aiming; eyes.fear = maxf(v.eyes.fear, rage); eyes._pain = maxf(eyes._pain, v.eyes._pain * 0.6); eyes._flare = maxf(eyes._flare, v.eyes._flare); face._snarl = maxf(f._snarl, rage); face._strain = f._strain; face._strain_for = f._strain_for
		if f._scream > face._scream + 0.2 and f._scream >= f._scream_len - 0.1: face.scream(f._scream * (1.0 + 0.25 * k))
		if f._bite >= 0.0 and f._bite < 0.1 and face._bite < 0.0: face.bite()
	func die() -> void: alive = false; face.dead(); eyes.alive = false; rage = 0.0
	func enrage() -> void: rage = 1.0; face.scream(1.6); eyes.fear = 1.0; face.snarl(1.0)
	func show_now(dt: float) -> void:
		clock += dt; gone = move_toward(gone, 0.0 if alive else 1.0, dt * 0.8); var v := up.view; var tb := v._bone("torso"); var nb := v._bone("neck")
		for i in few: skel.set_bone_global_pose(i, v.skel.get_bone_global_pose(i))
		T = v.skel.get_bone_global_pose(tb) * body.bind(tb); var s: float = carry.side
		var want := Vector3.ZERO; var low := Vector3.ZERO; var hard := 60.0; var damp := 9.0
		if alive:   # it watches you, each with its own restlessness; how it was grown is not how it wants to sit, so it is always a little crooked
			var mid := (T * S) * Vector3(0, 1.59, 0.03); var d := (up.view.global_transform.affine_inverse() * look - mid); d = T.basis.inverse() * d; var f := S.basis * Vector3(0, 0, 1); var q := 1.0 + k * 0.7
			want = Vector3(clampf(atan2(-d.y, Vector2(d.x, d.z).length()) - atan2(-f.y, Vector2(f.x, f.z).length()), -0.5, 0.45), clampf(wrapf(atan2(d.x, d.z) - atan2(f.x, f.z), -PI, PI), -0.75, 0.75), 0.13 * s) + Vector3(0.035 * sin(clock * 1.3 * q + k), 0.05 * sin(clock * 0.9 * q + 2.0 * k), 0.05 * sin(clock * 0.7 * q))
			want += rage * Vector3(0.05 * sin(clock * 11.0) - 0.06, 0.07 * sin(clock * 8.3), 0.05 * sin(clock * 9.7)); low = Vector3(0.12 * rage, 0.0, 0.10 * s * rage)
			var m := v.mind; if m: want.z -= m.duck * (0.32 + 0.12 * rage) + m.bob * 0.05; low.z -= m.duck * (0.16 + 0.10 * rage); want.x += absf(m.duck) * 0.10      # out of your sights
		else: want = Vector3(0.62, 0.20 * s, -0.55 * s); low = Vector3(0.40, 0.0, -0.40 * s); hard = 42.0; damp = 3.2      # dead weight on the end of a neck: it falls outwards and swings
		var at := v.global_transform * (T * nape); var vel := (at - was) / dt if dt > 0.0 and was != Vector3.ZERO else Vector3.ZERO; var push := (vel - went).limit_length(1.2); was = at; went = vel
		if not alive and dt > 0.0: push = (v.global_basis * T.basis).inverse() * push; _speed += Vector3(-push.z, 0.0, push.x) * 5.0      # it lags behind the body
		var n := clampi(ceili(dt / 0.01), 1, 20)
		for i in n: _speed += ((want - _swing) * hard - _speed * damp) * dt / n; _swing += _speed * dt / n
		_swing = _swing.clamp(Vector3(-0.7, -0.9, -0.95), Vector3(1.0, 0.9, 0.95)); turn = _swing; bow = bow.lerp(low, 1.0 - exp(-dt * 6.0))
		N = T * _about(base, bow); H = N * _about(nape, turn); skel.set_bone_global_pose(nb, N * body.bind(nb).affine_inverse()); skel.set_bone_global_pose(head_bone, H * body.bind(head_bone).affine_inverse())
		head.transform = H * S; var im := Image.create_from_data(parts.size(), 2, false, Image.FORMAT_RGBAF, body.state_bytes(false))
		for i in own: var c := im.get_pixel(i, 1); c.b = 1.0; im.set_pixel(i, 1, c)
		for i in bare: var c := im.get_pixel(i, 1); c.b = 1.0; im.set_pixel(i, 1, c)
		state.update(im); eyes.look = look; eyes.step(dt); face.step(dt)
		var g := gone * gone * (3.0 - 2.0 * gone); flesh.set_shader_parameter("meat_dark", Vector3(0.058, 0.0018, 0.0026).lerp(Vector3(0.020, 0.006, 0.007), g)); flesh.set_shader_parameter("meat_light", Vector3(0.27, 0.0135, 0.0105).lerp(Vector3(0.085, 0.030, 0.030), g)); flesh.set_shader_parameter("tendon_light", Vector3(0.80, 0.70, 0.54).lerp(Vector3(0.36, 0.33, 0.27), g)); flesh.set_shader_parameter("wetness", 1.0 - 0.55 * g)
	func _about(p: Vector3, a: Vector3) -> Transform3D: return Transform3D(Basis.from_euler(a), p) * Transform3D(Basis(), -p)

## Skin of gristle grown between the two necks: a sagging sheet with holes in it, and cords across. It stretches as they move: every point knows
## the spot on either neck it hangs between, and the graphics card works out the rest.
class Web extends Node3D:
	const LOOK := "shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
uniform mat4 one; uniform mat4 two;
varying vec2 q; varying float cord;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	q = UV; cord = COLOR.r; vec3 a = (one * vec4(CUSTOM0.xyz, 1.0)).xyz, b = (two * vec4(CUSTOM1.xyz, 1.0)).xyz; float u = UV.x, w = 4.0 * u * (1.0 - u), far = distance(a, b), sag = CUSTOM0.w * far; vec3 p = mix(a, b, u) - vec3(0.0, w * sag, 0.0);
	vec3 t = normalize(b - a - vec3(0.0, 4.0 * (1.0 - 2.0 * u) * sag, 0.0)), e = normalize(cross(t, vec3(0.0, 0.0, 1.0))), f = cross(e, t), m;
	if (cord > 0.5) { m = e * cos(CUSTOM2.x) + f * sin(CUSTOM2.x); p += m * CUSTOM2.y; } else { m = -f; p.z += 0.012 * sin(u * 9.0 + UV.y * 5.0) * w; }
	VERTEX = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz; NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * m);
}
void fragment() {
	float run = n(vec2(q.x * 5.0, q.y * 46.0)) * 0.6 + n(vec2(q.x * 9.0, q.y * 110.0)) * 0.4; float edge = min(q.x, 1.0 - q.x);
	if (cord < 0.5) { float hole = n(vec2(q.x * 6.0 + 3.0, q.y * 7.0)) * 0.7 + 0.3 * run; float low = smoothstep(0.0, 0.75, q.y) * 0.30 + 0.34 * (1.0 - smoothstep(0.0, 0.30, edge)); if (hole > 0.50 + low) { discard; } if (hole > 0.44 + low) { run = 1.0; } }
	vec3 gristle = mix(vec3(0.30, 0.055, 0.042), vec3(0.58, 0.36, 0.26), smoothstep(0.42, 0.85, run)); float raw = smoothstep(0.42, 0.04, edge) * 0.95 + 0.7 * smoothstep(0.55, 0.85, n(q * vec2(9.0, 14.0) + 5.0)); vec3 c = mix(gristle, vec3(0.15, 0.007, 0.007), clamp(raw + 0.35 * smoothstep(0.6, 1.0, q.y), 0.0, 1.0));
	ALBEDO = c; ROUGHNESS = 0.22 + 0.2 * run; SPECULAR = 0.6; BACKLIGHT = vec3(0.35, 0.05, 0.03) * (1.0 - 0.6 * raw); CLEARCOAT = 0.5; CLEARCOAT_ROUGHNESS = 0.1;
	NORMAL = normalize(NORMAL + (n(vec2(q.x * 5.0, q.y * 46.0 + 0.4)) - n(vec2(q.x * 5.0, q.y * 46.0 - 0.4))) * (mat3(VIEW_MATRIX) * vec3(0.0, 0.9, 0.0)));
}"
	const NU := 22; const NV := 12; const NC := 7
	var up: TwoHeads; var o := MeshInstance3D.new(); static var _look: Shader; static var _sheet: ArrayMesh
	func setup(u: TwoHeads) -> void:
		up = u; add_child(o); o.custom_aabb = AABB(Vector3(-12, -0.3, -12), Vector3(24, 2.8, 24))
		if _look == null: _look = Shader.new(); _look.code = LOOK; _sheet = _make()
		o.mesh = _sheet; var m := ShaderMaterial.new(); m.shader = _look; o.material_override = m
	func stretch() -> void: o.material_override.set_shader_parameter("one", Projection(up.necks[0].N)); o.material_override.set_shader_parameter("two", Projection(up.necks[1].N))
	## A spot on the side of neck k that faces the other one, at this height and depth at rest.
	static func _spot(k: int, y: float, z: float) -> Vector3:
		var c: Dictionary = TwoHeads.CARRY[k]; var x := lerpf(0.050, 0.036, smoothstep(1.44, 1.52, y)) * (1.0 - 0.35 * smoothstep(0.02, 0.05, absf(z + 0.01))); return TwoHeads.bend(Vector3(-c.side * x, y, z), c, false)
	static func _make() -> ArrayMesh:
		var g := RandomNumberGenerator.new(); g.seed = 4; var P := PackedVector3Array(); var Nn := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedColorArray(); var I := PackedInt32Array(); var A := PackedFloat32Array(); var B := PackedFloat32Array(); var D := PackedFloat32Array()
		var add := func(a: Vector3, b: Vector3, sag: float, uv: Vector2, cord: float, turn: float, r: float) -> void: P.append(a.lerp(b, uv.x)); Nn.append(Vector3.BACK); U.append(uv); C.append(Color(cord, 0, 0)); A.append_array(PackedFloat32Array([a.x, a.y, a.z, sag])); B.append_array(PackedFloat32Array([b.x, b.y, b.z, 0])); D.append_array(PackedFloat32Array([turn, r, 0, 0]))
		for j in NV + 1:
			var v := float(j) / NV; var y := lerpf(1.520, 1.425, v); var a := _spot(0, y, -0.022 + 0.012 * v); var b := _spot(1, y, -0.018 + 0.010 * v)
			for i in NU + 1: add.call(a, b, 0.42 * (1.0 - v) + 0.05, Vector2(float(i) / NU, v), 0.0, 0.0, 0.0)
		for j in NV: for i in NU: var k := j * (NU + 1) + i; I.append_array(PackedInt32Array([k, k + NU + 1, k + 1, k + 1, k + NU + 1, k + NU + 2]))
		for q in 17:
			var a := _spot(0, g.randf_range(1.455, 1.535), g.randf_range(-0.045, 0.03)); var b := _spot(1, g.randf_range(1.455, 1.535), g.randf_range(-0.045, 0.03)); var thick := 0.0010 + 0.0052 * pow(g.randf(), 2.2); var sag := g.randf_range(0.02, 0.34); var id := g.randf(); var at := (NU + 1) * (NV + 1) + q * 15 * (NC + 1)
			for i in 15: for z in NC + 1: var u := i / 14.0; add.call(a, b, sag, Vector2(u, id + 0.1 * z / NC), 1.0, TAU * z / NC, thick * (0.75 + 1.9 * pow(absf(2.0 * u - 1.0), 3.0)))
			for i in 14: for z in NC: var k := at + i * (NC + 1) + z; I.append_array(PackedInt32Array([k, k + NC + 1, k + 1, k + 1, k + NC + 1, k + NC + 2]))
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_NORMAL] = Nn; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_COLOR] = C; arr[Mesh.ARRAY_INDEX] = I; arr[Mesh.ARRAY_CUSTOM0] = A; arr[Mesh.ARRAY_CUSTOM1] = B; arr[Mesh.ARRAY_CUSTOM2] = D
		var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fl << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT); return m
