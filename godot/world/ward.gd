class_name Ward
extends Hospital
## Scene 1, the hospital ward, built in code like the halls: 11 m wide, 36 m long, 3.4 m high. You come in on the right at the near end and look along -Z to the double doors to the lifts.
## The left wall is the outside of the building: tall windows, boarded up. The right wall is an inside wall and has none. Beds stand along both with their heads to the wall, nine of them curtained off; on the left, past the desk, the row is open, and there is room to crawl beneath it.
## The nurses' desk is a third of the way down, between two columns. What is in here and why is listed in story/scene1/INVENTORY.md.

const ROOM := AABB(Vector3(-5.5, 0, -29.0), Vector3(11.0, 3.4, 36.0))
const AREA := Rect2(-5.5, -32.6, 11.0, 39.6)      # where anybody can walk, the lift lobby behind the doors included
const ENTRY_Z := 5.2                              # the door you come in by, in the right wall
const FAR_DOOR := 1.2                             # half the width of the double doors in the end wall
const DESK := Vector3(0, 0, -10.7); const BACK_DESK := Vector3(-0.4, 0, -7.0); const CART := Vector3(1.5, 0, 2.5)
const COLUMN_X := 1.4; const AISLE := 2.9         # the curtains hang this far from the middle
static func bed_z(i: int) -> float: return -26.0 + 2.8 * i
## The drawn bays: side (1 right, -1 left), which bed, and whether all there is behind it is a drip stand with a coat on.
const DRAWN := {right_8 = [1, 8], right_5 = [1, 5], right_3 = [1, 3], right_2 = [1, 2], left_9 = [-1, 9], left_8 = [-1, 8], left_1 = [-1, 1], coat = [1, 0], coat_2 = [-1, 10]}
const COATS := ["coat", "coat_2"]
const WINDOWS := [-24.6, -19.0, -13.4, -7.8, -2.2]
const PANELS := [[1.4, "tube_b"], [-4.2, ""], [-9.4, "tube"], [-15.0, ""], [-20.6, "tube_a"], [-26.4, "tube"]]      # lights in the ceiling: where, and how well they work ("" = dead)

var bays := {}                                    # name -> {side, z, front, sides, lamp, glow, lit, coat}
var curtains: Array[Curtain] = []

