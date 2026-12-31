extends Node3D
## Shooting range: free-standing demons, moved only by their muscles.

var demons: Array[DemonView] = []
var demon: DemonView   # the one last hit; its state is the one on screen
var cam := Camera3D.new(); var yaw := 0.35; var pitch := -0.02; var dist := 3.1; var look := Vector3(0, 1.0, 0); var shake := 0.0
var tool := 0; var scale_t := 1.0; var frozen := false; var layer := 1; var queue := []; var shots := []; var replay := []; var log_lines := []
var flash := OmniLight3D.new(); var spurts := []; var ui := {}; var fell_note := false; var snd := {}
## hole = radius torn in the muscle (metres), kick = push along the shot (newton-seconds), rate = shots a second (0 = one per click)
## A round is energy. joules = what it has at the muzzle. soak = metres of flesh that take two thirds of it: short for a round that opens up and stays in, long for one that
## punches through. What a muscle soaks up is what tears it; bone takes a fixed share (BONE), torn flesh half as much as whole. The exploding round bursts at the first thing it meets
const TOOLS := [
	{n = "Pistol", joules = 500.0, soak = 0.03, rip = 0.22, bone = 0.6, skull = 1.0, d = "One clean hole", hole = 0.021, kick = 8.0, stun = Vector2(0.7, 0.12), rate = 0.0, pellets = 1, spread = 0.0, blast = 0.0},
	{n = "Exploding rounds", joules = 0.0, soak = 0.01, rip = 0.85, bone = 1.3, skull = 1.6, d = "Bursts inside the flesh and takes the deep muscles too", hole = 0.024, kick = 30.0, stun = Vector2(0.95, 0.45), rate = 0.0, pellets = 1, spread = 0.0, blast = 0.062},
	{n = "Machine gun", joules = 1700.0, soak = 0.115, rip = 0.12, bone = 0.35, skull = 0.8, d = "Hold to fire. The aim climbs", hole = 0.014, kick = 4.5, stun = Vector2(0.5, 0.08), rate = 11.0, pellets = 1, spread = 0.007, blast = 0.0},
	{n = "Shotgun", joules = 220.0, soak = 0.055, rip = 0.09, bone = 0.3, skull = 0.75, d = "Nine pellets that spread with distance", hole = 0.013, kick = 4.5, stun = Vector2(0.8, 0.3), rate = 0.0, pellets = 9, spread = 0.03, blast = 0.0},
	{n = "Seize", d = "The muscle cramps and won't let go", hole = 0.0, kick = 1.0, rate = 0.0, pellets = 1, spread = 0.0, blast = 0.0},
	{n = "Shove", d = "Pushes without hurting. Hold Shift to shove hard", hole = 0.0, kick = 11.0, rate = 0.0, pellets = 1, spread = 0.0, blast = 0.0}]
const SEIZE := 4
const SHOVE := 5
const HOLE := 0.021
var trigger := false; var cool := 0.0; var climb := 0.0; var dice := RandomNumberGenerator.new()

func _ready() -> void:
	_hall(); _hud(); add_child(cam); cam.fov = 38; cam.near = 0.05; cam.add_child(flash); flash.light_energy = 0; flash.omni_range = 9; flash.light_color = Color(1, 0.75, 0.45); flash.position = Vector3(0.12, -0.1, -0.4)
	if not add_demon(): ui.say.text = "The demon could not be loaded. Check that the data and bin folders are complete."; set_process(false); return
	_sounds(); _aim_cam()
	var a := OS.get_cmdline_user_args()
	if a.size() > 1 and a[1] == "play": _play_test(a[2] if a.size() > 2 else "user://")
	elif a.size() > 0 and a[0] == "test": set_process(false); _test(a)

func add_demon() -> bool:
	var d := DemonView.new(); add_child(d); if not d.setup(): d.queue_free(); return false
	demons.append(d); if demon == null: demon = d
	d.beat = 1.7 * (demons.size() - 1); if layer > 1: d.peel(layer)
	_hooks(d); d.glow = demon.glow; _line_up(); return true

func drop_demon() -> void:
	if demons.size() < 2: return
	var d: DemonView = demons.pop_back(); d.body.sync(); if demon == d: demon = demons[0]
	shots = shots.filter(func(s): return s.who != d); replay = replay.filter(func(s): return s.who != d); d.queue_free(); _line_up()

func _line_up() -> void:   # side by side, then in rows of five
	var n := demons.size()
	for i in n: var row := i / 5; var in_row := mini(5, n - row * 5); demons[i].position = Vector3((i % 5 - (in_row - 1) * 0.5) * 1.35, 0, -1.5 * row)
	dist = maxf(dist, 3.1 + 0.75 * (mini(n, 5) - 1)) if n > 1 else 3.1

const BLOCKS := [[Vector3(-1.75, 0.6, -1.5), Vector3(1.0, 1.2, 0.55)], [Vector3(1.85, 0.6, -1.9), Vector3(1.0, 1.2, 0.55)]]   # broken stone to hide behind: middle, size

## Where a shot meets stone before it meets anything else, or null.
func _stone(o: Vector3, d: Vector3, far: float) -> Variant:
	var near = null
	for b in BLOCKS: var p = AABB(b[0] - b[1] * 0.5, b[1]).intersects_segment(o, o + d * far); if p != null and (near == null or o.distance_to(p) < o.distance_to(near)): near = p
	return near

func _hall() -> void:
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.006, 0.007, 0.009); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.5, 0.6, 0.75); env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.15; env.ssao_enabled = true; env.ssao_radius = 0.35; env.ssao_intensity = 2.0; env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_hdr_threshold = 1.4; env.fog_enabled = true; env.fog_light_color = Color(0.03, 0.035, 0.045); env.fog_density = 0.045
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/wet_room_sky.gdshader"); var sky := Sky.new(); sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_256; env.sky = sky; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); fl.mesh = pm; var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/floor.gdshader"); fl.material_override = fm; add_child(fl)
	var stone := StandardMaterial3D.new(); stone.albedo_color = Color(0.09, 0.085, 0.085); stone.roughness = 0.9
	for b in BLOCKS: var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = b[1]; m.mesh = bm; m.material_override = stone; m.position = b[0]; add_child(m)
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0; var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.38; cm.bottom_radius = 0.45; cm.height = 7.0; c.mesh = cm; c.material_override = stone; c.position = Vector3(sin(a) * 6.2, 3.5, cos(a) * 6.2); add_child(c)
	for s in [[Vector3(-2.2, 3.6, 2.6), Color(1.0, 0.86, 0.68), 16.0, 28.0], [Vector3(2.4, 3.0, -2.6), Color(0.45, 0.65, 1.0), 13.0, 34.0], [Vector3(-2.6, 1.2, -2.0), Color(1.0, 0.32, 0.12), 5.0, 40.0], [Vector3(2.8, 1.6, 2.4), Color(0.7, 0.8, 1.0), 2.2, 40.0]]:
		var l := SpotLight3D.new(); add_child(l); l.look_at_from_position(s[0], Vector3(0, 0.95, 0)); l.light_color = s[1]; l.light_energy = s[2]; l.spot_angle = s[3]; l.spot_range = 12; l.shadow_enabled = s[2] > 4.0; l.shadow_bias = 0.02; l.light_size = 0.05
	# lamps over the player's end of the hall, so a demon that gets close is still lit: warm from high on one side, cold from behind it
	for s in [[Vector3(-1.5, 2.7, 4.5), Vector3(0.1, 1.2, 3.0), Color(1, 0.74, 0.5), 5.0, true], [Vector3(1.9, 2.5, 1.6), Vector3(0, 1.3, 3.2), Color(0.5, 0.66, 1.0), 4.5, false], [Vector3(1.6, 0.9, 4.6), Vector3(0, 1.2, 3.2), Color(1, 0.3, 0.2), 0.7, false]]:
		var l := SpotLight3D.new(); add_child(l); l.look_at_from_position(s[0], s[1]); l.light_color = s[2]; l.light_energy = s[3]; l.spot_angle = 46; l.spot_angle_attenuation = 0.8; l.spot_range = 4.6; l.shadow_enabled = s[4]; l.shadow_bias = 0.02; l.light_size = 0.04

