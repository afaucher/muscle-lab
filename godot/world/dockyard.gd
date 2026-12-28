class_name Dockyard
extends Node3D
## An abandoned loading hall under a dock, built in code when it enters the scene. The player stands at (0, 1.55, 4.3) looking along -Z.
## Everything here is on render layer 2 only, so a light with cull_mask 1 lights the demons and not the hall.

@export_enum("low", "high") var quality := "high":
	set(v):
		quality = v
		if env: _set_quality()

## The lighting of the first version: a key, a rim and three lights on the demons alone, none of them with a lamp to come from.
@export var staged := false:
	set(v):
		staged = v
		if env: _set_quality()

## Solid things a demon can hide behind: {position (on the floor), size, yaw, material}. size is already the box around it in world axes.
var covers: Array[Dictionary] = []

const HALL := AABB(Vector3(-7.2, 0, -22.0), Vector3(14.4, 4.2, 30.0))
const COL_X := [-3.0, 3.5]
const COL_Z := [4.9, -0.3, -5.5, -10.7, -15.9]
const COL := 0.82
const BLOCK := AABB(Vector3(-7.2, 0, -12.6), Vector3(3.5, 4.2, 5.4))   # the walled-off corner on the left, with the first shutter

## Four halls make the ring. Same columns, other things standing about, other light.
var variant := 0
const NAMES := ["Loading hall", "Pump hall", "Cold store", "Boiler hall"]
const TINT := [[Color(1.0, 0.89, 0.77), Color(0.72, 0.90, 1.0), Color(0.050, 0.060, 0.065)], [Color(0.93, 1.0, 0.78), Color(0.70, 1.0, 0.72), Color(0.044, 0.064, 0.050)], [Color(0.80, 0.90, 1.0), Color(0.55, 0.75, 1.0), Color(0.040, 0.055, 0.078)], [Color(1.0, 0.78, 0.55), Color(1.0, 0.74, 0.44), Color(0.074, 0.055, 0.040)]]
const EXIT := Vector3(7.2, 0, -13.4)      # the door to the next hall, in the right-hand wall
const ENTRY := Vector3(0, 0, 8.0)         # the door you come in by
const CRATES := [
	[],
	[[Vector3(1.45, 0, -5.0), 0.2, Vector3(1.2, 1.15, 1.15)], [Vector3(1.5, 1.165, -5.05), -0.2, Vector3(0.85, 0.8, 0.8)], [Vector3(-2.1, 0, -2.7), 0.3, Vector3(1.0, 0.9, 0.95)], [Vector3(-6.2, 0, -2.2), 0.1, Vector3(1.1, 1.1, 1.1)], [Vector3(5.7, 0, -8.6), 0.2, Vector3(1.2, 1.2, 1.1)], [Vector3(-0.6, 0, -13.6), 0.4, Vector3(1.2, 1.15, 1.2)], [Vector3(-0.65, 1.165, -13.6), 0.1, Vector3(0.9, 0.85, 0.9)]],
	[[Vector3(-0.9, 0, -6.6), -0.1, Vector3(1.3, 1.2, 1.2)], [Vector3(-0.95, 1.215, -6.6), 0.15, Vector3(1.0, 0.9, 0.95)], [Vector3(1.9, 0, -1.9), 0.25, Vector3(0.9, 0.85, 0.9)], [Vector3(2.0, 0, -9.0), -0.3, Vector3(1.2, 1.1, 1.1)], [Vector3(2.05, 1.115, -9.0), -0.1, Vector3(0.9, 0.85, 0.85)], [Vector3(-6.3, 0, -4.4), 0.0, Vector3(1.0, 1.0, 1.0)], [Vector3(5.9, 0, -2.5), 0.3, Vector3(1.1, 1.0, 1.1)]],
	[[Vector3(0.9, 0, -3.9), 0.1, Vector3(1.1, 1.1, 1.1)], [Vector3(0.95, 1.115, -3.9), 0.3, Vector3(0.8, 0.8, 0.8)], [Vector3(-1.9, 0, -8.4), -0.2, Vector3(1.2, 1.15, 1.2)], [Vector3(-1.9, 1.165, -8.4), 0.0, Vector3(0.9, 0.85, 0.9)], [Vector3(5.6, 0, -6.4), 0.2, Vector3(1.2, 1.2, 1.2)], [Vector3(-5.6, 0, -1.2), 0.5, Vector3(1.0, 0.95, 1.0)]]]
## What you get down behind: low, and with gaps, so it stops most things and not everything. It stands left of where you stop, so they can still come at you on the right.
const SHELTER := Vector3(-0.8, 0, 2.95)
func _shelter(k: DockKit) -> void:
	var crate := func(at: Vector3, turn: float, s: Vector3) -> void: var x := DockKit.at(SHELTER + at, turn); DockProps.crate(k, x, s); solid(x * DockKit.at(Vector3(0, s.y * 0.5, 0)), s, "wood", at.y == 0.0)
	var drum := func(at: Vector3, col: Color) -> void: DockProps.drum(k, DockKit.at(SHELTER + at, k.rng.randf() * TAU), col, 0.45); solid(DockKit.at(SHELTER + at + Vector3(0, 0.44, 0)), Vector3(0.59, 0.88, 0.59), "metal", true, true)
	match variant:
		0: var x := DockKit.at(SHELTER, 0.07); DockProps.barrier(k, x, 1.4); solid(x * DockKit.at(Vector3(0, 0.455, 0)), Vector3(1.4, 0.91, 0.4), "stone", true)
		1: drum.call(Vector3(-0.36, 0, 0), DockProps.BLUE); drum.call(Vector3(0.36, 0, 0.05), Color(0.24, 0.07, 0.045))
		2: crate.call(Vector3(-0.32, 0, 0), 0.08, Vector3(0.75, 0.88, 0.6)); crate.call(Vector3(0.42, 0, 0.04), -0.15, Vector3(0.6, 0.66, 0.55))
		3: crate.call(Vector3(0.28, 0, 0), -0.06, Vector3(0.8, 0.86, 0.6)); drum.call(Vector3(-0.5, 0, 0.04), Color(0.1, 0.16, 0.1))

