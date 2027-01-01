class_name Barricade
extends Hospital
## Scene 1, the ground floor corridor by the lift: 4.4 m wide, 3 m high. You come out of the lift on the right, near z = 2. To one side (-Z) it goes to the entrance hall and Administration, but it is packed to the ceiling with furniture,
## piled up from the other side, with one gap at eye height that a lamp shines through. To the other side (+Z) are the doors to Outpatients. The porters' room is on the right, the kitchens (the way round) on the left, both short of the barricade.
## What is in here and why is listed in story/scene1/INVENTORY.md.

const HALF := 2.2; const HIGH := 3.0; const WALL := 0.4; const MOUTH := -10.9      # the corridor ends here, in the entrance hall
const END := 8.6; const LIFT := 2.2; const PORTERS := -5.2; const KITCHEN := -6.0
const AREA := Rect2(-6.0, -21.0, 12.2, 33.0)
const PANELS := [[6.6, "tube_a"], [2.6, "tube"], [-1.4, ""], [-4.6, "tube_b"], [-7.6, ""]]
const TROLLEY := Vector3(-0.5, 0, -0.6)
const GAP := AABB(Vector3(-0.85, 1.10, -10.4), Vector3(1.45, 0.86, 1.6))      # what is left open
## Where somebody can wait or come from.
const PLACES := {porters = Vector3(4.9, 0, -6.3), porters_2 = Vector3(4.9, 0, -4.3), behind = Vector3(0.5, 0, 10.6), behind_2 = Vector3(-0.6, 0, 10.9), post = Vector3(-0.2, 0, -13.0), hall = Vector3(3.9, 0, -14.2), lurker = Vector3(1.0, 0, -6.9)}
const DOORS := {porters = "porters", porters_2 = "porters", behind = "end", behind_2 = "end"}

var _plug: Node3D; var _fallen := 0.0; var _falling := false

func area() -> Rect2: return AREA
func _ready() -> void:
	var k := DockKit.new(); k.rng.seed = 53; panels = PANELS; high = HIGH; half_wide = HALF
	_shell(k); _hall(k); _services(k); _pile(k); _clutter(k); _finish(k); var w := get_node("HallFloor") as MeshInstance3D; (w.material_override as ShaderMaterial).set_shader_parameter("half_wide", 7.0); (w.material_override as ShaderMaterial).set_shader_parameter("high", 4.8)
func _process(dt: float) -> void:
	super(dt)
	if _falling and _fallen < 1.0: _fallen = minf(1.0, _fallen + dt * (0.5 + 3.0 * _fallen)); _plug.rotation.x = -1.35 * _fallen

# ---- the building

## A wall along Z with openings: [from, to, how high].
func _side(k: DockKit, x0: float, x1: float, z0: float, z1: float, gaps: Array) -> void:
	var z := z0
	for g in gaps: _wall(k, Vector3(x0, 0, z), Vector3(x1, HIGH, g[0])); _wall(k, Vector3(x0, g[2], g[0]), Vector3(x1, HIGH, g[1])); z = g[1]
	_wall(k, Vector3(x0, 0, z), Vector3(x1, HIGH, z1))
func _floor_at(k: DockKit, mat: String, a: Vector3, b: Vector3) -> void:
	var f := k.buf(mat); var id := []; for c in [a, Vector3(b.x, a.y, a.z), b, Vector3(a.x, a.y, b.z)]: id.append(f.vert(c, Vector3.UP, Vector3.RIGHT, Vector2(c.x, c.z), Color.WHITE, c, 0.0, Vector3.ONE * 50.0, 0.0, -1.0))
	f.quad(id[0], id[1], id[2], id[3])
func _lid(k: DockKit, a: Vector3, b: Vector3, kind: float) -> void: var x := DockKit.at((a + b) * 0.5); k.box("plaster", x, b - a, 0.0, Color.WHITE, kind); solid(x, b - a, "stone")
## A steel frame round an opening in a wall along Z (side: which way the wall faces) or along X.
func _frame(k: DockKit, x: Transform3D, half: float, h: float) -> void:
	for s in [-1.0, 1.0]: k.box("metal", x * DockKit.at(Vector3(s * (half + 0.03), h * 0.5, 0)), Vector3(0.09, h, WALL + 0.05), 0.006, WardProps.STEEL)
	k.box("metal", x * DockKit.at(Vector3(0, h + 0.03, 0)), Vector3(half * 2.0 + 0.15, 0.09, WALL + 0.05), 0.006, WardProps.STEEL)