func _label(parent: Control, size: int, col := Color(0.93, 0.89, 0.82)) -> Label:
	var l := Label.new(); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); parent.add_child(l); return l

func _hud() -> void:
	var c := CanvasLayer.new(); add_child(c); var r := Control.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(r); ui.root = r; ui.sting = ColorRect.new(); ui.sting.color = Color(0.5, 0, 0, 0); ui.sting.set_anchors_preset(Control.PRESET_FULL_RECT); ui.sting.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(ui.sting)
	var tl := VBoxContainer.new(); tl.position = Vector2(28, 22); r.add_child(tl); ui.say = _label(tl, 30); ui.sub = _label(tl, 17, Color(0.72, 0.7, 0.66))
	var tr := VBoxContainer.new(); tr.set_anchors_preset(Control.PRESET_TOP_RIGHT); tr.offset_left = -400; tr.offset_top = 26; tr.offset_right = -28; tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN; r.add_child(tr); ui.hurt = _label(tr, 18); ui.hurt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; ui.hurt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.can = Control.new(); ui.can.set_script(load("res://scripts/can_do.gd")); ui.can.position = Vector2(28, 190); ui.can.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(ui.can)
	var bl := VBoxContainer.new(); bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); bl.offset_left = 28; bl.offset_top = -112; r.add_child(bl); ui.tools = _label(bl, 20); ui.keys = _label(bl, 15, Color(0.62, 0.6, 0.57))
	ui.keys.text = "Click to fire   Right-drag to look around   Wheel to zoom   1 to 6 weapon   Space slow motion   F freeze   R reset   T same shots again\nTab peel a layer   G show effort   E change eyes   W make it come at you   Q what it carries   + and - add or remove a demon   C count how many   Esc menu this PC can run"
	var x := Control.new(); x.set_script(load("res://scripts/crosshair.gd")); x.set_anchors_preset(Control.PRESET_FULL_RECT); x.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(x)

func _aim_cam() -> void:
	if walk_cam:
		cam.look_at_from_position(_eye(), Vector3(sin(yaw - 0.35) * 3.0, 1.15 + pitch * 2.0, 0)); if shake > 0.0: cam.rotate_object_local(Vector3.RIGHT, shake * 0.012)
		return
	var d := Vector3(sin(yaw) * cos(pitch), sin(-pitch), cos(yaw) * cos(pitch)); cam.look_at_from_position(look + d * dist, look); if shake > 0.0: cam.rotate_object_local(Vector3.RIGHT, shake * 0.012)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		if e.button_mask & MOUSE_BUTTON_MASK_MIDDLE: look.y = clampf(look.y + e.relative.y * 0.002 * dist, 0.1, 1.8)
		else: yaw -= e.relative.x * 0.006; pitch = clampf(pitch - e.relative.y * 0.005, -1.2, 0.25)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed: trigger = false
	elif e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: trigger = true; cool = 1.0 / maxf(TOOLS[tool].rate, 1.0); aim(e.position)
			MOUSE_BUTTON_WHEEL_UP: dist = maxf(0.6, dist * 0.9)
			MOUSE_BUTTON_WHEEL_DOWN: dist = minf(6.0, dist * 1.1)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6: tool = e.keycode - KEY_1; trigger = false
			KEY_SPACE: scale_t = 1.0 if scale_t < 1.0 else 0.12
			KEY_ESCAPE: Engine.time_scale = 1.0; get_tree().change_scene_to_file("res://scenes/menu.tscn")
			KEY_F: frozen = not frozen
			KEY_G: var g := not demon.glow; for d in demons: d.glow = g
			KEY_EQUAL, KEY_KP_ADD: queue.append(add_demon)
			KEY_MINUS, KEY_KP_SUBTRACT: queue.append(drop_demon)
			KEY_W: queue.append(func(): _come(not coming))
			KEY_Q: carry = Fighter.WEAPONS[(Fighter.WEAPONS.find(carry) + 1) % 3]; queue.append(func(): for d in demons: d.fighter.hold(carry))
			KEY_E: var st := "smoky" if demon.eyes.style == "frantic" else "frantic"; queue.append(func(): for d in demons: d.set_eyes(st))
			KEY_C: counting = 0.0; count_log.clear(); queue.append(func(): while demons.size() > 1: drop_demon())
			KEY_TAB: layer = layer % 6 + 1; queue.append(func(): for d in demons: d.peel(layer))
			KEY_R: replay = []; shots = []; queue.append(_reset)
			KEY_T: replay = shots.duplicate(); shots = []; queue.append(_reset)

func _reset() -> void:
	for d in demons: d.restore(); d.eyes.fear = 0.35; d.fighter.hold(carry)
	aim_for.clear()
	fell_note = false; log_lines.clear(); for s in spurts: s[0].queue_free(); spurts.clear()

## One pull of the trigger at a point on the screen.
func aim(at: Vector2) -> void:
	var w: Dictionary = TOOLS[tool]; at.y -= climb * 26.0; var o := cam.project_ray_origin(at); var d := cam.project_ray_normal(at); var right := cam.global_basis.x; var up := cam.global_basis.y
	for i in w.pellets: var a := dice.randf() * TAU; var r: float = sqrt(dice.randf()) * w.spread; var dd := (d + right * cos(a) * r + up * sin(a) * r).normalized(); var k := tool; var hard := Input.is_key_pressed(KEY_SHIFT); queue.append(func(): _aimed(o, dd, k, hard))
	if tool < SEIZE: flash.light_energy = [3.0, 4.5, 2.2, 6.0][tool]; shake = [1.0, 1.4, 0.45, 2.0][tool]; climb = minf(climb + (0.35 if w.rate > 0.0 else 0.0), 3.0); _play(["shot", "boom", "tick", "blast"][tool])
	else: shake = 0.3; _play("thump")

