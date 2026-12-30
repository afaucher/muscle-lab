class_name FirstPerson extends Node3D
## The player's gun and hands. Add it as a child of the camera. The meshes are made by the python files in player/make.
##   hold(kind)  0 pistol, 1 the same pistol with exploding rounds, 2 machine gun, 3 pump shotgun
##   fire(last)  one shot. `last` true leaves the pistol's slide locked back
##   reload(s)   the whole reload, lasting s seconds; firing or changing gun cuts it short
##   aim(point)  a point in the world to turn towards; call it every frame
##   sway(dt)    moves everything on. It runs by itself; call it yourself only to drive the clock (slow motion, stills), and then it stops running by itself
##   muzzle()    where the barrel ends, in the world
const MESH := "res://player/mesh/"
const FOV := 50.0                        # the view the rig was laid out in; it looks the same at any other
const LAYER := 1 << 18                   # its own light layer, so its own lamps touch nothing else
const BIG := 1.25
const RAKE := deg_to_rad(-17.0)          # how the grip leans

## Millimetres, in the gun's own space: x right, y up, -z forward, the bore along z.
const GUNS := [
	{muzzle = Vector3(0, 28, -172), port = Vector3(8, 36, -60), throw = Vector3(1.0, 1.5, 0.35), at = Vector3(0.118, -0.098, -0.36), kick = 1.0, climb = 1.0, flash = 1.0, still = Vector3(0, 0, 0)},
	{muzzle = Vector3(0, 28, -172), port = Vector3(8, 36, -60), throw = Vector3(1.0, 1.5, 0.35), at = Vector3(0.118, -0.098, -0.36), kick = 1.35, climb = 1.35, flash = 1.35, still = Vector3(0, 0, 0)},
	{muzzle = Vector3(0, 26, -322), port = Vector3(15, 33, -98), throw = Vector3(1.5, 0.8, 0.5), at = Vector3(0.125, -0.112, -0.33), kick = 0.5, climb = 0.32, flash = 1.15, still = Vector3(0, 20, -218)},
	{muzzle = Vector3(0, 38, -352), port = Vector3(15, 36, -98), throw = Vector3(1.3, 0.9, 0.5), at = Vector3(0.125, -0.112, -0.33), kick = 1.9, climb = 1.7, flash = 1.7, still = Vector3(0, 14, -205)},
]
const PARTS := [
	[["pistol_slide", "steel"], ["pistol_sights", "dark"], ["pistol_dots", "dot"], ["pistol_barrel", "bright"], ["pistol_hammer", "dark"], ["pistol_frame", "polymer"], ["pistol_levers", "dark"], ["pistol_trigger", "dark"], ["pistol_lamp", "lamp"], ["pistol_lens", "glass"]],
	[],
	[["mg_lower", "polymer"], ["mg_upper", "steel"], ["mg_sights", "dark"], ["mg_dots", "dot"], ["mg_bolt", "bright"], ["mg_port", "bright"], ["mg_fore", "polymer"], ["mg_barrel", "dark"], ["pistol_trigger", "dark"]],
	[["sg_body", "steel"], ["sg_steel", "dark"], ["sg_shield", "dark"], ["sg_dot", "dot"], ["sg_pump", "polymer"], ["sg_bolt", "bright"], ["sg_saddle", "polymer"], ["sg_shells", "red"], ["sg_heads", "brass"], ["pistol_trigger", "dark"]],
]

var kind := 0
var recoil := 1.0                        # turn the kick up or down