func _ready() -> void:
	var k := DockKit.new(); k.rng.seed = 41; panels = PANELS
	_shell(k); _services(k); _beds(k); _station(k); _clutter(k); _finish(k); find_child("Night", false, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(dt: float) -> void:
	super(dt)
	for n in bays:      # a bedside lamp comes on with a stutter
		var b: Dictionary = bays[n]; b.on = move_toward(b.on, 1.0 if b.lit else 0.0, dt * 1.6); var e: float = b.on if b.on >= 1.0 or b.on <= 0.0 else b.on * (0.3 if fmod(sin(floor(_t * 26.0) * 78.233) * 43758.5453, 1.0) > 0.0 else 1.0)
		b.lamp.visible = e > 0.0; b.lamp.light_energy = LAMP * e; b.glow.emission_energy_multiplier = 5.0 * e

func area() -> Rect2: return AREA
func burst() -> void: open_door("far")
## A drawn curtain hides who is behind it, unless a lamp shows the shadow.
func hides(o: Vector3, d: Vector3, far: float) -> bool:
	for n in bays: var b: Dictionary = bays[n]; if b.on < 1.0: for c: Curtain in [b.front] + b.ends: if c.blocks(o, d, far): return true
	return false

# ---- the building

func _shell(k: DockKit) -> void:
	var r := ROOM; var e := r.end; var p := r.position; var t := 0.4; var fl := k.buf("floor"); var id := []
	for c in [Vector3(p.x - 1, 0, p.z - 5), Vector3(e.x + 0.4, 0, p.z - 5), Vector3(e.x + 0.4, 0, e.z + 1), Vector3(p.x - 1, 0, e.z + 1)]: id.append(fl.vert(c, Vector3.UP, Vector3.RIGHT, Vector2(c.x, c.z), Color.WHITE, c, 0.0, Vector3.ONE * 50.0, 0.0, -1.0))
	fl.quad(id[0], id[1], id[2], id[3]); var top := Vector3(0, e.y + 0.05, -13.0); k.box("plaster", DockKit.at(top), Vector3(12, 0.1, 42), 0.0, Color.WHITE, 3.0); solid(DockKit.at(top), Vector3(12, 0.1, 42), "stone")
	# right: an inside wall, with the door you come in by
	_wall(k, Vector3(e.x, 0, p.z), Vector3(e.x + t, e.y, ENTRY_Z - 0.57)); _wall(k, Vector3(e.x, 0, ENTRY_Z + 0.57), Vector3(e.x + t, e.y, e.z)); _wall(k, Vector3(e.x, 2.19, ENTRY_Z - 0.57), Vector3(e.x + t, e.y, ENTRY_Z + 0.57))
	_wall(k, Vector3(p.x, 0, e.z), Vector3(e.x, e.y, e.z + t))
	# left: the outside wall, with its windows
	var z := p.z
	for w: float in WINDOWS:
		_wall(k, Vector3(p.x - t, 0, z), Vector3(p.x, e.y, w - 0.62)); _wall(k, Vector3(p.x - t, 0, w - 0.62), Vector3(p.x, 1.3, w + 0.62)); _wall(k, Vector3(p.x - t, 3.05, w - 0.62), Vector3(p.x, e.y, w + 0.62)); _window(k, Vector3(p.x, 0, w)); z = w + 0.62
	_wall(k, Vector3(p.x - t, 0, z), Vector3(p.x, e.y, e.z)); solid(DockKit.at(Vector3(p.x - t - 0.1, 1.7, -11)), Vector3(0.2, 3.4, 36), "stone")
	# the end: double doors, and the lift lobby behind them
	_wall(k, Vector3(p.x, 0, p.z - t), Vector3(-FAR_DOOR, e.y, p.z)); _wall(k, Vector3(FAR_DOOR, 0, p.z - t), Vector3(e.x, e.y, p.z)); _wall(k, Vector3(-FAR_DOOR, 2.25, p.z - t), Vector3(FAR_DOOR, e.y, p.z))
	_wall(k, Vector3(-3.0, 0, p.z - 4.2), Vector3(3.0, e.y, p.z - 4.0)); for s in [-1.0, 1.0]: _wall(k, Vector3(minf(s * 3.0, s * 3.2), 0, p.z - 4.2), Vector3(maxf(s * 3.0, s * 3.2), e.y, p.z - t)); k.box("metal", DockKit.at(Vector3(s * (FAR_DOOR + 0.03), 1.13, p.z + 0.01)), Vector3(0.1, 2.26, 0.08), 0.006, WardProps.STEEL)
	k.box("metal", DockKit.at(Vector3(0, 2.28, p.z + 0.01)), Vector3(2.55, 0.08, 0.08), 0.006, WardProps.STEEL); k.box("metal", DockKit.at(Vector3(0, 1.1, p.z - 3.98)), Vector3(1.5, 2.15, 0.04), 0.006, WardProps.STEEL, 1.0)      # the lift
	_door("far", DockKit.at(Vector3(0, 0, p.z - 0.2)), FAR_DOOR)

func _window(k: DockKit, at_: Vector3) -> void:      # a deep sill, a steel frame, night behind it and planks across
	var x := at_.x; k.box("plaster", DockKit.at(Vector3(x - 0.14, 1.285, at_.z)), Vector3(0.40, 0.05, 1.34), 0.01, Color.WHITE, 6.0); k.box("night", DockKit.at(Vector3(x - 0.33, 2.17, at_.z)), Vector3(0.01, 1.76, 1.24), 0.0)
	for z in [-0.6, -0.2, 0.2, 0.6]: k.box("metal", DockKit.at(Vector3(x - 0.27, 2.17, at_.z + z)), Vector3(0.05, 1.76, 0.04), 0.004, WardProps.CREAM)
	for y in [1.33, 1.9, 2.47, 3.03]: k.box("metal", DockKit.at(Vector3(x - 0.27, y, at_.z)), Vector3(0.05, 0.04, 1.24), 0.004, WardProps.CREAM)
	var y := 1.42
	while y < 3.0:
		if k.rng.randf() < 0.86: k.box("wood", DockKit.at(Vector3(x - 0.06 + k.rng.randf_range(-0.01, 0.01), y, at_.z), 0.0, k.rng.randf_range(-0.06, 0.06)), Vector3(0.022, 0.17, 1.42), 0.003, Color(0.5, 0.45, 0.4))
		y += k.rng.randf_range(0.20, 0.26)

## What runs along the walls and the ceiling: a trunk with sockets and oxygen over the beds, pipes, panels that have come down.
func _services(k: DockKit) -> void:
	for s: float in [-1.0, 1.0]:
		k.box("metal", DockKit.at(Vector3(s * 5.45, 1.52, -12.0)), Vector3(0.1, 0.17, 30.6), 0.012, WardProps.CREAM)
		for i in 11: var z := bed_z(i); k.box("metal", DockKit.at(Vector3(s * 5.39, 1.52, z - 0.25)), Vector3(0.03, 0.09, 0.16), 0.004, Color(0.10, 0.11, 0.10, 0.2)); k.lathe("metal", DockKit.at(Vector3(s * 5.4, 1.52, z + 0.2), 0, 0, s * PI * 0.5), [Vector2(0.0, 0.05), Vector2(0.022, 0.05), Vector2(0.03, 0.0)], 10, Color(0.5, 0.5, 0.45, 0.2), 1.0)
		k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([Vector3(s * 5.38, 3.25, 6.9), Vector3(s * 5.38, 3.25, -28.9)]), 0.045, 9, WardProps.CREAM); k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([Vector3(s * 5.42, 3.12, 6.9), Vector3(s * 5.42, 3.12, -28.9)]), 0.022, 7, Color(0.28, 0.12, 0.06, 0.6))
	for w: float in WINDOWS:      # a radiator under each window
		for i in 11: k.box("metal", DockKit.at(Vector3(-5.40, 0.62, w - 0.45 + 0.09 * i)), Vector3(0.10, 0.70, 0.06), 0.02, WardProps.CREAM)
	for q in PANELS: WardProps.panel_light(k, DockKit.at(Vector3(0, ROOM.end.y, q[0])), q[1] if q[1] != "" else "dead")
	for q in [Vector3(-1.5, 3.395, -13.2), Vector3(0.9, 3.395, -16.8), Vector3(-2.1, 3.395, 0.6), Vector3(2.1, 3.395, -23.1), Vector3(1.5, 3.395, -5.4)]:      # panels that came down: a black hole, a loose wire, and the panel on the floor
		k.box("hole", DockKit.at(q), Vector3(0.6, 0.012, 0.6), 0.0); var l := k.rng.randf_range(0.4, 1.0); k.tube("metal", Transform3D.IDENTITY, DockKit.bend([q + Vector3(0.1, 0, 0), q + Vector3(0.14, -l * 0.6, 0.05), q + Vector3(0.02, -l, 0.1)], 0.2), 0.006, 5, WardProps.DARK)
		k.box("plaster", DockKit.at(Vector3(q.x + 0.5, 0.02, q.z + 0.35), k.rng.randf() * 3.0, 0.03), Vector3(0.58, 0.018, 0.4), 0.002, Color.WHITE, 3.0)

