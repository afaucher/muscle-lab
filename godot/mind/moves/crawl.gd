extends Do
## Along the floor to you, on its arms.
var last_far := 99.0; var last_gain := 0.0

func _init() -> void: what = "crawl"; strain = 0.55

func _begin(_d: DemonView, board: Blackboard) -> void: last_far = board.get_value("far", 99.0); last_gain = began

func _do(d: DemonView, t: float, board: Blackboard) -> int:
	var near := board.get_value("far", 99.0) as float
	if near < last_far - 0.05: last_far = near; last_gain = t
	if t - last_gain > 25.0 or not d.mind.can_drag(): d.body.stop_crawl(); return FAILURE   # it can't get anywhere like this
	while d.fighter.weapon == "club": d.fighter.let_go()
	d.body.crawl_to(d.to_local(d.mind.feet)); return RUNNING