var _rig := Node3D.new()                 # turns to aim, sways, kicks
var _right := Node3D.new(); var _left := Node3D.new(); var _load := Node3D.new(); var _cup := Node3D.new()
var _guns: Array[Node3D] = []; var _parts: Array[Dictionary] = []; var _mags: Array[Node3D] = []; var _shell := Node3D.new()
var _inks := {}
var _lamp := OmniLight3D.new(); var _star: MeshInstance3D; var _tongues: Array[MeshInstance3D] = []
var _puffs: Array[Dictionary] = []; var _cases: Array[Dictionary] = []; var _next_puff := 0; var _next_case := 0
var _driven := false; var _time := 0.0
var _target := Vector3(0, 0, -8); var _turn := Vector2(0.13, 0.05)            # yaw, pitch
var _push := Vector3.ZERO; var _push_v := Vector3.ZERO                        # recoil: metres
var _tilt := Vector3.ZERO; var _tilt_v := Vector3.ZERO                        # recoil: radians
var _lag := Vector2.ZERO; var _was := Basis.IDENTITY
var _shot := 9.0; var _flash := 0.0; var _open := 0.0; var _locked := false; var _thrown := true
var _re := -1.0; var _re_long := 1.0; var _bumped := 0; var _dry := false; var _shells := 3
var _swap := 1.0; var _next := 0

func _init() -> void:
	name = "FirstPerson"
	add_child(_rig); _rig.scale = Vector3.ONE * BIG
	_make_inks()
	for i in 4:
		var g := Node3D.new(); var d := {}
		_rig.add_child(g); _guns.append(g); _parts.append(d)
		for p in PARTS[i]:
			d[p[0]] = _part(p[0], p[1], g)
	_parts[1] = _parts[0]; _guns[1] = _guns[0]
	# magazines: the pistol's, and the machine gun's with the same foot
	var m0 := Node3D.new(); _rig.add_child(m0); _part("pistol_mag", "dark", m0); _part("pistol_base", "polymer", m0); _parts[0].round = _part("pistol_round", "brass", m0); _parts[0].bullet = _part("pistol_bullet", "copper", m0)
	_parts[0].foot = m0.get_child(1)
	var m2 := Node3D.new(); _rig.add_child(m2); _part("mg_mag", "dark", m2)
	var foot := _part("pistol_base", "polymer", m2); foot.transform = _foot()
	_mags = [m0, m0, m2, Node3D.new()]; _rig.add_child(_mags[3])
	for h in [["right", _right], ["left", _left], ["load", _load], ["cup", _cup]]:
		_rig.add_child(h[1])
		for p in [["_glove", "leather"], ["_stitch", "thread"], ["_skin", "skin"], ["_nails", "nail"], ["_sleeve", "cloth"]]:
			_part(h[0] + p[0], p[1], h[1])
	_cup.add_child(_shell); _part("hull", "red", _shell); _part("head", "brass", _shell); _shell.position = Vector3(0, -0.004, -0.020)
	for l in [[Vector3(-0.30, 0.45, -0.25), Color(0.80, 0.90, 1.0), 0.55, 1.6], [Vector3(0.55, 0.30, -0.75), Color(0.75, 0.86, 1.0), 0.35, 1.8], [Vector3(-0.5, -0.1, 0.1), Color(1.0, 0.80, 0.62), 0.10, 1.5]]:
		var o := OmniLight3D.new(); o.position = l[0]; o.light_color = l[1]; o.light_energy = l[2]; o.omni_range = l[3]; o.light_cull_mask = LAYER; o.light_size = 0.12; o.light_specular = 1.0 if l[0].x < 0.0 else 0.35
		add_child(o)
	_make_smoke_and_fire()
	hold(0, true)

func _ink(n: String, grain: String, size: float, v: Dictionary) -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://player/surface.gdshader")
	m.set_shader_parameter("grain", load(MESH + "grain_%s.res" % grain)); m.set_shader_parameter("grain_size", size)
	for k: String in v:
		m.set_shader_parameter(k, v[k])
	_inks[n] = m

## For a gun that lies about instead of being in your hands: without the trick that draws it nearer than it is. With it, it shows through walls.
static var _lying := {}
static func lying(m: Material) -> Material:
	if not m is ShaderMaterial: return m
	if not _lying.has("shader"): var s := Shader.new(); s.code = (load("res://player/surface.gdshader") as Shader).code.replace("Z_CLIP_SCALE = 0.5;", ""); _lying.shader = s
	if not _lying.has(m): var q: ShaderMaterial = m.duplicate(); q.shader = _lying.shader; _lying[m] = q
	return _lying[m]