func _beds(k: DockKit) -> void:
	for side: int in [1, -1]:
		for i in 11:
			var z := bed_z(i); var n := ""; for q in DRAWN: if DRAWN[q] == [side, i]: n = q
			var turn := -PI * 0.5 * side; var bz := z - 0.72 if n != "" else z + k.rng.randf_range(-0.08, 0.08); var askew := 0.0 if n != "" else k.rng.randf_range(-0.05, 0.05); var x := DockKit.at(Vector3(side * 4.36, 0, bz), turn + askew); var fed: bool = side == -1 and i == 7
			WardProps.bed(k, x, 0.5 if fed else k.rng.randf_range(0.0, 0.35), fed); solid(x * DockKit.at(Vector3(0, WardProps.UNDER + 0.11, 0)), Vector3(0.95, 0.22, 2.1), "wood"); solids[-1].bed = true
			for e in [-1.04, 1.04]: solid(x * DockKit.at(Vector3(0, 0.88, e)), Vector3(0.9, 0.36, 0.04), "metal"); solids[-1].bed = true
			var lz := z + 1.1; if i < 10 or side < 0: WardProps.locker(k, DockKit.at(Vector3(side * 5.2, 0, lz), turn)); solid(DockKit.at(Vector3(side * 5.2, 0.42, lz)), Vector3(0.44, 0.82, 0.48), "metal")
			if n != "": _bay(k, n, side, z)
			elif i % 2 == 0: var c := Curtain.make(DockKit.at(Vector3(side * 4.2, 0, z + 1.4)), 2.5, side * 2.0 + i, _dye(k)); add_child(c); c.across = 0.14; c._want = 0.14; c._show(); _rail(k, Vector3(side * AISLE, 0, z + 1.4), Vector3(side * 5.5, 0, z + 1.4))      # drawn back against the aisle
			if i % 3 == 1 and n == "": WardProps.drip(k, DockKit.at(Vector3(side * 4.9, 0, z - 0.72), k.rng.randf() * 3.0))
