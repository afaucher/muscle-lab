class_name Loose
extends Node3D
## Things in the level that move when you shoot them, break, or blow up, and the weapons and supplies you can take by shooting them.
## They live on physics layer 2; bullets find them with hit().

signal burst(at: Vector3, size: float)       ## something blew up
signal taken(what: String)                   ## you got something: shotgun, mg, explosive, rounds, medkit
var fx: Impact; var things: Array[RigidBody3D] = []; var finds := []; var _fuses := []; var _rng := RandomNumberGenerator.new()
static var _stock := {}      # meshes, made once

## kind: hit points, weight, what it is made of, size of its box or cylinder
const KINDS := {
	fuel = {hp = 2.0, kg = 24.0, of = "metal", r = 0.29, h = 0.88}, drum = {hp = 1e9, kg = 18.0, of = "metal", r = 0.29, h = 0.88}, paint = {hp = 1e9, kg = 1.4, of = "metal", r = 0.085, h = 0.19}, can = {hp = 1e9, kg = 0.08, of = "metal", r = 0.034, h = 0.12},
	bottle = {hp = 0.1, kg = 0.45, of = "glass", r = 0.036, h = 0.27}, jar = {hp = 0.1, kg = 0.6, of = "glass", r = 0.055, h = 0.16}, box = {hp = 1.2, kg = 5.0, of = "wood", size = Vector3(0.42, 0.36, 0.38)}, carton = {hp = 3.0, kg = 0.9, of = "card", size = Vector3(0.34, 0.26, 0.28)}, gas = {hp = 1.0, kg = 11.0, of = "metal", r = 0.11, h = 0.62}}

static func _metal() -> ShaderMaterial: var s := ShaderMaterial.new(); s.shader = load("res://world/metal.gdshader"); s.set_shader_parameter("tex", DockKit.noise()); return s
static func _wood() -> ShaderMaterial: var s := ShaderMaterial.new(); s.shader = load("res://world/wood.gdshader"); s.set_shader_parameter("tex", DockKit.noise()); return s
static func _flat(col: Color, rough: float, metal := 0.0) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; m.metallic = metal; return m

## Builds a thing's look once, with its middle at the origin.
static func _look(kind: String, i: int) -> Array:   # [[mesh, material], ...]
	var key := "%s%d" % [kind, i]; if _stock.has(key): return _stock[key]
	if not _stock.has("metal"): _stock.metal = _metal(); _stock.wood = _wood()
	var k := DockKit.new(); k.rng.seed = 7 + i; var q: Dictionary = KINDS[kind]; var out := []; var low := DockKit.at(Vector3(0, -q.h * 0.5, 0)) if q.has("h") else DockKit.at(Vector3(0, -q.size.y * 0.5, 0))
	match kind:
		"fuel": DockProps.drum(k, low, Color(0.42, 0.028, 0.014), 0.3); k.lathe("metal", low * DockKit.at(Vector3(0, 0.44, 0)), [Vector2(0.2885, 0), Vector2(0.2905, 0.004), Vector2(0.2905, 0.1), Vector2(0.2885, 0.104)], 28, Color(0.75, 0.55, 0.05, 0.25))
		"drum": DockProps.drum(k, low, [DockProps.BLUE, Color(0.24, 0.07, 0.045), Color(0.1, 0.16, 0.1)][i % 3], 0.45)
		"paint": k.lathe("metal", low, [Vector2(0, 0), Vector2(0.083, 0), Vector2(0.083, 0.17), Vector2(0.087, 0.175), Vector2(0.087, 0.186), Vector2(0.07, 0.186), Vector2(0.068, 0.178), Vector2(0, 0.178)], 20, [Color(0.5, 0.5, 0.52, 0.3), Color(0.1, 0.25, 0.4, 0.3), Color(0.45, 0.35, 0.08, 0.3)][i % 3])
		"can": k.lathe("metal", low, [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.033, 0.008), Vector2(0.033, 0.108), Vector2(0.027, 0.119), Vector2(0, 0.117)], 16, [Color(0.5, 0.04, 0.03, 0.15), Color(0.05, 0.3, 0.12, 0.15), Color(0.6, 0.6, 0.62, 0.15)][i % 3])
		"gas": k.lathe("metal", low, [Vector2(0, 0), Vector2(0.105, 0), Vector2(0.11, 0.02), Vector2(0.11, 0.42), Vector2(0.095, 0.49), Vector2(0.05, 0.53), Vector2(0.03, 0.54), Vector2(0.03, 0.58), Vector2(0.045, 0.585), Vector2(0.045, 0.615), Vector2(0, 0.62)], 20, Color(0.55, 0.32, 0.04, 0.3))
		"box": DockProps.crate(k, low, q.size)
		"carton": var b := BoxMesh.new(); b.size = q.size; out.append([b, _flat(Color(0.36, 0.25, 0.15), 0.95)]); var t := BoxMesh.new(); t.size = Vector3(q.size.x * 1.004, q.size.y * 1.004, 0.05); out.append([t, _flat(Color(0.5, 0.42, 0.3), 0.5)])
		"bottle", "jar":
			var pr := [Vector2(0, 0), Vector2(0.034, 0), Vector2(0.036, 0.01), Vector2(0.036, 0.15), Vector2(0.03, 0.18), Vector2(0.014, 0.205), Vector2(0.013, 0.255), Vector2(0.016, 0.258), Vector2(0.016, 0.27), Vector2(0, 0.27)] if kind == "bottle" else [Vector2(0, 0), Vector2(0.052, 0), Vector2(0.055, 0.01), Vector2(0.055, 0.12), Vector2(0.045, 0.135), Vector2(0.047, 0.16), Vector2(0, 0.16)]
			k.lathe("glass", low, pr, 18); var g := _flat([Color(0.05, 0.16, 0.06, 0.62), Color(0.2, 0.09, 0.02, 0.7), Color(0.4, 0.5, 0.5, 0.35)][i % 3], 0.05); g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; g.cull_mode = BaseMaterial3D.CULL_BACK; g.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS; g.render_priority = -1; g.metallic_specular = 0.8;      # glass comes before steam and smoke and hides what is behind it from them, so it does not matter which one is nearer
			out.append([k.mesh("glass"), g])
	for m in ["metal", "wood"]: if k.bufs.has(m): out.append([k.mesh(m), _stock[m]])
	_stock[key] = out; return out