func _make_inks() -> void:
	_ink("steel", "metal", 0.03, {base = Color(0.115, 0.12, 0.13), worn = Color(0.62, 0.64, 0.67), wear = 0.35, metal = 0.9, rough = 0.42, grain_deep = 0.5})
	_ink("dark", "metal", 0.03, {base = Color(0.07, 0.072, 0.078), worn = Color(0.5, 0.5, 0.52), wear = 0.35, metal = 0.85, rough = 0.42, grain_deep = 0.5})
	_ink("bright", "metal", 0.03, {base = Color(0.42, 0.43, 0.45), worn = Color(0.75, 0.75, 0.76), wear = 0.6, metal = 1.0, rough = 0.28, grain_deep = 0.4})
	_ink("polymer", "polymer", 0.012, {base = Color(0.028, 0.029, 0.031), worn = Color(0.10, 0.10, 0.105), wear = 0.6, metal = 0.0, rough = 0.55, grain_deep = 0.55})
	_ink("lamp", "metal", 0.03, {base = Color(0.05, 0.052, 0.056), worn = Color(0.45, 0.45, 0.47), wear = 0.5, metal = 0.7, rough = 0.45, grain_deep = 0.5})
	_ink("glass", "metal", 0.03, {base = Color(0.10, 0.13, 0.16), metal = 0.6, rough = 0.08, grain_deep = 0.0})
	_ink("dot", "metal", 0.03, {base = Color(0.9, 0.35, 0.08), rough = 0.4, glow = Color(1.0, 0.32, 0.06), glow_power = 0.9})
	_ink("leather", "leather", 0.020, {base = Color(0.020, 0.0195, 0.0195), worn = Color(0.085, 0.078, 0.072), wear = 0.45, rough = 0.50, shine = 0.42, grain_deep = 0.75, grain_tint = 0.5})
	_ink("thread", "cloth", 0.030, {base = Color(0.10, 0.10, 0.105), rough = 0.8, shine = 0.3})
	_ink("skin", "skin", 0.016, {base = Color(0.60, 0.42, 0.33), rough = 0.52, shine = 0.42, grain_deep = 0.35, grain_tint = 0.2, blood = Color(0.78, 0.42, 0.34)})
	_ink("nail", "skin", 0.05, {base = Color(0.72, 0.54, 0.46), rough = 0.40, shine = 0.5, grain_deep = 0.05})
	_ink("cloth", "cloth", 0.030, {base = Color(0.032, 0.043, 0.078), worn = Color(0.075, 0.095, 0.14), wear = 0.2, rough = 0.88, shine = 0.25, grain_deep = 0.8, grain_tint = 0.5})
	_ink("brass", "metal", 0.03, {base = Color(0.72, 0.49, 0.20), metal = 1.0, rough = 0.34, grain_deep = 0.3})
	_ink("copper", "metal", 0.03, {base = Color(0.72, 0.36, 0.20), metal = 1.0, rough = 0.28, grain_deep = 0.3})
	_ink("red", "polymer", 0.03, {shine = 0.3, base = Color(0.42, 0.018, 0.012), worn = Color(0.6, 0.10, 0.07), wear = 0.4, rough = 0.38, grain_deep = 0.2})
	_ink("tip", "metal", 0.03, {base = Color(0.75, 0.03, 0.015), rough = 0.3, glow = Color(1.0, 0.06, 0.02), glow_power = 0.35})