func _aimed(o: Vector3, d: Vector3, kind: int, hard: bool) -> void:
	var best := {}; for v in demons: var h := v.shoot(o, d); if not h.is_empty() and (best.is_empty() or h.distance < best.distance): best = h; demon = v
	if _off_hand(o, d, best.distance if not best.is_empty() else 30.0, kind): return
	var stop = _stone(o, d, best.distance if not best.is_empty() else 30.0)
	if stop != null: _burst({point = demon.to_local(stop), normal = -d}, d, true, 1.0); return
	_limb(o, d, best.distance + 0.12 if not best.is_empty() else 30.0, kind)
	_hit(best, d, kind, hard)

## Did it hit a weapon before it hit anyone?
func _off_hand(o: Vector3, d: Vector3, far: float, kind: int) -> bool:
	for v in demons:
		var at: float = v.fighter.weapon_on(o, d)
		if at > 0.0 and at < far: demon = v; v.fighter.knocked(d, TOOLS[kind].kick); _spray(o + d * at, -d, d, Color(1.0, 0.75, 0.35), 1.0, 40, 4.0); _note("Shot the weapon away"); return true
	return false

## Tell the bodies what they can bump into. Needs each demon standing where it will stay: the shapes are kept in its own space.
func _bump(d: DemonView) -> void: d.body.set_solids(_solids().map(func(s): return {x = Transform3D(d.global_transform.affine_inverse() * s.x), half = s.hs, round = s.round}))
func _solids() -> Array: return BLOCKS.map(func(b): return {x = Transform3D(Basis.IDENTITY, b[0]), hs = b[1] * 0.5, round = false})

func _hit(h: Dictionary, d: Vector3, kind: int, hard: bool) -> void:
	if h.is_empty(): return
	shots.append({who = demon, t = demon.body.status().time, h = h, d = d, k = kind, x = hard}); _apply(h, d, kind, hard)

func _apply(h: Dictionary, d: Vector3, kind: int, hard: bool) -> void:
	_wound(h, d, kind, hard); if kind >= SEIZE: return
	_torn[demon] = [d, TOOLS[kind].kick * TOOLS[kind].pellets]

## Something came off.
func _off_it(bit: RigidBody3D, d: Vector3) -> void:
	_spray(bit.global_position, Vector3.UP, d, Color(0.22, 0.004, 0.006), 2.6, 110); demon.say("scream"); _note("Lost %s" % ["", "its right arm", "its left arm", "its right leg", "its left leg", "its head", "everything below the waist"][demon.cuts[-1].limb])
	if demon.cuts[-1].limb == 5 and not demon.dead: demon.face.brain_gone.emit()

const BONE := {humerus = 225.0, ulna = 175.0, radius = 125.0, femur = 275.0, tibia = 225.0, pelvis = 300.0, sacrum = 300.0, lumbar5 = 250.0, lumbar4 = 250.0, lumbar3 = 250.0, lumbar2 = 250.0, lumbar1 = 250.0, neck = 200.0, torso = 62.0, scapula = 88.0, clavicle = 100.0, patella = 125.0, head = 125.0}      # joules to get through
const SOFT := 2.5       # how much further a round gets in what lies between the muscles of the trunk than in muscle
func _in_trunk(b: int) -> bool: var n: String = demon.body.bones()[b].n; return b == demon.head_bone or n in ["torso", "pelvis", "sacrum", "abdomen"] or n.begins_with("lumbar")
const SPENT := 60.0      # with less than this a bullet stops where it is
var _deep := -1.0; var _left_over := 0.0; var _out_at := Vector3.ZERO      # joules: what a bullet from another body still has (below 0: fresh from the gun), what it has left when it comes out at the back, and where that is
## h: the first thing it meets, in the demon's own space. d: which way it flies, in the world.
func _wound(h: Dictionary, d: Vector3, kind: int, hard: bool) -> void:
	var w: Dictionary = TOOLS[kind]; var p: int = h.part; var secs := 0.15 if kind == SHOVE else 0.03; var l := (demon.global_basis.inverse() * d).normalized(); _left_over = 0.0      # l: the same, as the demon sees it, whichever way it stands
	demon.body.shove(h.bone, h.point, l * (w.kick * (5.5 if hard and kind == SHOVE else 1.0) / secs), secs)
	if kind != SHOVE: demon.eyes.hurt(clampf(w.kick * 0.12, 0.25, 1.0)); demon.eyes.fear = minf(1.0, demon.eyes.fear + 0.08)
	if p >= 0: demon.body.kick(p, l * clampf(w.kick * 0.3, 0.4, 2.0))
	if kind == SHOVE: return
	if w.has("stun"): demon.body.stun(h.bone, w.stun.x, w.stun.y); demon.body.reel(h.point, l, w.kick)
	if kind == SEIZE: if p >= 0: demon.cramp(p); _note(demon.title(p) + " seized"); return
	if h.bone == demon.head_bone: demon.face_at(h).hurt(0.6); demon.eyes_at(h).stun(1.6)
	elif h.bone == demon._bone("torso") and randf() < 0.4: demon.face.gasp()
	if w.blast > 0.0 or w.pellets > 1: demon.waist_shot(h, w.rip)
	if demon.fighter.disarmed_by(h.bone, d, w.kick): _note("Shot out of its hand"); demon.say("pain")
	if w.blast > 0.0:
		if demon.face_at(h).shot(h, l, w.hole * w.skull): _note("Head shot, %d%% of the brain left" % roundi((1.0 - demon.face_at(h).gone_share) * 100.0))
		_explode(h, d, w); return
	_travel(h, d, l, w)

