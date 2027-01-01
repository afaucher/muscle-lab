class_name Fighter
extends Node
## What one demon can do to you, as plain commands. It decides nothing: a player test, a script or a behaviour tree calls it.
## What a hit MEANS is left to whoever listens to the signals, so the game can change its mind: damage, a grab, knocking your aim off.

signal struck(attack: String, speed: float, at: Vector3)     ## the hand or weapon reached the target, at this speed (m/s)
signal missed(attack: String, by: float)                     ## closest it came, in metres
signal held(side: int)                                   ## a hand has hold of you
signal fired(from: Vector3, dir: Vector3, error_deg: float)  ## a shot, along where the barrel really points

const WEAPONS := ["bare", "club", "gun"]
## The guns. look: the one of yours it is (Guns `n`). mouth: where the barrel ends, seen from the hand (x up, z ahead). fore: how far ahead the other hand holds it. first: seconds of aiming before the first shot, again: before the next
const GUNS := {
	gun = {look = "Pistol", kg = 1.15, fore = 0.0, mouth = Vector3(0.073, 0, 0.18), kick = 3.2, burst = 1, gap = 0.0, pellets = 1, spread = 0.0, hurt = 0.16, first = 1.4, again = 0.5, stand = 14.0, sound = "pistol", care = 9.0},
	rifle = {look = "Machine gun", kg = 3.1, fore = 0.22, mouth = Vector3(0.09, 0, 0.42), kick = 1.5, burst = 4, gap = 0.1, pellets = 1, spread = 1.1, hurt = 0.075, first = 1.5, again = 0.3, stand = 8.0, sound = "rifle", care = 1.8},
	shotgun = {look = "Shotgun", kg = 3.3, fore = 0.22, mouth = Vector3(0.105, 0, 0.47), kick = 7.0, burst = 1, gap = 0.0, pellets = 8, spread = 2.4, hurt = 0.06, first = 1.7, again = -0.2, stand = 4.6, sound = "shotgun", care = 2.4}}
const EAGER := 0.45      # share of a gun's first that it really waits before the first shot
const FARTHER := 4.0     # and it opens fire from this much further off than where it likes to stand (m)
var kind := "gun"; var _left := 0; var _next_shot := 0.0
static var books := {}      # kind of body: its blows, see book()
var attacks := {}; var low_attacks := {}; var blow := {}      # what its upper arms can do, what a lower pair can, and the one under way

var demon: DemonView
var weapon := "bare"
var side := 0           # the arm it is using
var armed := 0          # the hand with the weapon
var doing := ""          # the attack in progress
var lost: RigidBody3D; var lost_kind := ""   # what it dropped, and where
var grip_side := -1; var grip_at := Vector3.ZERO; var holding := false; var _grip_until := 0.0   # the hand that holds on to you while the other one hits
var landed_at := -9.0      # when it last hit you, on the body's clock
var _told := false; var _prop: Node3D; var _from: Transform3D; var _pass := 0.0

func _init(d: DemonView) -> void:
	demon = d; attacks = book(d.kind).upper; low_attacks = book(d.kind).lower
	struck.connect(func(_a: String, _v: float, _at: Vector3) -> void: landed_at = demon.body.status().time)
	_new = Mind.as_new(self, ["demon", "weapon", "kind", "_prop", "_from", "_pass", "lost", "lost_kind", "attacks", "low_attacks", "more", "armed", "_litter"])
var _new := {}

## With more than two arms each hand can have a weapon of its own. The one in front is weapon, kind, _prop and armed, as for anybody; the others wait here, each in its hand: {hand: {weapon, kind, prop}}. Hands: 0 right, 1 left, 2 and 3 the lower pair
var more := {}; var _shots := {}; var _full := {}; var _litter := []; var _hit_hand := 0; var _partner_at := 0.0; var _mark := Vector3.ZERO
const ROUNDS := 4; const RELOAD := 2.5      # with several guns: shots before a pair of hands reloads (s), and the other pair takes over
const CLOSE := 1.6      # with guns and pipes: nearer than this it is the pipes (m)
## A weapon, or one of the loads its plan names (body.json).
func equip(what: String) -> void:
	if demon.plan.loads.has(what): carry_all(demon.plan.loads[what])
	else: hold(what)
