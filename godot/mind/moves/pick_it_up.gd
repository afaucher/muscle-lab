extends Do
## Crawls to the gun it lost and takes hold of it.
var last_gain := 0.0; var lashed := false; var with_hand := 0

func _init() -> void: what = "pick it up"

func fits(d: DemonView, _board: Blackboard, _can: Dictionary) -> bool:
	var f := d.fighter
	if f.weapon != "bare" or not Fighter.GUNS.has(f.lost_kind) or not is_instance_valid(f.lost) or d.mind.spare_hand() < 0: return false
	return d.body.crawl_state().doing in ["crawling", "grabbing"] and d.mind.to_floor(f.lost.global_position) < 1.8

func _begin(_d: DemonView, _board: Blackboard) -> void: last_gain = began; lashed = false

func _do(d: DemonView, t: float, _board: Blackboard) -> int:
	var f := d.fighter; var m := d.mind; var it := f.lost.global_position; var s: Dictionary = d.body.crawl_state()
	if lashed:
		if s.doing == "grabbing" and not s.grabbed: return RUNNING
		lashed = false; if s.grabbed: f.pick_up(with_hand); return SUCCESS
		return FAILURE
	if t - last_gain > 12.0: f.lost_kind = ""; return FAILURE   # give it up
	var hand := m.near_hand(it); d.body.crawl_to(d.to_local(it)); if s.doing == "crawling" and m.to_floor(it) < 0.62 and hand >= 0: with_hand = hand; lashed = d.body.lash_at(hand, d.to_local(it))
	return RUNNING
