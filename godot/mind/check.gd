class_name Check
extends ConditionLeaf
## One yes-or-no question about the demon. With no question of its own it asks the move that comes after it whether this is the moment;
## a body that never learned that move need not ask.

@export_enum("dead", "down") var question := ""
var _next: Do

func tick(actor: Node, board: Blackboard) -> int: return SUCCESS if _yes(actor, board) else FAILURE

func _yes(d: DemonView, board: Blackboard) -> bool:
	match question:
		"dead": return d.dead
		"down":
			if d.body.is_limp() or d.body.crawl_state().doing != "off": d.mind.steady_at = d.body.status().time + 1.6
			return d.body.status().time < d.mind.steady_at                 # and for a moment after it has got up
	if _next == null: _next = move()
	return d.plan.knows(_next.what) and _next.fits(d, board, board.get_value("can", {}))

## The move after it, or the first of several.
func move() -> Do:
	var n := get_parent().get_child(get_index() + 1)
	while not n is Do: n = n.get_child(0)
	return n