func add(kind: String, at: Vector3, yaw := 0.0) -> RigidBody3D:   # at: where it stands
	var q: Dictionary = KINDS[kind]; var b := RigidBody3D.new(); b.mass = q.kg; b.collision_layer = 2; b.collision_mask = 3; b.can_sleep = true; b.sleeping = true; b.continuous_cd = q.kg < 1.0; var pm := PhysicsMaterial.new(); pm.friction = 0.6; pm.bounce = 0.22 if q.of in ["metal", "glass"] else 0.05; b.physics_material_override = pm
	var c := CollisionShape3D.new(); var half: float
	if q.has("size"): var s := BoxShape3D.new(); s.size = q.size; c.shape = s; half = q.size.y * 0.5
	else: var s := CylinderShape3D.new(); s.radius = q.r; s.height = q.h; c.shape = s; half = q.h * 0.5
	b.add_child(c); for m in _look(kind, _rng.randi() % 3): var o := MeshInstance3D.new(); o.mesh = m[0]; o.material_override = m[1]; o.layers = 3; b.add_child(o)
	b.set_meta("kind", kind); b.set_meta("hp", q.hp); b.set_meta("quiet", 0.0); add_child(b); b.global_transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * (half + 0.002)); things.append(b); return b

## Furnish a level: a few things on and beside whatever stands there. covers: Dockyard.covers. free: is there room on the floor here?
func furnish(covers: Array, seed_: int, free: Callable) -> void:
	_rng.seed = 100 + seed_
	for c in covers:
		var top: float = c.size.y; if absf(c.position.x) > 5.8 or c.position.z < -13.0 or top > 2.1 or top < 0.5: continue
		var w := minf(c.size.x, c.size.z) * 0.32; var kinds: Array = ["bottle", "can", "paint", "jar", "can", "bottle", "carton"] if c.size.x > 0.7 else ["can", "bottle", "paint"]
		for i in _rng.randi_range(1, 4): add(kinds[_rng.randi() % kinds.size()], Vector3(c.position.x + (i - 1.5) * w * 0.62, top + (0.03 if c.material == "wood" else 0.0), c.position.z + _rng.randf_range(-w, w) * 0.7), _rng.randf() * TAU)
	var tries := 0; var want := ["fuel", "fuel", "fuel", "gas", "gas", "box", "box", "box", "carton", "carton", "paint", "drum", "box"]
	while want.size() and tries < 400:
		tries += 1; var p := Vector3(_rng.randf_range(-5.6, 5.6), 0, _rng.randf_range(-11.0, 0.6)); if absf(p.x) < 1.1 and p.z > -3.0: continue
		if not free.call(p, 0.42) or things.any(func(t): return t.position.distance_to(p) < 0.95): continue
		var k: String = want.pop_front(); add(k, p, _rng.randf() * TAU); if k == "box" and _rng.randf() < 0.6: add("carton" if _rng.randf() < 0.5 else "can", p + Vector3(0, 0.40, 0), _rng.randf())

