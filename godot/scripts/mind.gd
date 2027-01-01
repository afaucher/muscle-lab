class_name Mind
extends Node
## One demon's behaviour: a Beehave tree (mind/mind.tscn) plus its nature. The tree never looks at muscles, only at what the body can still do.

signal screamed

## How it is, as numbers. Everything that differs between temperaments is here: to add one, add a line.
## comes: how often one walks in (0: only by turning into it). hide: how much of its flesh it will lose before it looks for cover. shy: how long your sights stay on it before it does so anyway (s).
## walk_on: strength its better leg needs before it will walk. bad_leg: how weak the other leg may be. care: how steady (degrees) before it fires. pace: how quick its blows are.
## stare: how long your sights stay on it before it stops running (s). unseen: it runs when you look this far away from it (degrees). rallies: a scream sets it running.
## stops: it stops in front of you, and at corners; if not, it runs into you. runs: how many of its rushes are at a full run. duck: how soon it jerks its head out of your sights (s). wild: how much it throws itself about.
const NATURES := {
	reckless = {comes = 1, hide = 9.0, shy = INF, walk_on = 0.3, bad_leg = 0.02, care = 6.0, pace = 1.12, stare = INF, unseen = INF, rallies = true, stops = true, runs = 0.8, duck = 0.45, wild = 1.0, likes = {overhead = 2.0, swipe = 1.5, club = 2.0}},
	steady = {comes = 2, hide = 0.12, shy = INF, walk_on = 0.4, bad_leg = 0.15, care = 3.0, pace = 1.0, stare = 0.9, unseen = INF, rallies = true, stops = true, runs = 0.5, duck = 0.28, wild = 0.85, likes = {swipe = 1.4, jab = 1.2}},      # only a gun held on it makes it slow down
	cautious = {comes = 1, hide = 0.04, shy = 0.7, walk_on = 0.55, bad_leg = 0.35, care = 1.8, pace = 0.95, stare = 0.0, unseen = 14.0, rallies = false, stops = true, runs = 0.3, duck = 0.16, wild = 0.65, likes = {jab = 2.0, backhand = 1.3}},
	furious = {comes = 0, hide = 99.0, shy = INF, walk_on = 0.25, bad_leg = 0.02, care = 8.0, pace = 1.3, stare = INF, unseen = INF, rallies = true, stops = false, runs = 0.95, duck = 0.12, wild = 0.6, likes = {overhead = 2.2, swipe = 1.8, club = 2.5}}}      # one of its two heads is gone
## The ones that walk in, each as many times as it comes.
static func arrivals() -> Array:
	var r := []
	for n in NATURES: for i in NATURES[n].comes: r.append(n)
	return r
var nature: Dictionary = NATURES.steady
var nature_name := "steady":
	set(n): nature_name = n; nature = NATURES[n]

var demon: DemonView; var falls := 0; var steady_at := 0.0; var grab_after := 0.0; var threat := 0.0; var up_after := 0.0; var last_blow := ""; var last_spot := -1; var walk_to_shoot := 14.0; var sees := true; var flushed := false; var others := []; var covers := []; var hide_after := 0.0; var target := Vector3.ZERO; var feet := Vector3.ZERO;
var shaken := -9.0      # until then it only reels
var no_shot_until := 0.0; var tree: BeehaveTree; var now := ""; var move: Do; var can := {};   # what it believes it can do
var trail := []; var _pick := {}; var _until := 0.0

func _init(d: DemonView, kind := "steady") -> void:
	if OS.has_environment("NATURE"): kind = OS.get_environment("NATURE")   # for tests
	demon = d; nature_name = kind; tree = load("res://mind/mind.tscn").instantiate(); tree.process_thread = BeehaveTree.ProcessThread.MANUAL; tree.actor = d; add_child(tree); _new = as_new(self, ["demon", "tree", "nature", "nature_name", "yours"])