const DRUMS := [[], [Vector3(-0.2, 0, -8.0), Vector3(-0.75, 0, -8.35), Vector3(5.0, 0, -3.2), Vector3(5.6, 0, -3.5), Vector3(-4.6, 0, -4.6), Vector3(2.6, 0, -8.6)], [Vector3(-4.5, 0, -1.9), Vector3(-5.1, 0, -2.2), Vector3(4.9, 0, -7.4), Vector3(0.4, 0, -11.6)], [Vector3(-3.9, 0, -3.5), Vector3(-4.4, 0, -4.0), Vector3(2.7, 0, -7.4), Vector3(2.3, 0, -7.9), Vector3(5.2, 0, -10.0), Vector3(-0.3, 0, -12.0)]]
const BARRIERS := [[], [[Vector3(3.0, 0, -11.9), 1.2], [Vector3(-2.6, 0, -11.4), 0.1]], [[Vector3(-1.4, 0, -3.3), 0.08], [Vector3(4.6, 0, -10.4), 0.2]], [[Vector3(-1.6, 0, -4.9), -0.12], [Vector3(1.0, 0, -9.6), 0.1]]]

var env: Environment
var shared_world := false      # the game keeps all four halls and shows one: then the air belongs to it
var more := []      # the passages that hang on this hall, for bullets
var solids: Array[Dictionary] = []
var _tubes := []   # {light, base, group}
var _glow := {}    # emissive materials, by group
var _red := []; var _ground: ShaderMaterial; var _beacon: SpotLight3D; var _lamp_dir: PackedVector4Array; var _probe: ReflectionProbe; var _smoke: MultiMeshInstance3D; var _steam: MultiMeshInstance3D; var _rain: MultiMeshInstance3D; var _second: Array[Light3D] = []; var _on_demons := []; var _floods := []; var _staged := []; var _t := 0.0

func _ready() -> void:
	var k := DockKit.new(); k.rng.seed = 20 + variant * 7
	_shell(k); _columns(k); _overhead(k); _things(k); _lamps(k)
	var mats := {}
	for m in ["concrete", "ground", "metal", "wood"]: var s := ShaderMaterial.new(); s.shader = load("res://world/%s.gdshader" % m); s.set_shader_parameter("tex", DockKit.noise()); mats[m] = s
	for g in _glow: mats[g] = _glow[g]
	k.build(self, mats, 2); _ground = mats.ground; _ground.set_shader_parameter("lamp_dir", _lamp_dir); _ground.set_shader_parameter("col_x", Vector2(COL_X[0], COL_X[1])); _ground.set_shader_parameter("col_z", PackedFloat32Array(COL_Z)); (get_node("Ground") as MeshInstance3D).layers = 8; _air(); _environment(); _lights(); _set_quality()
	for l in find_children("*", "Light3D", true, false): l.light_cull_mask &= ~16      # the passages have their own lamps

func _process(dt: float) -> void:
	_t += dt
	for g in ["tube_a", "tube_b"]:   # failing tubes: long steady stretches, then a stutter
		var s := 0.37 if g == "tube_a" else 0.0; var slow := fmod(_t * 0.21 + s, 1.0); var on := 1.0
		if slow > 0.8: on = 0.12 if fmod(sin(floor(_t * 23.0) * 12.9898 + s) * 43758.5453, 1.0) > 0.05 else 1.0
		_glow[g].emission_energy_multiplier = 7.0 * on
		for q in _tubes: if q.group == g: q.light.light_energy = q.base * on
	var beat := 0.55 + 0.45 * sin(_t * 3.4); _glow.red.emission_energy_multiplier = 1.5 + 4.0 * beat
	for l in _red: l.light_energy = 0.35 + 1.5 * beat
	var at := PackedVector4Array(); for i in TUBES.size(): at.append(Vector4(TUBES[i][0].x, TUBES[i][0].y - 0.055, TUBES[i][0].z, _glow[TUBES[i][3]].emission_energy_multiplier))
	_ground.set_shader_parameter("lamp_at", at); at = PackedVector4Array(); for q in REDS: var p: Vector3 = q[0] + Basis(Vector3.UP, q[1]) * Vector3(0, 0, 0.11); at.append(Vector4(p.x, p.y, p.z, _glow.red.emission_energy_multiplier))
	_ground.set_shader_parameter("red_at", at)
	if _beacon: _beacon.rotation.y = _t * 2.6

# ---- the building

func solid(x: Transform3D, size: Vector3, mat: String, cover := false, round_ := false) -> void:
	solids.append({inv = x.affine_inverse(), x = x, hs = size * 0.5, material = mat, round = round_})
	if not cover: return
	var b := x.basis; var s := Vector3.ZERO
	for i in 3: s[i] = absf(b.x[i]) * size.x + absf(b.y[i]) * size.y + absf(b.z[i]) * size.z
	covers.append({position = Vector3(x.origin.x, 0, x.origin.z), size = Vector3(s.x, x.origin.y + s.y * 0.5, s.z), yaw = b.get_euler().y, material = mat})

func _slab(k: DockKit, a: Vector3, b: Vector3, kind: float, bevel := 0.02) -> void:   # concrete between two corners, also stops bullets
	var x := DockKit.at((a + b) * 0.5); k.box("concrete", x, b - a, bevel, Color.WHITE, kind); solid(x, b - a, "stone")

