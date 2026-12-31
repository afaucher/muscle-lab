extends Do
## On its feet to you, or to its place among the others round you.
var last_gain := 0.0; var lately := -1

func _init() -> void: what = "walk up"

func fits(d: DemonView, board: Blackboard, can: Dictionary) -> bool:
	if d.pulling_up(): return true
	var m := d.mind; var spot := Crowd.turn(d, m.others, m.target, m.stand_off())
	return d.fighter.distance(spot.at) > spot.near + (0.05 if d.body.walking().phase != "stand" else 0.2) and board.get_value("strong_leg", 0.0) > m.nature.walk_on and not d.body.walking().lame and (d.body.walking().limp != "" or (d.plan.weakest(can, "step", d.plan.legs) > 0.05 and board.get_value("weak_leg", 0.0) > m.nature.bad_leg))

func _begin(_d: DemonView, _board: Blackboard) -> void: last_gain = began
func _end(d: DemonView) -> void: if not d.body.is_limp() and not d.pulling_up(): d.fighter.halt()

func _do(d: DemonView, t: float, _board: Blackboard) -> int:
	var f := d.fighter; var m := d.mind
	if d.body.is_limp(): return FAILURE
	var spot := Crowd.turn(d, m.others, m.target, m.stand_off()); var near: float = spot.near; var far: float = f.distance(spot.at)
	if far < near + 0.05: return RUNNING if d.pulling_up() else SUCCESS
	if d.pulling_up() and not d.body.walking().running: last_gain = t; return RUNNING      # just come to a stand: no steps yet
	var next := m.via(spot.at); var by := Crowd.way(d, m.others, next); f.go(by, near if next == spot.at else 0.15, 0.0 if d.manner.hurry or d.manner.stride == 1.0 else -d.manner.stride)
	if d.body.walking().steps != lately: lately = d.body.walking().steps; last_gain = t
	return RUNNING if t - last_gain < 5.0 else FAILURE     # getting nowhere