## Seconds the body has lived since `was`: what to count time with. Frames come at any rate, and in slow motion they are not seconds at all.
static func since(was: float, now_: float) -> float: return clampf(now_ - was, 0.0, 0.05)
var passed := 0.0; var _thought := 0.0      # since the last thought (s), and when that was
func think() -> void:   # only while the body's physics is idle
	passed = since(_thought, demon.body.status().time); _thought = demon.body.status().time
	if demon.body.walking().phase == "stand": demon.settled += passed
	else: demon.settled = 0.0
	if demon.body.walking().steps > 6: falls = 0   # walking again: it may try getting up afresh next time
	demon.body.look_at_point(demon.to_local(target), 0.0 if demon.dead else 1.0); _mouth(); if demon.body.status().time < shaken and not demon.dead: threat = 0.0; demon.fighter.spoil(); demon.fighter.halt(); return
	if not demon.body.walking().running: catching = false
	demon.body.charge(not nature.stops or catching); demon.manner.fast = wants_run(); _dodge(demon.body.status().time); threat = 0.0; _ram(); run_in(demon.fighter.distance(target)); step_in(demon.fighter.distance(target)); var was := now; tree.tick(); if now != was: trail.push_front(now); if trail.size() > 6: trail.pop_back()

var _cry := 0.0
func _call() -> void:   # a scream, and the ones near enough take it up
	demon.say("scream"); var at := demon.to_global(demon.body.position())
	for o in others: if o != demon and not o.dead and o.to_global(o.body.position()).distance_to(at) < 7.0: o.mind.heard = o.body.status().time
## Within reach of you it saves its breath, unless it has just hit you.
func hushed() -> bool: return demon.fighter.distance(target) < 1.5 and demon.body.status().time - demon.fighter.landed_at > 1.5
func _mouth() -> void:   # teeth bared as it closes in, and a scream now and then
	var t: float = demon.body.status().time; demon.face.snarl(clampf((3.0 - demon.fighter.distance(target)) / 2.0, 0.1, 1.0)); demon.eyes.aiming = move != null and move.aims
	if move and move.strain > 0.0: demon.face.strain(move.strain)
	if _cry == 0.0: _cry = t + randf_range(0.5, 5.0)
	if t > _cry and demon.fighter.doing == "": _cry = t + randf_range(6.0, 14.0); _call() if randf() < 0.45 and not hushed() else demon.say("growl")

## The next corner on the way to somewhere, or the place itself. Worked out again now and then, not every moment, so it walks in straight stretches.
var _corners := []; var _path_at := -9.0; var _path_to := Vector3.INF
func via(goal: Vector3) -> Vector3:
	var t: float = demon.body.status().time; var at := demon.to_global(demon.body.position()); at.y = 0.0
	if t < _path_at or t - _path_at > 4.0 or goal.distance_to(_path_to) > 0.6: _path_at = t; _path_to = goal; _corners = Crowd.path(at, goal)
	while _corners.size() and Vector2(_corners[0].x - at.x, _corners[0].z - at.z).length() < 0.5: _corners.pop_front()
	if _corners.size(): return _corners[0]
	# nobody walks straight down a gun barrel: it comes at you in a weaving line, from the side it likes
	var gap := goal - at; gap.y = 0.0; var far := gap.length(); if t > _tack_at: _tack_at = t + randf_range(1.1, 2.4); _tack = -signf(_tack) * randf_range(0.5, 1.0) if _tack != 0.0 else randf_range(-1.0, 1.0)
	var wide := (0.0 if demon.manner.hurry else weave) * _tack * clampf((far - 2.0) * 0.4, 0.0, 0.8)
	if absf(wide) < 0.05: return goal
	var on := at + gap * minf(1.0, 1.8 / far) + Vector3(-gap.z, 0, gap.x) / far * wide; return on if absf(on.x) < 4.6 and Crowd.open(at, on) else goal

## Heads that move are hard to hit. It sways as it comes, and when it sees your sights settle on its head it jerks it out of the way, if there is muscle left to do it.
var weave := 1.0; var _tack := 0.0; var _tack_at := 0.0; var bob := 0.0; var duck := 0.0; var _duck_to := 0.0; var _duck_end := 0.0; var _duck_next := 0.0; var _aimed_for := 0.0; var _sway := randf_range(0.75, 1.25)
func _dodge(t: float) -> void:
	if you.is_empty() or demon.dead: duck = 0.0; bob = 0.0; return
	var h: Vector3 = demon.to_global(demon.body.crawl_state().head); var to: Vector3 = h - you.eye; var miss: float = (to - (you.look as Vector3) * to.dot(you.look)).length()
	_aimed_for = _aimed_for + passed if miss < 0.2 else 0.0
	if _aimed_for > nature.duck and t > _duck_next: _duck_to = [-1.0, 1.0].pick_random(); _duck_end = t + randf_range(0.35, 0.7); _duck_next = _duck_end + randf_range(0.25, 0.9)
	duck = move_toward(duck, _duck_to if t < _duck_end else 0.0, passed * 7.0)
	bob = sin(t * 4.3 * _sway + _sway * 40.0) * 0.6 + sin(t * 2.6 * _sway) * 0.4