## The way of a bullet through a body: it tears every muscle on its line, and goes through bone, for as long as it has any push left.
func _travel(h: Dictionary, d: Vector3, l: Vector3, w: Dictionary) -> void:
	var full: float = w.joules; var push: float = _deep if _deep >= 0.0 else full; var usual: float = full * (1.0 - exp(-0.025 / w.soak)); var tore := 0; var name_ := ""; var out: Vector3 = h.point; var chips := 0; var skull := false; var says := ""
	var way := demon.pierce(h.point - l * 0.01, l); if way.is_empty(): way = [h]
	var gone_in := -1.0
	for q: Dictionary in way:
		if gone_in >= 0.0 and q.distance > gone_in and _in_trunk(q.bone): push *= exp(-(q.distance - gone_in) / (w.soak * SOFT))      # lungs, guts, brain
		gone_in = maxf(gone_in, q.distance + q.get("thick", 0.02)) if _in_trunk(q.bone) else -1.0
		if push <= SPENT: break
		if q.part >= 0:
			var much := minf(q.get("thick", 0.02), float(demon.parts[q.part].r) * 2.2 + 0.006); var whole: bool = q.get("left", 1.0) > 0.0; var kept := push * exp(-much / w.soak * (1.0 if whole else 0.5))
			if whole: var left := demon.tear(q, w.hole * clampf(sqrt((push - kept) / usual), 0.35, 1.15)); tore += 1; if name_ == "": name_ = demon.title(q.part) + (" torn through" if left <= 0.0 else ", %d%% left" % roundi(left * 100.0))
			if tore > 1: demon.body.kick(q.part, l * 0.8 * sqrt(push / full))
			push = kept
		else:
			var n: String = demon.body.bones()[q.bone].n; var hard := sqrt(push / full)
			if q.bone == demon.head_bone and not skull:
				skull = true; var f := demon.face_at(q); if f.shot(q, l, w.hole * w.skull * hard) or push > 150.0 and f.shot_through(q, l, w.hole * w.skull * 0.85 * hard): says = "Head shot, %d%% of the brain left" % roundi((1.0 - f.gone_share) * 100.0)
				elif chips < 2: chips += 1; demon.chip_at(q, w.hole * 0.8 * hard)
			elif chips < 2: chips += 1; demon.chip_at(q, w.hole * 0.8 * hard)
			push -= BONE.get(n.get_slice("_", 0), 50.0)
		out = q.get("exit", q.point)
	_burst(h, d, h.part < 0, w.hole / HOLE)
	if push > SPENT and way[0].has("exit"):      # out at the back
		_burst({point = out, normal = l}, d, false, 1.3 * w.hole / HOLE); _left_over = push; _out_at = demon.to_global(out)
	_note(says if says != "" else name_ + (" and %d more" % (tore - 1) if tore > 1 else "") if tore > 0 else "Hit bone")

func _part_of(w: Dictionary) -> float: return sqrt(clampf(_deep / maxf(1.0, w.joules), 0.0, 1.0)) if _deep >= 0.0 and w.joules > 0.0 else 1.0
## What the bullet does to the limb it goes through, whether or not there is any flesh left in its way. Returns whose limb it was.
func _limb(o: Vector3, d: Vector3, far: float, kind: int, only: DemonView = null) -> DemonView:
	var w: Dictionary = TOOLS[kind]; if not w.has("rip"): return null
	var best := {}; var who: DemonView = null
	for v in ([only] if only else demons):
		if v.to_global(v.body.position()).distance_to(o) > far + 2.0: continue
		var h: Dictionary = v.limb_on(o, d, far); if not h.is_empty() and (best.is_empty() or h.distance < best.distance): best = h; who = v
	if who == null: return null
	demon = who; var at := who.to_global(best.at); if who.limb_shot(best, (who.global_basis.inverse() * d).normalized(), w.bone * _part_of(w), w.rip * _part_of(w)): _spray_bone(at, d); _note("Broke the %s" % best.name.replace("_r", ", right side").replace("_l", ", left side"))
	who.eyes.hurt(0.3); _torn[who] = [d, w.kick * w.pellets]
	return who

## Once all the pellets are in, see whether anything comes off.
var _torn := {}
func _fall_off() -> void:
	for v in _torn: if is_instance_valid(v): var bit: RigidBody3D = v.come_apart(_torn[v][0], _torn[v][1]); if bit: demon = v; _off_it(bit, _torn[v][0])
	_torn.clear()
func _spray_bone(at: Vector3, d: Vector3) -> void: _burst({point = demon.to_local(at), normal = -d}, d, true, 2.0)

func _explode(h: Dictionary, d: Vector3, w: Dictionary) -> void:
	var at: Vector3 = h.point + (demon.global_basis.inverse() * d).normalized() * 0.025; var gone := 0
	for q in demon.near(at, w.blast): demon.body.kick(q.part, ((h.point - at).normalized() + Vector3(0, 0.4, 0)) * 1.8 * q.share); if q.share > 0.15 and demon.tear(q, w.hole * (0.5 + 1.0 * q.share)) <= 0.0: gone += 1
	if h.part < 0: demon.chip_at(h, 0.04)
	_burst(h, d, false, 2.6); _burst(h, d, true, 1.6); flash.light_energy = 7.0; _note("Blast tore through %d muscle%s" % [gone, "" if gone == 1 else "s"])

func _note(s: String) -> void: log_lines.push_front(s); if log_lines.size() > 3: log_lines.pop_back()

func _burst(h: Dictionary, d: Vector3, chips: bool, size := 1.0) -> void: _spray(demon.to_global(h.point), h.normal, d, Color(0.75, 0.66, 0.55) if chips else Color(0.22, 0.004, 0.006), size, 26 if chips else 110)

static var _dust: StandardMaterial3D
func _spray(at: Vector3, normal: Vector3, d: Vector3, col: Color, size: float, many: int, glow := 0.0) -> void:
	if spurts.size() > 40: var old = spurts.pop_front(); old[0].queue_free()
	var g := GPUParticles3D.new(); var m := ParticleProcessMaterial.new(); m.direction = (normal * 0.8 - d * 0.6).normalized(); m.spread = 32; m.initial_velocity_min = 0.6; m.initial_velocity_max = 2.4 + size; m.gravity = Vector3(0, -9.8, 0); m.scale_min = 0.3; m.scale_max = 1.3; m.damping_min = 0.2; m.damping_max = 1.2; m.particle_flag_align_y = true; g.process_material = m
	if _dust == null: _dust = StandardMaterial3D.new(); _dust.albedo_color = Color(0.75, 0.66, 0.55); _dust.roughness = 0.5
	if glow == 0.0: g.draw_pass_1 = Impact.drop_of(col) if col.r < 0.5 else Impact.shard(Vector3(0.005, 0.007, 0.0035), _dust, dice.randi())
	var q := SphereMesh.new(); q.radius = 0.0042; q.height = 0.0084; q.radial_segments = 8; q.rings = 4; var s := StandardMaterial3D.new(); s.albedo_color = col; s.roughness = 0.12; if glow > 0.0: s.emission_enabled = true; s.emission = col; s.emission_energy_multiplier = glow
	if glow > 0.0: q.material = s; g.draw_pass_1 = q
	g.amount = maxi(6, int(many * size)); g.lifetime = 0.9; g.one_shot = true; g.explosiveness = 0.94; g.position = at; g.collision_base_size = 0.004; add_child(g); g.emitting = true; spurts.append([g, 1.6])

func _pose(d: DemonView, t: float) -> void:
	var dt := Mind.since(d.posed_at, t); d.posed_at = t; var w := d.body.walking(); d.gait_mix = move_toward(d.gait_mix, 1.0 if w.going or w.phase != "stand" or d.body.arm_state().aiming or d.pulling_up() or coming else 0.0, dt * 1.5)
	var q := Menace.pose(t, d.beat, coming or carry != "bare", smoothstep(0.0, 1.0, d.gait_mix)); 
	if d.gait_mix > 0.0:
		var walk := d.manner.add(q, t, dt, d, d.fighter.distance(_eye()), smoothstep(0.0, 1.0, d.gait_mix)); if walk.size(): d.body.set_walk(walk)
	var low: float = q.lower; q.erase("lower"); d.body.set_pose(q, low)

