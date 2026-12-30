class_name Impact
extends Node3D
## Everything a shot leaves behind or throws up: holes, sparks, dust, splinters, blood on the wall, tracers, and explosions. All made in code, and reused.

const KIND := {stone = 0, wood = 1, metal = 2, blood = 3, scorch = 4, pool = 5, smear = 6}
const CHIP := {stone = Color(0.40, 0.39, 0.37), wood = Color(0.45, 0.30, 0.16), metal = Color(0.5, 0.5, 0.52)}
var _marks: Array[MeshInstance3D] = []; var _next := 0; const MARKS := 140
var _fresh := []      # marks still changing: [mesh, age]
var _pools := {}      # name -> particle nodes to use in turn
var _lines: Array[MeshInstance3D] = []; var _lights := []; var _sounds := {}; var _voices: Array[AudioStreamPlayer3D] = []; var _turn := 0

func _init() -> void:
	var q := QuadMesh.new(); q.size = Vector2.ONE; var m := ShaderMaterial.new(); m.shader = load("res://effects/mark.gdshader"); m.render_priority = -2; q.material = m      # on the wall itself: before glass, steam and smoke, or it shows through them
	_mark_mesh = q; for i in MARKS: _marks.append(_new_mark())
	var spark := _streak(Color(1.0, 0.62, 0.22), 9.0, 0.004, 0.07); var cm := StandardMaterial3D.new(); cm.vertex_color_use_as_albedo = true; cm.roughness = 0.9
	var splinter := BoxMesh.new(); splinter.size = Vector3(0.006, 0.05, 0.004); splinter.material = cm; var drop := drop_of(Color(0.16, 0.002, 0.003))
	_pool("sparks", 8, spark, 34, 0.45, [2.0, 9.0], 38, 9.8, [0.5, 1.4], true); _pool("chips", 8, null, 16, 1.1, [0.8, 3.6], 40, 9.8, [0.4, 1.8], true); for i in 8: _pools.chips[i].draw_pass_1 = shard(Vector3(0.007, 0.010, 0.005), cm, i); _pool("splinters", 5, splinter, 14, 1.0, [0.8, 4.0], 36, 9.8, [0.4, 1.5])
	_pool("dust", 8, _soft(0.0), 7, 1.1, [0.2, 1.3], 30, -0.15, [0.14, 0.3], false, Color(0.42, 0.41, 0.39, 0.42), 2.2); _pool("mist", 8, _soft(0.0), 6, 0.55, [0.4, 1.9], 26, 1.2, [0.10, 0.2], false, Color(0.20, 0.006, 0.008, 0.6), 2.0); _pool("drops", 8, drop, 60, 0.9, [0.8, 4.6], 30, 9.8, [0.35, 2.1], true)
	_pool("fire", 3, _soft(1.0), 18, 0.75, [0.8, 5.0], 180, -2.0, [0.5, 1.0], false, Color(0.09, 0.085, 0.08, 0.85), 2.0); _pool("smoke", 3, _soft(0.0), 14, 3.6, [0.3, 1.6], 90, -0.7, [0.7, 1.3], false, Color(0.07, 0.07, 0.072, 0.6), 2.6); _pool("embers", 3, spark, 90, 1.1, [3.0, 13.0], 180, 9.8, [0.6, 2.0], true)
	var lm := StandardMaterial3D.new(); lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lm.albedo_color = Color(1.0, 0.8, 0.5, 0.7); lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; lm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; lm.emission_enabled = true; lm.emission = Color(1, 0.7, 0.35); lm.emission_energy_multiplier = 5.0
	for i in 12: var c := CylinderMesh.new(); c.top_radius = 0.003; c.bottom_radius = 0.0016; c.height = 1.0; c.radial_segments = 5; c.rings = 1; c.material = lm; var o := MeshInstance3D.new(); o.mesh = c; o.visible = false; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); _lines.append(o)
	for i in 4: var l := OmniLight3D.new(); l.light_energy = 0.0; l.omni_range = 4.0; l.light_volumetric_fog_energy = 1.0; add_child(l); _lights.append([l, 0.0, 1.0])
	for i in 14: var v := AudioStreamPlayer3D.new(); v.unit_size = 5.0; v.bus = "SFX"; v.max_db = 2.0; add_child(v); _voices.append(v)

var _mark_mesh: Mesh
func _new_mark() -> MeshInstance3D: var o := MeshInstance3D.new(); o.mesh = _mark_mesh; o.visible = false; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.layers = 2; add_child(o); return o