func _shell(k: DockKit) -> void:
	var t := WALL; var o := HALF + t; _floor_at(k, "floor", Vector3(-6.6, 0, MOUTH), Vector3(7.0, 0, 12.8)); _lid(k, Vector3(-6.6, HIGH, MOUTH), Vector3(7.0, HIGH + 0.1, 12.8), 3.0)
	_side(k, HALF, o, MOUTH, END + t, [[PORTERS - 0.55, PORTERS + 0.55, 2.19], [LIFT - 0.75, LIFT + 0.75, 2.22]]); _side(k, -o, -HALF, MOUTH, END + t, [[KITCHEN - 0.85, KITCHEN + 0.85, 2.25]])
	for q in [[DockKit.at(Vector3(HALF + 0.2, 0, PORTERS), PI * 0.5), 0.55, 2.19], [DockKit.at(Vector3(HALF + 0.2, 0, LIFT), PI * 0.5), 0.75, 2.22], [DockKit.at(Vector3(-HALF - 0.2, 0, KITCHEN), PI * 0.5), 0.85, 2.25], [DockKit.at(Vector3(0, 0, END + 0.2)), 1.05, 2.25]]: _frame(k, q[0], q[1], q[2])
	_door("porters", DockKit.at(Vector3(HALF + 0.2, 0, PORTERS), PI * 0.5), 0.55, 1); _door("kitchen", DockKit.at(Vector3(-HALF - 0.2, 0, KITCHEN), -PI * 0.5), 0.85); _door("end", DockKit.at(Vector3(0, 0, END + 0.2), PI), 1.05); _door("lift", DockKit.at(Vector3(HALF + 0.2, 0, LIFT), PI * 0.5), 0.75, 2, true)
	# the end: double doors, and the dark beyond them
	_wall(k, Vector3(-HALF, 0, END), Vector3(-1.05, HIGH, END + t)); _wall(k, Vector3(1.05, 0, END), Vector3(HALF, HIGH, END + t)); _wall(k, Vector3(-1.05, 2.25, END), Vector3(1.05, HIGH, END + t)); _wall(k, Vector3(-o, 0, 12.4), Vector3(o, HIGH, 12.8)); for s in [-1.0, 1.0]: _wall(k, Vector3(minf(s * HALF, s * o), 0, END + t), Vector3(maxf(s * HALF, s * o), HIGH, 12.4))
	# the porters' room, and the first of the kitchens
	_wall(k, Vector3(o, 0, -7.6), Vector3(6.6, HIGH, -7.4)); _wall(k, Vector3(o, 0, -3.3), Vector3(6.6, HIGH, -3.1)); _wall(k, Vector3(6.2, 0, -7.4), Vector3(6.6, HIGH, -3.3))
	_wall(k, Vector3(-6.4, 0, -7.4), Vector3(-o, HIGH, -7.2)); _wall(k, Vector3(-6.4, 0, -4.8), Vector3(-o, HIGH, -4.6)); _wall(k, Vector3(-6.6, 0, -7.4), Vector3(-6.4, HIGH, -4.6))
	# the lift: a steel box with a rail and a lamp
	for q in [[Vector3(3.5, 1.3, LIFT - 1.0), Vector3(1.9, 2.6, 0.08)], [Vector3(3.5, 1.3, LIFT + 1.0), Vector3(1.9, 2.6, 0.08)], [Vector3(4.45, 1.3, LIFT), Vector3(0.08, 2.6, 2.0)], [Vector3(3.5, 2.45, LIFT), Vector3(1.9, 0.08, 2.0)], [Vector3(3.5, 0.01, LIFT), Vector3(1.9, 0.02, 2.0)]]: k.box("metal", DockKit.at(q[0]), q[1], 0.004, WardProps.STEEL if q[1].y > 0.05 else WardProps.DARK, 1.0); solid(DockKit.at(q[0]), q[1], "metal")
	for s in [-1.0, 1.0]: k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([Vector3(2.8, 0.92, LIFT + s * 0.9), Vector3(4.35, 0.92, LIFT + s * 0.9)]), 0.018, 8, WardProps.STEEL, 1.0)
	k.box("warm", DockKit.at(Vector3(3.5, 2.405, LIFT)), Vector3(0.5, 0.015, 0.5), 0.0); k.box("metal", DockKit.at(Vector3(HALF - 0.01, 2.43, LIFT)), Vector3(0.03, 0.2, 0.44), 0.006, WardProps.DARK); k.box("metal", DockKit.at(Vector3(HALF - 0.012, 1.15, LIFT + 1.05)), Vector3(0.03, 0.24, 0.12), 0.006, WardProps.STEEL, 1.0); k.box("warm", DockKit.at(Vector3(HALF - 0.03, 1.19, LIFT + 1.05)), Vector3(0.01, 0.035, 0.035), 0.002)

