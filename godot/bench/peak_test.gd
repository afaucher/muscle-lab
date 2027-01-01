extends "res://scripts/stage.gd"
## The worst frames, and what each was doing. The real game with the stand-in player at the mouse, who cannot die and changes guns; more keep coming.
##   godot --path godot res://bench/peak_test.tscn -- peak        needs a graphics card. SECS=45 of play, OVER=40 ms is slow, HALL=0..3, SEED
var SECS := float(OS.get_environment("SECS")) if OS.has_environment("SECS") else 45.0
var OVER := float(OS.get_environment("OVER")) if OS.has_environment("OVER") else 40.0
var _man: Gunner; var _did := []; var _all := []; var _last := 0; var _kinds := {}; var _swap := 8.0; var _done := false; var _man_ms := 0.0      # what the stand-in player costs: the real game has none of it
const MADE := {canvas = RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, mesh = RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, surface = RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, draw = RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, special = RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION}
func _ready() -> void:
	var from := Time.get_ticks_msec(); seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 7); super(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; GameSettings.apply(GameSettings.load_settings()); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	while not warmed: await get_tree().process_frame
	print("loading took %.1f s" % ((Time.get_ticks_msec() - from) / 1000.0))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; aims = null; owned.fill(true); spare = _spare(999)
	if OS.has_environment("HALL"): _go_to(int(OS.get_environment("HALL")))
	if OS.has_environment("PIECES"): await _pieces_of_hits(); get_tree().quit(); return
	_man = Cheap.new(self, AimLog.player()); _man.again(7); clock = 0.0; next_at = 0.5; _last = 0; print("%s, %d x %d, %d bodies ready" % [RenderingServer.get_video_adapter_name(), get_viewport().size.x, get_viewport().size.y, pool.size()])
func _process(dt: float) -> void:
	if _man == null or _done: super(dt); return
	var now := Time.get_ticks_usec(); var made := {}
	for k in MADE: var n := RenderingServer.get_rendering_info(MADE[k]); if n != _kinds.get(k, n): made[k] = n - _kinds[k]
	for k in MADE: _kinds[k] = RenderingServer.get_rendering_info(MADE[k])
	if _last > 0:
		var parts := {}; for k in _parts: if _parts[k] > 3.0: parts[k] = snappedf(_parts[k], 0.1)
		_all.append({t = snappedf(clock, 0.01), ms = (now - _last) / 1000.0 - _man_ms, gpu = snappedf(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), 0.1), parts = parts, made = made, did = _did})
	_last = now; _did = []; life = 1.0; held_by = null; left_here = maxi(left_here, 3)
	if clock > SECS: _done = true; _report(); return
	if clock > _swap: _swap += 8.0; _timed("take gun %d" % ((tool + 1) % owned.size()), func(): _take((tool + 1) % owned.size()))
	var m0 := Time.get_ticks_usec(); _man.step(dt); _man_ms = (Time.get_ticks_usec() - m0) / 1000.0; super(dt)
func _shaders() -> int: return MADE.values().reduce(func(n, k): return n + RenderingServer.get_rendering_info(k), 0)
func _timed(what: String, f: Callable) -> void:
	var t0 := Time.get_ticks_usec(); var n := _shaders(); f.call(); var ms := (Time.get_ticks_usec() - t0) / 1000.0; n = _shaders() - n
	if ms > 2.0 or n > 0 or what.begins_with("shot"): _did.append("%s %.1f%s" % [what, ms, " made %d" % n if n else ""])
func _apply(h: Dictionary, d: Vector3, kind: int, hard: bool) -> void: _timed("apply", func(): super._apply(h, d, kind, hard))
func _wound(h: Dictionary, d: Vector3, kind: int, hard: bool) -> void: _timed("wound", func(): super._wound(h, d, kind, hard))
func _travel(h: Dictionary, d: Vector3, l: Vector3, w: Dictionary) -> void: _timed("travel", func(): super._travel(h, d, l, w))
func _fall_off() -> void: _timed("fall off", func(): super._fall_off())
func _off_it(bit: RigidBody3D, d: Vector3) -> void: _timed("off it", func(): super._off_it(bit, d))
func _burst(h: Dictionary, d: Vector3, chips: bool, size := 1.0) -> void: _timed("burst", func(): super._burst(h, d, chips, size))
func _say(what: String) -> void: _timed("say", func(): super._say(what))
## What sending one in is made of, on a body that has been shot about.
func _pieces_of_enter() -> void:
	var d: DemonView = demons[0]; for q in demons: if q.dead: d = q
	print("sending in one that has %d opened parts, %d cuts:" % [d.own.size(), d.cuts.size()]); d.body.sync(); _did = []
	for q in [["restore", d.restore], ["restore again", d.restore], ["body.reset", d.body.reset], ["face.restore", d.face.restore], ["spots", _spots], ["path", func(): Crowd.path(d.position, eye)], ["bump", _bump.bind(d)], ["set eyes", d.set_eyes.bind("smoky")], ["hold club", d.fighter.hold.bind("club")], ["hold gun", d.fighter.hold.bind("gun")], ["hold rifle", d.fighter.hold.bind("rifle")], ["hold shotgun", d.fighter.hold.bind("shotgun")], ["forget", d.mind.forget], ["one new part", func(): d._open(range(d.parts.size()).filter(func(i): return not d.shared.part.has(i))[0])], ["another", func(): d._open(range(d.parts.size()).filter(func(i): return not d.shared.part.has(i))[0])]]:
		var t0 := Time.get_ticks_usec(); q[1].call(); print("   %-14s %.1f ms" % [q[0], (Time.get_ticks_usec() - t0) / 1000.0])
