extends "res://scripts/range.gd"
## The game: four halls in a ring. Demons come out from behind cover until a hall is clear, then you walk through the door on the right to the next one, round and round, harder each lap.

const EMPTY_SOUND := "dry"
const GIVES := [["shotgun"], ["mg", "medkit"], ["explosive", "rounds"], ["medkit", "rounds", "rounds"]]      # what lies in each hall: guns by their Guns `take`, and supplies
const STAND := Vector3(0, 1.55, 4.3)
const SIZES := Vector2(0.85, 1.15)      # how big they come, drawn anew for each: it spreads the heads up and down your view
const USUAL := Vector2(0.94, 1.06)      # for those who have to fit something: a gap to shoot through, the space under a bed
func _usual_size(d: DemonView) -> void: d.scale = Vector3.ONE * remap(d.scale.x, SIZES.x, SIZES.y, USUAL.x, USUAL.y); _bump(d)

var staged := false; var high := true; var torch: SpotLight3D; var dock: Dockyard; var halls: Array[Dockyard] = [null, null, null, null]; var hall := 0; var lap := 0
var gun: FirstPerson; var you: PlayerBody; var hud: Hud; var warn: Warning; var cross: Control; var dark: ColorRect; var fx: Impact; var loose: Loose
var pool: Array[DemonView] = []      # every body made so far; `demons` are the ones in play
var rare: Array[DemonView] = []      # and those of another kind than usual: one of each body that comes in waves (body.json), where its body is there
func _all_out() -> bool: return pool.all(func(p): return demons.has(p))
var most := 6                        # bodies thinking and walking at once, for the PC's sake
var clock := 0.0; var over := false; var watching := false; var was_down := {}

# you
var stand := STAND; var hide_at := HIDE; var stroll := 3.4      # where you stand, where you get down, and how fast you walk on
var eye := STAND; var face_yaw := 0.0; var face_pitch := -0.04; var life := 1.0; var left := Guns.each("rounds"); var spare := _spare(0); var owned := Guns.each("take").map(func(t): return t == "")     # spare rounds; -1 = never runs out
var reloading := 0.0; var loading := 0; var combo_until := 0.0; var bob := 0.0; var held_by: DemonView = null; var tug := 0.0; var since_mouse := 9.0

# ---- setting up

func _hall() -> void: fx = Impact.new(); add_child(fx); loose = Loose.new(); loose.fx = fx; add_child(loose); loose.burst.connect(_boom); loose.taken.connect(_got); _go_to(0)

## Bring in a hall. All four sit in the same place, one at a time: the dark passage between them hides the change.
var ground: StaticBody3D
func _go_to(n: int) -> void: _hang(n); _fill(); way_in.slam(); way_out.slam()

## The passages: one behind you, one ahead. They change places when you have gone through.
var air: WorldEnvironment; var way_in: Passage; var way_out: Passage
const AT_ENTRY := Transform3D(Basis.IDENTITY, Vector3(0, 0, 8.4 + Passage.LONG)); static var AT_EXIT := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(Dockyard.EXIT.x + 0.4, 0, Dockyard.EXIT.z))
func _hang(n: int) -> void:
	hall = n % 4; if dock: dock.visible = false; dock.process_mode = Node.PROCESS_MODE_DISABLED
	if air == null: air = WorldEnvironment.new(); add_child(air)
	if halls[hall] == null: halls[hall] = Dockyard.new(); halls[hall].variant = hall; halls[hall].shared_world = true; halls[hall].quality = "high" if high else "low"; halls[hall].staged = staged; add_child(halls[hall])
	dock = halls[hall]; dock.visible = true; dock.process_mode = Node.PROCESS_MODE_INHERIT; air.environment = dock.env; dock.env.fog_light_color = Dockyard.TINT[hall][2]
	if way_in == null: way_in = Passage.new(); add_child(way_in); way_out = Passage.new(); add_child(way_out)
	way_in.place(AT_ENTRY); way_out.place(AT_EXIT); _hard()
func _hard() -> void: dock.more = way_in.hard() + way_out.hard()

func _fill() -> void:
	fx.clear(); loose.empty(); _find_ways()
	if ground: ground.queue_free()
	ground = StaticBody3D.new(); add_child(ground); var plane := CollisionShape3D.new(); plane.shape = WorldBoundaryShape3D.new(); ground.add_child(plane)
	for s in dock.solids: var q := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = s.hs * 2.0; q.shape = b; q.transform = s.x; ground.add_child(q)
	_furnish()
var _mine := {}; var _ways := {}      # where there is room to walk, worked out once for each hall
func _find_ways() -> void:
	if not _ways.has(hall): Crowd.map(_solids(), Rect2(-7.0, -14.6, 14.0, 20.1), 0.34); _mine[hall] = Crowd.room; Crowd.map(_solids(), Rect2(-7.0, -14.6, 14.0, 20.1), 0.5); _ways[hall] = Crowd.room      # you can squeeze through where they can't
	Crowd.room = _ways[hall]
func _furnish() -> void:
	loose.furnish(dock.covers, hall + lap * 4, func(p: Vector3, room: float) -> bool: return dock.solids.all(func(s): var q: Vector3 = (s.inv * Vector3(p.x, s.x.origin.y, p.z)).abs() - s.hs; return maxf(q.x, maxf(q.y, q.z)) > room or s.x.origin.y - s.hs.y > 1.0))
	_lay_out(); left_here = 8 + 2 * hall + 4 * lap; out_here = 0; clear_at = 0.0; next_at = 1e9 if trip != "" else clock + 1.2; hud_name()
func hud_name() -> void: if hud: hud.stage = "%s%s" % [Dockyard.NAMES[hall], "   Lap %d" % (lap + 1) if lap > 0 else ""]
func _solids() -> Array: return dock.solids.filter(func(s): return s.x.origin.y - s.hs.y < 1.9 and s.x.origin.y + s.hs.y > 0.05)

## Weapons and supplies lie on things you can see from where you stand. Shoot them to take them.
func _lay_out() -> void:
	var tops := dock.covers.filter(func(c): return c.size.y < 2.2 and c.size.y > 0.6 and absf(c.position.x) < 5.8 and c.position.z > -9.0); tops.shuffle(); var give: Array = GIVES[hall].duplicate(); if lap > 0: give.append("rounds")
	for w in give:
		if tops.is_empty(): break
		var c: Dictionary = tops.pop_back(); loose.find(w, Vector3(c.position.x, c.size.y + 0.24, c.position.z), _shape_of(w))

func _shape_of(w: String) -> Node3D:   # the very gun you will hold, or a case
	var k := Guns.lying(w); if k < 0: return Loose.supplies(w)
	var f := FirstPerson.new(); add_child(f); var g: Node3D = f._guns[k].duplicate(); f.queue_free(); var n := Node3D.new(); var t := Node3D.new(); n.add_child(t); t.add_child(g); g.visible = true; g.transform = Transform3D.IDENTITY
	var box := AABB(); var first := true
	for m in g.find_children("*", "MeshInstance3D", true, false): m.layers = 3; m.visible = true; m.material_override = FirstPerson.lying(m.material_override)
	for m in g.find_children("*", "MeshInstance3D", true, false):
		var x := Transform3D.IDENTITY; var p: Node = m
		while p != g: x = p.transform * x; p = p.get_parent()
		var b: AABB = x * m.get_aabb(); box = b if first else box.merge(b); first = false
	var s: float = Guns.ALL[k].long / maxf(0.001, box.get_longest_axis_size()); t.scale = Vector3.ONE * s; t.position = -box.get_center() * s; return n

func _got(what: String) -> void:
	var gun_ := Guns.lying(what)
	match what:
		"rounds":
			for k in Guns.ALL.size(): if owned[k] and spare[k] >= 0: spare[k] += Guns.ALL[k].box
			hud.score += 200
		"medkit": life = minf(1.0, life + 0.4); hud.health = life
		_: owned[gun_] = true; spare[gun_] += Guns.ALL[gun_].found; left[gun_] = Guns.ALL[gun_].rounds; _take(gun_)
	_say(Guns.ALL[gun_].n if gun_ >= 0 else {rounds = "Ammunition", medkit = "Patched up"}[what]); _count_rounds()
## The same number of spare rounds for every gun that can run out.
func _spare(n: int) -> Array: return Guns.each("take").map(func(t): return -1 if t == "" else n)

var _note_until := 0.0
func _say(s: String) -> void: hud.stage = s; _note_until = clock + 1.8
func _count_rounds() -> void: hud.stock(spare[tool], range(owned.size()).map(func(k): return -1 if not owned[k] else left[k] + maxi(spare[k], 0))); hud.ammo(left[tool], Guns.ALL[tool].rounds, tool)

func _hud() -> void:
	super(); ui.root.visible = false
	hud = Hud.new(); add_child(hud); hud.health = 1.0; hud.ammo(6, 6, 0); hud_name(); warn = Warning.new(); warn.set_anchors_preset(Control.PRESET_FULL_RECT); warn.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(warn)
	cross = Control.new(); cross.set_script(load("res://scripts/crosshair.gd")); cross.middle = true; cross.set_anchors_preset(Control.PRESET_FULL_RECT); cross.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(cross)
	dark = ColorRect.new(); dark.color = Color(0, 0, 0, 0); dark.set_anchors_preset(Control.PRESET_FULL_RECT); dark.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(dark)

func _sounds() -> void:
	super()
	for g in Guns.ALL + [{sound = "thump", wav = "thud"}]: var p := AudioStreamPlayer.new(); p.stream = load("res://sound/%s.wav" % g.wav); p.volume_db = -5; p.max_polyphony = 4; p.bus = "SFX"; add_child(p); snd[g.sound] = p
	for k in ["dry", "clack"]: var p := AudioStreamPlayer.new(); p.stream = load("res://sound/%s.wav" % k); p.volume_db = -6; p.bus = "SFX"; add_child(p); snd[k] = p

## Run by the menu (scripts/game/demons/mode.gd): get everything ready, wait for begin(), and leave dying, pausing and starting again to it.
var aims: AimLog = null      # records how you play, for the stand-in player
var hosted := false; var warmed := false; var begun := false; var quick := 1.0; var shakes := 1.0
var tally := {score = 0, killed = 0, halls = 0, shots = 0, hits = 0}
func begin() -> void: begun = true; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func take_settings(d: Dictionary) -> void:
	quick = d.mouse_speed; shakes = 1.0 if d.screen_shake else 0.0; high = d.graphics == "high"
	if not watching: most = d.demons
	for h in halls: if h and not watching: h.quality = d.graphics
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; trigger = false; Engine.time_scale = 1.0
	elif what == NOTIFICATION_UNPAUSED and begun: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _ready() -> void:
	if not InputMap.has_action("fire"): InputSetup.setup(true)      # started on its own, without the menu
	super(); cam.fov = 58; walk_cam = true; coming = true; flash.visible = false; _aim_cam()
	gun = FirstPerson.new(); cam.add_child(gun); gun.hold(0, true); you = PlayerBody.new(); add_child(you); pool.append(demon); demons.clear(); _park(demon); demon = null
	var a := OS.get_cmdline_user_args(); watching = a.size() > 0 and a[0] in ["stage", "shots", "routes", "off", "ring", "look", "damage", "hitch", "walk", "hide", "film", "two", "duel", "trial"]
	if hosted: watching = false
	add_to_group("settings"); take_settings(GameSettings.load_settings())
	if not watching:
		if not hosted: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_warm_up()
	else:
		set_process(false)
		match a[0]:
			"stage": _watch(a)
			"hitch": _hitch()
			"walk": _walk_pics(a[1])
			"hide": _hide_pics(a[1])
			"film": _film(a[1], a[2])
			"two": _two(a[1])
			"duel": _duel(a[1])
			"shots": _shots()
			"off": _offs(a[1])
			"routes": _routes(float(a[1]))
			"ring": _round(a)
			"look": _looks(a[1])

