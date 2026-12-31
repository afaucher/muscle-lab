class_name Check
extends ConditionLeaf
## One yes-or-no question about the demon.

@export_enum("dead", "falling", "down", "weapon arm useless", "can attack", "can move", "can aim", "at your feet", "can crawl", "can shoot lying", "gun on the floor", "wants cover") var question := "down"

## The move each question leads to: a body that never learned it need not ask.
const LEADS := {"falling": "brace", "weapon arm useless": "switch hands", "can attack": "attack", "can move": "walk up", "can aim": "aim and fire", "at your feet": "grab at ankle", "can crawl": "drop to the floor", "can shoot lying": "shoot from there", "gun on the floor": "pick it up", "wants cover": "get behind cover"}

func tick(actor: Node, board: Blackboard) -> int:
	if LEADS.has(question) and not (actor as DemonView).plan.knows(LEADS[question]): return FAILURE
	return SUCCESS if _yes(actor, board) else FAILURE

func _yes(d: DemonView, board: Blackboard) -> bool:
	var can: Dictionary = board.get_value("can", {}); var f := d.fighter; var m := d.mind
	match question:
		"dead": return d.dead
		"falling": return not d.body.is_limp() and d.body.status().falling
		"down":
			if d.body.is_limp() or d.body.crawl_state().doing != "off": m.steady_at = d.body.status().time + 1.6
			return d.body.status().time < m.steady_at                 # and for a moment after it has got up
		"weapon arm useless":
			if f.weapon == "bare": return false
			var z := "_r" if d.body.arm_state().weapon_side == 0 else "_l"; return can["reach" + z] < 0.25 or can["grip" + z] < 0.3 or (f.weapon == "club" and not f.able("club", d.body.arm_state().weapon_side))
		"can attack": return not (f.doing == "" and d.pulling_up()) and (f.doing != "" or (f.weapon != "gun" and m.choose_attack(board.get_value("far", 99.0)).size() > 0))
		"can aim": return f.weapon == "gun" and m.sees and board.get_value("far", 99.0) < minf(m.walk_to_shoot, Fighter.GUNS[f.kind].stand) + Fighter.FARTHER
		"at your feet":
			if d.body.status().time < m.grab_after or d.body.crawl_state().doing == "crawling" and absf(m.aside(m.feet)) > 1.3: return false      # out of that arm's sweep, or it has just missed: crawl round to you first
			return (not m.legs_good() or m.falls > 0) and d.body.crawl_state().doing in ["crawling", "grabbing"] and board.get_value("far", 99.0) < (1.05 if d.body.crawl_state().doing == "grabbing" else 0.72)
		"can crawl": return not d.body.is_limp() and not m.legs_good() and m.can_drag() and board.get_value("far", 0.0) > m.stand_off() + 0.2 and f.weapon != "gun"
		"can shoot lying":
			if f.weapon != "gun" or not m.sees or d.body.status().time < m.no_shot_until: return false
			var c: Dictionary = d.body.crawl_state(); var z := "_r" if d.body.arm_state().weapon_side == 0 else "_l"
			return can["reach" + z] > 0.25 and (c.doing == "shooting" and absf(c.off) < 1.2 or c.doing == "crawling" and absf(c.off) < 0.5 and c.chest_down > 0.5)
		"gun on the floor":
			if f.weapon != "bare" or not Fighter.GUNS.has(f.lost_kind) or not is_instance_valid(f.lost) or m.spare_hand() < 0: return false
			return d.body.crawl_state().doing in ["crawling", "grabbing"] and m.to_floor(f.lost.global_position) < 1.8
		"wants cover":
			var c = m.nearest_cover(); if c == null or m.flushed or d.body.walking().lame or d.body.walking().limp != "" or board.get_value("strong_leg", 0.0) < 0.3 or d.body.status().time < m.hide_after: return false
			if m.nature_name == "cautious" and m.eyed > 0.7 and f.distance(m.target) > 2.5 and f.distance(c) < 3.0: return true       # you have your sights on it
			return d.lost_flesh() > m.nature.hide and f.distance(c) < 3.5
		"can move":
			if d.pulling_up(): return true
			var spot := Crowd.turn(d, m.others, m.target, m.stand_off())
			return f.distance(spot.at) > spot.near + (0.05 if d.body.walking().phase != "stand" else 0.2) and board.get_value("strong_leg", 0.0) > m.nature.walk_on and not d.body.walking().lame and (d.body.walking().limp != "" or (d.plan.weakest(can, "step", d.plan.legs) > 0.05 and board.get_value("weak_leg", 0.0) > m.nature.bad_leg))
	return false
