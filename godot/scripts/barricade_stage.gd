extends "res://scripts/room_stage.gd"
## Scene 1, the ground floor corridor (world/barricade.gd): you come out of the lift and stop behind a loaded trolley, 10 m from a barricade. Somebody stands at the gap in it, in front of a lamp, and one of them stands in the corridor with its back to you.
## The one at the gap shoots through it; the rest come from the porters' room and, behind you, from the doors to Outpatients. Who and when is written down in COMING. When it is quiet the kitchen doors open: that is the way round.
##   godot --path . res://scenes/barricade.tscn        or ..\launch\barricade.cmd

const AT := Vector3(-0.5, 1.55, 0.75); const LOW := Vector3(-0.5, 0.80, 0.2)
const QUIET := 4.0      # how long nothing happens if you do nothing (s)
## from: a place in Barricade.PLACES; its door opens first. wait: seconds after the one before. alive: not before only so many are left. cue: you hear it this long before it comes (s). post: it takes the place at the gap, when that is free.
const COMING := [
	{from = "porters", weapon = "bare", nature = "furious", wait = 5.0, cue = 0.8},
	{from = "behind", weapon = "bare", nature = "furious", wait = 5.5, cue = 0.9},
	{from = "porters_2", weapon = "club", nature = "furious", wait = 4.0, cue = 0.3, alive = 2},
	{from = "hall", weapon = "gun", post = true, wait = 3.0, cue = 0.0, alive = 2},
	{from = "behind", weapon = "bare", nature = "furious", wait = 3.5, cue = 0.5, alive = 2},
	{from = "behind_2", weapon = "club", nature = "furious", wait = 3.0, cue = 0.3, alive = 2}]

var hallway: Barricade
var posted := {}      # demon -> true: it holds the gap, and never comes round

func _new_room() -> Hospital: hallway = Barricade.new(); return hallway
func _room_name() -> String: return "Ground floor"
func _spots() -> Array: return [Barricade.PLACES.behind]
func _furnish() -> void:
	loose.add("bottle", Vector3(0.15, 1.06, -0.55), 0.4); loose.add("jar", Vector3(-1.1, 1.05, -0.65), 1.0); loose.add("carton", Vector3(1.5, 0, -4.0), 0.4); loose.add("carton", Vector3(-1.3, 0, 3.0), 1.0); loose.add("can", Vector3(1.1, 0, -1.9), 0.2); loose.add("can", Vector3(-1.6, 0, -4.4), 0.2); loose.add("gas", Vector3(1.85, 0, 7.6), 0.0)
	loose.find("medkit", Vector3(-1.6, 1.0, 5.0), _shape_of("medkit")); hud_name()
func _begin() -> void:
	posted.clear(); stand = AT; hide_at = LOW; stroll = 2.0; eye = Vector3(3.6, 1.55, Barricade.LIFT); face_yaw = PI * 0.5; face_pitch = -0.03
	for i in owned.size(): if Guns.ALL[i].take == "shotgun": owned[i] = true      # from the nurses' desk

# ---- getting about

func _on_the_way(dt: float) -> void:
	match trip:
		"opening":
			if leg < 2: leg += 1 if _settle_in(leg) else 0
			elif hallway.doors.lift.want == 0.0: hallway.open_door("lift"); fx.sound("door_open", Vector3(2.4, 1, Barricade.LIFT), 0.0, 0.7)
			elif hallway.doors.lift.open > 0.9: trip = "arriving"; moving = [Vector3(1.5, 0, 2.1), Vector3(0.3, 0, 1.7), Vector3(AT.x, 0, AT.z)]
		"arriving":
			if moving.is_empty(): face_to = 0.0; hallway.open_door("lift", false); fx.sound("door_shut", Vector3(2.4, 1, Barricade.LIFT), -4.0, 0.7); _stop_here(1, COMING)
		"to the kitchens":
			if moving.size() < 4 and hallway.doors.kitchen.want == 0.0: hallway.open_door("kitchen"); fx.sound("door_open", Vector3(-2.4, 1, Barricade.KITCHEN), 0.0)
			if moving.is_empty(): trip = "gone"; leg = 0; _say("The kitchens"); tally.halls += 1
		"gone":
			_gone()
	_turn_to(dt)