## The first loose thing or find on this line, or {}.
func hit(from: Vector3, dir: Vector3, far: float) -> Dictionary:
	var best := {}
	for f in finds:
		var p := Geometry3D.get_closest_point_to_segment(f.node.global_position, from, from + dir * far); if p.distance_to(f.node.global_position) < f.r: var d := from.distance_to(p); if best.is_empty() or d < best.distance: best = {find = f, position = p, normal = -dir, distance = d}
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * far, 2); var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h: var d2 := from.distance_to(h.position); if best.is_empty() or d2 < best.distance: best = {body = h.collider, position = h.position, normal = h.normal, distance = d2}
	return best

## A bullet hits it. True if the bullet goes on through.
func shoot(h: Dictionary, dir: Vector3, w: Dictionary) -> bool:
	if h.has("find"): take(h.find); return true
	var b: RigidBody3D = h.body; if not is_instance_valid(b) or not b.has_meta("kind"): return false
	var q: Dictionary = KINDS[b.get_meta("kind")]; b.sleeping = false; b.apply_impulse(dir * minf(w.kick * 0.8, b.mass * 7.0) + Vector3.UP * minf(w.kick * 0.12, b.mass * 1.5), h.position - b.global_position)
	b.set_meta("hp", b.get_meta("hp") - (3.0 if w.blast > 0.0 else 0.5 if w.pellets > 1 else 1.0 if w.rate == 0.0 else 0.6))
	if q.of == "glass": _shatter(b, h.position, dir); return true
	fx.hit("wood" if q.of == "card" else q.of, h.position, h.normal, dir, 0.7, b)
	if b.get_meta("hp") <= 0.0: _break(b, dir)
	elif b.get_meta("kind") == "fuel" and _fuses.all(func(f): return f[0] != b): _fuses.append([b, 2.2])     # holed: it burns, then goes
	return q.of == "card"

func _break(b: RigidBody3D, dir: Vector3) -> void:
	var at := b.global_position; var kind: String = b.get_meta("kind"); if b.has_meta("gone"): return
	b.set_meta("gone", true); things.erase(b); b.queue_free()
	if kind == "fuel": fx.explode(at, 1.0); burst.emit(at, 1.0)
	elif kind == "gas": fx.explode(at, 0.65); burst.emit(at, 0.65)
	else: fx.throw("splinters", at, Vector3.UP, Impact.CHIP.wood, 1.0); fx.throw("splinters", at, dir, Impact.CHIP.wood, 1.0); fx.throw("dust", at, Vector3.UP, Color(0.40, 0.31, 0.21, 0.4)); fx.sound("wood0", at, 2.0, 0.7)

func _shatter(b: RigidBody3D, at: Vector3, dir: Vector3) -> void:
	if b.has_meta("gone"): return
	b.set_meta("gone", true); things.erase(b); fx.throw("chips", b.global_position, dir + Vector3.UP * 0.4, Color(0.35, 0.5, 0.42)); fx.throw("chips", at, Vector3.UP, Color(0.5, 0.62, 0.6)); fx.sound("glass%d" % (randi() % 2), at, -2.0); b.queue_free()

## A blast throws things about, breaks them, and sets off other drums a moment later.
func blast(at: Vector3, reach: float, force: float) -> void:
	for b in things.duplicate():
		var gap: Vector3 = b.global_position - at; var l := gap.length(); if l > reach or l < 0.01: continue
		var share := 1.0 - l / reach; b.sleeping = false; b.apply_impulse((gap / l + Vector3.UP * 0.6) * minf(force * share, b.mass * 9.0), Vector3(randf(), randf(), randf()) * 0.08); var k: String = b.get_meta("kind")
		if KINDS[k].of == "glass": _shatter(b, b.global_position, gap / l)
		elif k in ["fuel", "gas"] and share > 0.25: if _fuses.all(func(f): return f[0] != b): _fuses.append([b, randf_range(0.12, 0.4)])
		elif k == "box" and share > 0.45: _break(b, gap / l)

