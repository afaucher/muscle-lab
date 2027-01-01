class_name Hospital
extends Dockyard
## What the rooms of the hospital share: tiled walls, vinyl floors, light panels that flicker and are mirrored in the floor, doors, signs, and things that stop only so many rounds.
## A room builds its parts into a DockKit in _ready and ends with _finish(k); it says where the panels hang (panels), where anybody can walk (area) and what hides without stopping anything (hides).

const SHADERS := {wall = "ward_wall", plaster = "ward_wall", floor = "ward_floor", hall_floor = "ward_floor", linen = "linen", metal = "metal", wood = "wood", concrete = "concrete"}
const TUBE := 3.2
const COLD := Color(0.80, 0.95, 0.86)
var panels := []      # lights in the ceiling, over x = 0: [z, how well it works ("" = dead)]
var high := 3.4; var half_wide := 5.5
var cloth: Array[Dictionary] = []      # nobody walks through these, bullets do
var _floor: ShaderMaterial; var _outside: Array[Light3D] = []; var _bright := {tube = 1.0, tube_a = 1.0, tube_b = 1.0}

func area() -> Rect2: return Rect2()
func hides(_o: Vector3, _d: Vector3, _far: float) -> bool: return false

func _finish(k: DockKit) -> void:
	var mats := {}
	for m in SHADERS: var s := ShaderMaterial.new(); s.shader = load("res://world/%s.gdshader" % SHADERS[m]); s.set_shader_parameter("tex", DockKit.noise()); mats[m] = s
	for g in [["tube", Color(0.84, 0.95, 0.90), TUBE], ["tube_a", Color(0.84, 0.95, 0.90), TUBE], ["tube_b", Color(0.90, 0.96, 0.84), TUBE], ["dead", Color.BLACK, 0.0], ["hole", Color.BLACK, 0.0], ["night", Color(0.30, 0.45, 0.68), 0.55], ["warm", Color(1.0, 0.78, 0.50), 5.0]]: _glow[g[0]] = _shining(g[1], g[2])
	for g in _glow: mats[g] = _glow[g]
	_glow.hole.albedo_color = Color(0.008, 0.008, 0.008); _glow.hole.roughness = 1.0; _glow.hole.metallic_specular = 0.0
	k.build(self, mats, 2); _floor = mats.floor; _floor.set_shader_parameter("half_wide", half_wide); _floor.set_shader_parameter("high", high); _signs(); _environment(); _lights(); _set_quality()
	for l in find_children("*", "Light3D", true, false): l.light_cull_mask &= ~16      # the passage has its own lamps
func _signs() -> void: pass
static func _shining(c: Color, e: float) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = Color(0.05, 0.05, 0.05); m.emission_enabled = e > 0.0; m.emission = c; m.emission_energy_multiplier = e; m.roughness = 0.3; return m

func _process(dt: float) -> void:
	_t += dt
	for g in ["tube_a", "tube_b"]:
		var s := 0.37 if g == "tube_a" else 0.0; var on := 1.0
		if fmod(_t * 0.19 + s, 1.0) > 0.72: on = 0.1 if fmod(sin(floor(_t * 21.0) * 12.9898 + s) * 43758.5453, 1.0) > 0.0 else 1.0
		_glow[g].emission_energy_multiplier = TUBE * on
		for q in _tubes: if q.group == g: q.light.light_energy = q.base * on
		_bright[g] = on
	var p := PackedVector4Array()      # the floor is told how bright each panel is, so that what it mirrors flickers with them
	for i in 6: p.append(Vector4(panels[i][0], 1.9 * _bright.get(panels[i][1], 0.0), 0.55, 0.24) if i < panels.size() else Vector4(1e4, 0.0, 0.55, 0.24))
	_floor.set_shader_parameter("panel", p)
	for n in doors:
		var d: Dictionary = doors[n]; if d.open != d.want: d.open = move_toward(d.open, d.want, dt * (1.1 if d.slide else 4.0 if d.want > 0.0 else 0.9)); _hang_door(d)

func _wall(k: DockKit, a: Vector3, b: Vector3) -> void: var x := DockKit.at((a + b) * 0.5); k.box("wall", x, b - a, 0.0, Color.WHITE, 2.0); solid(x, b - a, "stone")
func _text(s: String, x: Transform3D, tall: float, col := Color(0.74, 0.76, 0.68)) -> void:
	var l := Label3D.new(); l.text = s; l.font_size = 96; l.pixel_size = tall / 96.0; l.outline_size = 0; l.modulate = col; l.shaded = true; l.double_sided = false; l.layers = 2; l.transform = x; l.alpha_cut = Label3D.ALPHA_CUT_DISCARD; add_child(l)

# ---- doors