func _shell(k: DockKit) -> void:
	var h := HALL; var e := h.end; var p := h.position; var t := 0.4
	var fl := k.buf("ground"); var id := []
	for c in [Vector3(p.x - 3, 0, p.z - 6), Vector3(e.x + 3, 0, p.z - 6), Vector3(e.x + 3, 0, e.z), Vector3(p.x - 3, 0, e.z)]: id.append(fl.vert(c, Vector3.UP, Vector3.RIGHT, Vector2(c.x, c.z), Color.WHITE, c, 0.0, Vector3.ONE * 50.0, 0.0, -1.0))
	fl.quad(id[0], id[1], id[2], id[3])
	k.box("concrete", DockKit.at(Vector3(0, e.y + t * 0.5, p.z + h.size.z * 0.5)), Vector3(h.size.x + 1, t, h.size.z + 1), 0.0, Color.WHITE, 3.0)
	_slab(k, Vector3(p.x - t, 0, p.z), Vector3(p.x, e.y, e.z), 2.0)   # left wall
	# right wall with two door openings
	var z := e.z
	for d in [-7.6, -13.4]: _slab(k, Vector3(e.x, 0, d + 0.57), Vector3(e.x + t, e.y, z), 2.0); _slab(k, Vector3(e.x, 2.19, d - 0.57), Vector3(e.x + t, e.y, d + 0.57), 3.0); z = d - 0.57; if d > -10.0: DockProps.door(k, DockKit.at(Vector3(e.x + 0.1, 0, d), -PI * 0.5), 1.25)
	_slab(k, Vector3(e.x, 0, p.z), Vector3(e.x + t, e.y, z), 2.0); _slab(k, Vector3(e.x + 1.8, 0, -9.5), Vector3(e.x + 2.0, e.y, -6.0), 2.0)   # and a passage behind
	# far wall with a wide half open shutter and light behind it
	_slab(k, Vector3(p.x, 0, p.z - t), Vector3(-1.6, e.y, p.z), 2.0); _slab(k, Vector3(2.4, 0, p.z - t), Vector3(e.x, e.y, p.z), 2.0); _slab(k, Vector3(-1.6, 3.2, p.z - t), Vector3(2.4, e.y, p.z), 3.0)
	DockProps.shutter(k, DockKit.at(Vector3(0.4, 0, p.z - 0.1)), 4.0, 3.2, 1.9); solid(DockKit.at(Vector3(0.4, 2.55, p.z - 0.1)), Vector3(4.0, 1.3, 0.08), "metal")
	k.box("concrete", DockKit.at(Vector3(0.4, 2.0, p.z - 5.0)), Vector3(14, 6, 0.2), 0.0, Color.WHITE, 0.0)
	_slab(k, Vector3(p.x, 0, e.z), Vector3(-0.57, e.y, e.z + t), 2.0); _slab(k, Vector3(0.57, 0, e.z), Vector3(e.x, e.y, e.z + t), 2.0); _slab(k, Vector3(-0.57, 2.19, e.z), Vector3(0.57, e.y, e.z + t), 3.0); for q in [Vector3(0, 1.1, e.z + 0.2), Vector3(e.x + 0.2, 1.1, EXIT.z)]: solid(DockKit.at(q, 0.0 if q.x < 1.0 else PI * 0.5), Vector3(1.14, 2.2, 0.2), "metal"); solids[-1].door = true   # where the passages join on: shut to demons and loose things
	# the walled-off corner
	var b := BLOCK; var f := b.end.z; var s0 := -6.75; var s1 := -4.15
	_slab(k, Vector3(b.position.x, 0, f - 0.3), Vector3(s0, e.y, f), 2.0); _slab(k, Vector3(s1, 0, f - 0.3), Vector3(b.end.x, e.y, f), 2.0); _slab(k, Vector3(s0, 2.75, f - 0.3), Vector3(s1, e.y, f), 3.0)
	_slab(k, Vector3(b.end.x - 0.3, 0, b.position.z), Vector3(b.end.x, e.y, f - 0.3), 2.0); _slab(k, Vector3(b.position.x, 0, b.position.z), Vector3(b.end.x, e.y, b.position.z + 0.3), 2.0)
	DockProps.shutter(k, DockKit.at(Vector3((s0 + s1) * 0.5, 0, f - 0.14)), s1 - s0, 2.75, 0.0); solid(DockKit.at(Vector3((s0 + s1) * 0.5, 1.37, f - 0.14)), Vector3(s1 - s0, 2.75, 0.08), "metal")
	# a second shutter in the left wall, near the player
	DockProps.shutter(k, DockKit.at(Vector3(p.x + 0.02, 0, -3.1), PI * 0.5), 2.9, 2.75, 0.35); solid(DockKit.at(Vector3(p.x + 0.05, 1.4, -3.1), PI * 0.5), Vector3(2.9, 2.8, 0.1), "metal")

func _columns(k: DockKit) -> void:
	for z in COL_Z:
		for cx in COL_X:
			var x := DockKit.at(Vector3(cx, 2.1, z)); k.box("concrete", x, Vector3(COL, 4.24, COL), 0.022, Color.WHITE, 1.0); solid(x, Vector3(COL, 4.2, COL), "stone", z < 4.0)
			k.box("concrete", DockKit.at(Vector3(cx, 3.42, z)), Vector3(COL + 0.16, 0.16, COL + 0.16), 0.05, Color.WHITE, 0.0)   # collar under the beams

