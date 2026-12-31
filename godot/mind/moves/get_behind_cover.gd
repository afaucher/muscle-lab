extends Do
## Hurt, or shy of your sights: behind the nearest cover until it has its breath back.
var last_gain := 0.0; var there := false

func _init() -> void: what = "get behind cover"

func fits(d: DemonView, board: Blackboard, _can: Dictionary) -> bool:
	var f := d.fighter; var m := d.mind; var c = m.nearest_cover(); if c == null or m.flushed or d.body.walking().lame or d.body.walking().limp != "" or board.get_value("strong_leg", 0.0) < 0.3 or d.body.status().time < m.hide_after: return false
	if m.eyed > m.nature.shy and f.distance(m.target) > 2.5 and f.distance(c) < 3.0: return true       # you have your sights on it
	return d.lost_flesh() > m.nature.hide and f.distance(c) < 3.5

func _begin(_d: DemonView, _board: Blackboard) -> void: last_gain = began; there = false

func _do(d: DemonView, t: float, _board: Blackboard) -> int:
	var f := d.fighter; var m := d.mind
	if d.body.is_limp(): return FAILURE
	var c: Vector3 = m.nearest_cover()
	if f.distance(c) > 0.4 and not there: f.go(c, 0.35); if t - began > 14.0: m.hide_after = t + 20.0; return FAILURE
	if f.distance(c) > 0.4 and not there: return RUNNING
	if not there: there = true; last_gain = t; f.halt()
	if t - last_gain > 4.0: m.hide_after = t + 25.0; return SUCCESS   # breath back: out again
	return RUNNING