## The entrance hall, as much of it as the gap shows: two storeys, the foot of the great stair, a lamp somebody has set up.
const WORK_LAMP := Vector3(1.9, 1.95, -16.2); const GLOBE := Vector3(-0.3, 3.2, -19.6)
func _hall(k: DockKit) -> void:
	var z := MOUTH; _floor_at(k, "hall_floor", Vector3(-7, 0, -23), Vector3(7, 0, z)); _lid(k, Vector3(-7.4, 4.8, -23.4), Vector3(7.4, 4.9, z), 6.0)
	for s in [-1.0, 1.0]: _wall(k, Vector3(minf(s * 7.0, s * 7.4), 0, -23), Vector3(maxf(s * 7.0, s * 7.4), 4.8, z)); _wall(k, Vector3(minf(s * 2.6, s * 7.0), 0, z), Vector3(maxf(s * 2.6, s * 7.0), 4.8, z + 0.3)); var c := DockKit.at(Vector3(s * 3.6, 2.4, -15.5)); k.box("plaster", c, Vector3(0.55, 4.8, 0.55), 0.03, Color.WHITE, 6.0); solid(c, Vector3(0.55, 4.8, 0.55), "stone")
	_wall(k, Vector3(-7, 0, -23.4), Vector3(7, 4.8, -23)); _wall(k, Vector3(-2.6, HIGH, z - 0.02), Vector3(2.6, 4.8, z + 0.3))
	for i in 15: k.box("wood", DockKit.at(Vector3(-1.2, 0.08 + 0.16 * i, -18.2 - 0.3 * i)), Vector3(3.4, 0.16, 0.34), 0.012, Color(0.34, 0.20, 0.11)); k.box("linen", DockKit.at(Vector3(-1.2, 0.166 + 0.16 * i, -18.2 - 0.3 * i)), Vector3(1.5, 0.012, 0.345), 0.0, Color(0.20, 0.035, 0.03, 0.2), 2.0)
	for s in [-1.0, 1.0]:
		var a := Vector3(-1.2 + s * 1.62, 1.0, -18.1); k.tube("wood", Transform3D.IDENTITY, PackedVector3Array([a, a + Vector3(0, 2.24, -4.2)]), 0.045, 8, Color(0.24, 0.13, 0.07)); k.box("wood", DockKit.at(a + Vector3(0, -0.45, 0.02)), Vector3(0.15, 1.3, 0.15), 0.01, Color(0.24, 0.13, 0.07))
		for i in 15: k.box("wood", DockKit.at(a + Vector3(0, -0.42 + 0.16 * i, -0.1 - 0.3 * i)), Vector3(0.035, 0.84, 0.035), 0.004, Color(0.24, 0.13, 0.07))
	solid(DockKit.at(Vector3(-1.2, 1.1, -20.4), 0, 0.49), Vector3(3.4, 1.4, 5.0), "wood")
	var x := DockKit.at(WORK_LAMP).looking_at(Vector3(-0.2, 1.35, -9.5)); DockProps.flood(k, x, "warm", WORK_LAMP + Vector3(0.05, 0.02, -0.2)); k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([WORK_LAMP + Vector3(0.02, -0.1, -0.15), Vector3(1.92, 0.5, -16.35)]), 0.018, 8, WardProps.DARK)
	for i in 3: var a := TAU * i / 3.0; k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([Vector3(1.92, 0.75, -16.35), Vector3(1.92 + cos(a) * 0.5, 0.02, -16.35 + sin(a) * 0.5)]), 0.014, 6, WardProps.DARK)
	k.lathe("warm", DockKit.at(GLOBE - Vector3(0, 0.16, 0)), [Vector2(0.0, 0.0), Vector2(0.11, 0.05), Vector2(0.16, 0.16), Vector2(0.11, 0.27), Vector2(0.05, 0.32), Vector2(0.0, 0.32)], 18); k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([GLOBE + Vector3(0, 0.15, 0), Vector3(GLOBE.x, 4.8, GLOBE.z)]), 0.012, 6, WardProps.DARK)
	WardProps.table(k, DockKit.at(Vector3(-2.6, 0, -13.6), 0.3)); WardProps.chair(k, DockKit.at(Vector3(1.0, 0, -14.2), 2.6))