func _part(mesh: String, ink: String, to: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = load(MESH + mesh + ".res"); m.material_override = _inks[ink]
	_mine(m); to.add_child(m)
	return m

func _mine(m: MeshInstance3D) -> void:
	m.layers = 1 | LAYER; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

## From the grip's own leaning space to the gun's.
func _grip() -> Transform3D:
	var c := Vector3(0, 0.004, -0.018)
	return Transform3D(Basis(Vector3.RIGHT, RAKE), c) * Transform3D(Basis.IDENTITY, -c)

## Carries the pistol magazine's foot to the bottom of the machine gun's curved one, and the hand with it.
func _foot() -> Transform3D:
	var foot := _grip() * Vector3(0, -0.1135, -0.019)
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(43.0)), Vector3(0, -0.1385, -0.1475)) * Transform3D(Basis.IDENTITY, -foot)

func _make_smoke_and_fire() -> void:
	_lamp.light_color = Color(1.0, 0.70, 0.36); _lamp.omni_range = 7.0; _lamp.light_energy = 0.0; _lamp.visible = false; _lamp.shadow_enabled = false
	_rig.add_child(_lamp)
	for i in 3:
		var m := MeshInstance3D.new(); var q := QuadMesh.new(); var s := ShaderMaterial.new(); s.shader = load("res://player/flash.gdshader"); s.set_shader_parameter("along", 0.0 if i == 0 else 1.0)
		q.size = Vector2(0.17, 0.17) if i == 0 else Vector2(0.24, 0.12); q.material = s; m.mesh = q; _mine(m); m.visible = false
		_rig.add_child(m)
		if i == 0:
			_star = m
		else:
			_tongues.append(m)
	var sm := ShaderMaterial.new(); sm.shader = load("res://player/smoke.gdshader")
	for i in 14:
		var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE; q.material = sm; m.mesh = q; _mine(m); m.visible = false; add_child(m)
		_puffs.append({node = m, age = 9.0, life = 1.0, at = Vector3.ZERO, go = Vector3.ZERO, big = 0.1, strong = 1.0})
	for i in 10:
		var n := Node3D.new(); n.scale = Vector3.ONE * BIG; n.visible = false; add_child(n)
		_part("case", "brass", n); _part("hull", "red", n); _part("head", "brass", n)
		_cases.append({node = n, age = 9.0, go = Vector3.ZERO, spin = Vector3.UP, rate = 0.0})

# ---------------------------------------------------------------- what the game calls

## Take up a gun. It dips out of sight, changes and comes back; at_once skips that.
func hold(which: int, at_once := false) -> void:
	which = clampi(which, 0, 3)
	_next = which; _re = -1.0
	if at_once:
		_change(); _swap = 1.0; _flash = 0.0
		_push = Vector3.ZERO; _push_v = Vector3.ZERO; _tilt = Vector3.ZERO; _tilt_v = Vector3.ZERO
		for c in _cases:
			c.age = 9.0; c.node.visible = false
		for p in _puffs:
			p.age = 9.0; p.node.visible = false
	elif which != kind:
		_swap = 0.0

func _change() -> void:
	kind = _next; _shot = 9.0; _locked = false; _open = 0.0; _thrown = true
	for i in 4:
		_guns[i].visible = false
	for m in _mags:
		m.visible = false
	_guns[kind].visible = true; _mags[kind].visible = true
	_inks.steel.set_shader_parameter("stripe", 1.0 if kind == 1 else 0.0)
	_parts[0].bullet.material_override = _inks.tip if kind == 1 else _inks.copper
	_parts[0].foot.material_override = _inks.red if kind == 1 else _inks.polymer
	_place_hands()

