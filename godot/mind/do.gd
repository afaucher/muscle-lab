class_name Do
extends ActionLeaf
## One thing to do. Each reports what really happened: a blow that misses or a walk that ends in a fall has FAILED, and the tree chooses again.
## To add a move: a script in mind/moves that extends this one, and its place in mind.tscn, after a Check if it doesn't always fit.

var what := ""          # its name, for the body plans, the tests and the logs
var aims := false       # its eyes narrow as it takes aim
var strain := 0.0       # how much of the effort shows on its face
var began := 0.0        # on the body's clock

## Is this the moment for it?
func fits(_d: DemonView, _board: Blackboard, _can: Dictionary) -> bool: return true
## Once, as it starts.
func _begin(_d: DemonView, _board: Blackboard) -> void: pass
## Every tick, at t on the body's clock.
func _do(_d: DemonView, _t: float, _board: Blackboard) -> int: return FAILURE
## When it is done, or something else takes over.
func _end(_d: DemonView) -> void: pass

func before_run(actor: Node, board: Blackboard) -> void: var d: DemonView = actor; began = d.body.status().time; _begin(d, board); d.mind.now = what; d.mind.move = self
func after_run(actor: Node, _b: Blackboard) -> void: _end(actor)
func interrupt(actor: Node, board: Blackboard) -> void: after_run(actor, board); super(actor, board)
func tick(actor: Node, board: Blackboard) -> int: var d: DemonView = actor; return _do(d, d.body.status().time, board) if d.plan.knows(what) else FAILURE