## Everything that would otherwise be made at the worst moment is made now, behind a black screen: the bodies, the shaders for torn and missing parts, every kind of spark and mark, every sound.
var warming := false
func _warm_up() -> void:
	warming = true; RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true); dark.color.a = 1.0; fade = 1.0; set_process(false); fx.load_sounds(); DemonView.ready_cuts(); _say("Loading"); await get_tree().process_frame; await get_tree().process_frame
	while pool.size() < most + 2:
		var d := DemonView.new(); add_child(d); if not d.setup(): d.queue_free(); break
		pool.append(d); _hooks(d); _park(d); await get_tree().process_frame
	if rare.is_empty(): for p in BodyPlan.all():
		if p.waves.is_empty() or p.folder == DemonView.home or not FileAccess.file_exists(p.folder + "/demon.mjb"): continue
		var d := DemonView.new(); d.kind = p.folder; add_child(d)
		if d.setup(): rare.append(d); _hooks(d); _park(d); await get_tree().process_frame
		else: d.queue_free()
	if OS.has_environment("NO_WARM_UP"): _ready_now(); return      # pictures on a machine without a graphics card, which runs out of memory making every shader
	for h in [1, 2, 3]: _hang(h); _find_ways(); await get_tree().process_frame
	_hang(0); _find_ways()
	_aim_cam(); var p := pool[0]; p.restore(); p.position = Vector3(0, 0, 0.6); p.visible = true; pool[-1].restore(); pool[-1].position = Vector3(1.2, 0, -0.4); pool[-1].visible = true; pool[-1].body.sync(); pool[-1].grow_head(); pool[-1].refresh(1.0); for n in pool[-1].twin.necks: n._open(TwoHeads.made.mine.keys()[14]); n.face.crack(DemonFace._shared.points[0], 0.012)
	pool[-1].twin.show_now(0.0); p._record()
	for i in 3: p.body.set_pose({}, 0.0); p.body.advance(2); p.body.sync(); p.refresh(1.0)
	for i in range(0, p.parts.size(), 9): p._open(i)
	var o := cam.global_position; var q := p.to_global(p.body.bone_middle(p.head_bone)); var h := p.shoot(o, (q - o).normalized()); if not h.is_empty(): p.face.shot(h, (q - o).normalized(), 0.012)
	if not p.face.crack(DemonFace._shared.points[0], 0.012) and p.face.holes.is_empty(): push_warning("loading broke no skull: the first head shot will freeze the game")
	p.face._spray(Vector3(0, 1.6, 0.1), Vector3.UP, true, 1.0)      # the first bone chips take 9 ms
	for i in 2: await get_tree().process_frame      # draw the wounds and the broken skull once as they are: the cut below gives them other shaders
	var b := p._bone("humerus_r"); var at: Vector3 = p.body.bind(b).affine_inverse() * (p.body.bone_pose(b).affine_inverse() * p.body.bone_middle(b)); p._off(b, at, p.body.level(b, at), Vector3.FORWARD, 1.0)
	for n in fx._pools: for i in fx._pools[n].size(): fx.throw(n, Vector3(0.2 * i - 0.6, 1.2, 0.5), Vector3.UP)
	for k in Impact.KIND: fx.mark(k, Vector3(0.1 * Impact.KIND[k] - 0.3, 0, 1.0), Vector3.UP, 0.3)
	fx.tracer(Vector3(-1, 1, 1), Vector3(1, 1.2, 0)); fx.light(Vector3(0, 1, 1), Color.WHITE, 0.5, 0.3)
	var o2 := cam.global_position; var others := []
	for w in ["club", "gun"]: var g: DemonView = pool[1 + others.size()]; g.restore(); g.fighter.hold(w); g.position = Vector3(-1.2 + 2.4 * others.size(), 0, 0.2); g.visible = true; g.body.sync(); g.refresh(1.0); others.append(g)
	for kind in ["bottle", "can", "box", "carton", "fuel", "gas", "paint", "jar", "drum"]: var b9 := loose.add(kind, Vector3(randf_range(-1, 1), 0.4, 1.4)); loose.shoot({body = b9, position = b9.global_position, normal = Vector3.BACK, distance = 3.0}, Vector3.FORWARD, TOOLS[1])
	loose._shatter(loose.add("bottle", Vector3(0, 1, 1.4)), Vector3(0, 1.1, 1.4), Vector3.FORWARD)
	for x in [-1.0, 0.0, 1.0]: tool = 0; left[0] = 6; _aimed(o2, Vector3(x * 0.3, -0.25, -1).normalized(), 1, false)
	_fall_off(); left[0] = 6
	for k in 4:
		gun.hold(k, true)
		for i in 3: gun.fire(); await get_tree().process_frame
		if k < 2: others[k].fighter.hold(["rifle", "shotgun"][k])
	others[0].body.sync(); others[0].halve(); for i in 2: await get_tree().process_frame      # cut in two: 3.5 s of shaders if the first one happens in a fight
	for g in others: g.restore(); _park(g)
	gun.hold(0, true); p.restore(); _park(p); life = 1.0; hud.health = 1.0; hud.score = 0; hud.combo = 0; shake = 0.0; _fill(); left = Guns.each("rounds"); _count_rounds(); await get_tree().process_frame; _ready_now()

func _ready_now() -> void:
	tally = {score = 0, killed = 0, halls = 0, shots = 0, hits = 0}; warming = false; warmed = true; hud_name()
	while hosted and not begun: await get_tree().process_frame
	next_at = clock + 1.0; aims = AimLog.new(self); set_process(true)

func _park(d: DemonView) -> void: d.visible = false; d.position = Vector3(0, 0, -60); d.rest()

## Leaving: give back what is not in the scene any more, or Godot complains about every piece of it.
func _exit_tree() -> void:
	Engine.time_scale = 1.0; PhysicsServer3D.set_active(true); if not watching: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	halls = [null, null, null, null]; Fighter.kept.clear()

# ---- slow frames, written down so the cause can be found: coach/frames.jsonl

var _frame_at := 0; var _slow: FileAccess; var _parts := {}; var _slow_seen := 0; var _built := 0
func _part(n: String, from: int) -> void: _parts[n] = _parts.get(n, 0.0) + (Time.get_ticks_usec() - from) / 1000.0
var _all_ms: Array[float] = []; var _all_gpu := 0.0; var _sum_at := 0.0
func _open_slow() -> void: var dir := ProjectSettings.globalize_path("res://").path_join("../coach"); if DirAccess.dir_exists_absolute(dir): _slow = FileAccess.open(dir.path_join("frames.jsonl"), FileAccess.WRITE)
func _frame() -> void:
	var now := Time.get_ticks_usec(); var ms := (now - _frame_at) / 1000.0; _frame_at = now; var made := 0
	for k in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]: made += RenderingServer.get_rendering_info(k)
	if ms > 28.0 and ms < 5000.0 and clock > 0.5 and _slow_seen < 400:
		_slow_seen += 1
		if _slow == null:
			_open_slow()
		if _slow: _slow.store_line(JSON.stringify(_slow_line(ms, made))); _slow.flush()
	if ms < 5000.0 and clock > 0.5: _all_ms.append(ms); _all_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if clock > _sum_at + 10.0 and _all_ms.size() > 5:      # and every ten seconds how it goes, slow or not
		_all_ms.sort(); var n := _all_ms.size(); var line := {t = snappedf(clock, 0.1), hall = hall, frames = n, middle = snappedf(_all_ms[n / 2], 0.1), one_in_20 = snappedf(_all_ms[n * 19 / 20], 0.1), worst = snappedf(_all_ms[-1], 0.1), gpu = snappedf(_all_gpu / n, 0.1), bodies = demons.size(), size = [get_viewport().size.x, get_viewport().size.y]}
		if _slow == null: _open_slow()
		if _slow: _slow.store_line(JSON.stringify(line)); _slow.flush()
		_sum_at = clock; _all_ms.clear(); _all_gpu = 0.0
	_built = made; _parts.clear()
func _slow_line(ms: float, made: int) -> Dictionary:
	var q := {t = snappedf(clock, 0.1), ms = snappedf(ms, 0.1), bodies = demons.size(), standing = demons.filter(func(d): return not d.dead).size(), shaders_made = made - _built, draw_cpu = snappedf(RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu(), 0.1), draw_gpu = snappedf(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), 0.1), loose = snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1)}
	for n in _parts: q[n] = snappedf(_parts[n], 0.1)
	return q

# ---- looking and moving

func _eye() -> Vector3: return eye
func _look() -> Vector3: return Vector3(-sin(face_yaw) * cos(face_pitch), sin(face_pitch), -cos(face_yaw) * cos(face_pitch))
func _aim_cam() -> void:
	var b := Basis.from_euler(Vector3(face_pitch + climb * 0.012, face_yaw, 0)); var sway := Vector3(0, 0.022 * sin(bob * 2.0), 0) + b.x * 0.018 * sin(bob); if shake > 0.0: b = b * Basis.from_euler(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.006 * shakes)
	cam.global_transform = Transform3D(b, eye + sway)
	if held_by: cam.rotate_object_local(Vector3.FORWARD, tug * 0.05 * sin(clock * 9.0)); cam.rotate_object_local(Vector3.RIGHT, -tug * 0.03)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: var k := 0.0021 * cam.fov / 58.0 * quick; face_yaw = wrapf(face_yaw - e.relative.x * k, -PI, PI); face_pitch = clampf(face_pitch - e.relative.y * k, -1.45, 1.45); since_mouse = 0.0
	elif e is InputEventMouseButton:
		if e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; return
	if e.is_action_released("fire"): trigger = false
	elif e.is_action_pressed("fire"):
		if over:
			if not hosted: _again()
		else: trigger = true; _pull(); cool = 1.0 / maxf(TOOLS[tool].rate, 1.0)
	elif e.is_action_pressed("reload"): _reload()
	elif e.is_action_pressed("weapon_next") or e.is_action_pressed("weapon_prev"):
		var step := 1 if e.is_action_pressed("weapon_next") else owned.size() - 1; var k := (tool + step) % owned.size()
		while not owned[k]: k = (k + step) % owned.size()
		_take(k)
	elif e.is_action_pressed("slow"): scale_t = 1.0 if scale_t < 1.0 else 0.15
	for i in owned.size(): if e.is_action_pressed("weapon_%d" % (i + 1)) and owned[i]: _take(i)
	if e is InputEventKey and e.pressed and not e.echo:      # and for trying things out
		match e.keycode:
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; trigger = false
			KEY_F: frozen = not frozen
			KEY_B: queue.append(_enter.bind("bare"))
			KEY_P: queue.append(_enter.bind("club"))
			KEY_G: queue.append(_enter.bind("gun"))
			KEY_J: queue.append(_enter.bind("shotgun"))
			KEY_U: queue.append(_enter.bind("rifle"))
			KEY_H: queue.append(_enter_torn)
			KEY_Y: queue.append(_enter_two)
			KEY_N: queue.append(func(): left_here = 0; for d in demons.duplicate(): _leave(d))
			KEY_0: owned.fill(true); for k in spare.size(): if spare[k] >= 0: spare[k] = Guns.ALL[k].lots
			KEY_EQUAL, KEY_KP_ADD: most = mini(most + 1, 12); _say("Up to %d at once" % most)
			KEY_MINUS, KEY_KP_SUBTRACT: most = maxi(most - 1, 1); _say("Up to %d at once" % most)
			KEY_L: high = not high; GameSettings.set_value("graphics", "high" if high else "low"); for h in halls: if h: h.quality = "high" if high else "low"
			KEY_K: staged = not staged; for h in halls: if h: h.staged = staged
			KEY_F1 when not hosted: Engine.time_scale = 1.0; PhysicsServer3D.set_active(true); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; get_tree().change_scene_to_file("res://scenes/range.tscn")

# ---- the director

