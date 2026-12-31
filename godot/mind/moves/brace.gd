extends Do
## Falling: it throws out an arm.

func _init() -> void: what = "brace"

func fits(d: DemonView, _board: Blackboard, _can: Dictionary) -> bool: return not d.body.is_limp() and d.body.status().falling

func _do(d: DemonView, _t: float, _board: Blackboard) -> int:
	d.mind.brace(); return RUNNING if d.body.status().falling else SUCCESS