func carry_all(what: Array) -> void:      # one for each hand, "bare" for an empty one
	hold("bare")
	for h: int in what.size():
		if what[h] == "bare": continue
		if weapon == "bare": hold(what[h], h); continue
		var gun := GUNS.has(what[h]); demon.body.lead(h)
		if gun: demon.body.gun_shape(GUNS[what[h]].kg, GUNS[what[h]].fore, GUNS[what[h]].mouth)
		demon.body.hold_weapon(2 if gun else 1, h); more[h] = {weapon = "gun" if gun else what[h], kind = what[h] if gun else "gun", prop = _make(what[h])}; demon.add_child(more[h].prop)
	demon.body.lead(armed)
func holds(h: int) -> bool: return weapon != "bare" and armed == h or more.has(h)
## Another hand's weapon becomes the one in front.
func take_over(h: int) -> bool:
	if not more.has(h): return false
	_rest_guns(); _put_by(); _bring(h); return true
func _put_by() -> void: if weapon != "bare": more[armed] = {weapon = weapon, kind = kind, prop = _prop}
func _bring(h: int) -> void:
	var m: Dictionary = more[h]; more.erase(h); weapon = m.weapon; kind = m.kind; _prop = m.prop; _pass = 0.0; armed = h; _left = 0; _partner_at = 0.0; demon.body.lead(h)
func _rest_guns() -> void:
	for h: int in more: demon.body.lead(h); demon.body.rest_arms()
	demon.body.lead(armed); demon.body.rest_arms()
func lead_with(what: String, among := [0, 1, 2, 3]) -> bool:
	if weapon == what and armed in among: return true
	for h: int in among: if more.has(h) and more[h].weapon == what: return take_over(h)
	return false
func loaded() -> bool: return demon.body.status().time >= _full.get(armed, 0.0)
## That hand has nothing any more.
func lose_hand(h: int) -> void:
	if not holds(h): return
	var was := armed; var mine := h == armed
	if not mine: _put_by(); _bring(h)
	let_go()
	if not mine and more.has(was): _put_by(); _bring(was)
## Going down: each of the others stays in its hand half the time.
func fell() -> void: for h: int in more.keys(): if randf() < 0.5: lose_hand(h)
func _others(t: float) -> void:      # the weapons that are not in front: seen in their hands, and the other gun of the pair fires too
	for h: int in more.keys():
		if can_do().get("grip" + demon.plan.hands[h], 1.0) < 0.18: lose_hand(h); continue
		more[h].prop.transform = demon.body.hand_pose(h)
	if more.is_empty() or demon.body.is_limp(): return
	if doing == "" and demon.mind:
		var near := distance(demon.mind.target) < CLOSE + (0.3 if weapon == "club" else 0.0); lead_with("club" if near else "gun")
	var p := armed ^ 1
	if weapon != "gun" or not more.has(p) or more[p].weapon != "gun": return
	var aiming: bool = demon.body.arm_state().aiming; demon.body.lead(p)
	if aiming: demon.body.aim_at(demon.to_local(_mark), false)
	elif demon.body.arm_state().aiming: demon.body.rest_arms()
	if _partner_at > 0.0 and t >= _partner_at:
		_partner_at = 0.0; var s := demon.body.arm_state()
		if s.aiming and s.aim_error < GUNS[more[p].kind].care + 3.0 and not demon.dead: _shots[p] = _shots.get(p, 0) + 1; demon.body.fire(GUNS[more[p].kind].kick); fired.emit(demon.to_global(s.muzzle), (demon.global_basis * s.aim).normalized(), s.aim_error)
	demon.body.lead(armed)