func _overhead(k: DockKit) -> void:
	for z in COL_Z: _slab(k, Vector3(-7.2, 3.5, z - 0.27), Vector3(7.2, 4.25, z + 0.27), 3.0, 0.03)
	for cx in COL_X: _slab(k, Vector3(cx - 0.2, 3.7, -22), Vector3(cx + 0.2, 4.25, 8), 3.0, 0.03)
	for i in 5: _slab(k, Vector3(-7.2, 3.92, -2.9 - 5.2 * i + 2.6 - 0.1 - 2.6), Vector3(7.2, 4.25, -2.9 - 5.2 * i + 0.1), 3.0, 0.02)   # lighter ribs between
	var iron := Color(0.16, 0.17, 0.17, 0.5)
	# pipes along the hall
	for q in [[-0.75, 3.28, 0.085, Color(0.15, 0.17, 0.17, 0.55)], [-0.50, 3.33, 0.05, Color(0.30, 0.09, 0.06, 0.45)], [-0.33, 3.34, 0.03, iron], [5.9, 3.25, 0.11, Color(0.2, 0.22, 0.21, 0.5)], [6.25, 3.32, 0.055, iron], [-5.9, 3.3, 0.07, iron], [-5.68, 3.34, 0.035, iron]]:
		var end := -21.9 if q[0] > -5.0 else -7.0
		k.tube("metal", DockKit.at(Vector3.ZERO), PackedVector3Array([Vector3(q[0], q[1], 7.9), Vector3(q[0], q[1], end)]), q[2], 14, q[3])
		var z := 6.0
		while z > end: k.lathe("metal", DockKit.at(Vector3(q[0], q[1], z), 0, PI * 0.5), [Vector2(q[2], -0.035), Vector2(q[2] * 1.22 + 0.004, -0.035), Vector2(q[2] * 1.22 + 0.004, 0.035), Vector2(q[2], 0.035)], 14, Color(q[3], 0.62)); z -= 2.6
	for z in [3.0, 0.6, -2.0, -4.4, -7.2, -9.8, -12.4, -15.0, -18.0]:
		for q in [[-0.55, 0.62, 3.17], [6.06, 0.62, 3.12], [1.9, 0.9, 3.38]]:   # hangers
			if q[0] < 0.0 or q[0] > 5.0 or z > -14.0:
				k.box("metal", DockKit.at(Vector3(q[0], q[2], z)), Vector3(q[1], 0.03, 0.045), 0.003, iron)
				for s in [-1.0, 1.0]: k.tube("metal", DockKit.at(Vector3(q[0] + s * q[1] * 0.46, q[2], z)), PackedVector3Array([Vector3.ZERO, Vector3(0, 0.95, 0)]), 0.006, 5, iron)
	# cable ladder over the right aisle
	for s in [-1.0, 1.0]: k.box("metal", DockKit.at(Vector3(1.9 + s * 0.36, 3.43, -5.0)), Vector3(0.02, 0.075, 18.0), 0.003, iron)
	for i in 50: k.box("metal", DockKit.at(Vector3(1.9, 3.42, 3.8 - i * 0.36)), Vector3(0.71, 0.02, 0.035), 0.002, iron)
	for i in 7: var o := -0.27 + i * 0.09; var pts := []; for j in 16: pts.append(Vector3(1.9 + o + k.rng.randf_range(-0.015, 0.015), 3.45 + 0.012 * (i % 3), 3.9 - j * 1.2)); k.tube("metal", DockKit.at(Vector3.ZERO), PackedVector3Array(pts), k.rng.randf_range(0.011, 0.022), 6, Color(0.035, 0.035, 0.04, 0.1))
	# a pipe that crosses the hall, turns down a column and leaks, and loose cables
	k.tube("metal", DockKit.at(Vector3.ZERO), DockKit.bend([Vector3(7.1, 3.02, -3.9), Vector3(4.12, 3.02, -3.9), Vector3(4.12, 3.02, -5.3), Vector3(4.12, 0.3, -5.3), Vector3(4.6, 0.3, -5.3), Vector3(4.6, -0.1, -5.3)], 0.14), 0.06, 14, Color(0.13, 0.2, 0.2, 0.55))
	for y in [0.9, 2.2]: k.box("metal", DockKit.at(Vector3(4.02, y, -5.3)), Vector3(0.22, 0.05, 0.17), 0.004, iron)
	for q in [[Vector3(-3.0, 3.5, -0.75), Vector3(-0.8, 3.2, -0.75), 0.35], [Vector3(1.6, 3.4, -3.2), Vector3(3.4, 3.5, -5.2), 0.5], [Vector3(-2.6, 3.5, -5.9), Vector3(1.6, 3.4, -6.4), 0.4], [Vector3(3.9, 3.5, -0.4), Vector3(7.1, 3.4, -1.6), 0.45]]:
		var pts := PackedVector3Array(); for j in 13: var f := j / 12.0; pts.append(q[0].lerp(q[1], f) - Vector3(0, q[2] * 4.0 * f * (1.0 - f), 0))
		k.tube("metal", DockKit.at(Vector3.ZERO), pts, 0.011, 6, Color(0.03, 0.03, 0.035, 0.05))

func _first_things(k: DockKit) -> void:
	# crates: {place, turn, size}. The first ones stand in the open and are cover
	for q in [[Vector3(-1.55, 0, -4.7), 0.12, Vector3(1.25, 1.2, 1.2)], [Vector3(-1.68, 1.215, -4.78), -0.14, Vector3(0.82, 0.8, 0.82)], [Vector3(2.15, 0, -3.1), -0.32, Vector3(1.0, 0.92, 0.9)], [Vector3(-6.2, 0, -5.9), 0.08, Vector3(1.1, 1.05, 1.1)], [Vector3(-6.3, 1.06, -5.95), 0.4, Vector3(0.7, 0.62, 0.7)], [Vector3(-5.1, 0, -6.35), -0.1, Vector3(0.8, 0.75, 0.8)], [Vector3(5.6, 0, -11.6), 0.2, Vector3(1.3, 1.25, 1.2)], [Vector3(-1.9, 0, -13.2), 0.5, Vector3(1.2, 1.15, 1.2)]]:
		var x := DockKit.at(q[0], q[1]); DockProps.crate(k, x, q[2]); solid(x * DockKit.at(Vector3(0, q[2].y * 0.5, 0)), q[2], "wood", q[0].y == 0.0)
		if q[0].y > 0.0: covers[-1].size.y = q[0].y + q[2].y   # stacked: the pair is one tall cover
	for q in [[Vector3(5.0, 0, -4.7), DockProps.BLUE, 0.42], [Vector3(5.65, 0, -5.0), Color(0.05, 0.16, 0.27), 0.36], [Vector3(5.3, 0, -5.45), Color(0.24, 0.07, 0.045), 0.5], [Vector3(1.35, 0, -11.4), DockProps.BLUE, 0.4], [Vector3(2.0, 0, -11.7), Color(0.05, 0.15, 0.25), 0.5], [Vector3(-4.35, 0, -1.6), Color(0.06, 0.15, 0.24), 0.48], [Vector3(6.2, 0, -9.6), DockProps.BLUE, 0.45]]:
		var x := DockKit.at(q[0], k.rng.randf() * TAU); DockProps.drum(k, x, q[1], q[2]); solid(DockKit.at(q[0] + Vector3(0, 0.44, 0)), Vector3(0.59, 0.88, 0.59), "metal", true, true)
	var fallen := DockKit.at(Vector3(4.75, 0.295, -6.75), 0.5, PI * 0.5); DockProps.drum(k, fallen, Color(0.05, 0.14, 0.24), 0.55); solid(fallen * DockKit.at(Vector3(0, 0.44, 0)), Vector3(0.59, 0.88, 0.59), "metal", true, true)
	for q in [[Vector3(0.55, 0, -8.3), 0.10], [Vector3(-1.5, 0, -16.8), -0.2]]: var x := DockKit.at(q[0], q[1]); DockProps.barrier(k, x); solid(x * DockKit.at(Vector3(0, 0.455, 0)), Vector3(1.9, 0.91, 0.4), "stone", true)

