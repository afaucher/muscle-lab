extends Do
## Squares up to you, brings the gun to bear and fires.
var turning := false; var on_at := 0.0; var squared := 0

func _init() -> void: what = "aim and fire"; aims = true

func fits(d: DemonView, board: Blackboard, _can: Dictionary) -> bool:
	var f := d.fighter; return f.weapon == "gun" and d.mind.sees and board.get_value("far", 99.0) < minf(d.mind.walk_to_shoot, Fighter.GUNS[f.kind].stand) + Fighter.FARTHER

func _begin(_d: DemonView, _board: Blackboard) -> void: on_at = began; squared = 0; turning = false
func _end(d: DemonView) -> void: if not d.body.is_limp(): d.fighter.lower()

func _do(d: DemonView, t: float, board: Blackboard) -> int:
	var f := d.fighter; var m := d.mind
	if d.body.is_limp(): return FAILURE
	var long_: bool = Fighter.GUNS[f.kind].fore > 0.0; var sg := -1.0 if d.body.arm_state().weapon_side % 2 == 1 else 1.0; var you := d.to_local(m.target); var side_on: float = d.body.off_heading(you) * sg
	var faces: bool = side_on < 0.6 and side_on > (0.12 if long_ else -0.6)      # a long gun is held part side-on, as anyone does: its own arm is in the way otherwise
	if turning:                                             # squaring up to you first, the gun coming up meanwhile
		if d.body.walking().going:
			if not long_: f.aim(m.target, true)
			m.threat = 0.2; return RUNNING
		turning = false; began = t
	elif not faces and squared < 3:
		if d.body.walking().phase != "stand": began = t; m.threat = 0.2; return RUNNING      # finish the step first
		if long_: f.lower()
		if long_: var o: Vector3 = d.body.position(); you = o + (you - o).rotated(Vector3.UP, -0.32 * sg)
		d.body.turn_to(you); turning = true; squared += 1; began = t; return RUNNING
	var can: Dictionary = board.get_value("can"); var off := f.aim(m.target, can.reach_r > 0.3 and can.reach_l > 0.3); var held := t - began
	var gun: Dictionary = Fighter.GUNS[f.kind]; if off > minf(m.nature.care * (1.0 + 1.3 * held), gun.care): on_at = t      # steady enough? It gets less particular as it waits
	if not f.loaded(): began = maxf(began, t - 0.3); m.threat = 0.1; return RUNNING      # changing magazines
	var ok: bool = t - on_at > (0.1 if gun.fore > 0.0 else 0.2); m.threat = clampf(held / (gun.first * Fighter.EAGER if ok else 3.0), 0.05, 1.0)
	if not m.sees: return FAILURE                           # something is in the way: go and find a clear line
	if held > gun.first * Fighter.EAGER and ok: f.shoot(); began = t - gun.again; return RUNNING
	if held > 2.6 and off > 20.0: f.lower(); return FAILURE          # jammed against its own body: put it down and start again
	if held > 4.0: f.shoot(); began = t - gun.again              # tired of waiting for a steady aim
	return RUNNING