func _reload(t: float) -> void:      # this pair has shot itself empty: the other one goes on
	if more.is_empty() or _shots.get(armed, 0) < ROUNDS or _left > 0: return
	_partner_at = 0.0
	for h in [armed, armed ^ 1]: _shots[h] = 0; _full[h] = t + RELOAD
	for h in [armed ^ 2, armed ^ 3]: if more.has(h) and more[h].weapon == "gun" and t >= _full.get(h, 0.0): take_over(h); return
func forget() -> void: release(); Mind.renew(self, _new)

## The blows of one kind of body. Those the coach has taught it (tune/blows.cpp) are used once three in four land hard: of the file on this PC and the one that came with the game, the better one. What a body has not learned itself it does as the human does. Its lower arms do the blows its plan gives them as the arms above them, and others once they have learned them.
static func book(body: String) -> Dictionary:
	if books.has(body): return books[body]
	var root := ProjectSettings.globalize_path("res://"); var human := body == "res://data"
	var mine := root + "../gaits" if human else root + "../coach/bodies/" + body.get_file() + "/gaits"
	var plan := BodyPlan.of(body); var b: Dictionary = {upper = JSON.parse_string(FileAccess.get_file_as_string("res://data/attacks.json")), lower = {}} if human else {upper = book("res://data").upper.duplicate(true), lower = {}}
	for a: String in LESSONS:
		var best := taught([body + "/gaits/" + LESSONS[a] + ".txt", mine + "/" + LESSONS[a] + ".txt"])
		if best.size(): b.upper[a].merge(best, true)
		if not plan.more_arms(): continue
		var low := taught([body + "/gaits/low_" + LESSONS[a] + ".txt", mine + "/low_" + LESSONS[a] + ".txt"])
		if low.size() or plan.arms_for(a).any(func(i: int) -> bool: return i > 1): b.lower[a] = b.upper[a].duplicate(true); b.lower[a].merge(low, true)
	books[body] = b; return b
const LESSONS := {swipe = "rake", overhead = "overhead", backhand = "backhand", jab = "jab", club = "club"}      # blow: the lesson that teaches it
static func taught(files: Array) -> Dictionary:
	var best := {}; var most := 0.75
	for f: String in files:
		if not FileAccess.file_exists(f): continue
		var good := 0.0
		for l in FileAccess.get_file_as_string(f).split("\n"):
			if l.begins_with("arrived "): var w := l.split(" "); good = float(w[1]) / maxf(1.0, float(w[3]))
			if l.begins_with("json ") and good > most:
				var m = JSON.parse_string(l.substr(5)); if m: most = good; best = {keys = m.keys, strong = m.strong, fast = m.fast, strike = 2, learned = true}
	return best
func can_do() -> Dictionary: return demon.mind.can if demon.mind and demon.mind.can.size() else demon.can()

## Is this attack possible now, with what the body has left? side 0 = right, 1 = left; empty-handed the lower arm of that side will do as well. With a weapon: the hand that holds it.
func able(attack: String, side: int) -> bool: return _fit(attack, side) or side < 2 and weapon == "bare" and low_attacks.has(attack) and _fit(attack, side + 2)
func _fit(attack: String, side: int) -> bool:
	var a: Dictionary = attacks[attack]; var c := can_do(); var z: String = demon.plan.hands[side]
	if a.get("weapon", "bare") != "bare" and (weapon != a.weapon or demon.body.arm_state().weapon_side != side): return false
	for k in a.needs: if c.get(k + z, 0.0) < a.needs[k]: return false
	return true

func reach(attack: String) -> float: return attacks[attack].range