## How much danger one demon is, 0..1: whether it can still hurt you, and how soon. Asked of the body, not of a health bar.
var look_at := {}; var seen := {}      # when it last had you in sight
var nearest := {}   # demon -> [closest it has come, when]
## What goes wrong in real play, for the coach: one line each time one goes down or gives up getting up. Kept beside the project in coach/play.jsonl.
var was_up := {}
func _log(d: DemonView) -> void:
	var low: bool = d.body.is_limp(); var w := d.body.walking()
	if low and was_up.get(d, false) and not d.dead:
		var c := d.can(); var skill: String = {quads = "quads_r", glutes = "glutes_r", shin = "shin_r", hamstrings = "hamstrings_seized_r", thigh = "thigh_all_r", leg = "leg_dead_r"}.get(w.limp, "rush" if d.manner.hurry else "usual"); var shot: bool = clock - hit_at.get(d, -9.0) < 1.2
		_write({t = snappedf(clock, 0.1), what = "fell", skill = skill, shot = shot, style = d.manner.now, since_style = snappedf(d.body.status().time - d.manner.since, 0.1), steps = w.steps, doing = d.mind.now, wall = roundi(d.body.touching().wall), itself = roundi(d.body.touching().itself), legs = [snappedf(c.leg_r, 0.01), snappedf(c.leg_l, 0.01), snappedf(c.step_r, 0.01), snappedf(c.step_l, 0.01)], broken = d.broken.keys(), hall = hall, lap = lap})
	elif not low and was_up.has(d) and not was_up[d]: _write({t = snappedf(clock, 0.1), what = "got up", skill = "up", tries = d.mind.falls})
	if low and d.mind.falls > tries_seen.get(d, 0): _write({t = snappedf(clock, 0.1), what = "tried to get up", skill = "up", tries = d.mind.falls})
	tries_seen[d] = d.mind.falls; was_up[d] = not low
var hit_at := {}; var tries_seen := {}; var _file: FileAccess
func _write(q: Dictionary) -> void:
	if watching: return
	if _file == null:
		var dir := ProjectSettings.globalize_path("res://").path_join("../coach"); if not DirAccess.dir_exists_absolute(dir): return
		var f := dir.path_join("play.jsonl"); _file = FileAccess.open(f, FileAccess.READ_WRITE if FileAccess.file_exists(f) else FileAccess.WRITE); if _file == null: return
		_file.seek_end()
	_file.store_line(JSON.stringify(q)); _file.flush()

func _threat(d: DemonView) -> float:
	if d.dead: return 0.0
	var c: Dictionary = d.fighter.can_do(); var far: float = d.fighter.distance(Vector3(eye.x, 0, eye.z)); var arm := d.plan.best_arm(c); var side: String = d.plan.hands[d.body.arm_state().weapon_side]
	if not nearest.has(d) or far < nearest[d][0] - 0.2: nearest[d] = [far, clock]
	var shoots: bool = d.fighter.weapon == "gun" and c["reach" + side] > 0.25 and c["grip" + side] > 0.25; var stuck: bool = clock - nearest[d][1] > 9.0
	if not d.body.is_limp(): return 0.0 if stuck and far > 2.0 and not shoots else 1.0                       # on its feet: arms or teeth will do
	if shoots: return 0.7
	if far < 1.3 and arm > 0.2: return 0.6                                                              # at your ankles
	if stuck or not (d.mind.can_drag() or d.mind.legs_good()): return 0.0                                # going nowhere
	return 0.5 * clampf(1.2 - far / 9.0, 0.2, 1.0)

var came_from := INF; var left_here := 8; var out_here := 0; var next_at := 1.2; var clear_at := 0.0; var calm_until := 0.0; var danger := 0.0; var idle_since := {}; var gone_at := {}
func _direct() -> void: _tend(); _send()
## Who is still dangerous, who is done for, and who can be cleared away.
func _tend() -> void:
	danger = 0.0
	for d in demons.duplicate():
		if d.dead:
			if not gone_at.has(d): d.dead = false; _kill(d, "flesh")
			if clock - gone_at[d] > 20.0 or (demons.size() > most + 3 and clock - gone_at[d] > 3.0): _leave(d)
			continue
		_log(d); var t := _threat(d); danger += t
		if t > 0.0: idle_since.erase(d); continue
		if not idle_since.has(d): idle_since[d] = clock
		if clock - idle_since[d] > 5.0: _kill(d, "helpless")                   # it lies there, and the next one comes
func _send() -> void:
	if left_here > 0 and warmed and _all_out(): _make_room()
	_show_risen(); var alive := demons.filter(func(d): return not d.dead).size(); var want := (2.1 + 0.4 * hall + 0.6 * lap + 0.12 * mini(hud.combo, 8)) * (0.45 if clock < calm_until else 1.0)
	if left_here > 0 and clock > next_at and alive < most and danger < want:
		left_here -= 1
		var guest := _guest()
		if (randf() < 0.09 and hall + lap > 0 or OS.has_environment("TORN")) and rising.is_empty() and demons.all(func(d): return d.dead or not d.clings): _enter_torn("gun" if randf() < 0.4 else "bare")
		elif (randf() < 0.07 and hall + 4 * lap > 1 or OS.has_environment("TWO")) and demons.all(func(d): return d.dead or d.twin == null): _enter_two(_who())
		elif guest: _enter(guest.waves.get("with", ["bare"]).pick_random(), null, guest.folder)
		else: _enter(_who())
		next_at = clock + (0.35 if randf() < 0.45 else randf_range(0.8, 1.9)) / (1.0 + 0.2 * lap)    # often two at once, from different sides
	if left_here <= 0 and danger <= 0.05 and moving.is_empty() and trip == "" and not over:
		if clear_at == 0.0: clear_at = clock + 1.6; _say("%s clear" % Dockyard.NAMES[hall]); hud.score += 3000 + 1000 * lap; tally.halls += 1; tally.score = hud.score
		elif clock > clear_at: _set_off()

## Another kind of body whose turn it is, or null: each comes as often as its plan says, one of a kind at a time. GUEST=four_arms in the environment: that one every time.
func _guest() -> BodyPlan:
	for d in rare:
		var p := BodyPlan.of(d.kind)
		if not demons.has(d) and (randf() < p.waves.share and hall + lap >= p.waves.from or OS.get_environment("GUEST") == p.folder.get_file()): return p
	return null

## Nobody is spare for the next one: let go of the longest dead now, and hold the next one back while its body is put right on its own thread.
func _make_room() -> void:
	var old: DemonView = null
	for d in demons: if d.dead and d.kind == DemonView.home and clock - gone_at.get(d, clock) > 3.0 and (old == null or gone_at[d] < gone_at[old]): old = d
	if old: _leave(old); next_at = maxf(next_at, clock + 0.15)

func _who() -> String:   # who comes next: more pipes and pistols the further you get, never too many guns at once
	var guns := demons.filter(func(d): return not d.dead and d.fighter.weapon == "gun").size(); var deep := hall + 4 * lap; var r := randf()
	if r < 0.12 + 0.05 * mini(deep, 5) and guns < 1 + deep / 3 and (deep > 0 or left_here < 4): return "gun" if deep == 0 or randf() < 0.45 else "rifle" if randf() < 0.55 else "shotgun"
	return "club" if r > 0.72 - 0.05 * mini(deep, 5) else "bare"

func _spots() -> Array:   # behind each tall thing, seen from you
	var r := []
	for c in dock.covers:
		if c.size.y < 1.75 or absf(c.position.x) > 5.0 or c.position.z > 0.5 or c.position.z < -9.5: continue
		var out := Vector3(c.position.x - eye.x, 0, c.position.z - eye.z).normalized(); r.append(c.position + out * (0.5 * minf(c.size.x, c.size.z) + 0.55) / maxf(absf(out.x), absf(out.z)))
	return r

func _covers() -> Array:   # where one of them can hide
	var r := []
	for c in dock.covers:
		if absf(c.position.x) > 5.0 or c.position.z < -8.0 or c.position.z > 1.0 or c.size.y < 0.8: continue
		var off := Vector3(c.position.x - eye.x, 0, c.position.z - eye.z).normalized(); r.append(c.position + off * (0.5 * maxf(c.size.x, c.size.z) + 0.5))
	return r

func _enter(weapon: String, at = null, kind := DemonView.home) -> void:
	var d: DemonView = null; var mine := pool if kind == DemonView.home else rare
	for p in mine:
		if not demons.has(p) and p.kind == kind: d = p
	if d == null and warmed:   # take over the longest dead: making a new body takes a second, and everything stands still for it
		for q in demons: if q.dead and q.kind == kind and (d == null or gone_at.get(q, 0.0) < gone_at.get(d, 0.0)): d = q
		if d: _leave(d)
	if d == null and warmed and (kind != DemonView.home or pool.size() >= most + 2): return
	if d == null:
		d = DemonView.new(); d.kind = kind; add_child(d); if not d.setup(): d.queue_free(); return
		mine.append(d); _hooks(d); if watching: _tell(d)
	else: d.restore()
	if at == null:
		var spots := _spots(); var free := spots.filter(func(e): return demons.all(func(o): return o.to_global(o.body.position()).distance_to(e) > 1.2)); if free.size() == 0: free = spots
		at = free.pick_random(); if came_from != INF: var other := free.filter(func(e): return absf(atan2(e.x - eye.x, eye.z - e.z) - came_from) > 0.35); if other.size() and randf() < 0.75: at = other.pick_random()
		came_from = atan2(at.x - eye.x, eye.z - at.z)
	d.scale = Vector3.ONE * randf_range(SIZES.x, SIZES.y); d.born = 0.0; d.clings = false; d.position = at + Vector3(randf_range(-0.05, 0.05), 0, 0); var out: Array = Crowd.path(d.position, eye); var first: Vector3 = (out[0] if out.size() else Vector3(eye.x, 0, eye.z)) - d.position; d.rotation.y = atan2(first.x, first.z); d.visible = true; _bump(d); d.due = 0; d.beat = randf() * 20.0; d.manner = Menace.Gait.new(); d.gait_mix = 0.0
	d.mind.nature_name = Mind.arrivals().pick_random(); d.mind.walk_to_shoot = randf_range(5.5, 8.5); d.set_eyes("smoky" if randf() < 0.2 else "frantic"); d.eyes.fear = 0.2; d.fighter.equip(weapon)
	was_up.erase(d); tries_seen.erase(d); hit_at.erase(d); gone_at.erase(d); seen[d] = clock; look_at.erase(d); idle_since.erase(d); nearest.erase(d); demons.append(d); if demon == null: demon = d

func _off_it(bit: RigidBody3D, d: Vector3) -> void:
	super(bit, d); if demon.guts and demon.guts.smeared.get_connections().is_empty(): _drips(demon)
func _drips(d: DemonView) -> void: d.guts.smeared.connect(func(from: Vector3, to: Vector3, wide: float): if d.visible: fx.smear(from, to, wide))
## Half a demon: cut off at the waist, close, some with a gun. It is made out of sight, lies down there, and only then can you see it.
var rising := {}
func _enter_torn(what := "gun", at_ = null) -> void:
	var near := [at_] if at_ != null else _covers().filter(func(p): return Vector2(p.x - eye.x, p.z - eye.z).length() < 6.5 and demons.all(func(o): return o.to_global(o.body.position()).distance_to(p) > 1.4)); if near.is_empty(): return
	var had := demons.duplicate(); _enter(what, near.pick_random()); if demons.size() == had.size(): return
	var d: DemonView = demons[-1]; d.body.sync(); d.visible = false; d.clings = true; rising[d] = clock + 0.8
	d.halve(); _drips(d)
	d.born = d.lost_flesh(); d.rotation.y = atan2(eye.x - d.position.x, eye.z - d.position.z); _bump(d); d.body.lay()