func _things(k: DockKit) -> void:
	_shelter(k)
	if variant > 0:
		for q in CRATES[variant]:
			var x := DockKit.at(q[0], q[1]); DockProps.crate(k, x, q[2]); solid(x * DockKit.at(Vector3(0, q[2].y * 0.5, 0)), q[2], "wood", q[0].y == 0.0)
			if q[0].y > 0.0: covers[-1].size.y = q[0].y + q[2].y
		for q in DRUMS[variant]: DockProps.drum(k, DockKit.at(q, k.rng.randf() * TAU), [DockProps.BLUE, Color(0.24, 0.07, 0.045), Color(0.1, 0.16, 0.1), Color(0.3, 0.22, 0.05)][k.rng.randi() % 4], k.rng.randf_range(0.36, 0.52)); solid(DockKit.at(q + Vector3(0, 0.44, 0)), Vector3(0.59, 0.88, 0.59), "metal", true, true)
		for q in BARRIERS[variant]: var x := DockKit.at(q[0], q[1]); DockProps.barrier(k, x); solid(x * DockKit.at(Vector3(0, 0.455, 0)), Vector3(1.9, 0.91, 0.4), "stone", true)
	else: _first_things(k)
	DockProps.pallet(k, DockKit.at(Vector3(5.3, 0, -8.8), 0.25)); DockProps.pallet(k, DockKit.at(Vector3(5.33, 0.143, -8.78), 0.33)); DockProps.pallet(k, DockKit.at(Vector3(-5.4, 0, -4.5), 1.4)); DockProps.pallet(k, DockKit.at(Vector3(6.85, 0.62, -1.4), PI * 0.5, 0, 1.33))
	DockProps.cabinet(k, DockKit.at(Vector3(3.5 - 0.41, 1.55, -5.55), -PI * 0.5), Vector3(0.42, 0.62, 0.17)); DockProps.cabinet(k, DockKit.at(Vector3(7.2, 1.5, -4.9), -PI * 0.5), Vector3(0.7, 1.0, 0.22)); DockProps.cabinet(k, DockKit.at(Vector3(7.2, 1.6, -5.75), -PI * 0.5), Vector3(0.42, 0.5, 0.18), Color(0.4, 0.12, 0.06, 0.3))
	DockProps.cabinet(k, DockKit.at(Vector3(-3.95, 1.45, -7.2)), Vector3(0.3, 0.42, 0.14), Color(0.42, 0.1, 0.06, 0.3))
	for y in [2.9, 3.0, 3.1]: k.tube("metal", DockKit.at(Vector3.ZERO), DockKit.bend([Vector3(7.12, 2.0, -4.7 - (y - 2.9) * 4.0), Vector3(7.12, y, -4.7 - (y - 2.9) * 4.0), Vector3(7.12, y, 6.0)], 0.08), 0.014, 6, Color(0.25, 0.26, 0.26, 0.4), 1.0)
	DockProps.litter(k, 150, Rect2(-7.0, -20.0, 14.0, 24.0), func(p: Vector3) -> bool: return BLOCK.has_point(p + Vector3(0, 1, 0)))
	for q in [Vector3(-3.0, 0, 0.3), Vector3(3.5, 0, 0.35), Vector3(-2.4, 0, -5.4), Vector3(6.9, 0, -6.5)]: DockProps.litter(k, 9, Rect2(q.x - 0.7, q.z - 0.5, 1.4, 1.0), func(_p: Vector3) -> bool: return false)

# where the tubes hang: middle, turn, tilt, group, strength of its light
const TUBES := [
	[Vector3(1.15, 3.05, -1.0), 1.15, -0.42, "tube_b", 2.6], [Vector3(-5.0, 3.0, -3.6), 0.12, 0.0, "tube", 2.6], [Vector3(-1.35, 3.0, -7.6), 0.05, 0.05, "tube", 2.6], [Vector3(2.4, 3.02, -7.3), 1.45, 0.0, "tube", 2.4],
	[Vector3(5.3, 3.0, -8.0), 1.57, 0.0, "tube_a", 2.2], [Vector3(0.6, 3.0, -13.2), 1.5, 0.0, "tube", 2.8], [Vector3(-5.0, 3.0, -14.6), 0.1, 0.0, "tube", 2.4], [Vector3(0.7, 3.0, -18.8), 0.0, 0.0, "tube", 2.4], [Vector3(0.6, 3.05, 3.0), 1.57, 0.0, "tube", 1.6]]
