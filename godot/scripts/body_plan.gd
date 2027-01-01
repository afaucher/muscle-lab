class_name BodyPlan
extends RefCounted
## What a kind of body is made of and which things it has learned to do. The behaviour tree (mind/mind.tscn) is the same for every body:
## it asks general questions ("can it hold itself up?", "is a head still alive?") and this says which limbs count for the answer.
## A line of the tree whose move a body never learned is passed over; a plan that names no moves knows them all.
## Each body's folder says it in body.json (res://data for the human, res://bodies/<name> for the others). To add a creature: add its folder, and its moves. In the file:
##   name, heads; legs: how its legs end in DemonView.can()
##   hands, in the order of the arms in the physics: end: how it ends in can(); joints and side: what its joints' names begin and end with; cut: its number among the cuts; rises: it gets up on this one; blows: those of data/attacks.json it lands
##   half: the moves it has left once cut in two; moves: those it knows at all, left out if all of them
##   loads: what it can carry when it has a weapon for every hand, by name: one for each hand, "bare" for an empty one
##   lurch: share of the human's (1); a top-heavy body falls over its own: in full the Four-armed man fell in 2 walks of 4, at half in none; waves: how often one comes, 0 to 1, and from which hall on, and with what (weapons or loads, one picked at random; named twice it is twice as likely). Left out: never by itself
##   lessons: what coach.ps1 practises with it, of the lessons named there. Not used by the game itself

const HOME := "res://data"; const OTHERS := "res://bodies"
const FIELDS := ["name", "heads", "legs", "hands", "half", "moves", "loads", "lurch", "waves", "lessons"]
var folder := HOME; var name := ""; var legs: Array = []; var hands: Array = []; var heads := 1; var moves := {}; var arms: Array = []; var loads := {}; var lurch := 1.0; var waves := {}
## What the body can do, by the ending of the limb: {leg_r, step_r, reach_r, swing_r, grip_r, ...}, 0 to 1, as in DemonView.can().

static var _made := {}
static var human := of(HOME)
## Cut off at the waist: never on its feet, so nothing that needs standing.
static var half := of(HOME, true)
## One body, two heads: it can do all a man can, and killing one head is only half the work.
static var two := of(HOME, false, true)
static var half_two := of(HOME, true, true)

## The plan of the body in this folder: whole or cut in two, with its own heads or one more. Always the same object for the same answer.
static func of(at: String, cut := false, more := false) -> BodyPlan:
	var key := [at, cut, more]; if _made.has(key): return _made[key]
	var p := BodyPlan.new(); var q = JSON.parse_string(FileAccess.get_file_as_string(at + "/body.json")) if FileAccess.file_exists(at + "/body.json") else null
	if not q is Dictionary: push_error("%s/body.json is missing or not readable: taken for a human" % at); q = JSON.parse_string(FileAccess.get_file_as_string(HOME + "/body.json"))
	var known := [] if q.name == "human" else [q.name]
	if cut: known.append("half")
	if more: known.append("two-headed")
	p.folder = at; p.name = ", ".join(known) if known.size() else "human"; p.heads = int(q.heads) + int(more); p.arms = q.hands; p.hands = q.hands.map(func(h): return h.end); p.loads = q.get("loads", {}); p.lurch = q.get("lurch", 1.0); p.waves = q.get("waves", {})
	if not cut: p.legs = q.legs
	for m in q.half if cut else q.get("moves", []): p.moves[m] = true
	_made[key] = p; return p

## Every body the game has, the human first.
static func all() -> Array[BodyPlan]:
	var r: Array[BodyPlan] = [human]
	for n in DirAccess.get_directories_at(OTHERS): if FileAccess.file_exists("%s/%s/body.json" % [OTHERS, n]): r.append(of("%s/%s" % [OTHERS, n]))
	return r

## The arms (their numbers in the physics) that land this blow.
func arms_for(blow: String) -> Array: return range(arms.size()).filter(func(i): return blow in arms[i].blows)

## The number of the arm that this cut takes off, or -1.
func arm_of(cut: int) -> int:
	for i in arms.size(): if int(arms[i].cut) == cut: return i
	return -1
## It comes at you with more than one pair.
func more_arms() -> bool: return arms.size() > 2

func knows(move: String) -> bool: return moves.is_empty() or moves.has(move)

static func _all(can: Dictionary, what: String, limbs: Array) -> Array: return limbs.map(func(z): return can.get(what + z, 0.0))
func weakest(can: Dictionary, what: String, limbs: Array) -> float: return 0.0 if limbs.is_empty() else _all(can, what, limbs).min()
func strongest(can: Dictionary, what: String, limbs: Array) -> float: return 0.0 if limbs.is_empty() else _all(can, what, limbs).max()

## Good enough to get up on, with arms to push with.
func can_rise(can: Dictionary) -> bool: return weakest(can, "leg", legs) > 0.6 and weakest(can, "step", legs) > 0.4 and weakest(can, "reach", arms.filter(func(a): return a.rises).map(func(a): return a.end)) > 0.4 and can.get("upright", 1.0) > 0.6
func can_drag(can: Dictionary) -> bool: return strongest(can, "reach", hands) > 0.2
## How good its best arm is for hitting you: it has to get there and do something there.
func best_arm(can: Dictionary) -> float: return hands.reduce(func(best: float, z: String) -> float: return maxf(best, minf(can.get("reach" + z, 0.0), can.get("swing" + z, 0.0))), 0.0)
## An arm that can both get to you and do something there. One that nobody has measured doesn't count, unless none has been yet.
func can_strike(can: Dictionary) -> bool:
	var seen := hands.filter(func(z): return can.has("reach" + z) and can.has("swing" + z))
	return hands.size() > 0 if seen.is_empty() else seen.any(func(z): return minf(can["reach" + z], can["swing" + z]) >= 0.3)
