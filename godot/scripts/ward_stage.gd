extends "res://scripts/room_stage.gd"
## Scene 1, the hospital ward (world/ward.gd): you come in, stop behind the linen cart, and go on to the nurses' desk. Who comes, from where and in what order is written down in CART and DESK.
## At the cart: two feed on a body 10 m off and don't notice you; your first shot wakes the ward. On the way to the desk you pass a drawn curtain with somebody behind it, who turns to follow you and does nothing yet.
## At the desk they come from ahead and from behind, one that you left alive included; then one drags itself along under the beds, and the far doors fly open.
##   godot --path . res://ward.tscn        or ..\ward.cmd

const FROM := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(5.9 + Passage.LONG, 0, Ward.ENTRY_Z))      # the passage you come in by
const AT_CART := Vector3(1.5, 1.55, 3.75); const AT_DESK := Vector3(0, 1.55, -9.55)
const LOW_CART := Vector3(1.5, 0.83, 3.25); const LOW_DESK := Vector3(0, 0.83, -10.0)
const WAY := [Vector3(0.0, 0, 3.2), Vector3(-1.1, 0, 1.6), Vector3(-1.5, 0, -0.8), Vector3(-1.7, 0, -4.2), Vector3(-2.0, 0, -7.0), Vector3(-1.6, 0, -8.8)]
const QUIET := 12.0      # how long the two at the body go on feeding if you do nothing (s)
## A creature walks 0.5 m a second and runs 1.8; only a furious one keeps running round corners, so whoever has far to come is furious.
## bay: from behind this curtain. doors: through the far doors. under: along beneath the beds. wait: seconds after the one before. alive: not before only so many are left. cue: you hear it this long before it comes (s).
const CART := [
	{bay = "right_8", weapon = "bare", wait = 2.0, cue = 0.7},
	{doors = true, weapon = "bare", nature = "furious", wait = 2.5, cue = 0.5},
	{bay = "right_3", weapon = "gun", wait = 3.0, cue = 0.8, alive = 3},
	{bay = "left_1", weapon = "club", nature = "furious", wait = 2.0, cue = 0.6, alive = 2}]
const DESK := [
	{bay = "right_5", weapon = "bare", wait = 2.0, cue = 1.0},
	{bay = "left_9", weapon = "bare", wait = 4.0, cue = 2.0},
	{bay = "right_2", weapon = "club", wait = 2.0, cue = 0.6, alive = 2},
	{bay = "left_8", weapon = "bare", wait = 4.5, cue = 2.0, alive = 2},
	{under = true, weapon = "bare", wait = 1.5, cue = 0.0, alive = 1},
	{doors = true, weapon = "bare", nature = "furious", wait = 5.0, cue = 0.5},
	{doors = true, weapon = "bare", nature = "furious", wait = 6.0, cue = 0.0}]
const BENEATH := [Vector3(-4.36, 0, -7.9)]      # where the one under the beds heads before it turns to you: you see it between the legs, left of the desk

var ward: Ward
var crawls := {}      # demon -> what is left of its way under the beds

func _new_room() -> Hospital: ward = Ward.new(); return ward
func _room_name() -> String: return "Ward 3"
func _ways_in() -> void: way_in.place(FROM); way_out.place(HID)
func _spots() -> Array: return [Vector3(0, 0, -26), Vector3(-1.5, 0, -24), Vector3(1.5, 0, -24)]
## What lies about: medicine on the lockers and the desks, an oxygen bottle far down the ward, and what you can take.
func _furnish() -> void:
	for q in [Vector3(0.35, 1.125, -10.85), Vector3(-0.25, 1.125, -10.6), Vector3(-1.35, 1.125, -7.15), Vector3(0.5, 1.125, -6.95)]: loose.add("bottle" if q.x > 0.0 else "jar", q, q.z)
	for s in [-1.0, 1.0]:
		for i in range(1, 10): if (i + int(s)) % 3 != 0: loose.add("bottle" if i % 2 else "jar", Vector3(s * 5.15, 0.835, Ward.bed_z(i) + 1.0), i); if i % 3 == 1: loose.add("can", Vector3(s * 5.1, 0.835, Ward.bed_z(i) + 1.18), i)
	loose.add("gas", Vector3(2.35, 0, -19.0), 0.4); loose.add("carton", Vector3(-3.0, 0, -14.9), 0.3); loose.add("carton", Vector3(2.6, 0, 0.3), 1.0)
	loose.find("shotgun", Vector3(-0.75, 1.28, -7.0), _shape_of("shotgun")); loose.find("medkit", Vector3(0.25, 1.27, -7.0), _shape_of("medkit")); hud_name()