const REDS := [[Vector3(3.5 - 0.41, 2.55, -0.3), -PI * 0.5], [Vector3(3.5, 2.55, -5.5 + 0.41), 0.0], [Vector3(7.2, 2.6, -6.6), -PI * 0.5], [Vector3(-3.5, 2.65, -7.2), 0.0], [Vector3(-2.5, 2.7, -22.0), 0.0]]

## Work lights somebody bolted up: where, what they point at, what they are fixed to, colour (warm or cold), energy, angle
const FLOODS := [
	[Vector3(-2.42, 2.62, 0.02), Vector3(1.1, 0.55, -4.4), Vector3(-2.59, 2.62, -0.12), "warm", 11.0, 52],
	[Vector3(2.93, 2.72, -5.28), Vector3(-0.7, 0.75, 0.6), Vector3(3.09, 2.72, -5.42), "cold", 5.0, 46],
	[Vector3(1.6, 3.4, -12.6), Vector3(0.1, 0.7, 0.5), Vector3(1.6, 4.1, -12.9), "cold", 7.5, 40]]

func _lamps(k: DockKit) -> void:
	for g in [["warm", Color(1.0, 0.84, 0.62), 9.0], ["cold", Color(0.72, 0.87, 1.0), 7.0]]: var m := StandardMaterial3D.new(); m.albedo_color = Color(0.03, 0.03, 0.03); m.emission_enabled = true; m.emission = g[1]; m.emission_energy_multiplier = g[2]; m.roughness = 0.15; _glow[g[0]] = m
	for q in FLOODS: DockProps.flood(k, Transform3D(Basis.looking_at(q[1] - q[0]), q[0]), q[3], q[2])
	for g in [["tube", Color(0.80, 0.93, 1.0), 7.0], ["tube_a", Color(0.80, 0.93, 1.0), 7.0], ["tube_b", Color(0.84, 0.95, 1.0), 7.0], ["red", Color(1.0, 0.07, 0.02), 5.0]]:
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.02, 0.02, 0.02) if g[0] != "red" else Color(0.3, 0.01, 0.005); m.emission_enabled = true; m.emission = g[1]; m.emission_energy_multiplier = g[2]; m.roughness = 0.2; _glow[g[0]] = m
	for q in TUBES:
		var x := DockKit.at(q[0], q[1], 0.0, q[2]); DockProps.tube_light(k, x, q[3])
		for s in [-1.0, 1.0]:
			if q[2] < -0.2 and s < 0.0:   # this end has come off and trails its wire
				k.tube("metal", DockKit.at(Vector3.ZERO), DockKit.bend([x * Vector3(s * 0.62, 0.03, 0), x * Vector3(s * 0.72, 0.12, 0.05), q[0] + Vector3(-0.35, 0.6, 0.1), Vector3(q[0].x - 0.1, 4.2, q[0].z)], 0.15), 0.007, 5, Color(0.05, 0.05, 0.05, 0.1)); continue
			var a: Vector3 = x * Vector3(s * 0.5, 0.02, 0); k.tube("metal", DockKit.at(Vector3.ZERO), PackedVector3Array([a, Vector3(a.x, 4.2, a.z)]), 0.005, 5, Color(0.2, 0.2, 0.2, 0.3), 1.0)
	var dir := PackedVector4Array(); for q in TUBES: var v := DockKit.at(Vector3.ZERO, q[1], 0.0, q[2]) * Vector3(0.61, 0, 0); dir.append(Vector4(v.x, v.y, v.z, 0))
	_lamp_dir = dir
	for q in REDS: DockProps.red_lamp(k, DockKit.at(q[0], q[1]))

# ---- light and air

func _environment() -> void:
	env = Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.010, 0.013, 0.016); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.58, 0.66, 0.70); env.ambient_light_energy = 0.17
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.15; env.ssao_radius = 0.3; env.ssao_intensity = 3.0; env.ssao_power = 1.6; env.ssao_detail = 0.8; env.ssao_light_affect = 0.55; env.ssil_radius = 1.4; env.ssil_intensity = 1.4; env.glow_enabled = true; env.glow_intensity = 0.45; env.glow_hdr_threshold = 1.4
	env.fog_enabled = true; env.fog_light_color = TINT[variant][2]; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_depth_begin = 5.0; env.fog_depth_end = 40.0; env.fog_depth_curve = 1.4; env.fog_density = 0.85
	env.volumetric_fog_density = 0.010; env.volumetric_fog_albedo = Color(0.75, 0.85, 0.9); env.volumetric_fog_length = 26.0; env.volumetric_fog_anisotropy = 0.35; env.volumetric_fog_ambient_inject = 0.3
	env.ssr_max_steps = 48; env.ssr_fade_in = 0.1; env.ssr_fade_out = 2.0; env.ssr_depth_tolerance = 0.25
	if not shared_world: var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	_probe = ReflectionProbe.new(); _probe.position = Vector3(0, 2.1, -6.8); _probe.size = Vector3(14.4, 4.3, 30.4); _probe.origin_offset = Vector3(0, -0.4, 6.4); _probe.box_projection = true; _probe.interior = true; _probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; _probe.cull_mask = 10; _probe.reflection_mask = 0xFFFFF & ~8; _probe.update_mode = ReflectionProbe.UPDATE_ONCE; _probe.max_distance = 40.0; add_child(_probe)

func _spot(at: Vector3, to: Vector3, col: Color, energy: float, angle: float, reach: float, shadow := false, fall := 1.0) -> SpotLight3D:
	var l := SpotLight3D.new(); add_child(l); l.look_at_from_position(at, to, Vector3.UP if absf((to - at).normalized().y) < 0.99 else Vector3.RIGHT); l.light_color = col; l.light_energy = energy; l.spot_angle = angle; l.spot_range = reach; l.spot_attenuation = fall; l.spot_angle_attenuation = 0.8; l.shadow_enabled = shadow; l.shadow_bias = 0.03; return l