func fire(last := false) -> void:
	var g: Dictionary = GUNS[kind]
	_re = -1.0; _shot = 0.0; _flash = 1.0; _thrown = false; _locked = last and kind < 2
	var k: float = g.kick * recoil; var c: float = g.climb * recoil
	_push_v += Vector3(randf_range(-0.10, 0.10), 0.08, 0.52) * k
	_tilt_v += Vector3(2.5, randf_range(-0.5, 0.25), randf_range(-0.9, 0.2)) * c
	var seed_ := randf() * 6.28
	_star.position = _mm(g.muzzle) + Vector3(0, 0, -0.012); _star.rotation.z = seed_; _star.scale = Vector3.ONE * g.flash * randf_range(0.85, 1.2)
	for i in 2:
		_tongues[i].scale = Vector3.ONE * g.flash * randf_range(0.9, 1.15)
		_tongues[i].basis = Basis(Vector3.FORWARD, seed_ + i * PI * 0.5) * Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(_tongues[i].scale)
		_tongues[i].position = _mm(g.muzzle) + Vector3(0, 0, -0.115 * _tongues[i].scale.x)
	for m: MeshInstance3D in [_star] + _tongues:
		m.set_instance_shader_parameter("seed", seed_)
	_lamp.position = _mm(g.muzzle) + Vector3(0, 0.03, -0.06)
	for i in (3 if kind == 3 else 2):
		_puff(_mm(g.muzzle) + Vector3(0, 0.004, -0.03 - 0.03 * i), Vector3(randf_range(-0.05, 0.03), 0.07 + 0.03 * i, -0.30 + 0.11 * i), 0.9 + 0.3 * i, 0.05 + 0.02 * i, 0.8 * g.flash)

func reload(seconds: float) -> void:
	_re = 0.0; _re_long = maxf(seconds, 0.2); _bumped = 0; _dry = _locked
	_shells = clampi(roundi(seconds / 0.5), 1, 6)

func aim(point: Vector3) -> void:
	var cam := get_parent() as Node3D
	_target = cam.global_transform.affine_inverse() * point if cam else point

func muzzle() -> Vector3:
	return _rig.global_transform * _mm(GUNS[kind].muzzle)

func sway(dt: float) -> void:
	_driven = true
	_run(dt)

func _process(dt: float) -> void:
	if not _driven:
		_run(dt)

# ---------------------------------------------------------------- how it moves

static func _mm(v: Vector3) -> Vector3:
	return v * 0.001

static func _ease(a: float, b: float, t: float) -> float:
	return smoothstep(a, b, t)

func _run(dt: float) -> void:
	_time += dt
	var cam := get_parent() as Camera3D; var k := 1.0
	if cam:
		k = tan(deg_to_rad(cam.fov * 0.5)) / tan(deg_to_rad(FOV * 0.5))
		scale = Vector3(k, k, 1.0)
	var g: Dictionary = GUNS[kind]
	# springs, in small steps so a slow frame cannot throw the gun about
	var left := minf(dt, 0.1)
	while left > 0.0:
		var h := minf(left, 0.004); left -= h
		_push_v += (-_push * 420.0 - _push_v * 30.0) * h; _push += _push_v * h
		_tilt_v += (-_tilt * 190.0 - _tilt_v * 19.0) * h; _tilt += _tilt_v * h
	# aim: the barrel runs to the point on the screen, from where the gun is
	var t := _target
	if t.z > -0.2:
		t.z = -0.2
	var ray := Vector2(t.x, t.y) / -t.z / k
	ray = ray.clamp(Vector2(-1.1, -0.65), Vector2(1.1, 0.65))
	var at: Vector3 = g.at + Vector3(ray.x * 0.045, ray.y * 0.030, 0.0)
	var to := Vector3(ray.x, ray.y, -1.0) * 1.25 - at - Vector3(0, 0.03, 0)
	var want := Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	_turn = _turn.lerp(want, 1.0 - exp(-dt * 16.0)) if dt > 0.0 else want
	# the arms trail a turning head
	if is_inside_tree():
		var now := global_transform.basis.orthonormalized(); var d := (_was.inverse() * now).get_euler(); _was = now
		if dt > 0.0:
			_lag = _lag.lerp(Vector2(d.y, d.x).clampf(-0.08, 0.08) / maxf(dt, 0.004) * 0.02, 1.0 - exp(-dt * 9.0))
	var breath := Vector3(sin(_time * 0.9) * 0.0016, sin(_time * 1.7) * 0.0020, 0.0); var drift := Vector3(sin(_time * 1.7 + 0.7) * 0.0045, sin(_time * 0.75) * 0.004, sin(_time * 0.9) * 0.004)
	var pos := at + breath + _push + Vector3(_lag.x * 0.10, -_lag.y * 0.10, 0.0)
	var rot := Vector3(_turn.y, _turn.x, 0.0) + drift + _tilt + Vector3(-_lag.y, -_lag.x, _lag.x * 0.8)
	# changing guns: down, swap, up
	if _swap < 1.0:
		var before := _swap
		_swap = minf(1.0, _swap + dt / 0.42)
		if before < 0.45 and _swap >= 0.45:
			_change()
		var down := _ease(0.0, 0.45, _swap) * (1.0 - _ease(0.45, 1.0, _swap))
		pos += Vector3(0.03, -0.26, 0.04) * down; rot += Vector3(-0.75, 0.0, -0.25) * down
	_shot += dt
	_place_hands()
	if _re >= 0.0:
		var lean: Array = _run_reload(dt)
		pos += lean[0]; rot += lean[1]
	_rig.position = pos
	_rig.basis = Basis.from_euler(rot) * Basis.from_scale(Vector3.ONE * BIG)
	_run_action()
	_run_fire(dt)