func _process(dt: float) -> void:
	var s := 0.0 if frozen else scale_t; shake = maxf(0.0, shake - dt * 7.0); climb = maxf(0.0, climb - dt * (0.0 if trigger else 6.0)); cool -= dt
	if trigger and TOOLS[tool].rate > 0.0 and cool <= 0.0: cool = 1.0 / TOOLS[tool].rate; aim(get_viewport().get_mouse_position())
	flash.light_energy = maxf(0.0, flash.light_energy - dt * 40.0); _aim_cam()
	for p in spurts.duplicate(): p[0].speed_scale = maxf(0.0001, s); p[1] -= dt * s; if p[1] <= 0.0: p[0].queue_free(); spurts.erase(p)
	for d in demons: d.gather(dt * s); d.eyes.look = cam.global_position; d.eyes.alive = not d.body.is_limp(); d.eyes.step(dt * s); d.fighter.watch(); _drive(d, dt * s)
	_between()
	if demons.size() > 1 and s > 0.0: Crowd.part(demons, maxf(0.01, dt * s))
	for d in demons: d.launch(_pose)
	sting = maxf(0.0, sting - dt * 1.8); ui.sting.color.a = sting * 0.45; _count(dt); _show()

## W: let their minds loose on you. Each has a Beehave tree (mind/mind.tscn) and a nature.
var coming := false; var carry := "bare"; var sting := 0.0; var walk_cam := false; var aim_for := {}
func _come(on: bool) -> void:
	coming = on; walk_cam = on
	if on: look = Vector3(0, 1.05, 0); cam.fov = 55
	else: cam.fov = 38; for d in demons: d.fighter.halt()

func _eye() -> Vector3: return Vector3(0, 1.55, 4.3)

func _drive(d: DemonView, dt: float) -> void:
	if not coming or dt <= 0.0 or d.body.status().time < 1.0: return
	d.mind.others = demons; d.mind.covers = BLOCKS.map(func(b): return Vector3(b[0].x, 0, b[0].z) + (Vector3(b[0].x, 0, b[0].z) - Vector3(_eye().x, 0, _eye().z)).normalized() * 0.75); d.mind.target = _eye() - Vector3(0, 0.16, 0); d.mind.feet = Vector3(_eye().x, 0, _eye().z); d.mind.think()

func _hooks(d: DemonView) -> void:
	d.face.brain_gone.connect(_brained.bind(d))
	d.fighter.struck.connect(func(a: String, v: float, _at: Vector3): _note("%s hit you at %.1f m/s" % [a.capitalize(), v]); sting = clampf(v / 5.0, 0.3, 1.0); shake = 2.0; _play("thump"))
	d.fighter.missed.connect(func(a: String, by: float): _note("%s missed by %d cm" % [a.capitalize(), roundi(by * 100.0)]); if OS.is_debug_build() and OS.get_cmdline_user_args().size(): print("   ", d.body.arm_state(), " facing ", d.body.facing(), " at ", d.body.position()))
	d.fighter.fired.connect(func(from: Vector3, dir: Vector3, _e: float): var to: Vector3 = _eye() - from; var by: float = (to - dir * to.dot(dir)).length(); _note("Shot %s" % ("hit you" if by < 0.22 else "missed you by %d cm" % roundi(by * 100.0))); if by < 0.22: sting = 0.8; _tracer(from, from + dir * 12.0); _play("shot"))

func _brained(d: DemonView) -> void: d.dead = true; d.face.dead(); d.body.sync(); d.body.limp(true)

func _tracer(a: Vector3, b: Vector3) -> void:
	var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.004; c.bottom_radius = 0.004; c.height = a.distance_to(b); m.mesh = c; var q := StandardMaterial3D.new(); q.emission_enabled = true; q.emission = Color(1, 0.7, 0.3); q.emission_energy_multiplier = 6.0; m.material_override = q; add_child(m); m.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5); var l := OmniLight3D.new(); l.light_color = Color(1, 0.75, 0.4); l.light_energy = 4.0; l.omni_range = 4.0; add_child(l); l.global_position = a; get_tree().create_timer(0.06).timeout.connect(func(): m.queue_free(); l.queue_free())

var counting := -1.0; var count_log := []; var frame_ms := []
## Adds demons one at a time and stops when the game can no longer keep up, so the answer is for this PC.
func _count(dt: float) -> void:
	if counting < 0.0: return
	counting += dt; if counting > 1.5: frame_ms.append(dt * 1000.0)
	if counting < 4.0: return
	frame_ms.sort(); var slow: float = frame_ms[int(frame_ms.size() * 0.95)] if frame_ms.size() else 999.0; var phys := 0.0; for d in demons: phys = maxf(phys, d.body.status().ms_per_tick)
	count_log.append("%d: slowest frames %.0f ms, physics %.1f of 10 ms" % [demons.size(), slow, phys]); print(count_log[-1]); frame_ms.clear(); counting = 0.0
	if slow > 20.0 or phys > 9.0 or demons.size() >= 20: counting = -1.0; count_log.append("This PC keeps up with %d" % maxi(0, demons.size() - (1 if slow > 20.0 or phys > 9.0 else 0)) if slow <= 20.0 or phys <= 9.0 or demons.size() > 1 else "This PC can't keep up with one"); print(count_log[-1])
	else: add_demon()

func _between() -> void:
	for c in queue: c.call()
	queue.clear(); _fall_off(); if demon == null: return
	var t: float = demon.body.status().time
	while replay.size() > 0 and replay[0].t <= t + 0.001: var r = replay.pop_front(); demon = r.who; shots.append(r); _apply(r.h, r.d, r.k, r.x); flash.light_energy = 3.0; _play(["shot", "boom", "tick", "blast", "thump", "thump"][r.k])

func _show() -> void:
	var st := demon.body.status(); var hp := demon.body.health(); var sz := demon.body.seized(); var L := []
	for i in demon.wounded:
		var seized: bool = sz[i] > 0.0; if hp[i] < 1.0 or seized: L.append([hp[i] - demon.parts[i].vol * 1e-5, demon.title(i) + ("  seized" if seized and hp[i] >= 1.0 else ("  gone" if hp[i] <= 0.0 else "  %d%%" % roundi(hp[i] * 100.0)))])
	L.sort_custom(func(a, b): return a[0] < b[0]); ui.hurt.text = "\n".join(L.slice(0, 14).map(func(a): return a[1])) + ("\nand %d more" % (L.size() - 14) if L.size() > 14 else "")
	ui.can.show_for(demon.body.abilities(), st.standing); ui.say.text = "Standing" if st.standing else "Down"; if st.standing and st.sway > 0.05: ui.say.text = "Losing its balance"
	ui.sub.text = ("Average muscle effort %.0f%%" % (st.effort * 100.0) if st.standing else "Fell %.1f seconds in. Press R to stand it up again, or T to fire the same shots." % st.fell_at) + ("\n" + log_lines[0] if log_lines.size() else "") + ("\nIts nature is %s. Doing: %s" % [demon.mind.nature_name, demon.mind.now] if coming and demon.mind.now != "" else "") + "\nPhysics %.1f ms per 10 ms each, %d frames per second, %d demon%s" % [st.ms_per_tick, Engine.get_frames_per_second(), demons.size(), "" if demons.size() == 1 else "s"] + ("   Slow motion" if scale_t < 1.0 else "") + ("   Frozen" if frozen else "") + ("   Peeled to layer %d" % layer if layer > 1 else "")
	if count_log.size() or counting >= 0.0: ui.sub.text += "\nCounting how many demons this PC can run\n" + "\n".join(count_log.slice(-6)) if counting >= 0.0 else "\n" + "\n".join(count_log.slice(-4))
	ui.tools.text = "   ".join(range(TOOLS.size()).map(func(i): return ("[ %d %s ]" if i == tool else "  %d %s  ") % [i + 1, TOOLS[i].n])) + "      " + TOOLS[tool].d