func _services(k: DockKit) -> void:
	for s: float in [-1.0, 1.0]:
		var gaps: Array = [[PORTERS - 0.7, PORTERS + 0.7], [LIFT - 0.9, LIFT + 1.3]] if s > 0 else [[KITCHEN - 1.0, KITCHEN + 1.0]]; var z := -8.4
		for g in gaps + [[END - 0.05, END]]:      # a rail for people who cannot walk well
			if g[0] - z > 0.3: k.box("wood", DockKit.at(Vector3(s * (HALF - 0.065), 0.93, (z + g[0]) * 0.5)), Vector3(0.05, 0.13, g[0] - z), 0.012, Color(0.30, 0.19, 0.11)); k.box("metal", DockKit.at(Vector3(s * (HALF - 0.02), 0.28, (z + g[0]) * 0.5)), Vector3(0.03, 0.2, g[0] - z), 0.006, WardProps.STEEL)
			var q := z + 0.2
			while q < g[0]: k.box("metal", DockKit.at(Vector3(s * (HALF - 0.025), 0.93, q)), Vector3(0.05, 0.05, 0.03), 0.004, WardProps.STEEL); q += 1.1
			z = g[1]
	for q in [[-1.98, 2.86, 0.05, WardProps.CREAM], [-1.86, 2.88, 0.03, Color(0.28, 0.12, 0.06, 0.6)], [-1.76, 2.9, 0.018, WardProps.STEEL], [1.95, 2.84, 0.065, WardProps.CREAM]]:
		k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([Vector3(q[0], q[1], END), Vector3(q[0], q[1], MOUTH)]), q[2], 9, q[3]); var z := 7.4
		while z > -10.0: k.box("metal", DockKit.at(Vector3(q[0], q[1] + 0.04, z)), Vector3(q[2] * 2.3, 0.13, 0.025), 0.003, WardProps.STEEL); z -= 2.3
	for q in PANELS: WardProps.panel_light(k, DockKit.at(Vector3(0, HIGH, q[0])), q[1] if q[1] != "" else "dead")
	for q in [Vector3(-0.9, HIGH - 0.005, 0.3), Vector3(1.5, HIGH - 0.005, -3.0), Vector3(-0.3, HIGH - 0.005, 4.5), Vector3(0.9, HIGH - 0.005, -6.3)]:
		k.box("hole", DockKit.at(q), Vector3(0.6, 0.012, 0.6), 0.0); var l := k.rng.randf_range(0.3, 0.7); k.tube("metal", Transform3D.IDENTITY, DockKit.bend([q + Vector3(0.1, 0, 0), q + Vector3(0.14, -l * 0.6, 0.05), q + Vector3(0.02, -l, 0.1)], 0.2), 0.006, 5, WardProps.DARK)
	k.box("plaster", DockKit.at(Vector3(1.25, 0.02, -2.6), 0.5, 0.03), Vector3(0.58, 0.018, 0.4), 0.002, Color.WHITE, 3.0)
	# a fire hose in its box, and a board of notices opposite the lift
	k.box("metal", DockKit.at(Vector3(HALF - 0.06, 1.35, -1.6)), Vector3(0.14, 0.72, 0.62), 0.01, Color(0.34, 0.03, 0.02, 0.35)); k.lathe("metal", DockKit.at(Vector3(HALF - 0.12, 1.35, -1.6), 0, 0, PI * 0.5), [Vector2(0.0, 0.0), Vector2(0.24, 0.0), Vector2(0.25, 0.03), Vector2(0.06, 0.05), Vector2(0.0, 0.05)], 18, Color(0.10, 0.02, 0.02, 0.3))
	k.box("wood", DockKit.at(Vector3(-HALF + 0.02, 1.62, -1.0)), Vector3(0.03, 0.9, 1.5), 0.008, Color(0.26, 0.17, 0.10)); for i in 9: k.box("linen", DockKit.at(Vector3(-HALF + 0.04, 1.62 + k.rng.randf_range(-0.27, 0.27), -1.0 + k.rng.randf_range(-0.6, 0.6)), 0, k.rng.randf_range(-0.1, 0.1), PI * 0.5), Vector3(0.21, 0.001, 0.297) * k.rng.randf_range(0.7, 1.0), 0.0, Color(0.58, 0.55, 0.46, k.rng.randf_range(0.0, 0.5)), 7.0)