func _dye(k: DockKit) -> Color: return Color(0.60, 0.585, 0.48) * k.rng.randf_range(0.85, 1.1) if k.rng.randf() < 0.7 else Color(0.36, 0.47, 0.41)
func _rail(k: DockKit, a: Vector3, b: Vector3) -> void:
	var y := Curtain.HEM + Curtain.HIGH + 0.03; a.y = y; b.y = y; k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([a, b]), 0.012, 7, WardProps.STEEL, 1.0)
	for f in [0.06, 0.94]: var p := a.lerp(b, f); k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([p, Vector3(p.x, 3.4, p.z)]), 0.006, 5, WardProps.STEEL, 1.0)

const LAMP := 12.0
func _bay(k: DockKit, n: String, side: int, z: float) -> void:
	var half := 1.37; var front := Curtain.make(DockKit.at(Vector3(side * AISLE, 0, z), -PI * 0.5), half * 2.0, z, _dye(k)); var ends := []
	for e in [-half, half]: var c := Curtain.make(DockKit.at(Vector3(side * 4.2, 0, z + e)), 2.56, z + e, _dye(k)); ends.append(c); var x := DockKit.at(Vector3(side * 4.2, Curtain.HEM + Curtain.HIGH * 0.5, z + e)); cloth.append({inv = x.affine_inverse(), x = x, hs = Vector3(1.28, Curtain.HIGH * 0.5, 0.03), material = "cloth", round = false}); _rail(k, Vector3(side * AISLE, 0, z + e), Vector3(side * 5.5, 0, z + e))
	_rail(k, Vector3(side * AISLE, 0, z - half), Vector3(side * AISLE, 0, z + half))
	for c: Curtain in [front] + ends: add_child(c); curtains.append(c)
	var coat := n in COATS; if coat: WardProps.drip(k, DockKit.at(Vector3(side * 3.6, 0, z + 0.55), side * -PI * 0.5), true)
	var at_ := Vector3(side * 5.28, 1.62, z - 0.95); k.box("metal", DockKit.at(at_ + Vector3(side * 0.08, 0.05, 0)), Vector3(0.14, 0.05, 0.05), 0.006, WardProps.STEEL); var glow := _shining(Color(1.0, 0.78, 0.45), 0.0); glow.emission_enabled = true; var o := MeshInstance3D.new(); var ball := SphereMesh.new(); ball.radius = 0.045; ball.height = 0.09; o.mesh = ball; o.material_override = glow; o.position = at_; o.layers = 2; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)
	var l := _spot(at_, Vector3(side * 3.3, 1.15, z + 0.55), Color(1.0, 0.80, 0.52), 0.0, 50, 5.2, true, 0.7); l.spot_angle_attenuation = 1.6; l.light_size = 0.0; l.light_specular = 0.2; l.shadow_normal_bias = 0.5; l.light_volumetric_fog_energy = 0.4; l.shadow_caster_mask = ~Curtain.SHADE; l.visible = false
	bays[n] = {side = side, z = z, front = front, ends = ends, lamp = l, glow = glow, lit = coat, on = 1.0 if coat else 0.0, coat = coat}
## Where somebody stands behind the curtain, and the floor in front of it.
func inside(n: String) -> Vector3: return Vector3(bays[n].side * 3.5, 0, bays[n].z + 0.55)
func light(n: String) -> void: bays[n].lit = true
func pull_back(n: String) -> void: light(n); bays[n].front.open()
func close_bays() -> void:
	for n in bays: var b: Dictionary = bays[n]; b.lit = b.coat; b.on = 1.0 if b.coat else 0.0; for c: Curtain in [b.front] + b.ends: c.reset()