## Two heads on one body. Both have to go, and when the first one does the other is furious.
func _enter_two(what := "bare", at_ = null) -> void:
	var had := demons.duplicate(); _enter(what, at_); if demons.size() == had.size(): return
	var d: DemonView = demons[-1]; d.body.sync(); d.scale = Vector3.ONE * 1.06; _bump(d); d.grow_head()
	d.twin.lost_one.connect(func(_k: int): hud.score += 2500 * maxi(1, hud.combo); tally.score = hud.score; shake = maxf(shake, 0.8); _say("One head left"))
func _show_risen() -> void:
	for d in rising.keys():
		if not demons.has(d) or clock > rising[d] and (d.body.crawl_state().doing in ["crawling", "shooting"] or clock > rising[d] + 4.0): rising.erase(d); d.visible = true

func _leave(d: DemonView) -> void:
	demons.erase(d); warn.drop(d.get_instance_id()); d.drop_pieces(); _park(d); if held_by == d: held_by = null
	if demon == d: demon = demons[0] if demons.size() else null

func _kill(d: DemonView, how: String) -> void:
	if d.dead: return
	d.dead = true; d.face.dead(); d.body.sync(); if not d.body.is_limp(): d.body.limp(true)
	d.body.stop_crawl(); gone_at[d] = clock; out_here += 1; hud.score += {brain = 5000, flesh = 2000, helpless = 1500, blast = 3000}[how] * maxi(1, hud.combo); tally.killed += 1; tally.score = hud.score; warn.drop(d.get_instance_id())

func _brained(d: DemonView) -> void: _kill(d, "brain")

# ---- on to the next hall

var slide := 0.0; var moving := []; var leg := 0; var fade := 0.0; var trip := ""; var pace := Vector3.ZERO; var _foot := 0
## One walk without a cut: to the door that has just opened, down the passage, and out into the next hall. The halls change over while both doors are shut.
func _set_off() -> void:
	var door := Vector3(Dockyard.EXIT.x - 0.9, 0, Dockyard.EXIT.z); Crowd.room = _mine[hall]; moving = Crowd.path(Vector3(eye.x, 0, eye.z), door); Crowd.room = _ways[hall]; moving.append(door); for z in [-0.8, -2.6, -Passage.LONG + 1.35]: moving.append(AT_EXIT * Vector3(0, 0, z))
	trip = "leaving"; way_out.swing(0, true); fx.sound("door_open", AT_EXIT.origin + Vector3.UP, 4.0); _say("Go on"); if left[tool] < Guns.ALL[tool].rounds: _reload()

func _on_the_way(dt: float) -> void:
	match trip:
		"leaving":
			if (AT_EXIT.affine_inverse() * eye).z < -1.45: trip = "between"; way_out.swing(0, false); fx.sound("door_shut", AT_EXIT.origin + Vector3.UP, 2.0)
		"between":
			dock.env.fog_light_color = dock.env.fog_light_color.lerp(Dockyard.TINT[(hall + 1) % 4][2], 1.0 - exp(-dt * 7.0))
			if way_out.shut(0):   # nobody can see out: the next hall takes this one's place
				for d in demons.duplicate(): _leave(d)
				if hall == 3: lap += 1
				var here := AT_EXIT.affine_inverse() * eye; var on := AT_EXIT.affine_inverse().basis * pace; var w := way_in; way_in = way_out; way_out = w; way_out.slam(); _hang(hall + 1)
				eye = AT_ENTRY * here; pace = AT_ENTRY.basis * on; face_yaw = wrapf(face_yaw + PI * 0.5, -PI, PI); cam.reset_physics_interpolation(); moving = [AT_ENTRY * Vector3(0, 0, -Passage.LONG + 1.35)]; trip = "behind the door"; leg = 0
		"behind the door":   # a few frames to furnish the place
			leg += 1
			if leg == 2: _fill()
			elif leg == 4: way_in.swing(1, true); fx.sound("door_open", Vector3(0, 1, 8.2), 4.0); trip = "waiting"
		"waiting":
			if way_in._open[1] > 0.55: trip = "arriving"; moving = [AT_ENTRY * Vector3(0, 0, -Passage.LONG + 0.4), Vector3(0, 0, 6.6), Vector3(STAND.x, 0, STAND.z)]
		"arriving":
			if eye.z < 6.3: trip = ""; way_in.swing(1, false); fx.sound("door_shut", Vector3(0, 1, 8.2), 1.0); next_at = clock + 0.4
	if trip != "" or not way_in.shut(1): _hard()

const SIDE := 1.35      # how far you can step to either side
## Getting down behind cover, for as long as you hold the key. It takes a moment each way. Down there you can reload and nothing else; what comes at you keeps coming.
const HIDE := Vector3(Dockyard.SHELTER.x, 0.83, Dockyard.SHELTER.z + 0.72); const DOWN := 0.32; const UP := 0.42
var up := STAND; var tuck := 0.0; var ducking := false
func _duck(dt: float) -> void:
	var can_ := moving.is_empty() and trip == "" and not over; ducking = can_ and (Input.is_action_pressed("cover") if not watching else OS.has_environment("DUCK") and fmod(clock, 6.0) > 3.0)
	if watching and OS.has_environment("STILL"): ducking = tuck > 0.5
	var was := tuck; tuck = move_toward(tuck, 1.0 if ducking else 0.0, dt / (DOWN if ducking else UP) * (0.4 if held_by else 1.0))
	if was < 1.0 and tuck >= 1.0: _reload()
	if was == 0.0 and tuck > 0.0: trigger = false; fx.sound("step%d" % (randi() % 4), Vector3(eye.x, 0.1, eye.z), -6.0)
	var k := smoothstep(0.0, 1.0, tuck); eye = up.lerp(hide_at, k); gun.position = Vector3(0, -0.16, 0.04) * k; gun.rotation.x = 0.35 * k; cross.visible = tuck < 0.35
func _hidden() -> bool: return tuck > 0.55

func _walk_on(dt: float) -> void:
	var st := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)) if not watching else Vector2.ZERO
	if st.length() > 0.15: st *= (st.length() - 0.15) / 0.85 * 2.6 * quick * dt; face_yaw = wrapf(face_yaw - st.x, -PI, PI); face_pitch = clampf(face_pitch - st.y * 0.7, -1.45, 1.45); since_mouse = 0.0
	eye = up; _step(dt); up = eye; _duck(dt)
func _step(dt: float) -> void:
	if moving.is_empty() and not over and not watching:
		var go_ := signf(Input.get_axis("move_left", "move_right")); if held_by: go_ *= 0.24
		slide = move_toward(slide, go_ * 2.4, dt * 14.0); var x := clampf(eye.x + slide * dt, stand.x - SIDE, stand.x + SIDE); bob += absf(x - eye.x) * 3.0; eye.x = x
	_on_the_way(dt); fade = maxf(0.0, fade - dt * 1.5)
	if moving.is_empty(): pace = pace.move_toward(Vector3.ZERO, dt * 9.0); return
	var to: Vector3 = moving[0]; var gap := Vector3(to.x - eye.x, 0, to.z - eye.z); var l := gap.length(); var want := gap / maxf(l, 0.001) * (stroll if moving.size() > 1 else clampf(l * 2.6, 0.35, stroll)) * (0.32 if held_by else 1.0); pace = pace.lerp(want, 1.0 - exp(-dt * 7.0))      # leans into the corners and slows down to stop
	if since_mouse > 0.35 and l > 0.1 and pace.length() > 0.3: var on := gap if moving.size() < 2 else gap.lerp(Vector3(moving[1].x - eye.x, 0, moving[1].z - eye.z), clampf(1.0 - l / 3.2, 0.0, 1.0)); var turn := atan2(-on.x, -on.z); face_yaw = wrapf(face_yaw + angle_difference(face_yaw, turn) * (1.0 - exp(-dt * 3.2)), -PI, PI); face_pitch = move_toward(face_pitch, -0.03, dt * 0.5)     # it looks where it is going unless you do
	eye += pace * dt; bob += pace.length() * dt * 2.35; if l < (0.35 if moving.size() > 1 else 0.05): moving.pop_front()
	var f := floori(bob / PI); if f != _foot: _foot = f; fx.sound("step%d" % (randi() % 4), Vector3(eye.x, 0.1, eye.z), -9.0)

# ---- shooting

func _take(kind: int) -> void:
	if kind == tool: return
	tool = kind; trigger = false; reloading = 0.0; gun.hold(kind); _count_rounds()

func _reload() -> void:
	if reloading > 0.0 or left[tool] >= Guns.ALL[tool].rounds or over or spare[tool] == 0: return
	loading = Guns.ALL[tool].rounds - left[tool]; if spare[tool] >= 0: loading = mini(loading, spare[tool])
	reloading = Guns.reload_time(tool, loading); gun.reload(reloading, loading); hud.reload(false); _play("clack")

func _loaded() -> void:
	var n := mini(loading, Guns.ALL[tool].rounds - left[tool]); if spare[tool] >= 0: spare[tool] -= n      # finding the same gun on the way fills it
	left[tool] += n; _count_rounds()
	if spare[tool] == 0 and n > 0: _say("Last of the %s" % Guns.ALL[tool].ammo)

var _counted := false      # this shot has already hit somebody (nine pellets are one shot)
func _pull(at = null) -> void:
	if reloading > 0.0 or tuck > 0.35: return
	if left[tool] <= 0:
		_play(EMPTY_SOUND); trigger = false; hud.reload(true)
		if spare[tool] == 0: _say("Out of %s" % Guns.ALL[tool].ammo); _take(0)
		return
	if aims: aims.fired()
	tally.shots += 1; _counted = false; left[tool] -= 1; gun.fire(left[tool] == 0); _count_rounds(); cross.spread = minf(cross.spread + Guns.ALL[tool].wide, 22); aim(get_viewport().get_visible_rect().size * 0.5 if at == null else at)

func aim(at: Vector2) -> void: var was := climb; climb = 0.0; super(at); climb = minf(was + Guns.ALL[tool].climb, 4.0)

## The first thing on this line that stops a bullet: wall, crate or something loose.
## The lamp under the barrel: it shows you what you point at, and swings away when you reload.
func _shine(t: float) -> void:
	if torch == null:
		torch = SpotLight3D.new(); add_child(torch); torch.light_color = Color(1.0, 0.95, 0.87); torch.spot_range = 20.0; torch.spot_angle = 24.0; torch.spot_attenuation = 0.9; torch.spot_angle_attenuation = 1.3; torch.light_size = 0.015; torch.shadow_bias = 0.03; torch.light_volumetric_fog_energy = 0.5; torch.light_specular = 0.8
	torch.visible = not staged; torch.shadow_enabled = dock.quality == "high"; torch.light_energy = 6.5
	var to := (-gun._rig.global_basis.z).normalized(); var was := -torch.global_basis.z; torch.global_position = gun.muzzle() + cam.global_basis * Vector3(0, -0.03, 0.0); torch.global_basis = Basis.looking_at(was.slerp(to, 1.0 - exp(-t * 30.0)) if was.dot(to) > -0.9 else to)

func _wall(o: Vector3, d: Vector3, far: float) -> Dictionary: return dock.ray(o, d, far)