# ---- the barricade

## Everything in it stops bullets where it is, and nowhere else. They piled it up from the hall, so you see backs and undersides.
func _pile(k: DockKit) -> void:
	var box := func(x: Transform3D, s: Vector3, mat: String) -> void: solid(x, s, mat)
	var z := -9.6
	# left: a steel cupboard with its back to you
	var c := DockKit.at(Vector3(-1.84, 0, z + 0.1), PI + 0.05, 0, 0.02); WardProps.cupboard(k, c, Vector3(0.72, 1.94, 0.46), WardProps.GREEN); box.call(c * DockKit.at(Vector3(0, 0.97, 0)), Vector3(0.72, 1.94, 0.46), "metal")
	# in front of the mattress (_plug), a bed on its end: you see and shoot between its bars
	var f := DockKit.at(Vector3(-1.2, 1.06, z + 1.2), 0.06, -PI * 0.5 + 0.10); WardProps.frame(k, f)
	# under the gap: a chest of drawers on its back, and a filing cabinet on its side on top of it
	var a := DockKit.at(Vector3(-0.1, 0, z - 0.15), 0.04); k.box("wood", a * DockKit.at(Vector3(0, 0.29, 0)), Vector3(1.62, 0.58, 0.85), 0.012, Color(0.30, 0.19, 0.11)); for s in [-0.52, 0.0, 0.52]: k.box("wood", a * DockKit.at(Vector3(s, 0.29, 0.43)), Vector3(0.48, 0.5, 0.02), 0.006, Color(0.35, 0.23, 0.13)); k.box("metal", a * DockKit.at(Vector3(s, 0.34, 0.445)), Vector3(0.1, 0.02, 0.02), 0.004, WardProps.DARK)
	box.call(a * DockKit.at(Vector3(0, 0.29, 0)), Vector3(1.62, 0.58, 0.85), "wood"); var b := DockKit.at(Vector3(0.56, 0.83, z - 0.1), -0.05, 0, PI * 0.5); WardProps.files(k, b, 4, Color(0.22, 0.24, 0.22, 0.4), 2); box.call(b * DockKit.at(Vector3(0, 0.68, 0)), Vector3(0.46, 1.36, 0.62), "metal")
	# right: two filing cabinets, one with a drawer hanging out, and a wooden wardrobe
	for q in [[0.92, 4, WardProps.CREAM, -1, 0.10], [1.40, 4, WardProps.GREEN, 1, -0.05]]: var x := DockKit.at(Vector3(q[0], 0, z + 0.28), q[4]); WardProps.files(k, x, q[1], q[2], q[3]); box.call(x * DockKit.at(Vector3(0, 0.68, 0)), Vector3(0.46, 1.36, 0.62), "metal")
	var w := DockKit.at(Vector3(1.86, 0, z - 0.1), -0.12, 0, -0.03); k.box("wood", w * DockKit.at(Vector3(0, 1.0, 0)), Vector3(0.74, 2.0, 0.5), 0.012, Color(0.27, 0.16, 0.09)); for s in [-0.18, 0.18]: k.box("wood", w * DockKit.at(Vector3(s, 1.05, 0.256)), Vector3(0.33, 1.72, 0.02), 0.006, Color(0.31, 0.19, 0.11)); box.call(w * DockKit.at(Vector3(0, 1.0, 0)), Vector3(0.74, 2.0, 0.5), "wood")
	# on the filing cabinets: a suitcase, a crate of glass, a chair jammed in legs first
	WardProps.case_(k, DockKit.at(Vector3(0.98, 1.37, z + 0.25), 0.2)); WardProps.case_(k, DockKit.at(Vector3(1.05, 1.37, z + 0.0), -0.1), Vector3(0.7, 0.5, 0.2), Color(0.07, 0.09, 0.12, 0.2)); box.call(DockKit.at(Vector3(1.02, 1.62, z + 0.12)), Vector3(0.68, 0.48, 0.42), "wood"); WardProps.chair(k, DockKit.at(Vector3(1.5, 2.22, z + 0.35), 0.4, PI * 0.92))
	# a door and two planks laid across, and on them all the rest, up to the ceiling
	for q in [[0.15, 1.99, 0.03], [-0.25, 2.01, -0.02]]: k.box("wood", DockKit.at(Vector3(0, q[1], z + q[0]), q[2], 0, 0.004), Vector3(4.3, 0.045, 0.24), 0.005, Color(0.42, 0.34, 0.24))
	var d := DockKit.at(Vector3(-0.15, 2.05, z - 0.42), 0.0, 0.0); k.box("metal", d * DockKit.at(Vector3(0, 0.45, 0)), Vector3(2.05, 0.9, 0.045), 0.005, WardProps.CREAM); for s in [-0.5, 0.5]: k.box("metal", d * DockKit.at(Vector3(s, 0.45, 0.024)), Vector3(0.82, 0.6, 0.012), 0.01, WardProps.CREAM.darkened(0.1)); box.call(d * DockKit.at(Vector3(0, 0.45, 0)), Vector3(2.05, 0.9, 0.05), "metal"); box.call(DockKit.at(Vector3(0, 2.0, z - 0.05)), Vector3(4.3, 0.06, 0.7), "wood")
	var g := DockKit.at(Vector3(-0.3, 2.49, z + 0.5), PI * 0.5 + 0.05, 0.03, PI * 0.5 - 0.1) * DockKit.at(Vector3(0, -0.62, 0)); WardProps.frame(k, g)      # a bed on its side, its slats towards you
	var m := DockKit.at(Vector3(-1.45, 2.06, z - 0.05), 0.1); for i in 3: k.grid("linen", m * DockKit.at(Vector3(0.02 * i, 0.14 + 0.25 * i, 0)), 24, 12, func(u: float, v: float) -> Vector3: var t := u * TAU; var q := 0.15 + 0.012 * sin(t * 3.0 + i); return Vector3((v - 0.5) * 1.05 + 0.02 * sin(t * 2.0), q * sin(t) * 0.85, q * cos(t) * 1.25), Vector2(1.0, 1.0), [Color(0.47, 0.46, 0.39, 0.5), Color(0.54, 0.53, 0.46, 0.2), Color(0.36, 0.40, 0.36, 0.35)][i], 2.0)      # mattresses, rolled up
	box.call(DockKit.at(Vector3(-1.45, 2.45, z - 0.05)), Vector3(1.05, 0.8, 0.36), "wood"); WardProps.wheelchair(k, DockKit.at(Vector3(1.25, 2.95, z + 0.1), 0.7, 0.15, PI)); WardProps.case_(k, DockKit.at(Vector3(1.75, 2.05, z - 0.15), 0.2), Vector3(0.6, 0.46, 0.24), Color(0.12, 0.13, 0.08, 0.2)); k.box("wood", DockKit.at(Vector3(1.5, 2.46, z - 0.3), 0.1, 0, 0.06), Vector3(1.15, 0.85, 0.06), 0.008, Color(0.30, 0.2, 0.12)); box.call(DockKit.at(Vector3(1.5, 2.46, z - 0.3), 0.1, 0, 0.06), Vector3(1.15, 0.85, 0.06), "wood")
	# tied together with strips of sheet
	for q in [[Vector3(-1.5, 1.9, z + 0.4), Vector3(-0.95, 2.1, z + 0.62)], [Vector3(0.7, 2.06, z + 0.55), Vector3(1.15, 1.42, z + 0.62)], [Vector3(-0.2, 2.1, z + 0.58), Vector3(-0.15, 1.9, z + 0.3)]]: k.tube("linen", Transform3D.IDENTITY, DockKit.bend([q[0], q[0].lerp(q[1], 0.5) - Vector3(0, 0.1, -0.04), q[1]], 0.15), 0.018, 6, Color(0.52, 0.5, 0.43, 0.2), 2.0); k.grid("linen", DockKit.at(q[1]), 4, 8, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.08 + 0.02 * sin(v * 5.0), -v * 0.34, 0.03 * sin(v * 7.0 + u)), Vector2(0.1, 0.4), Color(0.52, 0.5, 0.43, 0.3), 2.0)
	# the mattress on its end beside the gap: it stops some rounds, then it falls over and the gap is wider
	var p := DockKit.new(); p.rng.seed = 6; WardProps.mattress(p, DockKit.at(Vector3(0, 0.97, 0), 0, PI * 0.5), 0.45); _plug = Node3D.new(); add_child(_plug); _plug.position = Vector3(-1.2, 0.0, z + 0.02); _plug.rotation.y = 0.04; var l := ShaderMaterial.new(); l.shader = load("res://world/linen.gdshader"); l.set_shader_parameter("tex", DockKit.noise()); p.build(_plug, {linen = l}, 2)
	solid(DockKit.at(Vector3(-1.2, 0.97, z - 0.05), 0.04), Vector3(0.88, 1.94, 0.14), "wood"); solids[-1].soft = 8; solids[-1].left = 8; solids[-1].what = "The mattress"