func _streak(col: Color, glow: float, w: float, l: float) -> Mesh:
	var b := BoxMesh.new(); b.size = Vector3(w, l, w); var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.15; if glow > 0.0: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = glow
	b.material = m; return b
static var shapes := {}      # built once and shared: a head shot must not wait for a mesh
## A drop of blood in flight: round in front, drawn out to a thin tail behind. It is turned to fly along +Y.
static func drop_of(col: Color) -> Mesh:
	if shapes.has(col): return shapes[col]
	var line := [Vector2(0, 0.0042), Vector2(0.0021, 0.0034), Vector2(0.0031, 0.0014), Vector2(0.0029, -0.0008), Vector2(0.0019, -0.0040), Vector2(0.0009, -0.0085), Vector2(0, -0.0135)]; var n := 7
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	for i in line.size() - 1:
		for k in n:
			var a := TAU * k / n; var b := TAU * (k + 1) / n; var at := func(p: Vector2, t: float) -> Vector3: return Vector3(p.x * cos(t), p.y, p.x * sin(t))
			var q: Array[Vector3] = [at.call(line[i], a), at.call(line[i], b), at.call(line[i + 1], b), at.call(line[i + 1], a)]
			for t in ([[0, 1, 2], [0, 2, 3]] if i > 0 else [[0, 2, 3]]): for c in t: st.add_vertex(q[c])
	st.generate_normals(); var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.08; m.cull_mode = BaseMaterial3D.CULL_DISABLED; st.set_material(m); shapes[col] = st.commit(); return shapes[col]
## A splinter of bone or stone with sharp edges: the hull of seven uneven points, longest the way it flies (+Y). which: there are eight, no two alike.
static func shard(half: Vector3, mat: Material, which: int) -> Mesh:
	var key := [half, mat, which % 8]
	if shapes.has(key): return shapes[key]
	var P := [Vector3(-0.35, -0.9, 0.1), Vector3(0.5, -0.55, -0.35), Vector3(0.3, -0.35, 0.5), Vector3(-0.55, 0.05, -0.4), Vector3(-0.4, 0.2, 0.45), Vector3(0.55, 0.25, 0.05), Vector3(0.12, 1.0, -0.1)]
	var r := RandomNumberGenerator.new(); r.seed = 40 + which % 8; var long := r.randf_range(0.7, 1.3); var flat := r.randf_range(0.6, 1.3)
	for i in P.size(): P[i] = (P[i] + Vector3(r.randf_range(-0.22, 0.22), r.randf_range(-0.22, 0.22), r.randf_range(-0.22, 0.22))) * Vector3(1.0, long, flat) * half
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in P.size(): for j in range(i + 1, P.size()): for k in range(j + 1, P.size()):      # every three corners with all the others on one side
		var n: Vector3 = (P[j] - P[i]).cross(P[k] - P[i]); var over := 0; var under := 0
		for q in P.size():
			if q in [i, j, k]: continue
			if n.dot(P[q] - P[i]) > 0.0: over += 1
			else: under += 1
		if over > 0 and under > 0: continue
		for c in ([i, j, k] if over > 0 else [i, k, j]): st.add_vertex(P[c])
	st.generate_normals(); st.set_material(mat); shapes[key] = st.commit(); return shapes[key]
func _soft(glow: float) -> Mesh: var q := QuadMesh.new(); q.size = Vector2.ONE; var m := ShaderMaterial.new(); m.shader = load("res://effects/puff.gdshader"); m.set_shader_parameter("glow", glow); q.material = m; return q