func _aimed(o: Vector3, d: Vector3, kind: int, hard: bool) -> void:
	var from := o; var far := 40.0; var tries := 0; _deep = -1.0; var w: Dictionary = TOOLS[kind]; var start := gun.muzzle()
	while tries < 4:
		tries += 1; var best := {}; var who: DemonView = null
		for v in demons:
			if not v.visible: continue
			var h := v.shoot(from, d); if not h.is_empty() and (best.is_empty() or h.distance < best.distance): best = h; who = v
		if _off_hand(from, d, best.distance if who else far, kind): hud.score += 300; return
		var wall := _wall(from, d, best.distance if who else far); var limb := _limb(from, d, minf(wall.distance if not wall.is_empty() else far, best.distance + 0.12 if who else far), kind) if tries == 1 or w.pellets == 1 else null
		if who == null and limb: fx.tracer(start, limb.to_global(limb.body.position())); hud.score += 50; return      # through a hole it has already
		var reach: float = wall.distance if not wall.is_empty() else (best.distance if who else far); var thing := loose.hit(from, d, reach)
		if not thing.is_empty():
			if tries == 1: fx.tracer(start, thing.position)
			if w.blast > 0.0 and not thing.has("find"): _boom(thing.position, 0.34)
			if loose.shoot(thing, d, w): from = thing.position + d * 0.12; continue      # glass and card don't stop it
			return
		if not wall.is_empty():
			if tries == 1: fx.tracer(start, wall.position)
			fx.hit(wall.material, wall.position, wall.normal, d, 1.0 if w.pellets == 1 else 0.45); if w.blast > 0.0: _boom(wall.position + wall.normal * 0.05, 0.34)
			if w.pellets == 1: hud.combo = 0
			return
		if who == null: return
		if tries == 1: fx.tracer(start, from + d * best.distance)
		if aims: aims.landed(who, best)
		hit_at[who] = clock; demon = who; combo_until = clock + 2.4; hud.combo += 1 if w.pellets == 1 else 0; hud.score += 100 * maxi(1, hud.combo); tally.score = hud.score; tally.hits += 0 if _counted else 1; _counted = true; _apply(best, d, kind, hard); if not who.dead and randf() < 0.5: who.say("pain")
		if w.pellets > 1 or _left_over <= SPENT: _deep = -1.0; return
		_deep = _left_over; from = _out_at + d * 0.03; continue      # right through, and on to whoever stands behind

var _blood := 0
func _burst(h: Dictionary, d: Vector3, chips: bool, size := 1.0) -> void:
	var at := demon.to_global(h.point); var out: Vector3 = (demon.global_basis * (h.normal as Vector3)).normalized()
	if chips: fx.throw("chips", at, (out * 0.8 - d * 0.5).normalized(), Color(0.75, 0.66, 0.55), size)
	elif _blood < 3: _blood += 1; fx.blood(at, out, d, clampf(size, 0.4, 2.0), _wall)      # nine pellets don't each need their own cloud
func _spray(at: Vector3, normal: Vector3, d: Vector3, col: Color, size: float, many: int, glow := 0.0) -> void:
	if glow > 0.0: fx.throw("sparks", at, normal, null, size); fx.sound("metal%d" % (randi() % 3), at)
	else: fx.blood(at, normal, d, 2.0, _wall); fx.mark("pool", Vector3(at.x, 0, at.z), Vector3.UP, 0.9)

## Something went off here. Bodies close by are torn and thrown, loose things fly, and you feel it too.
func _boom(at: Vector3, size: float) -> void:
	if size < 0.5: fx.light(at, Color(1, 0.65, 0.3), 9.0, 0.2, 4.0); fx.throw("fire", at, Vector3.UP, null, 0.4); fx.throw("dust", at, Vector3.UP, Color(0.3, 0.29, 0.28, 0.5))
	var reach := 3.0 * size; loose.blast(at, reach * 1.3, 95.0 * size)
	for d in demons:
		if d.to_global(d.body.position()).distance_to(at) > reach + 1.0: continue
		demon = d; var hits := []
		for n in ["torso", "pelvis", "head", "humerus_r", "humerus_l", "ulna_r", "ulna_l", "femur_r", "femur_l", "tibia_r", "tibia_l"]:
			var p: Vector3 = d.to_global(d.body.bone_middle(d._bone(n))); var l := p.distance_to(at); if l < reach and _wall(at + (p - at).normalized() * 0.1, (p - at).normalized(), maxf(0.0, l - 0.2)).is_empty(): hits.append([l, (p - at).normalized()])
		if hits.is_empty(): continue
		hits.sort_custom(func(a, b): return a[0] < b[0]); var share: float = 1.0 - hits[0][0] / reach
		for i in mini(4 if size > 0.5 else 1, hits.size()):
			if hits[i][0] > reach * 0.62: break
			var h := d.shoot(at - hits[i][1] * 0.05, hits[i][1]); if not h.is_empty(): _apply(h, hits[i][1], 1, false)
		var push: Vector3 = (hits[0][1] + Vector3.UP * 0.35).normalized(); var c := d.to_global(d.body.bone_middle(d._bone("torso"))); var here := (d.global_basis.inverse() * push).normalized(); d.body.shove(d._bone("torso"), d.to_local(c), here * (150.0 * share * size / 0.06), 0.06); d.body.reel(d.to_local(c), here, 34.0 * share * size); d.body.stun(d._bone("torso"), 0.95 * share, 0.7 * share); if not d.dead and share > 0.15: d.eyes.stun(3.0 * share)
		if not d.dead and share > 0.3: d.say("scream")
	var near := eye.distance_to(at); shake = maxf(shake, 5.0 * size * clampf(1.3 - near / 9.0, 0.0, 1.0)); if near < reach * 0.9 and _wall(at, (eye - at).normalized(), near - 0.2).is_empty(): _hurt(0.3 * (1.0 - near / reach), at)

# ---- being hurt

func _hooks(d: DemonView) -> void:
	d.face.brain_gone.connect(_brained.bind(d))
	d.fighter.held.connect(func(_z: int): held_by = d; tug = 1.0; shake = 1.2)
	d.fighter.struck.connect(func(a: String, v: float, _at: Vector3): if not d.dead: _hurt(0.07 if a == "grab" else 0.16 if a == "bite" else clampf(0.05 + 0.025 * v, 0.07, 0.22), d.to_global(d.body.position())); _play("thump"))
	d.fighter.fired.connect(_shot_at.bind(d))
	d.mind.rammed.connect(func(v: float): if not d.dead: _hurt(clampf(0.08 + 0.06 * v, 0.1, 0.22), d.to_global(d.body.position())); shake = maxf(shake, 4.0); _play("thump"))

## Can this one see you, from its head or from over its gun? And you it.
var saw := {}
func _sees(d: DemonView) -> bool:
	if _look_for(d): saw[d] = clock; return true
	return _hidden() and clock - saw.get(d, -9.0) < 2.6      # it saw you go down, and keeps shooting at the place
func _look_for(d: DemonView) -> bool:
	for p in [d.to_global(d.body.bone_middle(d.head_bone)), d.to_global(d.body.bone_middle(d._bone("torso"))) + Vector3.UP * 0.12]:
		var to: Vector3 = eye - p; if not _wall(p, to.normalized(), to.length() - 0.15).is_empty() or not _wall(eye, -to.normalized(), to.length() - 0.05).is_empty(): return false      # both ways: with its head against a crate it would look out from inside it
	return true

## Where one with a gun aims: the middle of your body, or the middle of what it can see of you when something covers the rest. Its aim wobbles, so a point
## just over the edge of your cover will not do: most of the low ones would hit the cover. Where nothing shows it keeps to `usual`.
const SHOWS := ["belt", "chest_r", "chest_l", "shoulder_r", "shoulder_l", "collar"]; var shows := {}
func _what_shows(d: DemonView, usual: Vector3) -> Vector3:
	var from := d.to_global(d.body.bone_middle(d._bone("torso"))) + Vector3.UP * 0.2; var spots := SHOWS.map(func(n: String) -> Vector3: return you.spot(n)); spots.append(eye - Vector3(0, 0.05, 0))
	return middle_of(spots, usual, func(p: Vector3) -> bool: return _wall(from, (p - from).normalized(), from.distance_to(p) - 0.05).is_empty())
static func middle_of(spots: Array, usual: Vector3, clear: Callable) -> Vector3:
	var open := spots.filter(clear); if open.is_empty() or open.size() == spots.size(): return usual
	var mid: Vector3 = open.reduce(func(a: Vector3, b: Vector3) -> Vector3: return a + b) / open.size(); if clear.call(mid): return mid
	open.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(mid) < b.distance_squared_to(mid)); return open[0]      # something stands between them: the one nearest the middle

func _shot_at(from: Vector3, dir: Vector3, _e: float, _d: DemonView) -> void:
	var chest := _d.to_global(_d.body.bone_middle(_d._bone("torso"))) + Vector3.UP * 0.2; var out := from - chest; var w := _wall(chest, out.normalized(), out.length())      # a gun poked into a pillar shoots the pillar
	if w.is_empty(): w = _wall(from, dir, 30.0)
	else: w.distance = 0.0
	var g: Dictionary = Fighter.GUNS[_d.fighter.kind]; fx.sound(g.sound, from, 2.0 if g.pellets > 1 else 0.0, 0.92); fx.light(from + dir * 0.1, Color(1, 0.75, 0.4), 4.0 if g.pellets < 2 else 8.0, 0.07, 3.5); fx.throw("sparks", from + dir * 0.05, dir, null, 0.25)
	var side := dir.cross(Vector3.UP).normalized(); var up_ := side.cross(dir); var hurt := 0.0
	for k in g.pellets:
		var a := randf() * TAU; var o := tan(deg_to_rad(g.spread)) * sqrt(randf()); var to := (dir + side * cos(a) * o + up_ * sin(a) * o).normalized(); var h := w if g.pellets == 1 and g.spread == 0.0 or w.get("distance", 1.0) == 0.0 else _wall(from, to, 30.0); var at := you.hit(from, to)
		if k < 3: fx.tracer(from, h.position if not h.is_empty() else from + to * 20.0)
		if at >= 0.0 and (h.is_empty() or h.distance > at - 0.05): hurt += g.hurt
		elif not h.is_empty(): fx.hit(h.material, h.position, h.normal, to, 0.8 if g.pellets == 1 else 0.4)
	_hurt(hurt, from)

func _tell(d: DemonView) -> void:   # tests: what went wrong, as it happens
	d.fighter.struck.connect(func(a, v, _x): print("   %.1f hit %s %.1f m/s%s" % [clock, a, v, " while holding" if d.fighter.holding else ""])); d.fighter.missed.connect(func(a, by): print("   %.1f missed %s by %.2f, far %.2f" % [clock, a, by, d.fighter.distance(d.mind.target)])); d.fighter.held.connect(func(z): print("   %.1f took hold with %s" % [clock, ["right", "left"][z]]))

func _hurt(much: float, from: Vector3) -> void:
	if over or much <= 0.0 or moving.size(): return
	life = maxf(0.0, life - much); hud.health = life; hud.combo = 0; shake = maxf(shake, 2.0); calm_until = clock + 2.5; var to := from - eye; hud.hurt(clampf(cam.global_basis.x.dot(to.normalized()) * 1.6, -1.0, 1.0))
	if life <= 0.0: over = true; hud.stage = "You are dead." + ("" if hosted else "   Click to try again")

func _again() -> void:
	queue.append(func():
		for d in demons.duplicate(): _leave(d)
		over = false; life = 1.0; hud.health = 1.0; hud.score = 0; hud.combo = 0; lap = 0; left = Guns.each("rounds"); spare = _spare(0); owned = Guns.each("take").map(func(t): return t == ""); tool = 0; gun.hold(0); eye = STAND; face_yaw = 0.0; face_pitch = -0.04; moving = []; trip = ""; pace = Vector3.ZERO; fade = 0.0; _go_to(0); _count_rounds())

# ---- each frame

func _process(dt: float) -> void:
	_frame(); var s := 0.0 if frozen else 1.0; Engine.time_scale = scale_t; var t := dt * s; clock += t; shake = maxf(0.0, shake - dt * 7.0); climb = maxf(0.0, climb - dt * (2.0 if trigger and TOOLS[tool].rate > 0.0 else 9.0)); cool -= t; since_mouse += dt; tug = maxf(0.0, tug - t * 0.4)
	if held_by and (not held_by.fighter.holding or held_by.dead): held_by = null
	if trigger and TOOLS[tool].rate > 0.0 and cool <= 0.0 and not over: cool = 1.0 / TOOLS[tool].rate; _pull()
	if reloading > 0.0:
		reloading -= t
		if reloading <= 0.0: _loaded(); _play("clack")
	if clock > combo_until and hud.combo > 0: hud.combo = 0
	if _note_until > 0.0 and clock > _note_until and not over: _note_until = 0.0; hud_name()
	var a0 := Time.get_ticks_usec(); _walk_on(t); dark.color.a = fade; _aim_cam(); gun.aim(cam.global_position + cam.global_basis * Vector3(0, 0, -12.0)); _shine(t); _my_body(t); fx.step(t, s); loose.step(t); PhysicsServer3D.set_active(s > 0.0); _part("you", a0)
	_crowd(t); a0 = Time.get_ticks_usec(); _warnings(); if aims: aims.step(t)
	_part("signs", a0)