func _gives_out(_s: Dictionary) -> void: _falling = true
func mend() -> void: super(); _falling = false; _fallen = 0.0; _plug.rotation.x = 0.0

func _clutter(k: DockKit) -> void:
	WardProps.trolley(k, DockKit.at(TROLLEY, 0.03)); solid(DockKit.at(TROLLEY + Vector3(0, 0.53, 0), 0.03), Vector3(1.8, 1.05, 0.6), "metal", true)
	var b := DockKit.at(Vector3(-1.68, 0, 5.6), 0.03); WardProps.bed(k, b, 0.5); solid(b * DockKit.at(Vector3(0, 0.45, 0)), Vector3(0.95, 0.9, 2.1), "wood", true)
	for i in 3: WardProps.chair(k, DockKit.at(Vector3(HALF - 0.3, 0, 4.5 + 0.55 * i), -PI * 0.5)); solid(DockKit.at(Vector3(HALF - 0.3, 0.45, 5.05)), Vector3(0.46, 0.9, 1.6), "metal")
	WardProps.wheelchair(k, DockKit.at(Vector3(-1.75, 0.33, -3.3), 0.9, 0, PI * 0.5)); solid(DockKit.at(Vector3(-1.75, 0.3, -3.3)), Vector3(0.7, 0.6, 0.8), "metal"); WardProps.drip(k, DockKit.at(Vector3(-1.9, 0, 4.2), 1.0))
	WardProps.chair(k, DockKit.at(Vector3(-0.2, 0.24, -8.3), 0.8, PI * 0.5)); WardProps.case_(k, DockKit.at(Vector3(0.75, 0, -8.2), 0.7)); k.box("linen", DockKit.at(Vector3(0.95, 0.04, -7.8), 0.3), Vector3(0.5, 0.07, 0.4), 0.03, Color(0.3, 0.33, 0.36, 0.3), 2.0)      # somebody's clothes
	WardProps.locker(k, DockKit.at(Vector3(-1.55, 0.2, -8.0), 0.4, 0, PI * 0.5)); solid(DockKit.at(Vector3(-1.55, 0.25, -8.0), 0.4), Vector3(0.84, 0.5, 0.45), "metal")
	# the porters' room: a table, a kettle's worth of light, coats
	WardProps.table(k, DockKit.at(Vector3(5.6, 0, -5.3), PI * 0.5), 1.2, 0.7); solid(DockKit.at(Vector3(5.6, 0.37, -5.3)), Vector3(0.7, 0.74, 1.2), "wood"); WardProps.cupboard(k, DockKit.at(Vector3(3.3, 0, -3.55), PI), Vector3(0.9, 1.9, 0.45)); solid(DockKit.at(Vector3(3.3, 0.95, -3.55)), Vector3(0.9, 1.9, 0.45), "metal")
	for i in 46: var n := k.rng.randf_range(-8.6, 8.0); k.box("linen", DockKit.at(Vector3(k.rng.randf_range(-2.0, 2.0), 0.004 + 0.0002 * i, n), k.rng.randf() * 6.0, k.rng.randf_range(-0.02, 0.02)), Vector3(0.21, 0.001, 0.297) * k.rng.randf_range(0.6, 1.0), 0.0, Color(0.5, 0.48, 0.41, k.rng.randf_range(0.0, 0.6)), 7.0)
	for i in 60: k.box("wall", DockKit.at(Vector3(k.rng.randf_range(1.75, 2.15) * (1.0 if k.rng.randf() < 0.5 else -1.0), 0.005, k.rng.randf_range(-8.6, 8.4)), k.rng.randf() * 6.0, k.rng.randf_range(-0.1, 0.1)), Vector3(k.rng.randf_range(0.03, 0.14), 0.008, k.rng.randf_range(0.03, 0.14)), 0.001, Color.WHITE, 2.0)