## The nurses' desk: a counter on the side of the far doors and one behind you, between two columns, with a sign over it.
func _station(k: DockKit) -> void:
	WardProps.counter(k, DockKit.at(DESK), 2.2, -1.0); solid(DockKit.at(DESK + Vector3(0, 0.56, 0)), Vector3(2.28, 1.12, 0.66), "wood", true); WardProps.counter(k, DockKit.at(BACK_DESK), 2.2, 1.0); solid(DockKit.at(BACK_DESK + Vector3(0, 0.56, 0)), Vector3(2.28, 1.12, 0.66), "wood", true)
	for s in [-1.0, 1.0]: var x := DockKit.at(Vector3(s * COLUMN_X, 1.7, DESK.z + 0.1)); k.box("wall", x, Vector3(0.42, 3.4, 0.46), 0.012, Color.WHITE, 2.0); solid(x, Vector3(0.42, 3.4, 0.46), "stone", true)
	WardProps.monitor(k, DockKit.at(DESK + Vector3(-0.72, 1.12, 0.02), 0.25)); WardProps.chair(k, DockKit.at(Vector3(1.9, 0, -8.3), -2.3)); WardProps.chair(k, DockKit.at(Vector3(1.6, 0.24, -6.0), 0.6, PI * 0.5))
	k.box("metal", DockKit.at(DESK + Vector3(0.62, 1.155, 0.1), 0.2), Vector3(0.2, 0.07, 0.24), 0.02, WardProps.DARK); k.tube("metal", DockKit.at(DESK + Vector3(0.62, 1.22, 0.1), 0.2), DockKit.bend([Vector3(0.0, 0, -0.1), Vector3(0.0, 0.04, -0.06), Vector3(0.0, 0.04, 0.06), Vector3(0.0, 0, 0.1)], 0.03), 0.022, 7, WardProps.DARK)      # the telephone
	k.box("metal", DockKit.at(Vector3(0, 2.72, DESK.z + 0.1)), Vector3(2.38, 0.34, 0.06), 0.006, Color(0.06, 0.13, 0.11, 0.35)); for s in [-0.9, 0.9]: k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([Vector3(s, 2.88, DESK.z + 0.1), Vector3(s, 3.4, DESK.z + 0.1)]), 0.008, 5, WardProps.STEEL)
	for i in 14: k.box("linen", DockKit.at(DESK + Vector3(k.rng.randf_range(-1.0, 1.0), 1.125 + 0.0015 * i, k.rng.randf_range(-0.25, 0.25)), k.rng.randf() * 6.0), Vector3(0.21, 0.001, 0.297), 0.0, Color(0.6, 0.58, 0.5, k.rng.randf_range(0.0, 0.5)), 7.0)

func _clutter(k: DockKit) -> void:
	WardProps.cart(k, DockKit.at(CART), 2.0); solid(DockKit.at(CART + Vector3(0, 0.53, 0)), Vector3(2.0, 1.06, 0.62), "wood", true); solids[-1].soft = 9; solids[-1].left = 9; solids[-1].what = "The cart"      # linen: it stops some rounds, and then none
	WardProps.sink(k, DockKit.at(Vector3(-5.5, 0, 4.9), PI * 0.5)); WardProps.wheelchair(k, DockKit.at(Vector3(-2.3, 0, 1.6), 0.7)); solid(DockKit.at(Vector3(-2.3, 0.45, 1.6), 0.7), Vector3(0.62, 0.9, 0.8), "metal", true)
	WardProps.wheelchair(k, DockKit.at(Vector3(-2.1, 0.33, -20.4), 2.2, 0, PI * 0.5)); solid(DockKit.at(Vector3(-2.1, 0.3, -20.4)), Vector3(0.8, 0.6, 0.8), "metal", true)
	WardProps.drip(k, DockKit.at(Vector3(1.9, 0.06, -17.4), 0.5, PI * 0.5)); k.box("metal", DockKit.at(Vector3(5.2, 0.95, -27.9)), Vector3(0.5, 1.9, 0.9), 0.012, WardProps.GREEN); solid(DockKit.at(Vector3(5.2, 0.95, -27.9)), Vector3(0.5, 1.9, 0.9), "metal")
	for i in 3: k.lathe("metal", DockKit.at(Vector3(-4.9 + 0.3 * i, 0, -28.6)), [Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.115, 0.02), Vector2(0.115, 1.15), Vector2(0.08, 1.27), Vector2(0.03, 1.31), Vector2(0.03, 1.42), Vector2(0.0, 1.42)], 16, Color(0.07, 0.09, 0.10, 0.45))      # oxygen
	for i in 70: var p := Vector3(k.rng.randf_range(-5.0, 5.0), 0.004 + 0.0002 * i, k.rng.randf_range(-28.0, 6.0)); k.box("linen", DockKit.at(p, k.rng.randf() * 6.0, k.rng.randf_range(-0.02, 0.02)), Vector3(0.21, 0.001, 0.297) * k.rng.randf_range(0.6, 1.0), 0.0, Color(0.5, 0.48, 0.41, k.rng.randf_range(0.0, 0.6)), 7.0)
	for i in 90: var p := Vector3(k.rng.randf_range(4.2, 5.4) * (1.0 if k.rng.randf() < 0.5 else -1.0), 0.005, k.rng.randf_range(-28.5, 6.5)); k.box("wall", DockKit.at(p, k.rng.randf() * 6.0, k.rng.randf_range(-0.1, 0.1)), Vector3(k.rng.randf_range(0.03, 0.14), 0.008, k.rng.randf_range(0.03, 0.14)), 0.001, Color.WHITE, 2.0)      # tiles off the walls