## It can't stop from a run, but you are in the way: it slams into you, and that stops it.
signal rammed(speed: float)
var _at := Vector3.INF; var _then := 0.0; var _pace := 0.0; var _going := Vector3.ZERO; var _rammed := -9.0
func _ram() -> void:
	var t: float = demon.body.status().time; var at := demon.to_global(demon.body.position()); at.y = 0.0; var on := Vector3(target.x, 0, target.z); var dt := t - _then
	if _at == Vector3.INF or dt > 0.3 or dt < 0.0: _pace = 0.0; _going = Vector3.ZERO
	elif dt > 0.0: _pace = lerpf(_pace, (_at.distance_to(on) - at.distance_to(on)) / dt, 1.0 - exp(-9.0 * dt)); _going = _going.lerp((at - _at) / dt, 1.0 - exp(-16.0 * dt))
	_at = at; _then = t
	if demon.dead or demon.body.is_limp() or _pace < 0.9 or at.distance_to(on) > RAM or t - _rammed < 3.0: return
	_rammed = t; rammed.emit(_pace); demon.say("growl")
	if demon.fighter.weapon == "bare" and demon.fighter.doing == "":      # and takes hold of you with whichever hand is nearer
		var which := 0 if demon.to_local(on).x - demon.to_local(at).x < 0.0 else 1; demon.fighter.seize(which, hold_point(which)); demon.fighter.clinch()
const RAM := 0.62      # chest to chest

## Does it come to a stand in front of you when it has run at you? Not in a fury: that one runs into you.
func stops() -> bool: return nature.stops and demon.body.knows("stop")

## Nothing between it and you, and already facing you: it can come at a run.
func clear_run() -> bool:
	var to := target
	if _corners.size():      # only a furious one runs at a corner
		if nature.stops or demon.fighter.distance(_corners[0]) < (0.9 if demon.manner.hurry else 1.7): return false
		to = _corners[0]
	if demon.manner.hurry and demon.body.walking().running and stops() and _path_to != Vector3.INF and absf(demon.body.off_heading(demon.to_local(to))) < 1.3: return true      # it knows how to stop: that is part of the run
	return _path_to != Vector3.INF and demon.fighter.distance(target) > (0.9 if demon.body.walking().running else 1.4 if demon.manner.hurry else 2.0) and absf(demon.body.off_heading(demon.to_local(to))) < (0.95 if demon.manner.hurry else 0.5)

## What it knows about you: {eye, look, busy (reloading or empty), held (who has hold of you), moving}. Set by the game.
static var you := {}; var yours: PlayerBody = null      # tests give each demon a person of its own
var eyed := 0.0; var heard := -9.0; var _go := false; var _go_since := -9.0
## When does it run? The bold ones whenever the way is clear. Most unless your sights stay on them. The careful ones when you look elsewhere, can't shoot, or someone has hold of you.
func wants_run() -> bool:
	if you.is_empty(): return demon.manner.fast
	var t: float = demon.body.status().time; var at := demon.to_global(demon.body.position()); var off: float = rad_to_deg((you.look as Vector3).angle_to(at + Vector3.UP * 0.3 - you.eye))
	if off < 6.0: eyed = minf(eyed + passed, 2.0)
	else: eyed = maxf(0.0, eyed - 1.9 * passed)
	var hers: bool = you.held != null and you.held != demon; var go: bool = eyed < nature.stare or off > nature.unseen or you.busy or hers or nature.rallies and t - heard < 5.0
	if go != _go and t - _go_since > 0.9: _go = go; _go_since = t
	return _go and demon.fighter.weapon != "gun" and demon.body.knows("rush")

func no_arms() -> bool: return not demon.plan.can_strike(can)
func floor_distance() -> float: return to_floor(feet)
## Where something on the floor is, against the way it lies: + is to its left, in radians. Its nearer usable hand can get at anything ahead or beside it.
func aside(at: Vector3) -> float:
	var c: Dictionary = demon.body.crawl_state(); var h: Vector3 = demon.to_global(c.head); var t: Vector3 = demon.to_global(demon.body.bone_middle(demon._bone("torso"))); var f := h - t; var g := at - t; return Vector2(f.z, f.x).angle_to(Vector2(g.z, g.x))