func _begin() -> void:
	crawls.clear(); ward.close_bays(); way_in.slam(); stand = AT_CART; hide_at = LOW_CART; stroll = 2.6; eye = FROM * Vector3(0, 1.55, -Passage.LONG + 1.5); face_yaw = PI * 0.5; face_pitch = -0.03

# ---- getting about

func _on_the_way(dt: float) -> void:
	match trip:
		"opening":      # the ward is furnished with who is in it while the door is still shut
			if leg < 4: leg += 1 if _settle_in(leg) else 0
			elif way_in._want[1] == 0.0: way_in.swing(1, true); fx.sound("door_open", FROM * Vector3(0, 1, -Passage.LONG), 2.0)
			elif way_in._open[1] > 0.55: trip = "arriving"; moving = [Vector3(4.7, 0, Ward.ENTRY_Z), Vector3(2.6, 0, 4.9), Vector3(AT_CART.x, 0, AT_CART.z)]; face_to = 0.0
		"arriving":
			if eye.x < 4.6 and way_in._want[1] > 0.0: way_in.swing(1, false); fx.sound("door_shut", FROM * Vector3(0, 1, -Passage.LONG), 1.0)
			if moving.is_empty(): _stop_here(1, CART)
		"to the desk":
			if moving.is_empty(): _stop_here(2, DESK); _say("The nurses' desk")
		"to the lift":
			if moving.is_empty(): trip = "gone"; leg = 0; _say("Administration, ground floor"); tally.halls += 1
		"gone":
			_gone()
	_turn_to(dt)
	if trip != "" or not way_in.shut(1): _hard()

## Who is there when you come in. One a frame: each body takes a moment to put right.
func _settle_in(n: int) -> bool:
	var q: Array = [["bare", Vector3(-2.35, 0, -6.15), "body"], ["bare", Vector3(-3.15, 0, -7.25), "body"], ["bare", ward.inside("left_9"), "left_9"], ["bare", ward.inside("right_8"), "right_8"]][n]; var d := _put(q[0], q[1], q[2]); if d == null: return false
	if n < 2: _face(d, Vector3(-4.4, 0, Ward.bed_z(7)))
	if n == 2: ward.light("left_9")
	return true

# ---- who comes when

func _wake() -> void:
	super(); var n := 0
	for d in asleep.keys(): if asleep[d] == "body": _later(0.35 + 0.8 * n, func(): if demons.has(d) and asleep.has(d): _let_go(d); d.say("scream" if n == 0 else "growl")); n += 1
func _fight() -> void:
	if part == 1 and not awake and clock - arrived > QUIET: _wake()
	if trip == "to the desk": _pass_by()
	super()

func _next() -> void:
	var s: Dictionary = steps[0]; if clock < step_at + s.wait or _about() > s.get("alive", 99): return
	var d: DemonView = _in(s.bay) if s.has("bay") else null
	if d == null and s.get("bay", "") == "left_9":      # you dealt with that one on the way
		steps.pop_front(); step_at = clock - 2.0; return
	if s.has("under"): d = _beneath(s.weapon)
	elif d == null: d = _put(s.weapon, ward.inside(s.bay) if s.has("bay") else Vector3(0.45 * (1 if steps.size() % 2 else -1), 0, Ward.ROOM.position.z - 2.4), s.get("bay", "doors"))
	if d == null: return
	steps.pop_front(); step_at = clock + s.cue; d.say("growl")
	if s.has("nature"): d.mind.nature_name = s.nature
	if s.weapon == "gun": d.mind.walk_to_shoot = 22.0
	if s.has("bay"):
		ward.light(s.bay); ward.bays[s.bay].front.stir(0.5); _later(s.cue, _come_out.bind(d, s.bay))
	if s.has("doors"):
		_later(s.cue, _doors_fly); _later(s.cue + 0.3, _come_out.bind(d, ""))