func _board(at_: Transform3D, size: Vector3) -> void:
	var o := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; o.mesh = b; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.03, 0.085, 0.07); m.roughness = 0.45; o.material_override = m; o.transform = at_; o.layers = 2; add_child(o)
func _signs() -> void:
	var dark := Color(0.08, 0.12, 0.10); var l := Vector3(-HALF + 0.05, 0, LIFT); _board(DockKit.at(l + Vector3(0, 2.0, 0), PI * 0.5), Vector3(2.5, 0.84, 0.05)); var x := func(z: float, y: float) -> Transform3D: return DockKit.at(l + Vector3(0.03, y, -z), PI * 0.5)
	_text("GROUND FLOOR", x.call(0.0, 2.28), 0.13); _text("ADMINISTRATION  \u2192", x.call(0.0, 2.05), 0.2); _text("\u2190  OUTPATIENTS", x.call(0.0, 1.78), 0.2)
	_board(DockKit.at(Vector3(0, 2.6, -7.0)), Vector3(2.5, 0.42, 0.05)); _text("ADMINISTRATION", DockKit.at(Vector3(0, 2.64, -6.97)), 0.26); _text("straight on", DockKit.at(Vector3(0, 2.46, -6.97)), 0.1)
	_text("PORTERS", DockKit.at(Vector3(HALF - 0.01, 2.42, PORTERS), -PI * 0.5), 0.2, dark); _text("KITCHENS", DockKit.at(Vector3(-HALF + 0.01, 2.56, KITCHEN), PI * 0.5), 0.24, dark); _text("staff only", DockKit.at(Vector3(-HALF + 0.01, 2.38, KITCHEN), PI * 0.5), 0.1, Color(0.30, 0.05, 0.04)); _text("OUTPATIENTS", DockKit.at(Vector3(0, 2.55, END - 0.01), PI), 0.24, dark)
	_text("G", DockKit.at(Vector3(HALF - 0.03, 2.43, LIFT), -PI * 0.5), 0.14, Color(1.0, 0.7, 0.35))