func near_hand(at: Vector3) -> int:   # the usable hand on that side, or the other one if it lies ahead
	var a := aside(at); var first := 1 if a > 0.0 else 0; var ok := func(s: int) -> bool: var z := "_r" if s == 0 else "_l"; return can.get("reach" + z, 0.0) > 0.35 and can.get("grip" + z, 0.0) > 0.3
	if absf(a) < 1.6 and ok.call(first): return first
	return 1 - first if absf(a) < 0.45 and ok.call(1 - first) else -1
func to_floor(at: Vector3) -> float: var h: Vector3 = demon.to_global(demon.body.crawl_state().head); h.y = 0.0; at.y = 0.0; return h.distance_to(at)
func spare_hand() -> int:   # the better hand that can still hold something, or -1
	var r := minf(can.get("reach_r", 0.0), can.get("grip_r", 0.0)); var l := minf(can.get("reach_l", 0.0), can.get("grip_l", 0.0)); return -1 if maxf(r, l) < 0.3 else (0 if r >= l else 1)
func nearest_cover() -> Variant:
	var best = null
	for c in covers: if best == null or demon.fighter.distance(c) < demon.fighter.distance(best): best = c
	return best
func legs_good() -> bool: return demon.plan.can_rise(can)
func can_drag() -> bool: return demon.plan.can_drag(can)

## Where the next blow goes: face, neck, either shoulder, chest. Never the same place twice running.
const SPOTS := [Vector3(0, 0.05, 0), Vector3(0.05, -0.09, 0), Vector3(-0.17, -0.16, 0), Vector3(0.17, -0.16, 0), Vector3(0, -0.24, 0), Vector3(-0.08, 0.02, 0), Vector3(0.08, 0.02, 0)]
func aim_point() -> Vector3:
	var from := demon.to_global(demon.body.position()); from.y = target.y; var dir := (target - from).normalized(); var i := randi() % SPOTS.size(); if i == last_spot: i = (i + 1) % SPOTS.size()
	last_spot = i; var o: Vector3 = SPOTS[i]; return target - dir * 0.12 + Vector3(-dir.z, 0, dir.x) * o.x + Vector3.UP * o.y
## Where a hand takes hold of you: your collar or shoulder on that side.
func hold_point(side: int) -> Vector3:
	var from := demon.to_global(demon.body.position()); from.y = target.y; var dir := (target - from).normalized(); return target - dir * 0.13 + Vector3(-dir.z, 0, dir.x) * (0.14 if side == 0 else -0.14) - Vector3.UP * 0.2
func stand_off() -> float: return 0.42 if no_arms() and demon.fighter.weapon == "bare" else 0.72 if demon.fighter.weapon == "club" else 0.5

## The best blow this body can still manage from here: what it is able to do, weighted by its nature. Kept for a moment so it doesn't flicker.
func choose_attack(far: float) -> Dictionary:
	var t: float = demon.body.status().time; if t < _until and _pick.size(): return _pick
	var best := {}; var top := 0.0
	for a in demon.fighter.attacks:
		if (a == "grab") != (far < 0.5) or a == "brace" or far > demon.fighter.reach(a) + (-0.18 if a == "club" and demon.settled < 1.2 else 0.02): continue
		if demon.fighter.weapon == "club" and a != "club": continue
		if OS.has_environment("ATT") and a != OS.get_environment("ATT"): continue
		for side: int in [demon.fighter.armed] if demon.fighter.weapon == "club" else [0, 1]:
			if not demon.fighter.able(a, side): continue
			var z: String = demon.plan.hands[side]; var s: float = nature.likes.get(a, 1.0) * (1.0 if a in ["club", "grab"] or demon.fighter.attacks[a].has("learned") else 0.3) * (0.3 + 0.7 * minf(can["swing" + z], can["reach" + z])) * randf_range(0.5, 1.0) * (0.35 if a == last_blow else 1.0); if s > top: top = s; best = {name = a, side = side}
	if far < 0.66 and demon.fighter.weapon == "bare" and demon.face.alive and (best.is_empty() or demon.fighter.holding and randf() < 0.35): best = {name = "bite", side = 0}     # teeth: when the arms are gone, or once it has hold of you
	_pick = best; _until = t + 0.6; if best.size(): last_blow = best.name
	return best