var doors := {}      # name -> {leaves: [[node, where it hangs, -1 or 1]], solids, open, want, slide}
## Two leaves (or one, hinged on the left), half = half the width of the opening. They turn towards the door's own +Z; a lift's slide apart.
func _door(n: String, x: Transform3D, half: float, leaves := 2, slide := false) -> void:
	var q := {leaves = [], solids = [], open = 0.0, want = 0.0, slide = slide, wide = half}; var w := half if leaves == 2 else half * 2.0; var g := w - 0.03
	for s: float in [-1.0, 1.0].slice(0, leaves):
		var d := DockKit.new(); d.rng.seed = 9; var h := Node3D.new(); add_child(h); h.transform = x * DockKit.at(Vector3(s * half, 0, 0)); var mid := -s * w * 0.5
		if slide: d.box("metal", DockKit.at(Vector3(mid, 1.11, 0)), Vector3(g + 0.02, 2.2, 0.04), 0.004, WardProps.STEEL, 1.0)
		else:
			for b in [[Vector3(mid, 0.66, 0), Vector3(g, 1.28, 0.05)], [Vector3(mid, 2.02, 0), Vector3(g, 0.42, 0.05)], [Vector3(mid - g * 0.5 + 0.185, 1.555, 0), Vector3(0.37, 0.51, 0.05)], [Vector3(mid + g * 0.5 - 0.185, 1.555, 0), Vector3(0.37, 0.51, 0.05)]]: d.box("metal", DockKit.at(b[0]), b[1], 0.004, WardProps.GREEN)
			for f in [-1.0, 1.0]: d.box("metal", DockKit.at(Vector3(mid, 0.2, f * 0.028)), Vector3(g - 0.07, 0.34, 0.006), 0.002, WardProps.STEEL, 1.0); d.box("metal", DockKit.at(Vector3(mid - s * (w * 0.5 - 0.16), 1.05, f * 0.03)), Vector3(0.1, 0.34, 0.008), 0.002, WardProps.STEEL, 1.0)
		var m := ShaderMaterial.new(); m.shader = load("res://world/metal.gdshader"); m.set_shader_parameter("tex", DockKit.noise()); d.build(h, {metal = m}, 2); q.leaves.append([h, h.transform, s]); var o := x * DockKit.at(Vector3(s * half + mid, 1.12, 0)); q.solids.append({inv = o.affine_inverse(), x = o, hs = Vector3(w * 0.5 - 0.01, 1.12, 0.04), material = "metal", round = false, leaf = true})
	doors[n] = q; solids.append_array(q.solids)
func _hang_door(d: Dictionary) -> void:
	var k := smoothstep(0.0, 1.0, d.open)
	for l in d.leaves: l[0].transform = l[1] * (Transform3D(Basis.IDENTITY, Vector3(l[2] * d.wide * 0.96 * k, 0, 0)) if d.slide else Transform3D(Basis(Vector3.UP, l[2] * k * 1.65), Vector3.ZERO))
	for s in d.solids:
		if d.open > 0.25: solids.erase(s)
		elif not solids.has(s): solids.append(s)
func open_door(n: String, open := true) -> void: doors[n].want = 1.0 if open else 0.0
func shut_now() -> void:
	for n in doors: doors[n].want = 0.0; doors[n].open = 0.0; _hang_door(doors[n])

# ---- cover that gives out

var _rags: Array[Dictionary] = []
## Some things stop rounds until they have been shot to rags. What they are, when this round was the last one it could stop; otherwise "".
func wear(at_: Vector3, rounds := 1) -> String:
	for s in solids:
		if not s.has("left"): continue
		var q: Vector3 = (s.inv * at_).abs() - s.hs; if maxf(q.x, maxf(q.y, q.z)) > 0.05: continue
		s.left -= rounds; if s.left > 0: return ""
		solids.erase(s); _rags.append(s); _gives_out(s); return s.what
	return ""
func _gives_out(_s: Dictionary) -> void: pass
func mend() -> void:
	solids.append_array(_rags); _rags.clear()
	for s in solids: if s.has("left"): s.left = s.soft

# ---- light

## What a panel lights below it is thrown back up once, from the floor: that is what you see the ceiling and the undersides by.
func _panel(z: float, group: String) -> void:
	var e := 5.6; var l := _spot(Vector3(0, high - 0.07, z), Vector3(0, 0, z), COLD, e, 76, 9.5, true, 0.9); l.light_size = 0.22; l.shadow_normal_bias = 2.0; l.shadow_bias = 0.09; l.light_specular = 0.3; l.light_volumetric_fog_energy = 1.1; _second.append(l); _tubes.append({light = l, base = e, group = group})
	var up := _spot(Vector3(0, -0.5, z), Vector3(0, 4, z), Color(0.66, 0.82, 0.72), 1.05, 80, 8.0, false, 0.7); up.light_specular = 0.0; up.light_volumetric_fog_energy = 0.0; _tubes.append({light = up, base = 1.05, group = group})

## Lamps that tell you who is there keep their shadows on any computer.
func _set_quality() -> void:
	var hi := quality == "high"; env.volumetric_fog_enabled = hi; env.ssr_enabled = hi; env.ssao_enabled = hi; env.ssil_enabled = hi; env.fog_density = 0.6 if hi else 0.8; env.tonemap_exposure = 1.18
	for l in _second: l.shadow_enabled = hi
	for l in _outside: l.visible = hi      # without shadows it would come through the wall