func _come_out(d: DemonView, bay: String) -> void:
	if bay != "": ward.pull_back(bay)
	_up(d)
func _doors_fly() -> void: ward.burst(); fx.sound("door_open", Vector3(0, 1.2, Ward.ROOM.position.z), 8.0); shake = maxf(shake, 0.8)
## Half of one, along the floor under the row on the left. It is slow (about 0.3 m a second), so it starts near.
func _beneath(weapon: String) -> DemonView:
	if demons.size() >= pool.size(): _make_room(); return null
	var had := demons.size(); _enter_torn(weapon, Vector3(-4.36, 0, Ward.bed_z(5) - 0.9)); if demons.size() == had: return null
	var d: DemonView = demons[-1]; crawls[d] = BENEATH.duplicate(); d.rotation.y = 0.0; _usual_size(d); return d      # it has to fit under the beds

## The way to the desk, close past somebody who only watches.
func _go_on() -> void:
	match part:
		1:
			trip = "to the desk"; moving = WAY.duplicate(); moving.append(Vector3(AT_DESK.x, 0, AT_DESK.z)); stand = AT_DESK; hide_at = LOW_DESK; stroll = 2.0; face_to = 0.0; _heard = false; _say("Go on")
		2:
			part = 3; trip = "to the lift"; ward.burst(); moving = [Vector3(-2.0, 0, -9.6), Vector3(-2.1, 0, -11.6), Vector3(-0.6, 0, -14.5), Vector3(0, 0, -27.0), Vector3(0, 0, -31.0)]; stroll = 3.4; hud.score += 3000; _say("Ward clear")
	if left[tool] < Guns.ALL[tool].rounds: _reload()
var _heard := false
func _pass_by() -> void:
	var d := _in("left_9"); if d == null or _heard or eye.z > ward.bays.left_9.z + 0.9: return
	_heard = true; d.say("growl"); ward.bays.left_9.front.stir(0.3)

func _threat(d: DemonView) -> float: return 0.02 if asleep.has(d) and not d.dead else maxf(0.3, super(d)) if crawls.has(d) and not d.dead and d.mind.can_drag() else super(d)
func _wait(d: DemonView, dt: float) -> void:
	if asleep[d] == "body": d.body.look_at_point(d.to_local(Vector3(-4.3, 0.85, Ward.bed_z(7))), 1.0); return
	super(d, dt)
	if asleep[d] == "left_9":      # its shadow turns as you go by
		var c := d.to_global(d.body.position()); var turn := angle_difference(d.rotation.y, atan2(eye.x - c.x, eye.z - c.z)); var by := clampf(turn, -dt * 1.1, dt * 1.1); d.global_transform = Transform3D(Basis.IDENTITY, c) * Transform3D(Basis(Vector3.UP, by), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -c) * d.global_transform
func _heads_for(d: DemonView) -> Vector3:
	if crawls.has(d):
		var at := d.to_global(d.body.position()); while crawls[d].size() and Vector2(crawls[d][0].x - at.x, crawls[d][0].z - at.z).length() < 1.9: crawls[d].pop_front()
		if crawls[d].size(): return crawls[d][0]
		crawls.erase(d)
	return super(d)

# ---- shooting

func _out_of_it(_d: DemonView, where: String) -> void: if ward.bays.has(where): ward.pull_back(where)
## Cloth stops nothing: the bullet leaves a hole in every curtain on its way, and goes on.
func _through(o: Vector3, d: Vector3) -> void:
	var w := dock.ray(o, d, 40.0); var far: float = w.distance if not w.is_empty() else 40.0
	for c in ward.curtains: var p = c.pierce(o, d, far); if p != null: fx.throw("dust", p, -d, Color(0.55, 0.52, 0.42, 0.35), 0.4)