func start(attack: String, which: int, at: Vector3, pace := 1.0) -> bool:
	if demon.body.is_limp() or doing != "": return false
	side = which; doing = attack; _told = false; demon.eyes.attack(); demon.face.strain(1.0, 1.1); var low := which < 2 and weapon == "bare" and low_attacks.has(attack) and _fit(attack, which + 2) and (randf() < 0.5 or not _fit(attack, which))
	blow = low_attacks[attack] if low or which > 1 and low_attacks.has(attack) else attacks[attack]; demon.body.strike(blow, which + 2 if low else which, demon.to_local(at), pace); return true

## Reach for a place with a free hand and hang on to it. The arm is posed by the walk (Menace.Gait); once the hand is there, it pulls.
## With a body to hold (Mind.you.body) it takes the nearest part of it and goes where that goes.
var _pull_v := Vector3.ZERO; var _hand_was := Vector3.ZERO; var _hand_t := 0.0; var grip_on := ""; var low := false; var chew := 0.0; var passed := 0.0; var _watched := 0.0      # body time since the last watch (s): how long a push has to last
func seize(which: int, at: Vector3) -> void:
	var c := can_do(); var z := "_r" if which == 0 else "_l"; if c["reach" + z] < 0.35 or c["grip" + z] < 0.3: release(); return
	if holding and grip_side == which: return
	grip_side = which; grip_at = at; low = false; holding = false; _grip_until = demon.body.status().time + 3.0; var y := _body_of_you(); grip_on = y.nearest(at, ["shoulder_r", "shoulder_l", "arm_r", "arm_l", "collar"]) if y else ""

## From the floor: the hand that has just closed on your ankle stays there.
func hang_low(which: int) -> void:
	var y := _body_of_you(); if y == null: return
	grip_side = which; low = true; holding = true; _grip_until = demon.body.status().time + 9.0; var hand := demon.to_global(demon.body.hand_pose(which).origin); grip_on = y.nearest(hand, ["ankle_r", "ankle_l"]); grip_at = y.spot(grip_on); demon.body.cling(true); chew = demon.body.status().time + 1.2; held.emit(which)

func release() -> void:
	if low: demon.body.cling(false)
	grip_side = -1; holding = false; low = false

var _slid := -9.0      # when it went down and its hand slid down your leg
func _body_of_you() -> PlayerBody: return demon.mind.yours if demon.mind and demon.mind.yours else Mind.you.get("body")
## You are solid: its chest, hips and head stop at yours.
func _bump() -> void:
	var y := _body_of_you()
	if y == null or demon.body.is_limp(): return
	if demon.mind and demon.body.status().time - demon.mind._rammed < 0.5:      # it has run into you: your weight takes the way off it
		for n in 2: demon.body.press(n, demon.global_basis.inverse() * (demon.mind._going * -SOAK).limit_length(500.0), passed)
	for q in [[0, 0.34], [1, 0.32], [2, 0.26]]:
		var at := demon.to_global(demon.body.lumps()[q[0]]); var off := at - y.axis(at.y); off.y = 0.0; var l := off.length()
		if l < q[1] and l > 0.01: demon.body.press(q[0], demon.global_basis.inverse() * (off / l * minf(260.0, (q[1] - l) * 2200.0)), passed)
const SOAK := 100.0; const SOAK_HAND := 240.0      # what your weight takes off one that has hold of you (N per m/s)
const ROOM := 0.5; const STIFF := 900.0      # and it keeps this far off you (m), pushed back this hard (N/m)
## Got you by running into you: the hand is already there.
func clinch() -> void:
	if grip_side < 0 or holding: return
	holding = true; _grip_until = demon.body.status().time + 3.5; held.emit(grip_side)