## Slide, bolt and pump.
func _run_action() -> void:
	var p: Dictionary = _parts[kind]; var back := _ease(0.0, 0.028, _shot) * (1.0 - _ease(0.045, 0.105, _shot))
	if kind < 2:
		if _locked:
			back = maxf(_ease(0.0, 0.028, _shot), _open)
		var z := 0.042 * back
		p.pistol_slide.position.z = z; p.pistol_sights.position.z = z; p.pistol_dots.position.z = z
		p.pistol_barrel.position = Vector3(0, -0.0012 * minf(1.0, back * 4.0), 0.003 * minf(1.0, back * 4.0)); p.pistol_barrel.rotation.x = 0.025 * minf(1.0, back * 4.0)
		var h := Vector3(0, 0.0175, 0.012); var fall := 1.0 - _ease(0.0, 0.02, _shot) * (1.0 - back) * (1.0 - _ease(0.05, 0.10, _shot))
		p.pistol_hammer.transform = Transform3D(Basis(Vector3.RIGHT, -0.55 * (1.0 - fall) + 0.35 * back), h) * Transform3D(Basis.IDENTITY, -h)
		if not _thrown and _shot > 0.018:
			_throw()
	elif kind == 2:
		p.mg_bolt.position.z = 0.030 * back; p.mg_port.position.z = 0.036 * back
		if not _thrown and _shot > 0.012:
			_throw()
	else:
		var rack := _ease(0.20, 0.31, _shot) * (1.0 - _ease(0.36, 0.48, _shot))
		if _re >= 0.0:
			var u := _re
			rack = _ease(0.88, 0.925, u) * (1.0 - _ease(0.945, 0.99, u))
		var z := 0.058 * rack
		p.sg_pump.position.z = z; p.sg_bolt.position.z = 0.055 * rack
		if _re < 0.0 or _re > 0.86:
			_cup.position.z += z
		if not _thrown and _shot > 0.29:
			_throw()
	var trig: float = 0.16 * (1.0 - _ease(0.03, 0.12, _shot))
	p.pistol_trigger.rotation.x = 0.0; p.pistol_trigger.position.z = 0.02 * trig

func _place_hands() -> void:
	_left.visible = kind < 2; _load.visible = false; _cup.visible = kind >= 2; _shell.visible = false
	_left.transform = Transform3D.IDENTITY; _load.transform = Transform3D.IDENTITY
	_cup.transform = Transform3D(Basis.IDENTITY, _mm(GUNS[kind].still))
	if _re < 0.0:
		_parts[0].round.visible = true; _parts[0].bullet.visible = true
		_mags[kind].transform = Transform3D.IDENTITY; _mags[kind].visible = true

