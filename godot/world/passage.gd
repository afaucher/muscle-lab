class_name Passage
extends Node3D
## The way between two halls: a door, a short service corridor full of pipes and steam, another door. You come in at z = 0 and walk along -Z to z = -LONG.
## It looks the same from whichever hall it hangs on, so while both doors are shut the hall behind it can be changed without anyone seeing.

const LONG := 8.0; const HALF := 1.0; const HIGH := 2.75
const LAYER := 16                    # its own light layer: lamps in the halls don't shine through its walls, nor its lamps into them
const WALL := 0.4                    # how thick the hall's wall is; the doors stand in the middle of it
var _leaf: Array[Node3D] = []; var _want := [0.0, 0.0]; var _open := [0.0, 0.0]; var _spill: Array[SpotLight3D] = []; var _tube: StandardMaterial3D; var _tube_light: OmniLight3D; var _t := 0.0; var _signs: Array[StandardMaterial3D] = []
var solids: Array[Dictionary] = []   # in its own space

func _ready() -> void:
	var k := DockKit.new(); k.rng.seed = 77; var g := k.buf("ground"); var id := []; var a := WALL; var b := -LONG - WALL
	for c in [Vector3(-HALF, 0.001, b), Vector3(HALF, 0.001, b), Vector3(HALF, 0.001, a), Vector3(-HALF, 0.001, a)]: id.append(g.vert(c, Vector3.UP, Vector3.RIGHT, Vector2(c.x, c.z), Color.WHITE, c, 0.0, Vector3.ONE * 50.0, 0.0, -1.0))
	g.quad(id[0], id[1], id[2], id[3])
	for s in [-1.0, 1.0]: _block(k, "concrete", Vector3(s * (HALF + 0.1), HIGH * 0.5, -LONG * 0.5), Vector3(0.2, HIGH, LONG + 0.02), 2.0)
	_block(k, "concrete", Vector3(0, HIGH + 0.1, -LONG * 0.5), Vector3(HALF * 2 + 0.4, 0.2, LONG + 0.02), 3.0)
	for z in [-0.02, -LONG + 0.02]:   # round the doors
		for s in [-1.0, 1.0]: k.box("concrete", DockKit.at(Vector3(s * (HALF + 0.57) * 0.5, HIGH * 0.5, z)), Vector3(HALF - 0.57, HIGH, 0.04), 0.0, Color.WHITE, 2.0)
		k.box("concrete", DockKit.at(Vector3(0, (HIGH + 2.19) * 0.5, z)), Vector3(1.14, HIGH - 2.19, 0.04), 0.0, Color.WHITE, 3.0)
	for i in 3: k.box("concrete", DockKit.at(Vector3(0, HIGH - 0.08, -LONG * (0.2 + 0.3 * i))), Vector3(HALF * 2, 0.16, 0.22), 0.02, Color.WHITE, 3.0)
	# pipes along the left, two of them hot; a cable tray on the right
	var teal := Color(0.13, 0.2, 0.2, 0.55); var rust := Color(0.30, 0.09, 0.06, 0.6); var iron := Color(0.16, 0.17, 0.17, 0.5)
	for q in [[-0.82, 2.28, 0.105, teal], [-0.84, 1.98, 0.075, rust], [-0.87, 1.78, 0.045, iron], [-0.62, 2.45, 0.05, iron]]:
		k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([Vector3(q[0], q[1], 0), Vector3(q[0], q[1], -LONG)]), q[2], 14, q[3]); var z := -0.9
		while z > -LONG: k.lathe("metal", DockKit.at(Vector3(q[0], q[1], z), 0, PI * 0.5), [Vector2(q[2], -0.035), Vector2(q[2] * 1.25 + 0.004, -0.035), Vector2(q[2] * 1.25 + 0.004, 0.035), Vector2(q[2], 0.035)], 14, Color(q[3], 0.65)); z -= 1.55
	k.tube("metal", Transform3D.IDENTITY, DockKit.bend([Vector3(-0.84, 1.98, -3.4), Vector3(-0.84, 0.5, -3.4), Vector3(-0.84, 0.5, -4.6), Vector3(-0.84, -0.1, -4.6)], 0.12), 0.06, 14, rust)
	k.tube("metal", DockKit.at(Vector3(-0.70, 1.25, -3.4), PI * 0.5), _ring(0.13), 0.013, 6, Color(0.5, 0.05, 0.03, 0.4)); k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([Vector3(-0.84, 1.25, -3.4), Vector3(-0.69, 1.25, -3.4)]), 0.014, 6, iron)
	for z in [-1.2, -4.0, -6.8]: k.box("metal", DockKit.at(Vector3(-0.92, 2.05, z)), Vector3(0.18, 0.7, 0.05), 0.004, iron)
	for s in [-0.12, 0.12]: k.box("metal", DockKit.at(Vector3(0.78 + s, 2.42, -LONG * 0.5)), Vector3(0.02, 0.06, LONG), 0.003, iron)
	for i in 22: k.box("metal", DockKit.at(Vector3(0.78, 2.41, -0.2 - i * 0.36)), Vector3(0.24, 0.02, 0.03), 0.002, iron)
	for i in 4: k.tube("metal", Transform3D.IDENTITY, PackedVector3Array([Vector3(0.7 + i * 0.05, 2.445, 0), Vector3(0.7 + i * 0.05, 2.44, -LONG * 0.5), Vector3(0.7 + i * 0.05, 2.445, -LONG)]), 0.013, 6, Color(0.035, 0.035, 0.04, 0.1))
	DockProps.cabinet(k, DockKit.at(Vector3(0.99, 1.45, -2.4), -PI * 0.5), Vector3(0.42, 0.6, 0.15), Color(0.4, 0.12, 0.06, 0.3))
	DockProps.litter(k, 16, Rect2(-0.8, -LONG + 0.5, 1.6, LONG - 1.0), func(_p: Vector3) -> bool: return false)
	for e in 2: var x := _door_at(e); DockProps.door_frame(k, x)
	var mats := {}
	for m in ["concrete", "ground", "metal", "wood"]: var s := ShaderMaterial.new(); s.shader = load("res://world/%s.gdshader" % m); s.set_shader_parameter("tex", DockKit.noise()); mats[m] = s
	var none := PackedVector4Array(); none.resize(9); none[0] = Vector4(0.1, 2.5, -LONG * 0.5, 5.0); var dir := PackedVector4Array(); dir.resize(9); dir[0] = Vector4(0, 0, 0.6, 0); mats.ground.set_shader_parameter("lamp_at", none); mats.ground.set_shader_parameter("lamp_dir", dir); mats.ground.set_shader_parameter("col_z", PackedFloat32Array([900.0, 900.0, 900.0, 900.0, 900.0])); mats.ground.set_shader_parameter("wet", 0.62)
	k.build(self, mats, LAYER)
	for e in 2:   # the doors turn on their hinges
		var d := DockKit.new(); d.rng.seed = 5 + e; DockProps.door_leaf(d, Transform3D.IDENTITY); var hinge := Node3D.new(); add_child(hinge); hinge.transform = _door_at(e) * DockKit.at(Vector3(-0.49, 0, 0.06)); d.build(hinge, mats, LAYER | 2); _leaf.append(hinge)
	# light: one tired tube, and a red lamp over each door that goes green when it lets you through
	_tube = StandardMaterial3D.new(); _tube.albedo_color = Color(0.02, 0.02, 0.02); _tube.emission_enabled = true; _tube.emission = Color(1.0, 0.86, 0.66); _tube.emission_energy_multiplier = 6.0
	var t := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.018; c.bottom_radius = 0.018; c.height = 1.2; t.mesh = c; t.material_override = _tube; t.rotation.x = PI * 0.5; t.position = Vector3(0.1, HIGH - 0.24, -LONG * 0.5); t.layers = LAYER; add_child(t)
	_tube_light = _omni(Vector3(0.1, HIGH - 0.4, -LONG * 0.5), Color(1.0, 0.84, 0.64), 2.4, 5.5)
	for e in 2:
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.1, 0.01, 0.01); m.emission_enabled = true; _signs.append(m); var o := MeshInstance3D.new(); var q := BoxMesh.new(); q.size = Vector3(0.3, 0.08, 0.05); o.mesh = q; o.material_override = m; o.layers = LAYER | 2; add_child(o); o.position = Vector3(0, 2.32, WALL + 0.03) if e == 0 else Vector3(0, 2.32, -LONG + 0.07)
	_omni(Vector3(0, 2.1, -0.4), Color(1.0, 0.16, 0.06), 0.5, 2.2); _omni(Vector3(0, 2.1, -LONG + 0.4), Color(1.0, 0.16, 0.06), 0.5, 2.2)
	for e in 2:   # what falls through the open door on to the floor of the hall
		var l := SpotLight3D.new(); add_child(l); var z := -1.6 if e == 0 else -LONG + 1.6;
		l.position = Vector3(0, 2.0, z); l.rotation = Vector3(-0.42, PI if e == 0 else 0.0, 0); l.light_color = Color(1.0, 0.84, 0.64); l.light_energy = 0.0; l.spot_angle = 38; l.spot_range = 7.5; l.shadow_enabled = true; l.light_specular = 0.2; l.visible = false; _spill.append(l)
	_steam()