func _crowd(dt: float) -> void:
	_tell_minds()
	var lumps := []
	for d in demons:
		var a0 := Time.get_ticks_usec(); d.gather(dt); _part("waiting", a0); a0 = Time.get_ticks_usec(); d.eyes.look = cam.global_position; d.eyes.alive = not d.dead; d.eyes.step(dt); d.fighter.watch(); _drive(d, dt); var l := d.body.lumps(); for i in l.size(): if i != 2: lumps.append([d.to_global(l[i]), Crowd.SIZE[i]])
		_part("minds", a0)
	var a1 := Time.get_ticks_usec(); loose.wade(lumps); _part("wade", a1); a1 = Time.get_ticks_usec(); if not _landing: _blood = 0
	_land(); _part("shots", a1); a1 = Time.get_ticks_usec(); _direct(); _part("director", a1)
	a1 = Time.get_ticks_usec(); if demons.size() > 1 and dt > 0.0: Crowd.part(demons, maxf(0.01, dt))
	for d in demons: d.launch(_pose)
	_part("poses", a1)

## A load of shot lands over three frames, not all in one: a pellet through a skull takes up to 8 ms. What comes off comes off when the last one is in.
var at_once := 3; var _landing := false      # pellets a frame; more of them to come
func _land() -> void:
	var now := queue.slice(0, at_once); queue = queue.slice(at_once); for c in now: c.call()
	_landing = queue.size() > 0; if not _landing: _fall_off()

## Your body goes where your eyes go; whoever has hold of you pulls it their way, and slows you down.
func _my_body(t: float) -> void:
	var at := Vector3.INF
	if held_by and held_by.fighter.grip_side >= 0: at = held_by.to_global(held_by.body.hand_pose(held_by.fighter.grip_side).origin) if not held_by.fighter.low else Vector3.INF
	you.pull(at); you.elbows(gun.elbows()); you.stand(eye, face_yaw, t, tuck)

func _tell_minds() -> void: Mind.you = {body = you, eye = eye, look = -cam.global_basis.z, busy = reloading > 0.0 or left[tool] == 0, held = held_by, moving = moving.size() > 0, clock = clock}

func _drive(d: DemonView, dt: float) -> void:
	if d.dead:
		d.body.look_at_point(Vector3.ZERO, 0.0); return
	if dt <= 0.0 or d.body.status().time < 0.35 or over and d.fighter.doing == "": return
	d.mind.others = demons; d.mind.covers = _covers(); d.mind.target = eye + Vector3(0, 0.2 * tuck - 0.16 * (1.0 - tuck), 0) if d.fighter.weapon != "gun" else up - Vector3(0, 0.38, 0) if tuck < 0.02 or _hidden() else eye - Vector3(0, 0.2, 0); d.mind.feet = _heads_for(d)
	if d.fighter.weapon == "gun" and not _hidden():
		if clock > look_at.get(d, 0.0) or not shows.has(d): shows[d] = _what_shows(d, d.mind.target) - eye
		d.mind.target = eye + shows[d]
	d.mind.target = _after(d, d.mind.target)
	if clock > look_at.get(d, 0.0): look_at[d] = clock + 0.15; d.mind.sees = _sees(d); if d.mind.sees: seen[d] = clock
	d.mind.flushed = clock - seen.get(d, clock) > 9.0; d.mind.think()

func _heads_for(_d: DemonView) -> Vector3: return Vector3(eye.x, 0, eye.z)      # where one on the floor crawls to
func _after(_d: DemonView, you_: Vector3) -> Vector3: return you_      # what it goes for

func _warnings() -> void:
	var on := false; var f := -cam.global_basis.z
	for d in demons:
		var u: float = d.mind.threat if not d.dead and not over else 0.0; var at := d.to_global(d.body.bone_middle(d.head_bone)) - Vector3(0, 0.12, 0); if not d.dead and f.angle_to(at - cam.global_position) < 0.06: on = true
		if u <= 0.0: warn.drop(d.get_instance_id()); continue
		var size := get_viewport().get_visible_rect().size; var p := cam.unproject_position(at); var r := clampf(absf(cam.unproject_position(at + Vector3(0, 0.3, 0)).y - p.y), 34.0, 170.0)
		if cam.is_position_behind(at) or not Rect2(Vector2.ZERO, size).grow(-20).has_point(p):   # out of view: at the edge of the screen on that side
			var l := cam.global_basis.inverse() * (at - cam.global_position); var q := Vector2(l.x, -l.y * 0.4).normalized(); p = size * 0.5 + q * (size.x * 0.44 / maxf(0.001, maxf(absf(q.x), absf(q.y) * size.x / size.y))); r = 44.0
		warn.track(d.get_instance_id(), p, r, u)
	cross.on_target = on

# ---- tests: -- stage <out folder or -> <seconds> [shoot]

func _watch(a: PackedStringArray) -> void:
	var out: String = a[1]; var secs := float(a[2]) if a.size() > 2 else 20.0; var shoot := a.size() > 3; var pics := [3.0, 7.0, 10.0, 14.0, 20.0, 28.0, 36.0]; var n := 0; var next := 1.0; var seen := 0
	while clock < secs:
		_tell_minds(); clock += 0.02; for d in demons: d.body.sync(); d.due = 0
		for d in demons:
			if d.twin: d.twin.show_now(0.02)
			d.refresh(1.0); d.eyes.step(0.02); d.face.step(0.02); d.fighter.watch(); _drive(d, 0.02)
		_between(); _direct(); if demons.size() > 1: Crowd.part(demons, 0.02)
		for d in demons:
			var low: bool = d.body.is_limp(); if low and not was_down.get(d, false): var p: Vector3 = d.to_global(d.body.position()); print("   %.1f DOWN at %.1f,%.1f doing %s, style %s for %.1f s, phase %s" % [clock, p.x, p.z, d.mind.now, d.manner.now, d.body.status().time - d.manner.since, d.body.walking().phase])
			elif not low and was_down.get(d, false): print("   %.1f UP" % clock)
			was_down[d] = low
		for d in demons: _pose(d, d.body.status().time); d.body.advance(2)
		if clock > next:
			next += 1.0; seen += 1
			if shoot and demons.size():
				var d: DemonView = demons.pick_random(); d.body.sync(); if left[tool] <= 0: left[tool] = Guns.ALL[tool].rounds; tool = (tool + 1) % owned.size(); gun.hold(tool, true)
				_pull(cam.unproject_position(d.to_global(d.body.bone_middle(randi() % d.body.bones().size()))))
			if seen % 4 == 0: print("%.0f s danger %.1f left %d life %.2f score %d  " % [clock, danger, left_here, life, hud.score], demons.map(func(d): d.body.sync(); var p: Vector3 = d.to_global(d.body.position()); return "%s %s%s %.1f,%.1f %s%s" % [d.fighter.weapon, d.mind.nature_name.left(1), "!" if d.manner.hurry else "?" if d.manner.fast else "", p.x, p.z, d.mind.now, " DEAD" if d.dead else ""]))
		if out != "-" and n < pics.size() and clock > pics[n]:
			for d in demons: d.body.sync(); d.refresh(1.0)
			_warnings(); await _snap(out + "/stage%d.png" % n); n += 1
	for d in demons: d.body.sync()
	get_tree().quit()

## -- routes <seconds>: how many reach you on their feet, and where and how the others go down
func _routes(secs: float) -> void:
	var said := {}; var from := {}; next_at = 1e9; left_here = 99
	while clock < secs:
		_tell_minds(); clock += 0.02; for d in demons: d.body.sync(); d.due = 0
		while demons.size() < 4: var had := demons.duplicate(); _enter(["bare", "bare", "club", "gun"].pick_random()); for d in demons: if not had.has(d): from[d] = [clock, d.position, d.fighter.weapon]
		for d in demons.duplicate():
			d.refresh(1.0); d.face.step(0.02); d.fighter.watch(); _drive(d, 0.02); var p: Vector3 = d.to_global(d.body.position()); var far: float = d.fighter.distance(d.mind.target); var end := ""
			if d.body.is_limp(): end = "FELL %s" % ("early" if clock - from[d][0] < 2.0 else "")
			elif d.fighter.doing != "" or d.body.arm_state().aiming: end = "arrived"
			elif clock - from[d][0] > 45.0: end = "STUCK"
			if end != "": print("%s  %s from %.1f,%.1f at %.1f,%.1f after %.0f s, style %s %.1f s, far %.1f, wall %.0f self %.0f, doing %s" % [end, from[d][2], from[d][1].x, from[d][1].z, p.x, p.z, clock - from[d][0], d.manner.now, d.body.status().time - d.manner.since, far, d.body.touching().wall, d.body.touching().itself, d.mind.trail.slice(0, 3)]); said[end.strip_edges()] = said.get(end.strip_edges(), 0) + 1; _leave(d)
		_between(); if demons.size() > 1: Crowd.part(demons, 0.02)
		for d in demons: _pose(d, d.body.status().time); d.body.advance(2)
	print(said); for d in demons: d.body.sync()
	get_tree().quit()

## -- shots : each kind of shot at a chosen bone, and what came of it
func _shots() -> void:
	next_at = 1e9; left_here = 99; owned.fill(true)
	for c in [["bare", "head", 0], ["bare", "head", 1], ["bare", "head", 2], ["bare", "head", 3], ["bare", "tibia_r", 0], ["bare", "femur_l", 1], ["bare", "humerus_r", 3], ["club", "hand", 0], ["gun", "hand", 2], ["gun", "weapon", 0]]:
		_enter(c[0], Vector3(0, 0, 0)); var d := demons[0]; tool = c[2]; for i in 60: d.body.sync(); d.fighter.watch(); d.refresh(1.0); _pose(d, d.body.status().time); d.body.advance(2)
		var n := 0; var end := ""
		while n < 12 and end == "":
			n += 1; for i in 15: d.body.sync(); d.fighter.watch(); d.refresh(1.0); d.face.step(0.02); _between(); _pose(d, d.body.status().time); d.body.advance(2)
			d.body.sync(); var at: Vector3
			if c[1] == "hand": at = d.to_global(d.body.hand_pose(0).origin)
			elif c[1] == "weapon": at = d.fighter._prop.global_transform * Vector3(0.05, 0, 0.12) if d.fighter._prop else Vector3.ZERO
			else: for b in d.body.bones().size(): if d.body.bones()[b].n == c[1]: at = d.to_global(d.body.bone_middle(b)) + (Vector3(0, 0.05, 0) if c[1] == "head" else Vector3.ZERO)
			left[tool] = 9; reloading = 0.0; _pull(cam.unproject_position(at)); _between()
			if d.dead: end = "dead, brain %.2f gone" % d.face.gone_share
			elif d.broken.size(): end = "broke %s" % [d.broken.keys()]
			elif c[0] != "bare" and d.fighter.weapon == "bare": end = "disarmed, dropped %s" % d.fighter.lost_kind
		print("%s at %s: %s after %d   legs %.2f %.2f arms %.2f %.2f brain %.2f" % [TOOLS[c[2]].n, c[1], end if end != "" else "nothing", n, d.fighter.can_do().leg_r, d.fighter.can_do().leg_l, d.body.abilities().reach_r, d.body.abilities().reach_l, d.face.gone_share]); d.body.sync(); _leave(d)
	get_tree().quit()

