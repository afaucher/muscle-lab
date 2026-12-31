extends Do
## Neither hand can hold it.

func _init() -> void: what = "let go of weapon"

func _do(d: DemonView, _t: float, _board: Blackboard) -> int: d.fighter.let_go(); return SUCCESS
