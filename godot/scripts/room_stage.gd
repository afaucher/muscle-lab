extends "res://scripts/stage.gd"
## A room of the campaign: you come in, stop at one place or a few, and go on when nobody is left. What all such rooms need is here; a room (ward_stage.gd, barricade_stage.gd) says where you go, who waits and who comes when.
## Anybody can be there before you (`_put`): it stands still and harmless until it is let go (`_let_go`).
## -- trial [seed] : a stand-in player (Gunner) goes through the room by itself, without a window, and says what happened when: who came, where it got to, what it cost.
##   godot --headless --path . res://ward.tscn -- trial 3

const HID := Transform3D(Basis.IDENTITY, Vector3(0, -60, 0))      # where the passages of the halls wait, out of the way
var room: Hospital; var part := 0; var steps := []; var step_at := 0.0; var awake := false; var arrived := 0.0; var face_to := 0.0
var asleep := {}      # demon -> where it waits
var _bump_at := {}; var _soon := []

# ---- what a room says

func _new_room() -> Hospital: return null
func _room_name() -> String: return ""
func _ways_in() -> void: way_in.place(HID); way_out.place(HID)
func _begin() -> void: pass      # the start of a game: where you are, and where you look
func _next() -> void: pass       # the next in `steps`, if it is time
func _go_on() -> void: pass      # nobody is left
func _out_of_it(_d: DemonView, _where: String) -> void: pass      # you hit one that was waiting there
func _wake() -> void: awake = true; step_at = clock

# ---- getting ready

func _hang(_n: int) -> void:
	hall = 0; if room: return
	air = WorldEnvironment.new(); add_child(air); room = _new_room(); room.shared_world = true; room.quality = "high" if high else "low"; halls[0] = room; dock = room; add_child(room); air.environment = room.env
	way_in = Passage.new(); add_child(way_in); way_out = Passage.new(); add_child(way_out); _ways_in(); for p in [way_in, way_out]: if p.position.y < -50.0: p.visible = false; p.process_mode = Node.PROCESS_MODE_DISABLED
	_hard()
func _find_ways() -> void:
	if not _ways.has(0): Crowd.map(_solids().filter(func(s): return not s.has("leaf")) + room.cloth, room.area(), 0.5); _ways[0] = Crowd.room; _mine[0] = Crowd.room
	Crowd.room = _ways[0]
func hud_name() -> void: if hud: hud.stage = _room_name()
func _covers() -> Array:
	var r := []
	for c in dock.covers:
		var off := Vector3(c.position.x - eye.x, 0, c.position.z - eye.z); if off.length() > 2.5: r.append(c.position + off.normalized() * (0.5 * maxf(c.size.x, c.size.z) + 0.5))
	return r

func _ready() -> void:
	super(); var a := OS.get_cmdline_user_args(); if a.size() and a[0] == "trial": _trial(int(a[1]) if a.size() > 1 else 7)
func _ready_now() -> void: _start(); super()
func _start() -> void:
	part = 0; steps = []; asleep.clear(); _bump_at.clear(); _soon.clear(); awake = false; room.shut_now(); room.mend(); tuck = 0.0; moving = []; pace = Vector3.ZERO; trip = "opening"; leg = 0; _begin(); up = eye; face_to = face_yaw
func _again() -> void:
	queue.append(func():
		for d in demons.duplicate(): _leave(d)
		over = false; life = 1.0; hud.health = 1.0; hud.score = 0; hud.combo = 0; left = Guns.each("rounds"); spare = _spare(0); owned = Guns.each("take").map(func(t): return t == ""); tool = 0; gun.hold(0); fade = 0.0; _fill(); _start(); _count_rounds())

## Where you come to a stop, and the fight that is there.
func _stop_here(n: int, who: Array) -> void: trip = ""; part = n; arrived = clock; step_at = clock; steps = who.duplicate()
func _turn_to(dt: float) -> void:      # just after you stop, you look where the danger is unless you do otherwise
	if moving.is_empty() and trip == "" and since_mouse > 0.5 and clock - arrived < 1.2: face_yaw = wrapf(face_yaw + angle_difference(face_yaw, face_to) * (1.0 - exp(-dt * 5.0)), -PI, PI)
func _gone() -> void: leg += 1; fade = 1.0; if leg > 150 and not hosted: trip = "done"; _again()

# ---- who is there

## Somebody new, standing still until it is let go. Null when every body is in use: ask again a little later.
func _put(weapon: String, at: Vector3, why: String) -> DemonView:
	if demons.size() >= pool.size(): _make_room()
	if demons.size() >= pool.size() or demons.filter(func(d): return not d.dead).size() >= most + 1: return null
	var had := demons.size(); _enter(weapon, at); if demons.size() == had: return null
	var d: DemonView = demons[-1]; asleep[d] = why; _face(d, eye); return d
func _face(d: DemonView, at: Vector3) -> void: d.rotation.y = atan2(at.x - d.position.x, at.z - d.position.z); _bump(d)
func _let_go(d: DemonView) -> void: asleep.erase(d); nearest.erase(d); idle_since.erase(d); look_at.erase(d); seen[d] = clock; _bump(d); _bump_at[d] = clock + 0.6
func _up(d: DemonView) -> void: if demons.has(d) and asleep.has(d) and not d.dead: _let_go(d)
func _about() -> int: return demons.filter(func(d): return not d.dead and not asleep.has(d)).size()
func _in(where: String) -> DemonView:
	for d in asleep: if asleep[d] == where and not d.dead: return d
	return null
func _later(secs: float, f: Callable) -> void: _soon.append([clock + secs, f])