func _door_at(e: int) -> Transform3D: return DockKit.at(Vector3(0, 0, WALL * 0.5), PI) if e == 0 else DockKit.at(Vector3(0, 0, -LONG - WALL * 0.5), PI)
func _omni(at: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D: var l := OmniLight3D.new(); l.position = at; l.light_color = col; l.light_energy = energy; l.omni_range = reach; l.light_cull_mask = LAYER | 1; l.light_volumetric_fog_energy = 0.6; add_child(l); return l
func _ring(r: float) -> PackedVector3Array:
	var p := PackedVector3Array(); for i in 19: var g := TAU * i / 18.0; p.append(Vector3(cos(g) * r, sin(g) * r, 0))
	return p
func _block(k: DockKit, mat: String, at: Vector3, size: Vector3, kind: float) -> void: k.box(mat, DockKit.at(at), size, 0.0, Color.WHITE, kind); solids.append({x = DockKit.at(at), hs = size * 0.5, material = "stone"})

## Steam leaking from the joints: jets that rise, spread and tear into rags.
var _mist: MultiMeshInstance3D
func _steam() -> void:
	_mist = Steam.make([[Vector3(-0.72, 1.98, -2.45), 1.5, 0.55, 0.9], [Vector3(-0.70, 0.55, -4.55), 2.2, 0.75, 1.0], [Vector3(-0.66, 2.0, -5.6), 1.4, 0.5, 0.8]], Vector3(0.1, HIGH, -LONG * 0.5), Color(1.0, 0.9, 0.78)); add_child(_mist)
	var h := AudioStreamPlayer3D.new(); var s: AudioStreamWAV = load("res://sound/hiss.wav").duplicate(); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = int(s.get_length() * s.mix_rate); h.stream = s; h.volume_db = -14.0; h.bus = "SFX"; h.unit_size = 1.2; h.max_distance = 9.0; h.autoplay = true; h.position = Vector3(-0.7, 1.4, -3.8); add_child(h)

## Doors: 0 the one you come in by, 1 the one that lets you into the next hall. Swings by itself; the caller makes the noise.
func swing(e: int, open: bool) -> void: _want[e] = 1.0 if open else 0.0
func shut(e: int) -> bool: return _open[e] <= 0.001 and _want[e] == 0.0
func place(x: Transform3D) -> void: transform = x; if _mist: _mist.multimesh.mesh.material.set_shader_parameter("lamp", x * Vector3(0.1, HIGH, -LONG * 0.5))
func slam() -> void: for e in 2: _want[e] = 0.0; _open[e] = 0.0; _place(e)

func _place(e: int) -> void:
	var o: float = _open[e]; var turn := smoothstep(0.0, 1.0, o) * 1.72; _leaf[e].transform = _door_at(e) * DockKit.at(Vector3(-0.49, 0, 0.06), turn if e == 0 else -turn)
	_spill[e].visible = o > 0.01; _spill[e].light_energy = 5.0 * o; var m := _signs[e]; var go: bool = _want[e] > 0.0; m.emission = Color(0.1, 1.0, 0.35) if go else Color(1.0, 0.07, 0.02); m.emission_energy_multiplier = 3.5

func _process(dt: float) -> void:
	_t += dt
	for e in 2: _open[e] = move_toward(_open[e], _want[e], dt * (1.15 if _want[e] > 0.0 else 2.0)); _place(e)
	var on := 1.0 if fmod(_t * 0.13, 1.0) < 0.86 or fmod(sin(floor(_t * 21.0) * 12.9898) * 43758.5453, 1.0) > 0.1 else 0.25; _tube.emission_energy_multiplier = 6.0 * on; _tube_light.light_energy = 2.4 * on

## What a bullet can hit here, in the hall's space.
func hard() -> Array:
	var out := []; for s in solids: var x: Transform3D = global_transform * s.x; out.append({x = x, inv = x.affine_inverse(), hs = s.hs, material = s.material, round = false})
	for e in 2: if _open[e] < 0.5: var x := global_transform * _door_at(e) * DockKit.at(Vector3(0, 1.1, 0)); out.append({x = x, inv = x.affine_inverse(), hs = Vector3(0.57, 1.1, 0.1), material = "metal", round = false})
	return out
