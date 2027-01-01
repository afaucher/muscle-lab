extends "res://scripts/stage.gd"
## The damage test: how many shots it takes, with each gun, at the distances you really fight at, aiming as well as a person does.
##   -- damage <tries> [weapon numbers] [distances]        run it with  godot --path godot --headless res://bench/damage.tscn -- damage 6
## Prints one line per gun, target and distance: shots until the limb is useless, the bone breaks, the limb comes off, it goes down, it is dead.
const AIMS := {"head" = "head", "chest" = "torso", "upper arm" = "humerus_r", "forearm" = "ulna_r", "thigh" = "femur_r", "shin" = "tibia_r"}
const SHAKE := 0.55      # how far off a person's aim is, in degrees (standard deviation), on a target that sways and walks
const MOST := [18, 8, 60, 10]                 # shots before it gives up, with each gun (their order in Guns.ALL)
const EVERY := [0.32, 0.45, 0.091, 0.95]      # seconds between shots, as fast as you can still aim
func _ready() -> void:
	super(); set_process(false); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; var a := OS.get_cmdline_user_args(); var tries := int(a[1]) if a.size() > 1 else 6; var guns: Array = Array(a[2].split(",")).map(func(x): return int(x)) if a.size() > 2 else [0, 3, 2, 1]; var fars: Array = Array(a[3].split(",")).map(func(x): return float(x)) if a.size() > 3 else [2.0, 5.0, 8.0]
	next_at = 1e9; left_here = 99; dock.quality = "low"; print("gun | aimed at | metres | hit rate | useless | bone broken | off | down | dead     (middle of %d tries, - = not within the limit)" % tries)
	for g in guns: for what in AIMS: for far in fars: _case(g, what, far, tries)
	for d in demons: d.body.sync()
	get_tree().quit()

func _case(g: int, what: String, far: float, tries: int) -> void:
	var got := {hit = [], useless = [], broken = [], off = [], down = [], dead = []}; var most_shots: int = MOST[g]
	for t in tries:
		dice.seed = 1000 * t + 17; seed(1000 * t + 5); _enter("bare", Vector3(0, 0, eye.z - far)); var d := demons[-1]; tool = g; owned[g] = true; for i in 45: _tick(d)
		var bone := d._bone(AIMS[what]); var hits := 0; var n := 0; var z: String = AIMS[what].right(2); var seen_ := {}; var start := [d.body.is_limp()]
		var every: float = EVERY[g]
		while n < most_shots and seen_.size() < 5:
			n += 1; for i in maxi(1, int(every / 0.02)): _tick(d)
			d.body.sync(); var at: Vector3 = d.to_global(d.body.bone_middle(bone)); var q := (at - eye).normalized(); var wob := deg_to_rad(SHAKE); q = (q + Vector3(randfn(0, wob), randfn(0, wob), 0)).normalized(); var before: float = d.lost_flesh(); var hb := d.harm.size() + d.face.holes.size()
			for p in TOOLS[g].pellets: var r: float = sqrt(dice.randf()) * TOOLS[g].spread; var th := dice.randf() * TAU; _aimed(eye, (q + Vector3(cos(th) * r, sin(th) * r, 0)).normalized(), g, false)
			if d.lost_flesh() > before or d.harm.size() + d.face.holes.size() > hb: hits += 1
			_tick(d); d.body.sync(); var c := d.can(); var mark_ := func(k: String): if not seen_.has(k): seen_[k] = true; got[k].append(n)
			if what in ["upper arm", "forearm"] and minf(c["swing" + z], c["reach" + z]) < 0.3: mark_.call("useless")
			if what in ["thigh", "shin"] and minf(c["leg" + z], c["step" + z]) < 0.3: mark_.call("useless")
			if d.broken.has(AIMS[what]): mark_.call("broken")
			if d.cuts.size(): mark_.call("off")
			if d.body.is_limp(): mark_.call("down")
			if d.dead: mark_.call("dead"); mark_.call("down"); break
		got.hit.append(float(hits) / n); _leave(d); for x in loose.things: x.sleeping = true
	var mid := func(k: String) -> String:
		var v: Array = got[k]; if v.size() * 2 < tries: return "-" if v.is_empty() else "- (%d of %d)" % [v.size(), tries]
		while v.size() < tries: v.append(999)
		v.sort(); return str(v[tries / 2])
	var rate := 0.0; for x in got.hit: rate += x / got.hit.size()
	print("%s | %s | %.0f | %d%% | %s | %s | %s | %s | %s" % [TOOLS[g].n, what, far, roundi(100 * rate), mid.call("useless"), mid.call("broken"), mid.call("off"), mid.call("down"), mid.call("dead")])

func _tick(d: DemonView) -> void: _fall_off(); d.body.sync(); d.fighter.watch(); d.refresh(1.0); clock += 0.02; _pose(d, d.body.status().time); d.body.advance(2)