# ---- light and air

func _environment() -> void:
	super(); env.ambient_light_color = Color(0.52, 0.64, 0.60); env.ambient_light_energy = 0.14; env.fog_light_color = Color(0.030, 0.038, 0.035); env.fog_depth_begin = 6.0; env.fog_depth_end = 46.0; env.fog_density = 0.7; env.volumetric_fog_density = 0.013; env.volumetric_fog_albedo = Color(0.84, 0.86, 0.80)
	_probe.position = Vector3(0, 1.5, -1.0); _probe.size = Vector3(4.6, 3.2, 19.8); _probe.origin_offset = Vector3(0, -0.2, 1.0)

func _lights() -> void:
	for q in PANELS: if q[1] != "": _panel(q[0], q[1])
	for q in _tubes: q.light.light_specular *= 0.25      # the ceiling is low: the floor mirrors the panels already
	# the lamp behind the barricade: it comes through every crack in it, and whoever is at the gap stands in front of it
	var w := _spot(WORK_LAMP + (Vector3(-0.2, 1.35, -9.5) - WORK_LAMP).normalized() * 0.08, Vector3(-0.2, 1.35, -9.5), Color(1.0, 0.76, 0.48), 20.0, 30, 22.0, true, 0.6); w.light_size = 0.05; w.light_volumetric_fog_energy = 0.55; w.light_specular = 0.5; w.shadow_bias = 0.05
	var globe := OmniLight3D.new(); globe.position = GLOBE; globe.light_color = Color(1.0, 0.78, 0.52); globe.light_energy = 3.2; globe.omni_range = 8.5; globe.shadow_enabled = false; globe.light_volumetric_fog_energy = 0.3; add_child(globe)      # lights the stair, so that whoever is at the gap stands dark against it
	var lift := _spot(Vector3(3.5, 2.38, LIFT), Vector3(3.5, 0, LIFT), Color(1.0, 0.80, 0.55), 5.0, 78, 5.0, true, 0.8); lift.light_size = 0.1; _second.append(lift)
	var room := OmniLight3D.new(); room.position = Vector3(5.5, 2.0, -5.2); room.light_color = Color(1.0, 0.72, 0.42); room.light_energy = 1.1; room.omni_range = 4.2; room.shadow_enabled = true; add_child(room)      # the porters' room
	var on := _spot(Vector3(-5.6, 2.9, KITCHEN), Vector3(-4.6, 0, KITCHEN), COLD, 7.0, 60, 6.0, true, 0.8); _second.append(on)      # the kitchens