func _hang_on() -> void:
	if grip_side < 0: return
	var c := can_do(); var z := "_r" if grip_side == 0 else "_l"; var t: float = demon.body.status().time
	if demon.dead or demon.body.is_limp() and not holding or not demon.body.is_limp() and low or t > _grip_until or c["grip" + z] < 0.25: release(); return
	if demon.body.is_limp() and not low: low = true; _grip_until = t + 5.0; chew = t + 9.0; _slid = t; grip_on = _body_of_you().nearest(demon.to_global(demon.body.position()), ["ankle_r", "ankle_l"]) if _body_of_you() else grip_on       # off its feet and still hanging on: you haul it along
	var y := _body_of_you(); if y and grip_on != "": grip_at = y.spot(grip_on)
	var hand := demon.to_global(demon.body.hand_pose(grip_side).origin)
	if not holding and y and not low: grip_on = y.nearest(hand, ["shoulder_r", "shoulder_l", "arm_r", "arm_l", "collar", "chest_r", "chest_l"]); grip_at = y.spot(grip_on)      # whatever its hand finds first
	var gap := grip_at - hand; var far := gap.length(); _pull_v = _pull_v.lerp((hand - _hand_was) / maxf(t - _hand_t, 0.005), 0.3) if t > _hand_t else _pull_v; _hand_was = hand; _hand_t = t
	if not holding:
		if far < 0.5: var own_ := (gap * 260.0 - _pull_v * 25.0).limit_length(55.0); var J := demon.global_basis.inverse(); demon.body.press(5 if grip_side == 0 else 6, J * own_, passed); demon.body.press(0, J * -own_, passed)      # reaches with all its arm has
		if far < 0.17: holding = true; _grip_until = t + 6.0; held.emit(grip_side)
	elif far < 1.1 and not low and demon.body.status().falling: pass            # going down: it does not let go of you for that
	elif far > (0.75 + 1.2 * maxf(0.0, 1.0 - (t - _slid)) if low else 0.68): release(); return
	if holding:
		var I := demon.global_basis.inverse(); var arm := 5 if grip_side == 0 else 6; var tug := gap * 900.0 - _pull_v * 60.0
		if low: demon.body.press(arm, I * (gap * 2200.0 - _pull_v * 90.0).limit_length(560.0), passed)                      # hauled along the floor
		else:   # its own arm does the holding, so what the hand is pulled with pushes back on its chest; only past arm's length does it get dragged
			var own := tug.limit_length(70.0); demon.body.press(arm, I * own, passed); demon.body.press(0, I * -own, passed)
			if far > 0.2: demon.body.press(0, I * (gap.normalized() * minf(90.0, (far - 0.2) * 320.0)), passed)
	if holding and not low and y and demon.mind and demon.pulling_up():      # came at you at a run and has hold of you: your weight takes the way off it
		var v := demon.mind._going - y.vel; v.y = 0.0; var away := demon.to_global(demon.body.position()) - demon.mind.target; away.y = 0.0; var l := maxf(away.length(), 0.05)
		demon.body.press(0, demon.global_basis.inverse() * (v * -SOAK_HAND + away / l * maxf(0.0, ROOM - l) * STIFF).limit_length(420.0), passed)
	if low and t > chew: chew = t + 1.4; struck.emit("grab", 1.0, grip_at); demon.face.bite(); demon.say("bite")

## Lunge with the head and snap the teeth shut. Needs no arms at all.
var _bite_at := 0.0
func bite() -> bool:
	if demon.body.is_limp() or doing != "" or not demon.face.alive: return false
	doing = "bite"; _told = false; _bite_at = demon.body.status().time; demon.eyes.attack(); demon.face.bite(); demon.say("growl"); return true

## 0..1: how far the lunge has got.
func lunge() -> float:
	if doing != "bite": return 0.0
	var t: float = demon.body.status().time - _bite_at; return smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.45, 0.95, t))

func teeth() -> void:   # they have come together
	if doing != "bite" or _told: return
	var by := demon.to_global(demon.body.bone_middle(demon.head_bone)).distance_to(demon.mind.target); _told = true; if by < 0.52: struck.emit("bite", 3.0, demon.mind.target)
	else: missed.emit("bite", by)

