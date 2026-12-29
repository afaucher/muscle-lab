class_name BodyPlan
extends RefCounted
## What a kind of body is made of and which things it has learned to do. The behaviour tree (mind/mind.tscn) is the same for every body:
## it asks general questions ("can it hold itself up?", "is a head still alive?") and this says which limbs count for the answer.
## A line of the tree whose move a body never learned is passed over. To add a creature: add a plan here, and its moves.

var name := ""; var legs: Array = []; var hands: Array = []; var heads := 1; var moves := {}
## What the body can do, by the ending of the limb: {leg_r, step_r, reach_r, swing_r, grip_r, ...}, 0 to 1, as in DemonView.can().

const ALL := ["stay down", "brace", "get up", "crawl", "grab at ankle", "lie and glare", "switch hands", "let go of weapon", "attack", "aim and fire", "walk up", "scream", "drop to the floor", "shoot from there", "pick it up", "get behind cover"]
static var human := make("human", ["_r", "_l"], ["_r", "_l"], 1, ALL)
## Cut off at the waist: never on its feet, so nothing that needs standing.
static var half := make("half", [], ["_r", "_l"], 1, ["stay down", "crawl", "grab at ankle", "lie and glare", "shoot from there", "pick it up"])

## One body, two heads: it can do all a man can, and killing one head is only half the work.
static var two := make("two-headed", ["_r", "_l"], ["_r", "_l"], 2, ALL)
static var half_two := make("half, two-headed", [], ["_r", "_l"], 2, half.moves.keys())

static func make(n: String, l: Array, h: Array, many: int, m: Array) -> BodyPlan:
	var p := BodyPlan.new(); p.name = n; p.legs = l; p.hands = h; p.heads = many
	for x in m: p.moves[x] = true
	return p

func knows(move: String) -> bool: return moves.has(move)

static func _all(can: Dictionary, what: String, limbs: Array) -> Array: return limbs.map(func(z): return can.get(what + z, 0.0))
func weakest(can: Dictionary, what: String, limbs: Array) -> float: return 0.0 if limbs.is_empty() else _all(can, what, limbs).min()
func strongest(can: Dictionary, what: String, limbs: Array) -> float: return 0.0 if limbs.is_empty() else _all(can, what, limbs).max()

## Good enough to get up on, with arms to push with.
func can_rise(can: Dictionary) -> bool: return weakest(can, "leg", legs) > 0.6 and weakest(can, "step", legs) > 0.4 and weakest(can, "reach", hands) > 0.4 and can.get("upright", 1.0) > 0.6
func can_drag(can: Dictionary) -> bool: return strongest(can, "reach", hands) > 0.2
## An arm that can both get to you and do something there.
func can_strike(can: Dictionary) -> bool: return hands.any(func(z): return minf(can.get("reach" + z, 1.0), can.get("swing" + z, 1.0)) >= 0.3)
