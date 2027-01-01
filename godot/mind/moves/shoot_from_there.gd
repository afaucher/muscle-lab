extends Do
## Shoots lying down.
var last_gain := 0.0

func _init() -> void: what = "shoot from there"; aims = true

func fits(d: DemonView, _board: Blackboard, can: Dictionary) -> bool:
	if d.fighter.weapon != "gun" or not d.mind.sees or d.body.status().time < d.mind.no_shot_until: return false
	if not d.fighter.lead_with("gun", [0, 1]): return false      # lying on its chest, a lower arm is under it
	var c: Dictionary = d.body.crawl_state(); var z: String = Fighter.HANDS[d.body.arm_state().weapon_side]
	return can["reach" + z] > 0.25 and (c.doing == "shooting" and absf(c.off) < 1.2 or c.doing == "crawling" and absf(c.off) < 0.5 and c.chest_down > 0.5)

func _begin(_d: DemonView, _board: Blackboard) -> void: last_gain = began

func _do(d: DemonView, t: float, _board: Blackboard) -> int:
	var m := d.mind
	if not d.body.prone_aim(d.to_local(m.target)): return FAILURE
	if not m.sees: return FAILURE
	var held := t - began; var off: float = d.body.arm_state().aim_error
	m.threat = clampf(held / 1.6, 0.05, 1.0) if off < 12.0 else 0.0
	if held > 1.6 and off < (3.0 if held < 4.0 else m.nature.care + 2.0): d.fighter.shoot(); began = t - 1.0; last_gain = t; return RUNNING
	if t - last_gain > 5.0: m.no_shot_until = t + 5.0; return FAILURE   # can't bring it to bear from here: get closer, or round
	return RUNNING
