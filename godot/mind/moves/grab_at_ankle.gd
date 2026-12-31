extends Do
## From the floor, at your feet: a hand lashes out for your ankle.
var lashed := false; var with_hand := 0

func _init() -> void: what = "grab at ankle"; strain = 0.8

func fits(d: DemonView, board: Blackboard, _can: Dictionary) -> bool:
	var m := d.mind
	if d.body.status().time < m.grab_after or d.body.crawl_state().doing == "crawling" and absf(m.aside(m.feet)) > 1.3: return false      # out of that arm's sweep, or it has just missed: crawl round to you first
	return (not m.legs_good() or m.falls > 0) and d.body.crawl_state().doing in ["crawling", "grabbing"] and board.get_value("far", 99.0) < (1.05 if d.body.crawl_state().doing == "grabbing" else 0.72)

func _begin(_d: DemonView, _board: Blackboard) -> void: lashed = false

func _do(d: DemonView, t: float, _board: Blackboard) -> int:
	var f := d.fighter; var m := d.mind; var s: Dictionary = d.body.crawl_state(); var side := m.near_hand(m.feet)
	if not lashed:
		if s.doing != "crawling" or not m.can_drag() or side < 0: return FAILURE
		d.body.crawl_to(d.to_local(m.feet)); lashed = d.body.lash(side); with_hand = side; d.eyes.attack(); return RUNNING
	if s.doing == "grabbing" and s.grabbed and not f.holding and f._body_of_you(): f.hang_low(with_hand)
	if t - began < 0.05 or s.doing == "grabbing": return RUNNING
	lashed = false; if not s.grabbed: m.grab_after = t + (0.5 if s.nearest < 0.45 else 2.5)
	if s.grabbed: f.struck.emit("grab", 1.0, m.feet); d.face.bite(); d.say("bite"); return SUCCESS
	return FAILURE