func _send() -> void:
	for q in _soon.duplicate(): if clock >= q[0]: _soon.erase(q); q[1].call()
	for d in _bump_at.keys(): if clock >= _bump_at[d]: _bump_at.erase(d); if demons.has(d) and not d.dead: _bump(d)
	_show_risen()
	for d in asleep.keys():
		if d.dead or not demons.has(d): asleep.erase(d)
	if part > 0 and not over: _fight()
func _fight() -> void:
	if not awake: return
	if steps.size() and trip == "": _next()
	elif steps.is_empty() and trip == "" and _soon.is_empty() and _about() == 0: _go_on()

func _threat(d: DemonView) -> float: return 0.02 if asleep.has(d) and not d.dead else super(d)
func _drive(d: DemonView, dt: float) -> void:
	if not asleep.has(d) or d.dead: super(d, dt)
	elif d.body.status().time >= 0.35: _wait(d, dt)
func _wait(d: DemonView, _dt: float) -> void: d.body.look_at_point(d.to_local(eye), 1.0)

# ---- shooting

func _pull(at = null) -> void:
	var n: int = left[tool]; super(at); if left[tool] < n: _later(0.05, _noise)
func _noise() -> void: if not awake and part > 0: _wake()
func _aimed(o: Vector3, d: Vector3, kind: int, hard: bool) -> void:
	_through(o, d); var w := dock.ray(o, d, 40.0); super(o, d, kind, hard); if not w.is_empty(): _wear(w.position, 1)
	for q in asleep.keys():
		if hit_at.get(q, -9.0) == clock and not q.dead: var where: String = asleep[q]; _let_go(q); _out_of_it(q, where)
func _shot_at(from: Vector3, dir: Vector3, e: float, d: DemonView) -> void:
	var w := dock.ray(from, dir, 30.0); _through(from, dir); super(from, dir, e, d); if not w.is_empty(): _wear(w.position, 1 if Fighter.GUNS[d.fighter.kind].pellets < 2 else 3)
func _through(_o: Vector3, _d: Vector3) -> void: pass      # what hides and does not stop anything
func _wear(at: Vector3, rounds: int) -> void:
	var what: String = room.wear(at, rounds); if what != "": fx.throw("dust", at, Vector3.UP, Color(0.6, 0.58, 0.5, 0.6), 2.0); _hard(); _say(what + " is shot through")

# ---- the stand-in player

const LIMIT := 240.0
var _man: Gunner; var bill := 0.0; var _looking := false; var _was := {}; var _trip := "?"
func _trial(s: int) -> void:
	seed(s); watching = false; set_process(false); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; room.quality = "low"; _man = Behind.new(self); _man.again(s); dice.seed = s
	while pool.size() < most + 2:
		var d := DemonView.new(); add_child(d); if not d.setup(): break
		pool.append(d); _hooks(d); _park(d)
	_start(); warmed = true; var t0 := Time.get_ticks_msec(); var n := 0
	while clock < LIMIT and trip != "gone":
		if trip == "" and (awake or not OS.has_environment("IDLE")): _man.step(0.02)
		for q in [room, way_in] + room.find_children("*", "Curtain", false, false): if q.is_processing(): q._process(0.02)      # the doors and the curtains keep the same time as the rest
		_process(0.02); _see_how(); n += 1
		if n % 50 == 0: await get_tree().process_frame
	print("END %s at %.1f s: seed %d, took %.2f of your life, %d shots, %d hits, %d killed; %.0f s of computing" % ["finished" if trip == "gone" else "STUCK in part %d, %s, steps left %d, soon %s, about %s" % [part, trip, steps.size(), _soon, demons.map(func(d): return [pool.find(d), d.dead, asleep.get(d, "")])], clock, s, bill, tally.shots, tally.hits, tally.killed, (Time.get_ticks_msec() - t0) / 1000.0])
	for d in demons: d.body.sync()
	Input.action_release("cover"); get_tree().quit()
func _tell_of(d: DemonView, what: String) -> void: var p := d.to_global(d.body.position()); print("%6.1f  #%d %-10s %s at %.1f, %.1f, %.1f m off, %s, %s" % [clock, pool.find(d), d.fighter.weapon, what, p.x, p.z, Vector2(p.x - eye.x, p.z - eye.z).length(), d.mind.now, d.body.crawl_state().doing])
func _see_how() -> void:
	if trip != _trip: _trip = trip; print("%6.1f  ---- part %d %s, life taken %.2f" % [clock, part, trip, bill])
	for d in demons:
		var now := "dead" if d.dead else "waiting" if asleep.has(d) else "down" if d.body.is_limp() else "up"
		if _was.get(d, "") != now: _was[d] = now; _tell_of(d, now)
	for d in _was.keys(): if not demons.has(d): _was.erase(d)
	if OS.has_environment("TALK") and fmod(clock, 1.0) < 0.02: for d in demons: if not d.dead and not asleep.has(d): _tell_of(d, "...")
func _hurt(much: float, from: Vector3) -> void:
	if _man == null: super(much, from); return
	if much > 0.0 and moving.is_empty(): bill += much; print("%6.1f  you lose %.2f, from %.1f, %.1f (%d about)" % [clock, much, from.x, from.z, _about()])
func _write(q: Dictionary) -> void: if _man == null: super(q)
func _frame() -> void: if _man == null: super()

## It sees no better than you.
class Behind extends Gunner:
	func _look() -> void: g._looking = true; super(); g._looking = false
func _wall(o: Vector3, d: Vector3, far: float) -> Dictionary: return {position = o, normal = -d, distance = 0.0, material = "cloth"} if _looking and room.hides(o, d, far) else super(o, d, far)
