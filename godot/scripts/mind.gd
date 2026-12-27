class_name Mind
extends Node
## One demon's behaviour: a Beehave tree (mind/mind.tscn) plus its nature. The tree never looks at muscles, only at what the body can still do.

signal screamed

## How it is, as numbers. walk_on: strength its better leg needs before it will walk. bad_leg: how weak the other leg may be. hide: how much of its flesh it will lose before it looks for cover. care: how steady (degrees) before it fires.
const NATURES := {
	reckless = {hide = 9.0, walk_on = 0.3, bad_leg = 0.02, care = 6.0, pace = 1.12, likes = {overhead = 2.0, swipe = 1.5, club = 2.0}},
	steady = {hide = 0.12, walk_on = 0.4, bad_leg = 0.15, care = 3.0, pace = 1.0, likes = {swipe = 1.4, jab = 1.2}},
	cautious = {hide = 0.04, walk_on = 0.55, bad_leg = 0.35, care = 1.8, pace = 0.95, likes = {jab = 2.0, backhand = 1.3}}}

var demon: DemonView; var falls := 0; var steady_at := 0.0; var others := []; var covers := []; var hide_after := 0.0; var target := Vector3.ZERO; var feet := Vector3.ZERO; var nature: Dictionary = NATURES.steady; var nature_name := "steady"
var no_shot_until := 0.0; var tree: BeehaveTree; var now := ""; var can := {};   # what it believes it can do
var trail := []; var _pick := {}; var _until := 0.0

func _init(d: DemonView, kind := "steady") -> void:
	if OS.has_environment("NATURE"): kind = OS.get_environment("NATURE")   # for tests
	demon = d; nature_name = kind; nature = NATURES[kind]; tree = load("res://mind/mind.tscn").instantiate(); tree.process_thread = BeehaveTree.ProcessThread.MANUAL; tree.actor = d; add_child(tree)

func think() -> void:   # only while the body's physics is idle
	if demon.body.walking().phase == "stand": demon.settled += 0.016
	else: demon.settled = 0.0
	if demon.body.walking().steps > 6: falls = 0   # walking again: it may try getting up afresh next time
	var was := now; tree.tick(); if now != was: trail.push_front(now); if trail.size() > 6: trail.pop_back()

func floor_distance() -> float: return to_floor(feet)
func to_floor(at: Vector3) -> float: var h: Vector3 = demon.to_global(demon.body.crawl_state().head); h.y = 0.0; at.y = 0.0; return h.distance_to(at)
func spare_hand() -> int:   # the better hand that can still hold something, or -1
	var r := minf(can.get("reach_r", 0.0), can.get("grip_r", 0.0)); var l := minf(can.get("reach_l", 0.0), can.get("grip_l", 0.0)); return -1 if maxf(r, l) < 0.3 else (0 if r >= l else 1)
func nearest_cover() -> Variant:
	var best = null
	for c in covers: if best == null or demon.fighter.distance(c) < demon.fighter.distance(best): best = c
	return best
func legs_good() -> bool: return minf(can.get("leg_r", 0.0), can.get("leg_l", 0.0)) > 0.6 and minf(can.get("step_r", 0.0), can.get("step_l", 0.0)) > 0.4 and minf(can.get("reach_r", 0.0), can.get("reach_l", 0.0)) > 0.4 and can.get("upright", 1.0) > 0.6
func can_drag() -> bool: return maxf(can.get("reach_r", 0.0), can.get("reach_l", 0.0)) > 0.2

func aim_point() -> Vector3: var from := demon.to_global(demon.body.position()); from.y = target.y; return target - (target - from).normalized() * 0.12
func stand_off() -> float: return 0.93 if demon.fighter.weapon == "club" else 0.58

## The best blow this body can still manage from here: what it is able to do, weighted by its nature. Kept for a moment so it doesn't flicker.
func choose_attack(far: float) -> Dictionary:
	var t: float = demon.body.status().time; if t < _until and _pick.size(): return _pick
	var best := {}; var top := 0.0
	for a in Fighter.attacks:
		if (a == "grab") != (far < 0.5) or a == "brace" or far > demon.fighter.reach(a) + 0.1: continue
		if demon.fighter.weapon == "club" and a != "club": continue
		for side in 2:
			if not demon.fighter.able(a, side): continue
			var z := "_r" if side == 0 else "_l"; var s: float = nature.likes.get(a, 1.0) * (0.3 + 0.7 * minf(can["swing" + z], can["reach" + z])) * randf_range(0.5, 1.0); if s > top: top = s; best = {name = a, side = side}
	_pick = best; _until = t + 0.6; return best

func brace() -> void: if demon.fighter.doing == "" and demon.fighter.weapon == "bare": var side := 0 if demon.body.abilities().reach_r >= demon.body.abilities().reach_l else 1; demon.body.strike(Fighter.attacks.brace, side, Vector3.ZERO, 1.0)
func forget() -> void: now = ""; trail.clear(); _pick = {}; can = {}; no_shot_until = 0.0; hide_after = 0.0; falls = 0; steady_at = 0.0; tree.blackboard.erase_value("can"); tree.interrupt()
