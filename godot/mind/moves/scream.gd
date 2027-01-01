extends Do
## Nothing else for it: it screams, and the ones near enough hear.

func _init() -> void: what = "scream"

func _do(d: DemonView, t: float, _board: Blackboard) -> int:
	if t - began > 2.5: return SUCCESS
	if d.mind.hushed(): return RUNNING      # waiting for its turn at you: in silence
	d.eyes.fear = 1.0; if t - began < 0.05: d.mind.screamed.emit(); d.mind._call()
	return RUNNING