## Knocked out of an attack.
func keep_hold() -> void: doing = ""; demon.body.rest_arms()      # drops the blow, not the grip
func spoil() -> void: if doing != "": var d := doing; doing = ""; demon.body.rest_arms(); if not _told: missed.emit(d, 9.0)

func go(at: Vector3, stop_within := 0.6, speed := 0.0) -> void: var p := demon.to_local(at); p.y = 0.0; demon.body.walk_to(p, speed, stop_within)
func halt() -> void: demon.body.halt()
func distance(at: Vector3) -> float: var p := demon.to_local(at) - demon.body.position(); p.y = 0.0; return p.length()

func pick_up(side: int) -> void:
	var k := lost_kind
	if is_instance_valid(lost): lost.queue_free()
	lost = null; hold(k, side)

func hold(what: String, side := 0) -> void:
	release()
	for h: int in more: demon.body.lead(h); demon.body.drop_weapon(); more[h].prop.queue_free()
	more.clear(); _shots.clear(); _full.clear(); demon.body.lead(armed if demon.four_arms() else 0)
	for x in _litter: if is_instance_valid(x): x.queue_free()
	_litter.clear(); _from = Transform3D(); _pass = 0.0; if _prop: _from = _prop.transform; _pass = 1.0 if what in [weapon, kind] else 0.0; _prop.queue_free(); _prop = null
	demon.body.drop_weapon(); _left = 0; kind = what if GUNS.has(what) else "gun"; weapon = "gun" if GUNS.has(what) else what
	demon.body.lead(side)
	if weapon == "gun": demon.body.gun_shape(GUNS[kind].kg, GUNS[kind].fore, GUNS[kind].mouth)
	if what != "bare": armed = side; demon.body.hold_weapon(WEAPONS.find(weapon), side); _prop = _make(what); demon.add_child(_prop)

## Let go: the weapon falls as an ordinary object.
func let_go() -> void:
	if weapon == "bare" or _prop == null: return
	var b := RigidBody3D.new(); b.mass = 1.5; var s := CollisionShape3D.new(); var q := BoxShape3D.new(); q.size = Vector3(0.5, 0.06, 0.3) if weapon == "club" else Vector3(0.14, 0.05, 0.6) if kind != "gun" else Vector3(0.14, 0.04, 0.2); s.shape = q; b.add_child(s); demon.get_parent().add_child(b); b.global_transform = _prop.global_transform.orthonormalized(); _prop.reparent(b); _prop.transform = Transform3D.IDENTITY; _prop = null
	if is_instance_valid(lost):
		if more.is_empty() and _litter.is_empty(): lost.queue_free()
		else: _litter.append(lost)      # it drops several
	lost = b; lost_kind = kind if weapon == "gun" else weapon; demon.body.lead(armed); demon.body.drop_weapon(); weapon = "bare"; doing = ""
	if more.size(): _bring(more.keys()[0])      # and goes on with the next

## Shot out of its hand. Which bones count as the hand, and how the weapon flies off.
const HAND := ["lunate", "scaphoid", "pisiform", "triquetrum", "capitate", "trapezium", "trapezoid", "hamate", "firstmc", "secondmc", "thirdmc", "fourthmc", "fifthmc", "proximal", "distal", "2proxph", "3proxph", "4proxph", "5proxph", "midph2", "midph3", "midph4", "midph5", "distph2", "distph3", "distph4", "distph5"]
func disarmed_by(bone: int, dir: Vector3, much: float) -> bool:
	if weapon == "bare": return false
	var n: String = demon.body.bones()[bone].n; if not (n.ends_with("_r") or n.ends_with("_l")): return false
	var h := (2 if n.begins_with("low_") else 0) + (0 if n.ends_with("_r") else 1); if not holds(h) or not HAND.has(n.trim_prefix("low_").split("_")[0]): return false
	_hit_hand = h
	knocked(dir, much); return true