func _pool(n: String, many: int, mesh: Mesh, amount: int, life: float, speed: Array, spread: float, fall: float, size: Array, along := false, col := Color.WHITE, grow := 0.0) -> void:
	_pools[n] = []; var m := ParticleProcessMaterial.new(); m.direction = Vector3.UP; m.spread = spread; m.initial_velocity_min = speed[0]; m.initial_velocity_max = speed[1]; m.gravity = Vector3(0, -fall, 0); m.scale_min = size[0]; m.scale_max = size[1]; m.color = col; m.damping_min = 0.5 if grow == 0.0 else 1.5; m.damping_max = 1.5 if grow == 0.0 else 3.5; m.particle_flag_align_y = along
	if not along and grow == 0.0: m.angle_min = -180; m.angle_max = 180; m.angular_velocity_min = -700; m.angular_velocity_max = 700; m.particle_flag_rotate_y = true
	var c := Curve.new(); c.max_value = 4.0
	if grow > 0.0: c.add_point(Vector2(0, 0.5)); c.add_point(Vector2(0.3, grow * 0.75)); c.add_point(Vector2(1, grow))
	else: c.add_point(Vector2(0, 1)); c.add_point(Vector2(0.7, 0.9)); c.add_point(Vector2(1, 0))
	var ct := CurveTexture.new(); ct.curve = c; m.scale_curve = ct
	for i in many: var g := GPUParticles3D.new(); g.process_material = m.duplicate(); g.draw_pass_1 = mesh; g.amount = amount; g.lifetime = life; g.one_shot = true; g.explosiveness = 0.95; g.emitting = false; g.local_coords = false; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.layers = 4 if grow > 0.0 else 2; g.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 7, 8)); add_child(g); _pools[n].append(g)

func throw(n: String, at: Vector3, dir: Vector3, col = null, size := 1.0) -> void:
	var g: GPUParticles3D = _pools[n].pop_front(); _pools[n].append(g); g.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())) if dir.normalized().dot(Vector3.UP) > -0.999 else Basis.from_euler(Vector3(PI, 0, 0)), at); g.amount_ratio = clampf(size, 0.15, 1.0)
	var m: ParticleProcessMaterial = g.process_material; if col != null: m.color = col
	g.visible = true; g.restart(); g.emitting = true

func mark(kind: String, at: Vector3, normal: Vector3, size: float, on: Node3D = null) -> void:
	var o := _marks[_next]; _next = (_next + 1) % MARKS; if not is_instance_valid(o) or o.is_queued_for_deletion(): o = _new_mark(); _marks[(_next + MARKS - 1) % MARKS] = o
	var home: Node = on if on else self
	if o.get_parent() != home: o.reparent(home, false)
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU); var b := Basis.looking_at(-normal, up)
	if kind != "blood" and absf(normal.y) < 0.9 and kind != "wood": b = b.rotated(normal, randf() * TAU)
	o.global_transform = Transform3D(b.scaled_local(Vector3(size, size, 1)), at + normal * (0.003 + 0.0004 * (_next % 9))); o.visible = true
	o.set_instance_shader_parameter("kind", float(KIND[kind])); o.set_instance_shader_parameter("seed", randf()); o.set_instance_shader_parameter("age", 0.0); if kind in ["blood", "pool"]: _fresh.append([o, 0.0]); if _fresh.size() > 30: _fresh.pop_front()

## Blood dragged over the floor from one spot to the next.
func smear(from: Vector3, to: Vector3, wide: float) -> void:
	var l := from.distance_to(to); if l < 0.02: return
	mark("smear", (from + to) * 0.5, Vector3.UP, 1.0); var o := _marks[(_next + MARKS - 1) % MARKS]; o.global_basis = Basis.looking_at(Vector3.DOWN, (to - from) / l) * Basis.from_scale(Vector3(wide, l * 1.7, 1))

func sound(n: String, at: Vector3, loud := 0.0, pitch := 1.0) -> void:
	if not _sounds.has(n): _sounds[n] = load("res://sound/%s.wav" % n)
	var v := _voices[_turn]; _turn = (_turn + 1) % _voices.size(); v.stream = _sounds[n]; v.volume_db = loud + randf_range(-2.0, 1.0); v.pitch_scale = pitch * randf_range(0.86, 1.15); v.global_position = at; v.play()

func load_sounds() -> void:
	for f in DirAccess.get_files_at("res://sound"): var n := f.trim_suffix(".import"); if n.ends_with(".wav") and not _sounds.has(n.get_basename()): _sounds[n.get_basename()] = load("res://sound/" + n)

func light(at: Vector3, col: Color, energy: float, secs: float, reach := 4.0) -> void: var l = _lights.pop_front(); _lights.append(l); l[0].global_position = at; l[0].light_color = col; l[0].light_energy = energy; l[0].omni_range = reach; l[1] = energy; l[2] = secs

func tracer(a: Vector3, b: Vector3) -> void:
	var o: MeshInstance3D = _lines.pop_front(); _lines.append(o); var l := a.distance_to(b); if l < 0.5: return
	var from := a.lerp(b, randf_range(0.02, 0.25)); o.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (from - b).normalized())).scaled_local(Vector3(1, from.distance_to(b), 1)), (from + b) * 0.5); o.visible = true; o.set_meta("t", 0.045)