func _play(n: String) -> void: if snd.has(n): snd[n].pitch_scale = randf_range(0.93, 1.07) * lerpf(0.5, 1.0, scale_t); snd[n].volume_db = -5.0 + randf_range(-1.5, 1.0); snd[n].play()

func _sounds() -> void:   # made from noise, so there are no sound files to ship
	for k in {shot = [14.0, 9.0, 62.0], boom = [5.0, 4.0, 41.0], tick = [26.0, 22.0, 90.0], blast = [8.0, 6.0, 50.0], thump = [40.0, 20.0, 78.0]}:
		var q: Array = {shot = [14.0, 9.0, 62.0], boom = [5.0, 4.0, 41.0], tick = [26.0, 22.0, 90.0], blast = [8.0, 6.0, 50.0], thump = [40.0, 20.0, 78.0]}[k]
		var n := 22050; var b := PackedByteArray(); b.resize(n * 2); var lp := 0.0; var rng := RandomNumberGenerator.new(); rng.seed = 3
		for i in n:
			var t := i / 22050.0; var w := rng.randf_range(-1, 1); lp += (w - lp) * (0.5 * exp(-t * q[0]) + 0.03); var v := lp * exp(-t * q[1]) * (0.5 if k == "thump" else 1.6) + (0.0 if k == "thump" else w * exp(-t * 90.0) * 0.7) + sin(TAU * q[2] * t * exp(-t * 3.0)) * exp(-t * q[1] * 1.7) * 0.8
			b.encode_s16(i * 2, int(clampf(v, -1, 1) * 26000 * (1.0 - t)))
		var a := AudioStreamWAV.new(); a.format = AudioStreamWAV.FORMAT_16_BITS; a.mix_rate = 22050; a.data = b; var p := AudioStreamPlayer.new(); p.stream = a; p.volume_db = -9; p.max_polyphony = 4; add_child(p); snd[k] = p

# ---- hands-off checks:  godot --path . -- test <scenario> [picture folder]
func _run(secs: float) -> void:
	for i in int(secs / 0.01): demon.body.sync(); _between(); _pose(demon, demon.body.status().time); demon.body.advance(1)
	demon.body.sync()
func _snap(f: String) -> void:
	flash.light_energy = 0.0; shake = 0.0; climb = 0.0
	demon.refresh(1.0); _show(); _aim_cam()
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(f)
func where(b: int) -> Vector3: return demon.to_global(demon.body.bone_middle(b))
func _find(n: String, side := "right") -> int:
	for i in demon.parts.size(): if demon.parts[i].n == n and demon.parts[i].side == side: return i
	return -1
func _key(k: int) -> void: var e := InputEventKey.new(); e.keycode = k; e.pressed = true; Input.parse_input_event(e); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e)
func _click(at: Vector2) -> void: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = at; e.global_position = at; e.pressed = true; Input.parse_input_event(e); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e)
func _play_test(out: String) -> void:   # presses the real keys and buttons
	var w := func(sec: float): await get_tree().create_timer(sec).timeout
	var pic := func(n: String): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/" + n)
	var at := func(b: String) -> Vector2:
		var i := demon.body.bones().find_custom(func(x): return x.n == b)
		return get_viewport().get_screen_transform() * cam.unproject_position(where(i))
	await w.call(3.0); _click(at.call("femur_r")); await w.call(1.0); _click(at.call("femur_r")); await w.call(1.0); _key(KEY_5); await w.call(0.3); _click(at.call("humerus_r")); await w.call(1.0); print("log ", log_lines, " shots ", shots.size()); await pic.call("p0.png")
	_key(KEY_G); _key(KEY_TAB); _key(KEY_SPACE); await w.call(1.5); print("glow ", demon.glow, " layer ", layer, " speed ", scale_t); await pic.call("p1.png"); _key(KEY_SPACE); _key(KEY_T); await w.call(8.0); print("replayed ", shots.size(), " left ", replay.size(), " ", log_lines); _key(KEY_F); await w.call(1.0); var t0: float = demon.body.status().time; await w.call(1.0); print("frozen ", demon.body.status().time == t0); _key(KEY_F); _key(KEY_R); await w.call(1.0); print("after reset ", demon.wounded.size(), " ", ui.say.text); get_tree().quit()
