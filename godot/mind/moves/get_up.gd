extends Do
## Off the floor and onto its feet again, if this body still can.

func _init() -> void: what = "get up"; strain = 0.8

func _do(d: DemonView, t: float, board: Blackboard) -> int:
	var m := d.mind
	if not d.body.is_limp(): return RUNNING                      # on its feet: stand still a moment
	if not m.legs_good() or m.falls >= 8: return FAILURE         # not with this body, or it has tried enough
	if m.falls > 0 and board.get_value("far", 99.0) < 2.2: return FAILURE     # this close it is quicker to come at you along the floor
	if t < m.up_after: return FAILURE                            # that didn't work: crawl for a bit first
	var s: Dictionary = d.body.crawl_state()
	if s.doing == "off" or s.doing == "crawling": d.body.crawl_to(d.to_local(m.feet))     # onto its front first, and a pull or two to straighten out
	if s.doing != "crawling" or s.chest_down < 0.8: began = t
	if s.doing == "shooting": return FAILURE
	if s.doing == "crawling" and s.chest_down > 0.8 and t - began > 1.5: m.falls += 1; began = t; d.body.get_up(); if m.falls % 2 == 0: m.up_after = t + 14.0
	return RUNNING