# ---- what you can take

func find(what: String, at: Vector3, look: Node3D) -> void:
	var n := Node3D.new(); add_child(n); n.global_position = at; n.add_child(look); var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.8, 0.4) if what != "medkit" else Color(0.4, 1.0, 0.6); l.light_energy = 0.9; l.omni_range = 1.4; l.position.y = 0.25; n.add_child(l); finds.append({what = what, node = n, r = 0.26, at = at, t = randf() * 6.0})
func take(f: Dictionary) -> void:
	if not finds.has(f): return
	finds.erase(f); var n: Node3D = f.node; fx.sound("clack", n.global_position); var cam := get_viewport().get_camera_3d(); var tw := create_tween(); tw.tween_property(n, "global_position", cam.global_position - cam.global_basis.z * 0.4 - cam.global_basis.y * 0.35, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); tw.tween_callback(func(): taken.emit(f.what); n.queue_free())
static func supplies(what: String) -> Node3D:   # a case with a mark on it
	var n := Node3D.new(); var put := func(s: Vector3, at: Vector3, m: Material): var o := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; o.mesh = b; o.material_override = m; o.position = at; o.layers = 3; n.add_child(o)
	if what == "medkit": put.call(Vector3(0.3, 0.2, 0.12), Vector3.ZERO, _flat(Color(0.75, 0.77, 0.75), 0.5)); var g := _flat(Color(0.03, 0.4, 0.14), 0.4); put.call(Vector3(0.11, 0.035, 0.125), Vector3.ZERO, g); put.call(Vector3(0.035, 0.11, 0.126), Vector3.ZERO, g); put.call(Vector3(0.1, 0.02, 0.03), Vector3(0, 0.11, 0), _flat(Color(0.1, 0.1, 0.1), 0.5))
	else: put.call(Vector3(0.26, 0.16, 0.13), Vector3.ZERO, _flat(Color(0.13, 0.15, 0.07), 0.6)); put.call(Vector3(0.262, 0.03, 0.132), Vector3(0, 0.02, 0), _flat(Color(0.7, 0.5, 0.05), 0.5)); for i in 5: put.call(Vector3(0.018, 0.05, 0.018), Vector3(-0.08 + i * 0.04, 0.1, 0), _flat(Color(0.7, 0.45, 0.12), 0.25, 0.9))
	return n

## Demons wade through: anything one of their limbs is in gets shoved out of the way. lumps: [place, radius, speed]
func wade(lumps: Array) -> void:
	for b in things:
		if not is_instance_valid(b): continue
		var r: float = KINDS[b.get_meta("kind")].get("r", 0.2); var p := b.global_position
		for l in lumps:
			var gap: Vector3 = p - l[0]; var tall: float = KINDS[b.get_meta("kind")].get("h", 0.36) * 0.5 if absf(b.global_basis.y.y) > 0.7 else 0.1
			var flat := Vector3(gap.x, maxf(0.0, absf(gap.y) - tall) * signf(gap.y), gap.z); var far := flat.length(); if far > r + l[1] or far < 0.01: continue
			b.sleeping = false; var v: Vector3 = flat / far * (r + l[1] - far) * 9.0; v.y *= 0.4; b.apply_central_impulse((v - b.linear_velocity * 0.15) * minf(b.mass, 14.0) * 0.3); break

func step(dt: float) -> void:
	for f in finds: f.t += dt; f.node.rotation.y += dt * 1.1; f.node.global_position = f.at + Vector3.UP * (0.03 * sin(f.t * 2.2))
	for f in _fuses.duplicate():
		f[1] -= dt; if not is_instance_valid(f[0]): _fuses.erase(f); continue
		if randf() < dt * 9.0 and f[1] > 0.3: fx.throw("mist", f[0].global_position + Vector3.UP * 0.35, Vector3.UP, Color(1.0, 0.45, 0.1, 0.9), 0.8)
		if f[1] <= 0.0: _fuses.erase(f); _break(f[0], Vector3.UP)

func empty() -> void:
	for t in things: if is_instance_valid(t): t.queue_free()
	for f in finds: f.node.queue_free()
	things.clear(); finds.clear(); _fuses.clear()