func _settle_in(n: int) -> bool:
	var d := _put(["gun", "bare"][n], Barricade.PLACES[["post", "lurker"][n]], ["post", "lurker"][n]); if d == null: return false
	if n == 0: _post(d)
	else: _face(d, Vector3(0.4, 0, -12.0))
	return true
func _go_on() -> void:
	part = 2; trip = "to the kitchens"; moving = [Vector3(1.15, 0, -0.1), Vector3(1.1, 0, -1.6), Vector3(0.3, 0, -3.8), Vector3(-1.0, 0, -5.6), Vector3(-2.4, 0, Barricade.KITCHEN), Vector3(-4.6, 0, Barricade.KITCHEN)]; stroll = 2.2; hud.score += 2000; _say("Round through the kitchens")
	if left[tool] < Guns.ALL[tool].rounds: _reload()

# ---- who comes when

func _post(d: DemonView) -> void: posted[d] = true; _usual_size(d); d.mind.nature_name = "reckless"; d.mind.walk_to_shoot = 22.0      # usual size: its gun has to come level with the gap
func _wake() -> void:
	super(); var a := _in("post"); var b := _in("lurker")
	if a: _later(0.3, _up.bind(a))
	if b: _later(1.6, func(): if asleep.has(b): b.say("scream"); _up(b))
func _fight() -> void:
	if not awake and clock - arrived > QUIET: _wake()
	for d in posted.keys(): if d.dead or not demons.has(d): posted.erase(d)
	super()
func _next() -> void:
	var s: Dictionary = steps[0]; if clock < step_at + s.wait or _about() > s.get("alive", 99) or s.has("post") and posted.size(): return
	var d := _put(s.weapon, Barricade.PLACES[s.from], s.from); if d == null: return
	steps.pop_front(); step_at = clock + s.cue; d.say("growl"); if s.has("nature"): d.mind.nature_name = s.nature
	if s.has("post"): _post(d)
	var door: String = Barricade.DOORS.get(s.from, ""); if door != "" and hallway.doors[door].want == 0.0: _later(s.cue, _fly_open.bind(door))
	_later(s.cue + 0.25, _up.bind(d))
func _fly_open(door: String) -> void: hallway.open_door(door); fx.sound("door_open", Vector3(0, 1.2, Barricade.END) if door == "end" else Vector3(2.4, 1.2, Barricade.PORTERS), 8.0); shake = maxf(shake, 0.6)

## The one at the gap stays there and keeps shooting at where it saw you. Without its gun it is no use there, and goes.
func _at_post(d: DemonView) -> bool: var p := d.to_global(d.body.position()) - Barricade.PLACES.post; return Vector2(p.x, p.z).length() < 0.8
func _useless(d: DemonView) -> bool: return d.fighter.weapon != "gun" or d.body.is_limp()
func _sees(d: DemonView) -> bool: return not _useless(d) and _at_post(d) if posted.has(d) else super(d)
func _after(d: DemonView, you_: Vector3) -> Vector3:
	if not posted.has(d) or asleep.has(d): return you_
	if d.fighter.weapon != "gun": return Barricade.PLACES.hall + Vector3(0, 1.4, 0)
	return you_ if _at_post(d) else Barricade.PLACES.post + Vector3(-0.65, 1.4, 0)      # it stops a little short of where it is sent
func _threat(d: DemonView) -> float: return 0.0 if posted.has(d) and not asleep.has(d) and not d.dead and _useless(d) else super(d)
func _wait(d: DemonView, dt: float) -> void:
	if asleep[d] == "lurker": d.body.look_at_point(d.to_local(Vector3(-0.1, 1.5, -10.0)), 1.0); return
	super(d, dt)