func _enter(weapon: String, at = null, kind := DemonView.home) -> void: _timed("enter " + weapon, func(): super._enter(weapon, at, kind))
func _enter_torn(what := "gun", at_ = null) -> void: _timed("torn " + what, func(): super._enter_torn(what, at_))
func _enter_two(what := "bare", at_ = null) -> void: _timed("two " + what, func(): super._enter_two(what, at_))
func _pull(at = null) -> void: _timed("shot %d" % tool, func(): super._pull(at))
func _kill(d: DemonView, how: String) -> void: _timed("kill", func(): super._kill(d, how))
func _leave(d: DemonView) -> void: _timed("leave", func(): super._leave(d))
func _report() -> void:
	var ms := _all.map(func(q): return q.ms); ms.sort(); var n := ms.size()
	print("%d frames: middle %.1f ms, 1 in 20 over %.1f, 1 in 100 over %.1f, worst %.1f; %d over %.0f ms" % [n, ms[n / 2], ms[n * 19 / 20], ms[n * 99 / 100], ms[-1], ms.filter(func(x): return x > OVER).size(), OVER])
	var slow := _all.filter(func(q): return q.ms > OVER); slow.sort_custom(func(a, b): return a.ms > b.ms)
	for q in slow.slice(0, 30): print("  %6.1f ms at %5.1f s   card %5.1f   %s   made %s   %s" % [q.ms, q.t, q.gpu, q.parts, q.made, q.did])
	for d in demons: d.body.sync()
	_pieces_of_enter(); get_tree().quit()
## The first and second time each thing happens after loading, one a frame, and what the frame after it cost.
func _pieces_of_hits() -> void:
	set_process(false)
	for turn in 2:
		_enter("bare", Vector3(-0.6 + turn, 0, 0.5)); var d := demons[-1]; demon = d; d.body.sync(); d.refresh(1.0); await get_tree().process_frame
		var o := cam.global_position; var to := d.to_global(d.body.bone_middle(d.head_bone)) + Vector3(0, 0.03, 0); var dir := (to - o).normalized(); var h := d.shoot(o, dir); var l := (d.global_basis.inverse() * dir).normalized(); var f := d.face
		print("turn %d: hits %s, in the braincase %s" % [turn + 1, h.get("bone", -1) == d.head_bone, f.in_braincase(h.rest)])
		for q in [["pierce", func(): d.pierce(h.point - l * 0.01, l)], ["tear", func(): if h.part >= 0: d.tear(h, 0.008)], ["chip", d.chip.bind(h.rest, 0.008)], ["teeth", f.knock_out.bind(h.rest, 0.01)], ["crack", f.crack.bind(h.rest, 0.012, l)], ["bone bits", f._spray.bind(h.point, h.normal, true, 1.0)], ["drops", f._spray.bind(h.point, h.normal, false, 1.0)], ["bore", f._bore.bind(h.rest, h.rest + l * 0.16, 0.018, l)], ["blood", fx.blood.bind(to, Vector3.BACK, dir, 1.0, _wall)], ["note", _note.bind("x")], ["say pain", d.say.bind("pain")], ["say scream", d.say.bind("scream")], ["kill", _kill.bind(d, "brain")], ["arm off", func(): var b := d._bone("humerus_r"); var at: Vector3 = d.body.bind(b).affine_inverse() * (d.body.bone_pose(b).affine_inverse() * d.body.bone_middle(b)); d._off(b, at, d.body.level(b, at), Vector3.FORWARD, 1.0)], ["halve", func(): d.body.sync(); d.halve()], ["let go", func(): d.fighter.hold("rifle"); d.fighter.let_go()], ["two heads", func(): _enter_two("bare", Vector3(1.4, 0, 0.2))], ["boom", _boom.bind(Vector3(0, 0.6, -2.5), 1.0)], ["gun", _take.bind(1 + turn)]]:
			var n := _shaders(); var t0 := Time.get_ticks_usec(); q[1].call(); var ms := (Time.get_ticks_usec() - t0) / 1000.0; var here := _shaders() - n; t0 = Time.get_ticks_usec(); d.body.sync(); d.refresh(1.0); await get_tree().process_frame; await get_tree().process_frame
			print("   %-10s %7.1f ms, made %d   then two frames %6.1f ms, made %d" % [q[0], ms, here, (Time.get_ticks_usec() - t0) / 1000.0, _shaders() - n - here])
	for d in demons: d.body.sync()
## The stand-in, but it looks for walls in the way of one demon a frame and not of all at once: that took up to 30 ms, more than the game itself.
class Cheap extends Gunner:
	var turn := 0
	func _look() -> void:
		var seen := {}; var all: Array = g.demons.filter(func(d): return d.visible); turn += 1
		for k in all.size():
			var d: DemonView = all[k]; var parts := Targets.of(d); var old: Dictionary = past[-1].seen.get(d, {}) if past.size() else {}; var open: Dictionary = old.get("open", {})
			if turn % all.size() == k:
				open = {}
				for p in parts: var line: PackedVector3Array = parts[p]; open[p] = range(line.size()).filter(func(i): return g._wall(g.eye, (line[i] - g.eye).normalized(), line[i].distance_to(g.eye) - 0.08).is_empty())
			seen[d] = {parts = parts, open = open, far = d.fighter.distance(Vector3(g.eye.x, 0, g.eye.z)), threat = d.mind.threat, dead = d.dead, armed = d.fighter.weapon == "gun", low = d.body.is_limp() or d.body.crawl_state().doing != "off", holds = g.held_by == d}
		past.append({t = t, seen = seen}); while past.size() > 2 and past[1].t < t - me.react - 0.1: past.pop_front()
