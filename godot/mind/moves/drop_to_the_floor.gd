extends Do
## It can stand but not walk: go down and crawl.

func _init() -> void: what = "drop to the floor"

func fits(d: DemonView, board: Blackboard, _can: Dictionary) -> bool:
	var m := d.mind; return not d.body.is_limp() and not m.legs_good() and m.can_drag() and board.get_value("far", 0.0) > m.stand_off() + 0.2 and d.fighter.weapon != "gun"

func _do(d: DemonView, _t: float, _board: Blackboard) -> int: d.body.limp(true); return SUCCESS