func _lights() -> void:
	# What there is now: light only comes out of lamps you can see. The lights of the first version, which had no lamp or reached only the demons, are kept to compare with (`staged`).
	for q in FLOODS:
		var l := _spot(q[0] + (q[1] - q[0]).normalized() * 0.06, q[1], TINT[variant][0].lerp(Color(1.0, 0.72, 0.42), 0.55) if q[3] == "warm" else Color(0.62, 0.82, 1.0), q[4], q[5], 20, true, 0.75); l.light_size = 0.09; l.light_volumetric_fog_energy = 0.9; l.light_specular = 0.7 if q[3] == "warm" else 0.18; _second.append(l); _floods.append(l)
	# (staged) 1. warm key over the player's shoulder: the light the demons are read by
	var key := _spot(Vector3(-1.7, 3.35, 5.4), Vector3(0.35, 0.9, -2.0), TINT[variant][0], 5.4, 47, 24, true, 0.7); key.light_size = 0.06; key.light_volumetric_fog_energy = 0.15
	# (staged) 2. cold light from deep in the hall: rims on the demons, long shadows towards the player
	var rim := _spot(Vector3(1.6, 3.4, -12.6), Vector3(0.1, 0.7, 0.5), Color(0.62, 0.82, 1.0), 9.0, 40, 24, true, 0.6); rim.light_size = 0.08; rim.light_volumetric_fog_energy = 0.8; _second.append(rim); rim.light_specular = 0.0   # its mirror image in the puddles would blind you
	# 3. daylight, or something like it, behind the far shutter (no shadow needed: the walls face away from it)
	var back := _spot(Vector3(0.4, 1.5, -21.6), Vector3(0.2, 0.1, -13.0), Color(0.75, 0.88, 1.0), 9.0, 50, 12, false, 0.7); back.light_volumetric_fog_energy = 3.0
	var out := OmniLight3D.new(); out.position = Vector3(0.4, 1.2, -24.0); out.light_color = Color(0.75, 0.88, 1.0); out.light_energy = 14.0; out.omni_range = 5.0; add_child(out)
	# (staged) lights that only reach the demons (layer 1): a soft fill from the camera, and a cold edge from behind on the other side
	var fill := _spot(Vector3(-2.7, 2.5, 5.0), Vector3(0.3, 1.0, -2), Color(1.0, 0.80, 0.60), 0.75, 60, 22, false, 0.25); fill.light_cull_mask = 1; fill.light_specular = 0.3; fill.light_volumetric_fog_energy = 0.0
	var edge := _spot(Vector3(-4.6, 3.0, -11.5), Vector3(0.3, 1.1, 1.0), Color(0.55, 0.75, 1.0), 4.5, 48, 24, false, 0.4); edge.light_cull_mask = 1; edge.light_volumetric_fog_energy = 0.0
	var edge2 := _spot(Vector3(4.6, 3.0, -11.5), Vector3(-0.3, 1.1, 1.0), Color(0.6, 0.8, 1.0), 2.2, 48, 24, false, 0.4); edge2.light_cull_mask = 1; edge2.light_volumetric_fog_energy = 0.0
	for l in [fill, edge, edge2]: l.shadow_bias = 0.02; l.shadow_normal_bias = 0.6; l.light_size = 0.05; _on_demons.append(l)
	_staged.append_array([key, rim, fill, edge, edge2])
	for q in TUBES:   # each tube throws a pool of light down and a little back up at the ceiling
		var l := _spot(q[0] + Vector3(0, -0.06, 0), Vector3(q[0].x, 0, q[0].z) + (Vector3(0.5, 0, 0.3) if q[2] < -0.2 else Vector3.ZERO), TINT[variant][1], q[4], 76, 6.5, false, 0.9); l.light_specular = 0.0; l.light_volumetric_fog_energy = 1.5;   # the floor mirrors the tubes themselves
		_tubes.append({light = l, base = q[4], group = q[3]})
		if q == TUBES[0]: l.shadow_enabled = true; _second.append(l)   # 3rd and last shadow: the lamp over the middle, so feet touch the floor
		var o := OmniLight3D.new(); o.position = q[0] + Vector3(0, 0.25, 0); o.light_color = TINT[variant][1]; o.light_energy = q[4] * 0.16; o.omni_range = 4.5; o.light_specular = 0.0; o.light_volumetric_fog_energy = 0.0; add_child(o); _tubes.append({light = o, base = q[4] * 0.16, group = q[3]})
	for q in REDS:
		var l := OmniLight3D.new(); l.position = q[0] + Basis(Vector3.UP, q[1]) * Vector3(0, 0, 0.32); l.light_color = Color(1.0, 0.09, 0.03); l.light_energy = 1.6; l.omni_range = 3.6; l.omni_attenuation = 1.3; l.light_volumetric_fog_energy = 1.5; add_child(l); _red.append(l)
	_beacon = _spot(Vector3(6.8, 2.6, -6.6), Vector3(0, 2.0, -6.6), Color(1.0, 0.08, 0.03), 5.0, 26, 9.0, false, 0.8); _beacon.rotation = Vector3(-0.15, 0, 0); _beacon.light_volumetric_fog_energy = 2.0
	var warm := OmniLight3D.new(); warm.position = Vector3(8.1, 2.2, -7.9); warm.light_color = Color(1.0, 0.55, 0.22); warm.light_energy = 1.1; warm.omni_range = 3.6; add_child(warm)   # somebody left a lamp on in the passage