## -- off [picture folder] : shoot at limbs until they come off
func _offs(out: String) -> void:
	dock.quality = "low"; if out != "-": RenderingServer.render_loop_enabled = false
	next_at = 1e9; left_here = 99; owned.fill(true); var pic := 0
	for c in [["club", "humerus_r", 1], ["bare", "ulna_l", 3], ["bare", "tibia_r", 0], ["gun", "femur_l", 1], ["bare", "humerus_l", 2], ["bare", "neck", 3], ["bare", "lumbar2", 1], ["gun", "lumbar2", 3]]:
		_enter(c[0], Vector3(0, 0, 1.2)); var d := demons[0]; tool = c[2]; for i in 60: d.body.sync(); d.fighter.watch(); d.refresh(1.0); _pose(d, d.body.status().time); d.body.advance(2)
		var n := 0; var bone := d._bone(c[1]); var at_rest: Vector3 = d.body.bind(bone).affine_inverse() * (d.body.bone_pose(bone).affine_inverse() * d.body.bone_middle(bone))
		while n < 40 and d.cuts.is_empty() and not d.dead:
			n += 1; for i in 6: d.body.sync(); d.fighter.watch(); d.refresh(1.0); _between(); _pose(d, d.body.status().time); d.body.advance(2)
			d.body.sync(); climb = 0.0; left[tool] = 9; reloading = 0.0; _pull(cam.unproject_position(d.to_global(d.body.bone_pose(bone) * d.body.bind(bone) * at_rest))); _between()
		var l := d.body.level(bone, at_rest); print("%s at %s: %d shots, broken %s, torn there %.2f, off %d, dead %s, holding %s" % [TOOLS[c[2]].n, c[1], n, d.broken.keys(), l.get("torn", 0.0), d.cuts.size(), d.dead, d.fighter.weapon])
		if out != "-":
			RenderingServer.render_loop_enabled = false     # tests only: nothing to see until the picture
			for i in 12: d.body.sync(); d.fighter.watch(); d.refresh(1.0); d.face.step(0.02); _pose(d, d.body.status().time); d.body.advance(2); await get_tree().process_frame
			d.body.sync(); d.refresh(1.0); cam.look_at_from_position(d.to_global(d.body.position()) + Vector3(0.5, 0.35, 1.9), d.to_global(d.body.position()) + Vector3(0, 0.0, 0)); gun.visible = false; RenderingServer.render_loop_enabled = true; await _snap(out + "/off%d.png" % pic); pic += 1; _aim_cam()
		else: for i in 40: d.body.sync(); d.fighter.watch(); d.refresh(1.0); _pose(d, d.body.status().time); d.body.advance(2)
		d.body.sync(); _leave(d)
	get_tree().quit()

## -- ring <seconds> : clear hall after hall by magic, to test the way round
func _round(a: PackedStringArray) -> void:
	for h in [1, 2, 3, 0]: _hang(h); var u0 := Time.get_ticks_usec(); _find_ways(); print("ways %d: %.0f ms" % [h, (Time.get_ticks_usec() - u0) / 1000.0])
	if OS.has_environment("MAPS"):
		for z in range(-73, -30): print("%6.1f " % (z * 0.2), "".join(range(-10, 36).map(func(x): return "#" if _mine[0].is_in_bounds(x, z) and _mine[0].is_point_solid(Vector2i(x, z)) else "." if _mine[0].is_in_bounds(x, z) else "?")))
	var secs := float(a[1]); var was := -1; var t := 0.0; var near := 9.0; var state := ""; var slow := 0.0
	while t < secs:
		t += 0.02; clock += 0.02; since_mouse = 9.0; left_here = 0; next_at = 1e9; var p0 := eye; var us := Time.get_ticks_usec(); _direct(); _walk_on(0.02); var ms := (Time.get_ticks_usec() - us) / 1000.0; slow = maxf(slow, ms); way_in._process(0.02); way_out._process(0.02); _aim_cam(); fx.step(0.02); loose.step(0.02)
		for s in dock.solids:
			if trip != "leaving" or s.has("door") or s.x.origin.y - s.hs.y >= 1.7: continue
			var q: Vector3 = (s.inv * eye).abs() - s.hs; var far_ := Vector2(maxf(q.x, 0), maxf(q.z, 0)).length()
			if far_ < 0.02 and near > 0.02: print("      through %s size %s at eye %.2f,%.2f heading for %s" % [s.x.origin, s.hs * 2.0, eye.x, eye.z, moving])
			near = minf(near, far_)
		if trip != state: print("   %5.1f %-16s eye %.1f,%.1f yaw %.2f  last step %.2f m  slowest %.0f ms  nearest to a wall or pillar %.2f m" % [t, trip, eye.x, eye.z, face_yaw, p0.distance_to(eye), slow, near]); state = trip; slow = 0.0; near = 9.0
		if hall != was: was = hall; print("%.1f hall %d lap %d  loose %d finds %s" % [t, hall, lap, loose.things.size(), loose.finds.map(func(f): return f.what)])
	get_tree().quit()

## -- look <folder> : stills of the halls, each with a hole or two and something blowing up
func _looks(out: String) -> void:
	for h in 4:
		RenderingServer.render_loop_enabled = false; if h > 0: _go_to(h)
		next_at = 1e9; clock = 3.0; for i in 3: await get_tree().physics_frame
		for q in [Vector2(120, 200), Vector2(300, 260), Vector2(520, 210), Vector2(660, 150)]: left[0] = 6; _pull(q * get_viewport().get_visible_rect().size.x / 800.0); _between()
		_count_rounds(); hud_name(); hud.settle(); RenderingServer.render_loop_enabled = true; for i in 5: _aim_cam(); fx.step(0.05); await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/hall%d.png" % h); print("saved ", h)
	get_tree().quit()

## -- hitch : where the time goes when you shoot one (milliseconds, processor side)
func _hitch() -> void:
	next_at = 1e9; left_here = 99; owned.fill(true); var us := func() -> float: return Time.get_ticks_usec() / 1000.0
	for round_ in 2:
		_enter("bare", Vector3(0, 0, 0)); var d := demons[0]; d.body.sync()
		var tick := func(n: int) -> float: d.body.sync(); d.fighter.watch(); d.refresh(1.0); _pose(d, d.body.status().time); var t0: float = us.call(); d.body.advance(n); d.body.sync(); return us.call() - t0
		for i in 60: tick.call(2)
		var quiet := 0.0; for i in 20: quiet += tick.call(2) / 20.0
		print("two ticks of physics, standing: %.1f ms" % quiet)
		var h0 := {}; var o0 := cam.global_position; var to0: Vector3 = d.to_global(d.body.bone_middle(d._bone("femur_l"))); var dir0 := (to0 - o0).normalized()
		var time := func(n: String, f: Callable) -> void: 
			var t9: float = us.call()
			for i in 5: f.call()
			print("   %-14s %.2f ms" % [n, (us.call() - t9) / 5.0])
		h0 = d.shoot(o0, dir0); time.call("shoot", func(): d.shoot(o0, dir0)); time.call("limb_on", func(): d.limb_on(o0, dir0, 40.0)); time.call("dock ray", func(): dock.ray(o0, dir0, 40.0)); time.call("loose hit", func(): loose.hit(o0, dir0, 40.0)); time.call("sees", func(): _sees(d)); time.call("crowd map", func(): Crowd.path(d.position, eye))
		time.call("open part", func(): for i9 in range(100, 120): d._open(i9 + (7 * randi()) % 90))
		if not h0.is_empty(): time.call("tell", func(): d.tear(h0, 0.001)); time.call("say", func(): d.say("pain")); time.call("limb", func(): _limb(o0, dir0, 3.0, 3)); time.call("face hurt", func(): d.face.hurt(0.01)); time.call("wound", func(): d.body.wound(h0.part, h0.rest, h0.s, 0.001)); time.call("level", func(): d.body.level(d._bone("femur_l"), Vector3.ZERO)); time.call("raycast_bone", func(): d.body.raycast_bone(d.to_local(o0), dir0)); time.call("abilities", func(): d.can()); time.call("health", func(): d.lost_flesh()); time.call("blood", func(): fx.blood(to0, Vector3.UP, dir0, 1.0, _wall))
		for b in ["torso", "femur_r", "torso", "humerus_l", "tibia_l", "ulna_r", "ulna_r", "ulna_r", "tibia_l", "tibia_l", "femur_r", "femur_r", "femur_r", "head", "head"]:
			tool = [0, 3, 1][randi() % 3]; left[tool] = 9; reloading = 0.0; var at: Vector3 = d.to_global(d.body.bone_middle(d._bone(b))); var cuts_was := d.cuts.size(); var own_was := d.own.size()
			var t: float = us.call(); _pull(cam.unproject_position(at)); var shot: float = us.call() - t; t = us.call(); _between(); var between: float = us.call() - t; t = us.call(); d.body.sync(); d.refresh(1.0); var show_: float = us.call() - t; var after: float = tick.call(2); var next_: float = tick.call(2)
			print("%-10s %-9s shot %.1f  between %.1f  refresh %.1f  physics after %.1f then %.1f   new parts %d cuts %d%s%s" % [TOOLS[tool].n.left(10), b, shot, between, show_, after, next_, d.own.size() - own_was, d.cuts.size() - cuts_was, " LIMP" if d.body.is_limp() else "", " DEAD" if d.dead else ""])
			for i in 12: tick.call(2)
		var lying := 0.0; for i in 20: lying += tick.call(2) / 20.0
		print("two ticks of physics, on the floor: %.1f ms" % lying); var t2: float = us.call(); _leave(d); print("leave %.1f" % (us.call() - t2)); t2 = us.call(); _enter("bare", Vector3(0, 0, 0)); print("enter again %.1f" % (us.call() - t2)); _leave(demons[0])
	get_tree().quit()

## -- walk <folder> : pictures along the way from one hall to the next
func _hide_pics(out: String) -> void:   # what getting down looks like in each hall
	DirAccess.make_dir_recursive_absolute(out); left_here = 99; next_at = 1e9
	while warming: await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	for n in 4:
		if n > 0: _go_to(n)
		for i in 40: await get_tree().process_frame
		_enter("bare", Vector3(0.4, 0, 0.6)); _enter("gun", Vector3(-1.8, 0, -1.6))
		for i in 30: await get_tree().process_frame
		for t in [0.0, 1.0]:
			tuck = t; face_pitch = -0.12 + 0.12 * t; eye = up.lerp(HIDE, t); RenderingServer.render_loop_enabled = true
			for i in 4: tuck = t; ducking = t > 0.5; eye = up; _walk_on(0.0001); _aim_cam(); gun.aim(cam.global_position + cam.global_basis * Vector3(0, 0, -12.0)); dark.color.a = 0.0; for d in demons: d.refresh(1.0)
			await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/h%d_%d.png" % [out, n, int(t)]); RenderingServer.render_loop_enabled = false
		for d in demons.duplicate(): _leave(d)
		await get_tree().process_frame
	get_tree().quit()

func _walk_pics(out: String) -> void:
	RenderingServer.render_loop_enabled = false; var t := 0.0; var pics := [0.4, 8.6, 10.4, 11.6]; var n := 0; await get_tree().process_frame; hud.settle()
	while n < pics.size():
		t += 0.02; clock += 0.02; since_mouse = 9.0; left_here = 0; next_at = 1e9; _direct(); _walk_on(0.02); way_in._process(0.02); way_out._process(0.02); fx.step(0.02); loose.step(0.02)
		if t > pics[n]:
			RenderingServer.render_loop_enabled = true
			for i in 4: _aim_cam(); gun.aim(cam.global_position + cam.global_basis * Vector3(0, 0, -12.0)); dark.color.a = 0.0; await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/walk%d.png" % n); print("%s at %.1f: %s eye %s" % [n, t, trip, eye]); n += 1; RenderingServer.render_loop_enabled = false
	get_tree().quit()

