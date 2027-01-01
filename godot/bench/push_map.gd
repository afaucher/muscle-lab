extends "res://bench/grade.gd"
## Which pushes can it recover from? One strength from eight sides, so many tries from each. lab/push_map.py runs them all and draws the map.
##   godot --path godot --headless res://bench/push_map.tscn -- push <stand|walk|run> <N s> <tries from each side> [chest|hips|head|shoulder|trip] [body=four_arms]
## shoulder: 20 cm to one side of the middle of the chest, so it twists him. trip: the swinging shin is stopped, whatever the side.
## Prints a line for each try: PUSH <mode> <N s> <side, 0 to its left, 2 forwards> <ok|what happened>
var hard := 0.0
var mode := "stand"
var part := 0

func _run_all() -> void:
	var a := OS.get_cmdline_user_args(); mode = a[1]; hard = float(a[2]); many = 8 * int(a[3]); part = maxi(0, ["chest", "hips", "head", "shoulder", "trip"].find(a[4])) if a.size() > 4 else 0; _set_up()
	_test(["push", "", "", "", 99, "bare", "", "", "pushed", 16.0 if mode == "run" else 14.0])
	for q in ds: q.d.body.sync()
	get_tree().quit()

func _live(q: Dictionary, t: Array, c: float) -> void:
	if c < 0.1: q.when = (1.5 if mode == "stand" else 3.0) + randf() * 1.5      # at any moment of a stride
	if mode == "run" and not q.pushed and not q.d.body.walking().running: q.when = maxf(q.when, c + 1.5 + randf())      # up to speed first
	q.kind = {stand = "stand", walk = "pushed", run = "run"}[mode]; super(q, t, c); q.kind = "pushed"
	if c > q.when and not q.pushed:
		if part == 4: _trip(q, c)
		elif part == 3: q.pushed = true; q.from = c; _shoulder(q.d, TAU * (q.n % 8) / 8.0, 0.2 if (q.n / 8) % 2 else -0.2)
		else: q.pushed = true; q.from = c; push(q.d, TAU * (q.n % 8) / 8.0, hard, part)

## the same push, 20 cm to one side of the middle of the chest: it turns him as well
func _shoulder(d: DemonView, way: float, aside: float) -> void:
	var f := Vector3(cos(way), 0, sin(way)); var b := d._bone("torso"); d.body.sync(); d.body.shove(b, d.body.bone_middle(b) + f.cross(Vector3.UP) * aside, f * hard / 0.1, 0.1)

## the shin that is swinging through is stopped short: sides 0 to 3 wait for the right leg, 4 to 7 for the left
func _trip(q: Dictionary, c: float) -> void:
	var w: Dictionary = q.d.body.walking(); var leg := 0 if q.n % 8 < 4 else 1
	if w.steps != q.get("step", -1): q.step = w.steps; q.stepped = c; q.late = 0.06 + randf() * 0.14
	if w.foot == leg and c > q.stepped + q.late and c < q.stepped + 0.25: q.pushed = true; q.from = c; q.d.body.press(9 + leg, Vector3(0, 0, -hard / 0.1), 0.1)

func _judge(q: Dictionary, _t: Array, c: float) -> void:
	if q.d.body.is_limp(): q.end = "fell" if q.pushed else "fell before the push"
	elif q.pushed and c > q.from + 5.0: q.end = "ok"
	elif c > 15.0 and not q.pushed: q.end = "never ran"

func _over(q: Dictionary, _t: Array, c: float) -> void: print("PUSH %s %.0f %d %s %.1f" % [mode, hard, q.n % 8, q.end.replace(" ", "_"), c - q.from])