func _air() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 4; var q := QuadMesh.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://world/smoke.gdshader"); sm.set_shader_parameter("tex", DockKit.noise()); q.material = sm
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q
	# middle, size, tint and thickness, plume
	var puffs := []
	# steam from the leaking pipe by the column, from a drain, and far off
	_steam = Steam.make([[Vector3(4.55, 0.12, -5.7), 3.1, 1.15, 0.95], [[Vector3(2.7, 0.0, -7.9), 3.3, 1.35, 0.9], [Vector3(-0.9, 0.0, -9.6), 3.0, 1.2, 0.85], [Vector3(5.2, 0.0, -9.9), 3.2, 1.3, 0.9], [Vector3(1.7, 0.0, -6.2), 3.2, 1.3, 0.95]][variant], [Vector3(-0.2, 0.0, -15.0), 3.2, 1.3, 0.7]], TUBES[3][0], TINT[variant][1].lerp(Color.WHITE, 0.3), 3); add_child(_steam)
	for i in 11: puffs.append([Vector3(r.randf_range(-6, 6.5), r.randf_range(0.4, 1.0), -5.0 - i * 1.35), Vector2(r.randf_range(5, 8), r.randf_range(1.6, 2.6)), Color(0.095, 0.108, 0.114, 0.34), 0.0])
	for i in 4: puffs.append([Vector3(r.randf_range(-5, 5), r.randf_range(2.6, 3.2), -6.0 - i * 3.5), Vector2(7, 1.8), Color(0.10, 0.113, 0.12, 0.28), 0.0])
	puffs.sort_custom(func(a, b): return a[0].z < b[0].z); mm.instance_count = puffs.size()
	for i in puffs.size(): var p = puffs[i]; mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(p[1].x, p[1].y, 1)), p[0])); mm.set_instance_color(i, p[2]); mm.set_instance_custom_data(i, Color(r.randf(), p[3], 0, 0))
	_smoke = MultiMeshInstance3D.new(); _smoke.multimesh = mm; _smoke.layers = 4; _smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_smoke)
	# drips: a thin curtain where the roof leaks
	var d := MultiMesh.new(); d.transform_format = MultiMesh.TRANSFORM_3D; d.use_custom_data = true; var dq := QuadMesh.new(); var dm := ShaderMaterial.new(); dm.shader = load("res://world/rain.gdshader"); dq.material = dm; d.mesh = dq; d.instance_count = 420
	for i in d.instance_count: var c: Vector3 = [Vector3(-1.2, 0, -2.2), Vector3(2.4, 0, -5.5), Vector3(-4.6, 0, -5.0), Vector3(0.5, 0, -11.0), Vector3(5.2, 0, -2.0)][i % 5]; d.set_instance_transform(i, Transform3D(Basis.IDENTITY, c + Vector3(r.randfn() * 1.3, 2.0, r.randfn() * 1.3))); d.set_instance_custom_data(i, Color(r.randf(), r.randf(), 0, 0))
	_rain = MultiMeshInstance3D.new(); _rain.multimesh = d; _rain.layers = 4; _rain.custom_aabb = AABB(Vector3(-9, 0, -16), Vector3(18, 4.3, 20)); _rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_rain)

func _set_quality() -> void:
	var hi := quality == "high"; env.volumetric_fog_enabled = hi; env.ssr_enabled = hi; env.ssao_enabled = hi; env.ssil_enabled = hi; env.fog_density = 0.72 if hi else 0.9
	for l in _second: l.shadow_enabled = hi
	for l in _on_demons: l.shadow_enabled = hi      # the lights that touch only them: without shadows of their own they look pasted on
	for l in _staged: l.visible = staged
	for l in _floods: l.visible = not staged
	for g in ["warm", "cold"]: _glow[g].emission_enabled = not staged
	env.tonemap_exposure = 1.15 if staged else 1.18
	_smoke.multimesh.visible_instance_count = -1 if hi else 9; _steam.multimesh.visible_instance_count = -1 if hi else 6; _rain.multimesh.visible_instance_count = -1 if hi else 160

# ---- for the game

## First thing a bullet meets: {} or {position, normal, material, distance}.
func ray(from: Vector3, dir: Vector3, far: float) -> Dictionary:
	dir = dir.normalized(); var best := far; var out := {}
	if dir.y < -1e-5 and from.y > 0.0: best = minf(best, -from.y / dir.y); if best < far: out = {normal = Vector3.UP, material = "stone"}
	if dir.y > 1e-5 and from.y < HALL.end.y: var t := (HALL.end.y - from.y) / dir.y; if t < best: best = t; out = {normal = Vector3.DOWN, material = "stone"}
	for s in solids + more:
		if s.has("door"): continue
		var o: Vector3 = s.inv * from; var d: Vector3 = s.inv.basis * dir; var h: Vector3 = s.hs; var t := -1.0; var n := Vector3.ZERO; var a := -INF; var b := INF
		if s.round:   # a drum
			var qa := d.x * d.x + d.z * d.z; var qb := o.x * d.x + o.z * d.z; var qc := o.x * o.x + o.z * o.z - h.x * h.x
			if qa < 1e-9:
				if qc > 0.0: continue
			else:
				var disc := qb * qb - qa * qc
				if disc <= 0.0: continue
				a = (-qb - sqrt(disc)) / qa; b = (-qb + sqrt(disc)) / qa; var p := o + d * a; n = Vector3(p.x, 0, p.z).normalized()
		for i in 3:
			if s.round and i != 1: continue
			if absf(d[i]) < 1e-9:
				if absf(o[i]) > h[i]: a = INF
				continue
			var t0 := (-signf(d[i]) * h[i] - o[i]) / d[i]; var t1 := (signf(d[i]) * h[i] - o[i]) / d[i]
			if t0 > a: a = t0; n = Vector3.ZERO; n[i] = -signf(d[i])
			b = minf(b, t1)
		if a > b or a <= 1e-4: continue
		t = a
		if t < best: best = t; out = {normal = (s.x.basis * n).normalized(), material = s.material}
	if out.is_empty(): return out
	out.position = from + dir * best; out.distance = best; return out

## Places a demon can come from, out of the player's sight or lost in the haze.
func spawn_points() -> Array[Vector3]:
	return [Vector3(-3.4, 0, -6.6), Vector3(3.5, 0, -11.8), Vector3(-3.0, 0, -11.9), Vector3(8.0, 0, -7.6), Vector3(0.4, 0, -21.0), Vector3(-5.2, 0, -13.6), Vector3(3.6, 0, -17.0), Vector3(-1.55, 0, -5.9)]