## At a run it does not wait until it stands. It keeps coming, one hand goes out for your shoulder, and it stops itself on you (Fighter._hang_on);
## the other arm is drawn back on the way in, so that the blow lands as it gets to you. With a pipe there is only the blow.
var catching := false
func run_in(far: float) -> void:
	var f := demon.fighter; var w := demon.body.walking(); if demon.dead or demon.body.is_limp(): catching = false; return
	if f.weapon == "gun" or not stops(): catching = false; return
	if not (w.running or w.gathering) or far > 3.5 or absf(demon.body.off_heading(demon.to_local(target))) > 0.5: if not w.running: catching = false; return
	if f.weapon == "bare" and w.running and not f.holding and can_reach() >= 0:
		catching = far > LET_GO
		if far - _pace * 0.55 < 0.72 and f.grip_side < 0: var which := can_reach(); f.seize(which, hold_point(which))
	if f.doing != "" or _pace < 0.3 or f.holding: return
	var a := {}
	if f.weapon == "club": a = choose_attack(0.6)
	else:      # quick ones: there is no time for a long wind-up
		var other := 1 - (f.grip_side if f.grip_side >= 0 else can_reach()) if can_reach() >= 0 else 0
		if _blow == "": var r := randf(); _blow = "jab" if r < 0.65 else "backhand" if r < 0.88 else "overhead"
		for n in [_blow, "jab"]: if a.is_empty() and f.able(n, other): a = {name = n, side = other}
	if a.is_empty() or a.name in ["bite", "grab"]: return
	var blow: Dictionary = demon.fighter.attacks[a.name]; var when: float = blow.keys[int(blow.strike)][0] / nature.pace
	if far - _pace * when * 0.9 < float(blow.range) - 0.05: f.start(a.name, a.side if f.grip_side < 0 else 1 - f.grip_side, aim_point(), nature.pace); demon.body.run_in(); _blow = ""

## Walking up to you it does not stop, settle and only then draw back: the arm goes back during the last steps, so that the blow lands as it comes to a stand.
## GLIDE: how far it still comes on after the blow has begun (m).
const GLIDE := 0.25
func step_in(far: float) -> void:
	var f := demon.fighter; var w := demon.body.walking()
	if demon.dead or demon.body.is_limp() or f.weapon == "gun" or f.doing != "" or f.holding or f.grip_side >= 0 or demon.pulling_up() or w.phase == "stand" and not w.going: return
	if far > 1.08 + GLIDE or far < 0.5 or _pace < 0.1 or absf(demon.body.off_heading(demon.to_local(target))) > 0.35: return
	if _step.is_empty() or not f.able(_step.name, _step.side):      # one choice for the whole approach, apart from what it would do standing where it is now
		var was := [_pick, _until]; _until = -1.0; _step = choose_attack(0.6); _pick = was[0]; _until = was[1]
		if _step.is_empty() or _step.name in ["bite", "grab"]: _step = {}; return
	var a := _step
	var blow: Dictionary = f.attacks[a.name]; var when: float = blow.keys[int(blow.strike)][0] / nature.pace
	if far - minf(_pace * when * 0.9, GLIDE) < float(blow.range) - 0.05: f.start(a.name, a.side, aim_point(), nature.pace); _step = {}
var _step := {}
const LET_GO := 1.4      # this close it stops running and starts stopping (m)
var _hand := -1; var _blow := ""
## Which hand goes out for you: whichever still can, and not always the same one.
func can_reach() -> int:
	if _hand < 0: _hand = randi() % 2
	for k in [_hand, 1 - _hand]: var z := "_r" if k == 0 else "_l"; if can.get("reach" + z, 0.0) >= 0.35 and can.get("grip" + z, 0.0) >= 0.3: return k
	return -1

func brace() -> void: if demon.fighter.doing == "" and demon.fighter.weapon == "bare": var side := 0 if demon.can().reach_r >= demon.can().reach_l else 1; demon.body.strike(demon.fighter.attacks.brace, side, Vector3.ZERO, 1.0)
## Everything it remembers goes back to how it was made: its moments are on the body's clock, which starts again at nought.
var _new := {}
func forget() -> void: renew(self, _new); tree.blackboard.erase_value("can"); tree.interrupt()
static func as_new(o: Object, but: Array) -> Dictionary:
	var r := {}
	for p in o.get_property_list(): if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name != "_new" and not p.name in but: r[p.name] = _own(o.get(p.name))
	return r
static func renew(o: Object, was: Dictionary) -> void: for k in was: o.set(k, _own(was[k]))
static func _own(v: Variant) -> Variant: return v.duplicate(true) if v is Array or v is Dictionary else v