## The reload, from 0 to 1. Gives back how the whole gun moves with it.
func _run_reload(dt: float) -> Array:
	_re += dt / _re_long
	var t := _re
	if t >= 1.0:
		_re = -1.0; _locked = false; _open = 0.0; _place_hands()
		return [Vector3.ZERO, Vector3.ZERO]
	var up := _ease(0.0, 0.14, t) * (1.0 - _ease(0.84, 1.0, t))
	if kind == 3:
		return _reload_shells(t, up)
	# magazine: the old one drops, the free hand brings the next from below and pushes it home
	var off: Node3D = _left if kind < 2 else _cup
	var rest: Transform3D = off.transform
	var away := _ease(0.0, 0.16, t) * (1.0 - _ease(0.82, 0.98, t))
	off.transform = Transform3D(Basis(Vector3.FORWARD, 0.5 * away) * Basis(Vector3.RIGHT, -0.25 * away), Vector3(-0.09, -0.24, 0.08) * away) * rest
	var hand := Transform3D.IDENTITY if kind < 2 else _foot()
	var line := (_grip().basis * Vector3.DOWN) if kind < 2 else Vector3(0, -0.94, -0.33).normalized()
	var fresh := t > 0.34
	off.visible = t < 0.20 or t > 0.80
	_load.visible = fresh and t < 0.86
	var mag: Node3D = _mags[kind]
	if kind < 2:                     # an empty magazine has no round on top
		_parts[0].round.visible = fresh or not _dry; _parts[0].bullet.visible = fresh or not _dry
	if not fresh:
		var f := maxf(0.0, t - 0.07) * _re_long
		mag.transform = Transform3D(Basis(Vector3.RIGHT, -0.8 * f), line * (0.10 * _ease(0.0, 0.10, f) + 2.2 * f * f)); mag.visible = f < 0.45
	else:
		var near := _ease(0.34, 0.58, t); var home := _ease(0.60, 0.68, t); var go := _ease(0.71, 0.86, t)
		var from := line * 0.115 * (1.0 - home) + Vector3(-0.07, -0.17, 0.05) * (1.0 - near)
		mag.transform = Transform3D(Basis(Vector3.FORWARD, 0.35 * (1.0 - near)), from); mag.visible = true
		_load.transform = Transform3D(Basis(Vector3.FORWARD, 0.35 * (1.0 - near) + 0.5 * go), from + Vector3(-0.08, -0.24, 0.06) * go) * hand
		if _bumped == 0 and t > 0.665:
			_bumped = 1; _push_v += Vector3(0, 0.30, 0.0); _tilt_v += Vector3(0.9, 0, 0.5)
	# slide or bolt goes forward
	if kind < 2 and _dry:
		_locked = t < 0.78; _open = 1.0 if _locked else 0.0
	_shot = 9.0
	if _bumped == 1 and t > 0.78:
		_bumped = 2; _push_v += Vector3(0, 0, -0.35); _tilt_v += Vector3(-0.9, 0, 0)
	var s := 1.0 if kind < 2 else 0.6
	return [(Vector3(-0.055, 0.115, -0.05) if kind < 2 else Vector3(-0.03, 0.095, -0.05)) * up, Vector3(0.30 * s, 0.10, -0.42 * s) * up]