func knocked(dir: Vector3, much: float) -> void:
	lose_hand(_hit_hand if holds(_hit_hand) else armed); if is_instance_valid(lost): lost.linear_velocity = dir * clampf(much * 0.35, 1.5, 5.0) + Vector3(randf_range(-0.8, 0.8), 2.2, 0); lost.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))

## How far along this line the weapon itself is, or -1: you can shoot that out of its hand too.
func weapon_on(from: Vector3, dir: Vector3) -> float:
	if weapon == "bare" or _prop == null: return -1.0
	var best := _on(_prop, weapon, kind, from, dir); _hit_hand = armed
	for h: int in more: var at := _on(more[h].prop, more[h].weapon, more[h].kind, from, dir); if at > 0.0 and (best < 0.0 or at < best): best = at; _hit_hand = h
	return best
static func _on(prop: Node3D, weapon: String, kind: String, from: Vector3, dir: Vector3) -> float:
	var x := prop.global_transform; var ax := Vector3(0.85, 0, 0.5).normalized(); var long: bool = GUNS[kind].fore > 0.0; var a := x * (ax * -0.08 if weapon == "club" else Vector3(0.09, 0, -0.05) if long else Vector3(0.02, 0, 0.0)); var b := x * (ax * 0.55 if weapon == "club" else Vector3(-0.14, 0, 0.42) if long else Vector3(0.073, 0, 0.18))
	var p := Geometry3D.get_closest_points_between_segments(from, from + dir * 30.0, a, b); return from.distance_to(p[0]) if p[0].distance_to(p[1]) < (0.028 if weapon == "club" else 0.035) else -1.0

## Point the gun. Returns how far off it is, in degrees. Call every frame while aiming.
## Once it has turned on its feet to face you its arms settle 2 to 4 degrees low (standing as it started, they do not), and at 14 m that is 0.5 to 1 m under you.
## So it sees where the barrel points and holds that much higher (`over`). Says how far off the barrel is from `at`, in degrees.
const MOST_OVER := 0.1      # as a share of how far off you are: 6 degrees
var over := Vector3.ZERO; var over_at := -1.0
func aim(at: Vector3, both := true) -> float:
	demon.body.lead(armed if weapon != "bare" else 0); var t: float = demon.body.status().time; var s := demon.body.arm_state(); var off: float = s.aim_error
	if not s.aiming or t < over_at: over = Vector3.ZERO
	else:
		var from := demon.to_global(s.muzzle); var far := from.distance_to(at); var way := (at - from) / maxf(far, 0.01); var miss: Vector3 = way - (demon.global_basis * s.aim).normalized(); off = rad_to_deg(2.0 * asin(minf(1.0, miss.length() * 0.5)))
		if off < 12.0: over = (over + miss * far * 1.5 * clampf(t - over_at, 0.0, 0.05)).limit_length(far * MOST_OVER)      # only once it is nearly there: not while the gun comes up
	over_at = t; _mark = at + over; demon.body.aim_at(demon.to_local(_mark), both and not more.has(armed ^ 1)); return off
func shoot() -> void:
	_left = GUNS[kind].burst; _next_shot = 0.0; _shots[armed] = _shots.get(armed, 0) + 1; _fire(); if _partner_at <= 0.0 and more.has(armed ^ 1): _partner_at = demon.body.status().time + 0.07
func _fire() -> void:   # one shot of a burst
	var g: Dictionary = GUNS[kind]; var s := demon.body.arm_state(); _left -= 1; _next_shot = demon.body.status().time + g.gap; demon.body.fire(g.kick); fired.emit(demon.to_global(s.muzzle), (demon.global_basis * s.aim).normalized(), s.aim_error)
func lower() -> void:
	if more.is_empty(): demon.body.rest_arms()
	else: _rest_guns()

