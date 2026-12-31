extends Do
## The arm that holds its weapon is no use any more: over to the other hand.

func _init() -> void: what = "switch hands"

func fits(d: DemonView, _board: Blackboard, can: Dictionary) -> bool:
	var f := d.fighter; if f.weapon == "bare": return false
	var z := "_r" if d.body.arm_state().weapon_side == 0 else "_l"; return can["reach" + z] < 0.25 or can["grip" + z] < 0.3 or (f.weapon == "club" and not f.able("club", d.body.arm_state().weapon_side))

func _do(d: DemonView, t: float, board: Blackboard) -> int:
	var f := d.fighter; var other: int = 1 - d.body.arm_state().weapon_side; var z := "_r" if other == 0 else "_l"; var can: Dictionary = board.get_value("can")
	if can["reach" + z] < 0.35 or can["grip" + z] < 0.3: return FAILURE
	if f.doing != "": return RUNNING
	if d.body.is_limp(): return FAILURE
	var a: Dictionary = d.body.arm_state()
	if a.apart < 0.2: f.hold(f.kind if f.weapon == "gun" else f.weapon, other); return SUCCESS       # that hand is on it already, or has got to it
	if not a.fetching: d.body.fetch()
	if t - began < 1.8: return RUNNING                      # it reaches over for it, tipping its shoulders to bring it closer
	d.body.rest_arms()
	f.let_go(); return FAILURE                              # it can't get to it: the weapon falls
