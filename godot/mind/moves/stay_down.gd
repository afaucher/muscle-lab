extends Do
## Dead: it lets go of everything and lies there.

func _init() -> void: what = "stay down"

func _do(d: DemonView, _t: float, _board: Blackboard) -> int:
	d.body.stop_crawl()
	if not d.body.is_limp(): d.body.limp(true)
	return RUNNING