func _signs() -> void:
	var z := ROOM.position.z; var o := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(2.5, 0.5, 0.05); o.mesh = b; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.03, 0.085, 0.07); m.roughness = 0.45; o.material_override = m; o.position = Vector3(0, 2.72, z + 0.04); o.layers = 2; add_child(o)
	_text("ADMINISTRATION", DockKit.at(Vector3(0, 2.78, z + 0.07)), 0.26); _text("by lift, ground floor", DockKit.at(Vector3(0, 2.57, z + 0.07)), 0.12)
	for e in [[0.14, 0.0], [0.06, PI]]: _text("NURSES", DockKit.at(Vector3(0, 2.72, DESK.z + e[0]), e[1]), 0.27)
	_text("WARD 3", DockKit.at(Vector3(5.49, 2.55, ENTRY_Z), -PI * 0.5), 0.34, Color(0.10, 0.17, 0.14)); _text("NOW WASH YOUR HANDS", DockKit.at(Vector3(-5.49, 2.1, 4.9), PI * 0.5), 0.1, Color(0.30, 0.05, 0.04))
	for side in [1, -1]: for i in 11: _text(str(i + 1 if side > 0 else 22 - i), DockKit.at(Vector3(side * 5.49, 1.86, bed_z(i)), -PI * 0.5 * side), 0.2, Color(0.08, 0.12, 0.10))

# ---- light and air

func _environment() -> void:
	super(); env.ambient_light_color = Color(0.52, 0.64, 0.60); env.ambient_light_energy = 0.15; env.fog_light_color = Color(0.030, 0.040, 0.038); env.fog_depth_begin = 8.0; env.fog_depth_end = 52.0; env.fog_density = 0.7; env.volumetric_fog_density = 0.012; env.volumetric_fog_albedo = Color(0.78, 0.86, 0.80)
	_probe.position = Vector3(0, 1.7, -11.0); _probe.size = Vector3(11.4, 3.6, 36.4); _probe.origin_offset = Vector3(0, -0.3, 4.0)

## Light only comes out of things you can see: the panels in the ceiling, the windows, the lift, the bedside lamps. What a panel lights below it is thrown back up once, from the floor: that is what you see the ceiling and the undersides by.
func _lights() -> void:
	for q in PANELS:
		if q[1] != "": _panel(q[0], q[1])
	for w in [-19.0, -13.4, -7.8]:      # the moon, through what the planks leave open
		var l := _spot(Vector3(-9.4, 5.6, w - 1.2), Vector3(-5.5, 2.2, w), Color(0.46, 0.62, 0.95), 10.0, 12, 13.0, true, 0.3); l.light_size = 0.02; l.light_volumetric_fog_energy = 1.1; l.light_specular = 0.5; _second.append(l); _outside.append(l)
	var lift := OmniLight3D.new(); lift.position = Vector3(0, 2.4, -31.2); lift.light_color = Color(1.0, 0.80, 0.55); lift.light_energy = 2.2; lift.omni_range = 5.0; lift.shadow_enabled = false; add_child(lift)