## A bullet meets something hard.
func hit(material: String, at: Vector3, normal: Vector3, dir: Vector3, size := 1.0, on: Node3D = null) -> void:
	var out := (normal * 0.8 + dir.bounce(normal) * 0.5).normalized(); mark(material, at, normal, randf_range(0.13, 0.18) * lerpf(0.7, 1.3, size * 0.5), on)
	if material == "metal": throw("sparks", at, out, null, size); light(at + normal * 0.1, Color(1.0, 0.65, 0.3), 1.6, 0.07, 2.0); sound("metal%d" % (randi() % 3) if randf() < 0.6 else "ricochet%d" % (randi() % 2), at, -4.0)
	elif material == "wood": throw("splinters", at, out, CHIP.wood, size); throw("dust", at, normal, Color(0.40, 0.31, 0.21, 0.35), size); sound("wood%d" % (randi() % 2), at, -3.0)
	else:
		throw("chips", at, out, CHIP.stone, size); throw("dust", at, normal, Color(0.42, 0.41, 0.39, 0.42), size); if randf() < 0.35: throw("sparks", at, out, null, 0.3)
		sound("stone%d" % (randi() % 3), at, -4.0); if randf() < 0.18: sound("ricochet%d" % (randi() % 2), at, -8.0)

## A bullet goes into a body: spray towards you, mist, and what comes out behind goes on to the wall or floor (wall: from Dockyard.ray).
func blood(at: Vector3, normal: Vector3, dir: Vector3, size: float, wall: Callable) -> void:
	throw("drops", at, (normal * 0.7 - dir * 0.5 + Vector3.UP * 0.2).normalized(), null, 0.45 * size); throw("mist", at, (normal - dir * 0.3).normalized(), null, size); throw("drops", at + dir * 0.12, (dir + Vector3.UP * 0.1).normalized(), null, 0.6 * size); sound("flesh%d" % (randi() % 3), at, -3.0)
	for i in (1 if size < 1.0 else 2):
		var d := (dir + Vector3(randf_range(-0.12, 0.12), randf_range(-0.45, 0.05), randf_range(-0.12, 0.12))).normalized(); var w: Dictionary = wall.call(at + dir * 0.2, d, 4.0)
		if not w.is_empty(): mark("blood", w.position, w.normal, randf_range(0.25, 0.5) * clampf(1.2 - w.distance * 0.12, 0.5, 1.0) * (0.7 + 0.3 * size))

func explode(at: Vector3, size := 1.0) -> void:
	throw("fire", at, Vector3.UP, null, size); throw("smoke", at + Vector3.UP * 0.2, Vector3.UP, null, size); throw("embers", at, Vector3.UP, null, size); throw("chips", at, Vector3.UP, CHIP.stone, 1.0); light(at + Vector3.UP * 0.4, Color(1.0, 0.62, 0.28), 26.0 * size, 0.45, 6.0 + 5.0 * size); sound("blast", at, 4.0 * size)
	if at.y < 1.2: mark("scorch", Vector3(at.x, 0, at.z), Vector3.UP, 2.6 * size)

func step(dt: float, pace := 1.0) -> void:
	for o in _lines: if o.visible: o.set_meta("t", o.get_meta("t") - dt); if o.get_meta("t") <= 0.0: o.visible = false
	for l in _lights: if l[0].light_energy > 0.0: l[0].light_energy = maxf(0.0, l[0].light_energy - l[1] * dt / l[2])
	for f in _fresh: f[1] += dt; if is_instance_valid(f[0]): f[0].set_instance_shader_parameter("age", f[1])
	_fresh = _fresh.filter(func(f): return f[1] < 12.0 and is_instance_valid(f[0]))
	for n in _pools: for g in _pools[n]: g.speed_scale = maxf(0.001, pace)

func clear() -> void:   # a mark on something that has since broken went with it
	for i in _marks.size():
		if not is_instance_valid(_marks[i]) or _marks[i].is_queued_for_deletion(): _marks[i] = _new_mark()
		elif _marks[i].get_parent() != self: _marks[i].reparent(self, false)
		_marks[i].visible = false
	_fresh.clear()
	for n in _pools: for g: GPUParticles3D in _pools[n]: g.emitting = false; g.visible = false      # whatever still hangs in the air: smoke stays for seconds
	for l in _lines: l.visible = false
