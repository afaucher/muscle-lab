extends Do
## Squares up to you and hits, with whatever this body can still do from here.
var landed := 0; var turning := false; var dragged := false; var grabbing_at := 0.0; var reach_with := 0

func _init() -> void: what = "attack"

func fits(d: DemonView, board: Blackboard, _can: Dictionary) -> bool:
	var f := d.fighter; return not (f.doing == "" and d.pulling_up()) and (f.doing != "" or (f.weapon != "gun" and d.mind.choose_attack(board.get_value("far", 99.0)).size() > 0))

func _begin(d: DemonView, _board: Blackboard) -> void:
	landed = 0; turning = false; grabbing_at = 0.0
	if not d.fighter.struck.is_connected(_hit): d.fighter.struck.connect(_hit)
func _hit(_a: String, _v: float, _at: Vector3) -> void: landed += 1

func _do(d: DemonView, t: float, board: Blackboard) -> int:
	var f := d.fighter; var m := d.mind
	if d.body.is_limp(): return FAILURE
	if f.doing == "bite": m.threat = 0.9; return RUNNING
	if f.holding and f.distance(m.target) > m.stand_off() + 0.14 and f._body_of_you() and f._body_of_you().vel.length() > 0.15:      # you are pulling away with it: it stumbles after you, still holding
		if f.doing != "": f.keep_hold()
		f.go(m.target, m.stand_off() - 0.05); began = t; turning = false; m.threat = 0.3; dragged = true; return RUNNING
	if dragged and d.body.walking().going and f.holding and f.distance(m.target) > m.stand_off() + 0.04: began = t; return RUNNING
	if dragged: dragged = false; f.halt(); began = t; return RUNNING
	if f.doing != "":
		var blow: Dictionary = Fighter.attacks[f.doing]; var when: float = blow.keys[maxi(0, int(blow.strike))][0]; m.threat = clampf(0.35 + 0.65 * d.body.arm_state().time * m.nature.pace / when, 0.0, 1.0) if d.body.arm_state().time * m.nature.pace < when + 0.05 else 0.0
		return RUNNING
	m.threat = 0.2
	if landed > 0: return SUCCESS
	if t - began > 0.4: return FAILURE                      # swung and missed
	if turning:                                             # squaring up to you first
		began = t
		if d.body.walking().going: return RUNNING
		turning = false
	if d.settled < 0.2 and not d.body.walking().limp in ["quads", "thigh", "leg"]: f.halt(); began = t; return RUNNING     # stop walking first
	if absf(d.body.off_heading(d.to_local(m.target))) > 0.35:                    # square up to you first
		d.body.turn_to(d.to_local(m.target)); turning = true; began = t; return RUNNING
	var a := m.choose_attack(board.get_value("far")); if a.is_empty(): return FAILURE
	if a.name == "bite": f.bite(); began = t; return RUNNING
	if f.weapon == "bare" and not f.holding and grabbing_at >= 0.0:      # one hand takes hold of you first, then the other one hits
		if grabbing_at == 0.0: grabbing_at = t; reach_with = 1 - a.side; f.seize(reach_with, m.hold_point(reach_with))
		if f.grip_side >= 0 and t - grabbing_at < 1.0: began = t; m.threat = 0.25; return RUNNING
		grabbing_at = -1.0; f.release()                      # didn't get you: hit anyway
	f.start(a.name, a.side if f.grip_side < 0 else 1 - f.grip_side, m.aim_point(), m.nature.pace)
	began = t; return RUNNING