## -- duel <dir|-> : the two-headed one comes at you; one head is shot out on the way, the other later. Through your eyes, 12.5 pictures a second
func _duel(out: String) -> void:
	if out != "-": DirAccess.make_dir_recursive_absolute(out)
	left_here = 99; next_at = 1e9; owned.fill(true)
	while warming: await get_tree().process_frame
	for i in 3: await get_tree().process_frame
	RenderingServer.render_loop_enabled = false; seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 3); clock = 1.0; eye = STAND + Vector3(0.3, 0, -0.2); up = eye; _enter_two("bare", Vector3(0.6, 0, -2.2)); var d: DemonView = demons[0]; d.mind.nature_name = "steady"; d.mind.nature = Mind.NATURES.steady
	var began := clock; var i := 0; var n := 0; var first := 2.6; var last := 0.0; var over_at := INF; var fired := 0.0
	while clock - began < (26.0 if not OS.has_environment("KEEP") else 15.0) and clock < over_at + 2.4:
		var t := clock - began; i += 1; _tell_minds(); clock += 0.02; d.body.sync(); d.refresh(1.0); d.twin.show_now(0.02); _between(); if held_by and (not d.fighter.holding or d.dead): held_by = null
		d.eyes.look = eye; d.eyes.step(0.02); d.face.step(0.02); d.fighter.watch(); _drive(d, 0.02); _pose(d, d.body.status().time)
		if i % 50 == 0: print("%.1f far %.2f %s %s fast %s limp %s heads %d hurry %s style %s corners %d off %.2f run %s walking %s life %.2f" % [t, d.fighter.distance(eye), d.mind.now, d.fighter.doing, d.manner.fast, d.body.is_limp(), d.heads_left(), d.manner.hurry, d.manner.now, d.mind._corners.size(), d.body.off_heading(d.to_local(d.mind.target)), d.body.knows("run"), d.body.walking().get("style", ""), life])
		var pick := 0 if d.twin.necks[0].alive else 1; var N = d.twin.necks[pick]; var spot: Vector3 = d.to_global(N.H * N.S * Vector3(0, 1.635, 0.02)); if not N.alive: spot = d.to_global(d.body.bone_middle(d._bone("torso")))
		if d.heads_left() == 1 and last == 0.0: last = t
		var to := spot.lerp(d.to_global(Vector3(0, 0, 0) + d.body.bone_middle(d._bone("torso"))), 0.25) - eye; face_yaw = lerp_angle(face_yaw, atan2(-to.x, -to.z), 0.10); face_pitch = lerpf(face_pitch, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.3, 0.4), 0.10); cam.make_current(); _aim_cam()
		if t > first and d.heads_left() == 2 and not OS.has_environment("SPARE") and t - fired > 0.45 or last > 0.0 and not OS.has_environment("KEEP") and d.heads_left() == 1 and t - fired > 0.5 and (d.body.status().time - d.mind._rammed < 9.0 and d.body.status().time - d.mind._rammed > 1.1 or t - last > 9.5): fired = t; tool = 0; left[0] = maxi(left[0], 3); reloading = 0.0; climb = 0.0; _pull(cam.unproject_position(spot)); _between(); print("%.1f shot at head %d: heads left %d" % [t, pick, d.heads_left()])
		if d.mind._rammed > d.body.status().time - 0.01: print("%.1f rammed at %.2f m/s, far %.2f" % [t, d.mind._pace, d.fighter.distance(eye)])
		if d.heads_left() == 0 and over_at == INF: over_at = clock
		gun.aim(cam.global_position + cam.global_basis * Vector3(0, 0, -12.0)); gun.sway(0.02); _my_body(0.02); if gun.has_method("step"): gun.step(0.02)
		shake = maxf(0.0, shake - 0.03); fx.step(0.02); loose.step(0.02); d.body.advance(2)
		if out == "-" or i % 4: continue
		RenderingServer.render_loop_enabled = true; dark.color.a = 0.0; hud.settle(); await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/d_%04d.jpg" % [out, n], 0.92); n += 1; RenderingServer.render_loop_enabled = false
	print("%d pictures" % n); d.body.sync(); get_tree().quit()

## -- two <dir> : the two-headed one in the hall, alive and with a head out
func _two(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out); left_here = 99; next_at = 1e9
	while warming: await get_tree().process_frame
	for i in 3: await get_tree().process_frame
	RenderingServer.render_loop_enabled = false; seed(3); clock = 1.0; eye = STAND + Vector3(0.3, 0, -0.2); up = eye; _enter("bare", Vector3(0.25, 0, 2.75)); var d: DemonView = demons[0]; d.visible = true; d.grow_head(); var th := d.twin
	d.eyes.look = eye; d.face.snarl(0.5)
	for i in 60: d.body.advance(2); d.body.sync(); d.refresh(1.0); fx.step(0.02); th.show_now(0.02)
	for shot in 4:
		if shot == 2:
			var N = th.necks[0]; N.face.crack(Vector3(-0.022, 1.652, 0.057), 0.016, Vector3(0, 0, -1)); N.face.brain_hit(Vector3(-0.022, 1.652, 0.03), 0.02); th.lose(0)
			for i in 90: d.body.advance(2); d.body.sync(); d.refresh(1.0); fx.step(0.02); th.necks[1].face.scream(3.0); th.show_now(0.02)
		print("shot ", shot)
		cam.make_current(); _aim_cam(); var at := d.to_global(Vector3(0, 1.42 if shot % 2 == 0 else 1.2, 0)); var from := eye if shot % 2 == 0 else d.to_global(Vector3(1.6, 1.7, -1.5) if shot == 1 else Vector3(-1.0, 1.55, 1.5)); cam.look_at_from_position(from, at); gun.visible = shot % 2 == 0; if gun.visible: gun.aim(cam.global_position + cam.global_basis * Vector3(0, 0, -12.0))
		hud.visible = gun.visible; cross.visible = gun.visible; dark.color.a = 0.0; RenderingServer.render_loop_enabled = true
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/two%d.png" % shot); RenderingServer.render_loop_enabled = false
	d.body.sync(); get_tree().quit()

## -- film <dir> <stand|low> : one gets hold of you, seen through your eyes (1_*) and from beside you (3_*), 15 pictures a second
func _film(out: String, kind: String) -> void:
	DirAccess.make_dir_recursive_absolute(out); left_here = 99; next_at = 1e9
	while warming: await get_tree().process_frame
	for i in 3: await get_tree().process_frame
	RenderingServer.render_loop_enabled = false; seed(3); clock = 1.0; eye = STAND + Vector3(0.3, 0, -0.2); up = eye
	if kind == "low": _enter_torn("bare", Vector3(0.15, 0, 1.9 if not OS.has_environment("FAR") else -1.0))
	if kind != "low": _enter("bare", Vector3(0.5, 0, 1.6))
	var beside := Camera3D.new(); add_child(beside); beside.fov = 42; var lamp := OmniLight3D.new(); beside.add_child(lamp); lamp.omni_range = 5.0; lamp.light_energy = 7.0; lamp.light_color = Color(0.8, 0.88, 1.0); lamp.position = Vector3(-0.8, 0.8, 0); lamp.visible = false; var d: DemonView = demons[0]; var since := -1.0; var n := 0; var i := 0; var began := clock; var g0 := gun.transform; d.visible = true
	while clock - began < 40.0 and since < 5.6:
		if i % 100 == 0: print("%.1f far %.2f doing %s %s limp %s" % [clock - began, d.fighter.distance(eye), d.mind.now, d.fighter.doing, d.body.is_limp()])
		i += 1; _tell_minds(); clock += 0.02; d.body.sync(); d.refresh(1.0); d.eyes.look = eye; d.eyes.step(0.02); d.face.step(0.02); d.fighter.watch(); _drive(d, 0.02); _pose(d, d.body.status().time)
		if held_by and since < 0.0: since = 0.0; print("held at %.1f by %s" % [clock - began, d.fighter.grip_on])
		if since >= 0.0: since += 0.02
		if since > 1.8 and since < 4.6: up.x -= 0.02 * (0.55 if held_by else 1.2); bob += 0.03
		eye = up; if d.guts: d.guts.step(0.02)
		tug = maxf(0.0, tug - 0.008); if held_by and (not d.fighter.holding or d.dead): held_by = null; print("let go at %.1f, %.1f after" % [clock - began, since])
		var look := (d.to_global(d.body.bone_middle(d.head_bone)) if since < 0.0 or since > 3.4 else you.spot(d.fighter.grip_on) if d.fighter.grip_on != "" else d.to_global(d.body.bone_middle(d.head_bone))) - eye; var to_yaw := atan2(-look.x, -look.z); var to_pitch := atan2(look.y, Vector2(look.x, look.z).length())
		if kind == "stand" and since >= 0.0 and since < 3.4: to_pitch = maxf(to_pitch, -0.95); var hd := d.to_global(d.body.bone_middle(d.head_bone)) - eye; var hy := atan2(-hd.x, -hd.z); to_yaw = hy + clampf(wrapf(to_yaw - hy, -PI, PI), -0.75, 0.75)
		face_yaw = lerp_angle(face_yaw, to_yaw, 0.06); face_pitch = lerpf(face_pitch, clampf(to_pitch, -1.3, 0.4), 0.06)
		cam.make_current(); _aim_cam(); gun.aim(cam.global_position + cam.global_basis * Vector3(0, 0, -12.0)); gun.sway(0.02); _my_body(0.02)
		d.body.advance(2); 
		if (since < 0.0 and d.fighter.distance(eye) > (0.8 if kind != "low" else 1.11 if not OS.has_environment("FAR") else 4.6)) or i % 4 or OS.has_environment("FAST"): continue
		if OS.has_environment("FROM") and n < int(OS.get_environment("FROM")): n += 1; continue
		fx.step(0.08); RenderingServer.render_loop_enabled = true; dark.color.a = 0.0; hud.settle(); await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/1_%03d.jpg" % [out, n], 0.9)
		if OS.has_environment("FAR") and n >= int(OS.get_environment("FAR")): n += 1; RenderingServer.render_loop_enabled = false; continue    # up close, only through your eyes
		# the same moment from outside
		var G := gun.global_transform; hud.visible = false; cross.visible = false; you.seen(true); _sleeves(gun, false); var b := Basis(Vector3.UP, face_yaw); gun.global_transform = Transform3D(b.scaled(Vector3.ONE * 0.8), eye + b * Vector3(-0.09, -0.05 - 0.10 * smoothstep(-0.2, -0.9, face_pitch), -0.07)); you.arms(gun.wrists()); you.stand(eye, face_yaw, 0.0, tuck)
		var mid := (eye + d.to_global(d.body.position())) * 0.5; mid.y = 0.95 if kind == "stand" else 0.62; var from := mid + Vector3(2.45, 0.35, 0.9) if kind == "stand" else mid + Vector3(2.2, 0.5, 0.5); if OS.has_environment("FAR"): mid = d.to_global(d.body.position()); mid.y = 0.2; mid.z += 0.1; var turn := lerpf(2.6, 0.9, clampf((clock - began) / 16.0, 0, 1)); from = mid + Vector3(sin(turn) * 1.9, 0.75, cos(turn) * 1.9)
		beside.look_at_from_position(from, mid); beside.make_current(); lamp.visible = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/3_%03d.jpg" % [out, n], 0.9)
		lamp.visible = false; you.seen(false); _sleeves(gun, true); gun.transform = g0; hud.visible = true; cross.visible = true; cam.make_current(); n += 1; RenderingServer.render_loop_enabled = false
	print("%d pictures, held for %.1f" % [n, since]); d.body.sync(); get_tree().quit()
func _sleeves(g: Node, on: bool) -> void:
	for c in g.get_children():
		if c is MeshInstance3D and c.mesh and c.mesh.resource_path.contains("_sleeve"): c.visible = on
		_sleeves(c, on)
