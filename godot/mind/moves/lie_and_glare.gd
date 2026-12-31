extends Do
## Nothing it can do from here: it lies there and looks at you, then sees whether anything has changed.

func _init() -> void: what = "lie and glare"

func _do(_d: DemonView, t: float, _board: Blackboard) -> int: return RUNNING if t - began < 1.5 else SUCCESS