## Once a frame, after the physics has been collected.
func watch() -> void:
	if _prop:
		var w: int = demon.body.arm_state().weapon_side; _pass = maxf(0.0, _pass - 0.1); _prop.transform = demon.body.hand_pose(w).interpolate_with(_from, smoothstep(0.0, 1.0, _pass))
		if can_do().get("grip" + demon.plan.hands[w], 1.0) < 0.18: let_go()   # the hand simply can't hold it
	if more.size(): _others(demon.body.status().time); _reload(demon.body.status().time)
	if _left > 0 and demon.body.status().time >= _next_shot: if weapon == "gun" and not demon.dead: _fire()
	passed = Mind.since(_watched, demon.body.status().time); _watched = demon.body.status().time
	if passed > 0.0: _hang_on(); _bump()
	if doing == "": return
	if doing == "bite": if demon.body.is_limp() or demon.body.status().time - _bite_at > 1.0: doing = ""
	if doing in ["", "bite"]: return
	var s := demon.body.arm_state()
	if s.hit and not _told: _told = true; struck.emit(doing, s.hit_speed, demon.to_global(s.hit_at))
	if not s.busy or demon.body.is_limp(): var d := doing; doing = ""; _next_pipe(); if not _told: missed.emit(d, s.nearest)

func _next_pipe() -> void:      # the next hand round that has one
	if weapon == "club": for n: int in [1, 2, 3]: var h: int = (armed + n) % 4; if more.has(h) and more[h].weapon == "club" and _can_swing(h): take_over(h); return
func _can_swing(h: int) -> bool:
	var c := can_do()
	return attacks.club.needs.keys().all(func(k: String): return c.get(k + demon.plan.hands[h], 0.0) >= attacks.club.needs[k])

static func _make(what: String) -> Node3D:   # the hand frame has +X to the thumb, +Z along the fingers
	return DockPipe.make() if what == "club" else _gun(what)

## Your own guns, turned to lie in this hand, the long ones with a stock. Built once, while loading: it takes 0.15 s and makes shaders. After that each is a copy.
static var kept := {}
static func _gun(what: String) -> Node3D:
	if not kept.has(what):
		var first := _build_gun(what); for q in first.find_children("*", "", true, false): q.owner = first
		var p := PackedScene.new(); p.pack(first); kept[what] = p; first.free()
	return kept[what].instantiate()
static func _build_gun(what: String) -> Node3D:
	var long: bool = GUNS[what].fore > 0.0; var which := Guns.named(GUNS[what].look); var f := FirstPerson.new(); var g: Node3D = f._guns[which].duplicate()
	var mag: Node3D = f._mags[Guns.ALL[which].works].duplicate(); g.add_child(mag); mag.visible = true
	f.free(); var root := Node3D.new(); var n := Node3D.new(); root.add_child(n); n.rotation.y = -PI / 6.0 if long else 0.0; n.add_child(g); g.visible = true; var k := 1.3 if long else 1.0      # a long gun's grip leans 30 degrees from the barrel (Arms::tilt)
	g.transform = Transform3D(Basis(Vector3(0, k, 0), Vector3(k, 0, 0), Vector3(0, 0, -k)), Vector3(0.045 * k, 0, 0.018 * k - (0.03 if long else 0.01))); var plain := Shader.new(); plain.code = (load("res://player/surface.gdshader") as Shader).code.replace("Z_CLIP_SCALE = 0.5;", "")
	for m in g.find_children("*", "MeshInstance3D", true, false): m.layers = 1; m.visible = true; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; var q: ShaderMaterial = m.material_override.duplicate(); q.shader = plain; m.material_override = q
	if not long: return root
	var black := StandardMaterial3D.new(); black.albedo_color = Color(0.03, 0.03, 0.032); black.roughness = 0.6
	for b in [[Vector3(0.022, 0.02, 0.2), Vector3(0.075, 0, -0.16)], [Vector3(0.12, 0.03, 0.05), Vector3(0.04, 0, -0.275)]]: var o := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = b[0]; x.material = black; o.mesh = x; o.position = b[1]; n.add_child(o)
	return root