func _test(a: PackedStringArray) -> void:
	var out: String = a[2] if a.size() > 2 else "user://"
	match a[1]:
		"steady":
			for k in 12: _run(5.0); var s := demon.body.status(); print("%.0fs standing=%s sway=%.1fcm effort=%.1f%% ms=%.2f" % [s.time, s.standing, s.sway * 100, s.effort * 100, s.ms_per_tick])
		"look":
			_run(1.0); await _snap(out + "/g0.png"); _run(4.75); await _snap(out + "/g1.png"); _run(0.55); await _snap(out + "/g2.png"); yaw = PI + 0.4; await _snap(out + "/g3.png"); yaw = 0.5; dist = 1.1; look = Vector3(-0.1, 0.62, 0); await _snap(out + "/g4.png")
		"check":   # the same standing tests as trials.py, now on the moving demon
			for c in [["both quads torn", ["Rectus femoris", "Vastus lateralis", "Vastus medialis", "Vastus intermedius"], ["left", "right"], 0], ["right quads torn", ["Rectus femoris", "Vastus lateralis", "Vastus medialis", "Vastus intermedius"], ["right"], 0], ["right calf seized", ["Medial head of gastrocnemius", "Lateral head of gastrocnemius", "Soleus"], ["right"], 1], ["right calf torn", ["Medial head of gastrocnemius", "Lateral head of gastrocnemius", "Soleus"], ["right"], 0], ["one shot, right deltoid", ["Acromial part of deltoid"], ["right"], 0]]:
				demon.restore(); _run(4.0); var miss := []
				for n in c[1]: for z in c[2]:
					var i := _find(n, z)
					if i < 0: miss.append(n); continue
					if c[3] == 1: demon.cramp(i)
					else: for k in 4: demon.body.wound(i, demon.centre(i), 0.0, HOLE)
				_run(5.0); var s := demon.body.status(); print("%-26s standing=%s fell=%.2f sway=%.1f effort=%.1f%% %s" % [c[0], s.standing, s.fell_at, s.sway * 100, s.effort * 100, miss])
			var r := []
			for n in 2:
				demon.restore(); _run(4.0); var h := demon.shoot(Vector3(0.3, 1.2, 3), (Vector3(-0.08, 0.7, 0) - Vector3(0.3, 1.2, 3)).normalized()); _hit(h, Vector3(0, 0, -1), 0, false); _run(1.0); r.append(demon.body.bone_pose(8).origin)
			print("same shot twice, head ends up ", r[0].distance_to(r[1]) * 1000.0, " mm apart"); var t0 := Time.get_ticks_usec()
			for k in 20: demon.shoot(Vector3(0.3, 1.2, 3), Vector3(-0.1, -0.1, -1).normalized())
			print("one shot test takes %.1f ms" % ((Time.get_ticks_usec() - t0) / 20000.0))
			for f in [75.0, 420.0]: demon.restore(); _run(4.0); demon.body.shove(6, demon.body.bone_pose(6).origin, Vector3(0, 0, -f), 0.15); _run(3.0); print("shove %d N standing=%s" % [f, demon.body.status().standing])
		"eyes":
			_run(4.0); var n := 0; ui.root.visible = false
			for st in ["frantic", "smoky"]:
				demon.set_eyes(st); demon.refresh(1.0); var mid: Vector3 = demon.head.global_transform * Vector3(0, 1.588, 0.075); var f: Vector3 = demon.head.global_basis.z.normalized()
				for v in [[0.42, 20.0, 0.0], [3.0, 14.0, -0.15]]:
					cam.fov = v[1]; cam.look_at_from_position(mid + f * v[0], mid + Vector3(0, v[2], 0)); demon.eyes.look = cam.global_position; demon.eyes._dart = Vector2.ZERO; demon.eyes._next = 99.0
					for i in 40: demon.eyes.step(0.016)
					for i in (30 if st == "smoky" else 3): await get_tree().process_frame
					await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/e%d.png" % n); n += 1
		"walks":   # how often it gets here: arm height and which walk
			for g in ["default", "res://data/gaits/intact.txt"]:
				for up in [6.0, 28.0, 50.0]:
					var ok := 0; var total := 0.0
					for k in 8:
						demon.restore(); seed(k); demon.beat = k * 0.77; demon.gait_mix = 0.0; pass
						if g != "default" and not demon.body.load_gait(g): push_error("Could not read the gait " + g)
						else: demon.body.default_gait()
						_run(1.0 + 0.13 * k); demon.fighter.go(Vector3(randf_range(-0.8, 0.8), 0, 4.3), 0.58); var t0: float = demon.body.status().time
						while demon.body.status().time < t0 + 16.0 and not demon.body.is_limp() and demon.fighter.distance(Vector3(0, 0, 4.3)) > 0.0 and demon.body.walking().going: _run(0.1)
						_run(1.0)
						if not demon.body.is_limp(): ok += 1; total += demon.body.status().time - t0 - 1.0
					print("%-30s arms %2d: %d of 8 arrive, %.1f s" % [g, up, ok, total / maxi(1, ok)])
		"run":   # a complete approach, filmed at 25 frames a second
			carry = a[3] if a.size() > 3 else "bare"; demon.fighter.hold(carry); _come(true); seed(4); var n := 0; var secs := float(a[4]) if a.size() > 4 else 11.0
			var hurt: String = a[5] if a.size() > 5 else ""; var said := ""
			while demon.body.status().time < secs:
				if OS.has_environment("SHOVE") and hurt == "" and demon.body.status().time > 2.5 and said != "" and not OS.has_environment("SHOVED"): OS.set_environment("SHOVED", "1"); demon.body.sync(); demon.body.shove(0, demon.body.position() + Vector3(0, 1.2, 0), Vector3(float(OS.get_environment("SHOVE")), 0, -300), 0.3); print("  shoved")
				if hurt != "" and demon.body.status().time > 2.0:
					demon.body.sync(); var rx := RegEx.create_from_string(hurt); hurt = ""
					for i in demon.parts.size(): if rx.search(demon.title(i)): for q in 5: demon.body.wound(i, demon.centre(i), 0.0, HOLE)
					pass
				if OS.has_environment("FINE") and demon.body.status().time > float(OS.get_environment("FINE")) and demon.body.status().time < float(OS.get_environment("FINE")) + 2.5: var z := demon.body.status(); print("   away -> %.2f %s head %.2f sway %.3f floor %.0f phase %s limp %s" % [z.time, demon.body.crawl_state().doing, z.head_height, z.sway, z.floor_newtons, demon.body.walking().phase, demon.body.is_limp()])
				if demon.mind.now != said: said = demon.mind.now; print("%.1f s   -> %s" % [demon.body.status().time, said])
				for i in 4: demon.body.sync(); demon.face.step(0.01); demon.fighter.watch(); _drive(demon, 0.01); _between(); _pose(demon, demon.body.status().time); demon.body.advance(1)
				demon.body.sync(); demon.refresh(1.0); demon.eyes.look = cam.global_position; demon.eyes.alive = not demon.body.is_limp(); demon.eyes.step(0.04); sting = maxf(0.0, sting - 0.07); shake = maxf(0.0, shake - 0.3); ui.sting.color.a = sting * 0.45; _aim_cam(); _show()
				if n % 50 == 0: print("%.1f s  %.2f m away  %s  steps %d  %s" % [demon.body.status().time, demon.fighter.distance(_eye()), demon.body.walking().phase, demon.body.walking().steps, log_lines[0] if log_lines.size() else ""], "  ", demon.body.crawl_state().doing if demon.body.is_limp() else "", " %.2f m from your feet, %.0f deg off, chest down %.2f" % [demon.mind.floor_distance(), rad_to_deg(demon.body.crawl_state().off), demon.body.crawl_state().chest_down] if demon.body.is_limp() else "", "  [", demon.mind.now, "]  right arm reach %.2f grip %.2f swing %.2f, left %.2f %.2f %.2f, legs %.2f %.2f" % ["reach_r", "grip_r", "swing_r", "reach_l", "grip_l", "swing_l", "leg_r", "leg_l"].map(func(k): return demon.body.abilities()[k]))
				if out != "-": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(out + "/f%04d.jpg" % n, 0.9)
				n += 1
		"weapons":
			dist = 2.4; look = Vector3(0, 0.95, 0); var n := 0
			for v in [[0, "femur_r", 1], [1, "femur_r", 1], [2, "femur_r", 14], [3, "femur_r", 1], [3, "torso", 1], [1, "humerus_r", 1]]:
				_reset(); _run(4.0); demon.refresh(1.0); tool = v[0]; _aim_cam(); var i := demon.body.bones().find_custom(func(x): return x.n == v[1]); var c: Vector3 = where(i)
				for k in v[2]: aim(cam.unproject_position(c)); _run(0.09); demon.refresh(1.0)
				_run(0.12); var hp := demon.body.health(); var lost := 0; for x in hp: if x <= 0.0: lost += 1
				print("%s at %s: %d gone, %d hurt, " % [TOOLS[v[0]].n, v[1], lost, demon.wounded.size()], log_lines[0] if log_lines.size() else "missed"); look = c; dist = 1.3; await _snap(out + "/w%d.png" % n); look = Vector3(0, 0.95, 0); dist = 2.4; _run(3.0); print("   3 s later standing=", demon.body.status().standing); n += 1
		"crawl":   # fall, roll over, crawl: a picture each second or so, from the side
			ui.root.visible = false; coming = true; var n := 0; var hurt := false
			while n < (3 if OS.has_environment("SHORT") else 12):
				for i in 4: demon.body.sync(); demon.refresh(1.0); _pose(demon, demon.body.status().time); _drive(demon, 0.01); demon.body.advance(1)
				demon.body.sync(); var t: float = demon.body.status().time
				if t > 2.0 and not hurt: hurt = true; for i in demon.parts.size(): if demon.title(i).contains("astus") or demon.title(i).contains("ectus femoris"): for q in 5: demon.body.wound(i, demon.centre(i), 0.0, HOLE)
				if t > [2.7, 3.1, 4.0, 5.0, 6.0, 7.5, 9.0, 11.0, 12.0, 12.5, 13.0, 13.5][n]:
					demon.refresh(1.0); var c: Vector3 = demon.to_global(demon.body.crawl_state().head); c.y = 0.25; cam.fov = 40; cam.look_at_from_position(c + Vector3(2.0, 1.3, 1.9), c); await _snap(out + "/crawl%d.png" % n); n += 1
		"crowd":   # several coming at you: do they keep apart?
			for i in 3: add_demon()
			coming = true; carry = "bare"; var worst := 9.0; var falls := {}
			for d in demons: d.position.z -= randf() * 1.2
			while demon.body.status().time < 24.0:
				for d in demons: d.body.sync(); d.refresh(0.01); _pose(d, d.body.status().time); _drive(d, 0.01)
				Crowd.part(demons, 0.01)
				for d in demons: d.body.advance(1)
				var t: float = demon.body.status().time
				for m in demons:
					if m.body.is_limp(): falls[m] = true
					for o in demons: if m != o: worst = minf(worst, m.to_global(m.body.position()).distance_to(o.to_global(o.body.position())))
				if int(t * 100) % 300 == 0: print("%.0f s  " % t, demons.map(func(d): var p: Vector3 = d.to_global(d.body.position()); return "%.1f,%.1f %s" % [p.x, p.z, d.mind.now]))
			print("closest two middles came: %.2f m; %d of %d went down" % [worst, falls.size(), demons.size()])
		"impact":   # each weapon against a demon walking at you: does it notice?
			var spots := {chest = "torso", hip = "sacrum", thigh = "femur_r", shin = "tibia_r", head = "head", arm = "humerus_r"}
			for kind in 4:
				for spot in spots:
					var fell := 0; var back := 0.0; var n := 3; var bent := 0.0
					for t in n:
						_reset(); coming = true; tool = kind; shots.clear(); var start := 0.0; var hit := false; var z0 := 0.0; var tz := 0.0
						while demon.body.status().time < 6.5 + 0.13 * t and not (hit and demon.body.is_limp()):
							demon.body.sync(); demon.refresh(0.01); _pose(demon, demon.body.status().time); _drive(demon, 0.01); var now: float = demon.body.status().time
							if now > 4.0 + 0.13 * t and not hit:
								hit = true; z0 = demon.position.z + demon.body.position().z; var o: Vector3 = _eye(); var idx := -1
								var list: Array = demon.body.bones()
								for b in list.size(): if str(list[b].get("n", list[b]) if list[b] is Dictionary else list[b]) == spots[spot]: idx = b
								var m: Vector3 = demon.to_global(demon.body.bone_middle(idx)); var d: Vector3 = (m - o).normalized()
								for p in int(TOOLS[kind].pellets):
									var spread: float = TOOLS[kind].spread; var dd: Vector3 = (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * spread).normalized(); var h := demon.shoot(o, dd)
									if not h.is_empty(): _apply(h, dd, kind, false)
							demon.body.advance(1)
						demon.body.sync(); if demon.body.is_limp(): fell += 1
						else: back += demon.position.z + demon.body.position().z - z0
					print("%-18s %-6s falls %d of %d, moves on %.2f m in 2.5 s" % [TOOLS[kind].n, spot, fell, n, back / maxi(1, n - fell)])
		"near":
			_run(1.0); var n := 0
			for z in [0.0, 1.4, 2.4, 3.4]: demon.position.z = z; demon.refresh(1.0); dist = 4.3; await _snap(out + "/near%d.png" % n); n += 1
		"three":
			add_demon(); add_demon()
			for i in 500:
				for d in demons: d.body.sync()
				for d in demons: _pose(d, d.body.status().time); d.body.advance(1)
			for d in demons: d.body.sync(); d.refresh(1.0); print("standing ", d.body.status().standing, " ", d.body.status().ms_per_tick)
			dist = 5.0; _aim_cam(); await _snap(out + "/three.png")
		"arms":
			var n := 0
			for v in [{shoulder_rot = 20.0}, {shoulder_rot = 55.0}, {shoulder_rot = 20.0, elv_angle = 85.0, pro_sup = -40.0}, {shoulder_rot = 55.0, elv_angle = 85.0, pro_sup = -40.0}, {shoulder_rot = -20.0, elv_angle = 85.0, pro_sup = -40.0}, {shoulder_rot = 35.0, elv_angle = 70.0, pro_sup = -70.0, flexion = 25.0}]:
				Menace.trial = v; demon.restore(); _run(2.6); dist = 2.2; yaw = 0.6; look = Vector3(0, 1.15, 0); await _snap(out + "/a%d.png" % n); n += 1
		"shoot":
			_run(4.0); dist = 1.7; look = Vector3(0, 0.62, 0); _aim_cam()
			for n in 7:
				var i := _find(["Rectus femoris", "Vastus lateralis", "Vastus medialis", "Vastus intermedius", "Rectus femoris", "Vastus lateralis", "Vastus intermedius"][n]); var h := {}
				for tries in 400:
					var q := Vector3(randf_range(-0.28, 0.02), randf_range(0.45, 0.85), 0); var o := cam.global_position; h = demon.shoot(o, (q - o).normalized()); if not h.is_empty() and h.part == i: break
				if h.is_empty(): continue
				var d: Vector3 = (h.point - cam.global_position).normalized(); _hit(h, d, 0, false); demon.refresh(1.0); print(log_lines[0], " standing=", demon.body.status().standing); _run(0.25)
				if n in [0, 3, 6]: await _snap(out + "/s%d.png" % n)
			_run(1.0); dist = 3.4; look = Vector3(0, 0.8, 0); await _snap(out + "/s8.png"); print(demon.body.status()); _run(1.5); await _snap(out + "/s9.png")
	get_tree().quit()