func _reload_shells(t: float, up: float) -> Array:
	var span := 0.72 / _shells; var u := (t - 0.12) / span; var port := Vector3(0, -0.052, -0.118)
	var low := port + Vector3(-0.04, -0.17, 0.06)
	var rest: Vector3 = _mm(GUNS[3].still); var at := rest; var tip := 0.0
	if t < 0.12:
		at = rest.lerp(low, _ease(0.0, 0.12, t))
	elif u < _shells:
		var f := fmod(u, 1.0); var i := int(u)
		at = low.lerp(port, _ease(0.05, 0.50, f)) + Vector3(0, 0.030, 0) * _ease(0.52, 0.68, f)
		at = at.lerp(low, _ease(0.76, 1.0, f)); tip = 0.35 * (1.0 - _ease(0.1, 0.5, f))
		_shell.visible = f < 0.69
		if _bumped <= i and f > 0.64:
			_bumped = i + 1; _push_v += Vector3(0, 0.22, 0); _tilt_v += Vector3(0.5, 0, 0.35)
	else:
		at = low.lerp(rest, _ease(0.84, 0.885, t))
	_cup.transform = Transform3D(Basis(Vector3.FORWARD, tip), at)
	_shot = 9.0
	return [Vector3(-0.03, 0.055, 0.02) * up, Vector3(0.26, 0.10, -0.50) * up]

func _puff(at: Vector3, go: Vector3, life: float, big: float, strong: float) -> void:
	var p := _puffs[_next_puff]; _next_puff = (_next_puff + 1) % _puffs.size()
	p.at = _rig.transform * at; p.go = _rig.basis.orthonormalized() * Vector3(go.x, 0, go.z) + Vector3(0, go.y, 0); p.age = 0.0; p.life = life; p.big = big; p.strong = strong
	p.node.set_instance_shader_parameter("seed", randf()); p.node.rotation.z = randf() * 6.28

func _throw() -> void:
	_thrown = true
	var g: Dictionary = GUNS[kind]; var c := _cases[_next_case]; _next_case = (_next_case + 1) % _cases.size()
	var n: Node3D = c.node; var shell := kind == 3
	n.get_child(0).visible = not shell; n.get_child(1).visible = shell; n.get_child(2).visible = shell
	n.visible = true; n.transform = _rig.transform * Transform3D(Basis.IDENTITY, _mm(g.port))
	c.age = 0.0; c.go = _rig.basis.orthonormalized() * (g.throw * randf_range(0.85, 1.15)); c.spin = Vector3(randf_range(-0.4, 0.4), 1.0, randf_range(-0.6, 0.6)).normalized(); c.rate = randf_range(14.0, 26.0)

func _run_fire(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt / 0.055)
	var lit := _flash > 0.0
	_lamp.visible = lit; _lamp.light_energy = 3.0 * _flash * GUNS[kind].flash
	for m: MeshInstance3D in [_star] + _tongues:
		m.visible = lit; m.set_instance_shader_parameter("power", _flash)
	for p in _puffs:
		p.age += dt
		var u: float = p.age / p.life; var n: MeshInstance3D = p.node
		n.visible = u < 1.0
		if n.visible:
			p.at += p.go * dt; p.go = p.go * exp(-dt * 2.6) + Vector3(0, 0.05 * dt, 0)
			n.position = p.at; var s: float = p.big * (1.0 + 2.6 * sqrt(u)) * BIG; n.basis = Basis(Vector3.BACK, n.rotation.z) * Basis.from_scale(Vector3(s, s, s))
			n.set_instance_shader_parameter("show", p.strong * smoothstep(0.0, 0.08, u) * (1.0 - u)); n.set_instance_shader_parameter("age", p.age)
	for c in _cases:
		if c.age < 1.2:
			c.age += dt; c.go += Vector3(0, -6.5 * dt, 0)
			var n: Node3D = c.node
			n.position += c.go * dt; n.basis = Basis(c.spin, c.rate * dt) * n.basis
			n.visible = c.age < 1.2

## Where the arms come from: right, left, in the world. For the body they belong to.
func elbows() -> Array: return [_right.global_transform * (Vector3(108, -100, 290) * 0.001), _left.global_transform * (Vector3(-160, -180, 260) * 0.001)]
func wrists() -> Array: return [_right.global_transform * (Vector3(20, -44, 80) * 0.001), _left.global_transform * (Vector3(-53, -60, 74) * 0.001)]
