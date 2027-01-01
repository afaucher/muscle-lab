extends "res://scripts/grade.gd"
## Which pushes can it recover from? One strength from eight sides, so many tries from each. lab/push_map.py runs them all and draws the map.
##   godot --path godot --headless res://push_map.tscn -- push <stand|walk> <N s> <tries from each side> [chest|hips|head] [body=four_arms]
## Prints a line for each try: PUSH <mode> <N s> <side, 0 to its left, 2 forwards> <ok|what happened>
var hard := 0.0
var walks := false
var part := 0

func _run_all() -> void:
	var a := OS.get_cmdline_user_args(); walks = a[1] == "walk"; hard = float(a[2]); many = 8 * int(a[3]); part = maxi(0, ["chest", "hips", "head"].find(a[4])) if a.size() > 4 else 0; _set_up()
	_test(["push", "", "", "", 99, "bare", "", "", "pushed", 14.0])
	for q in ds: q.d.body.sync()
	get_tree().quit()

func _live(q: Dictionary, t: Array, c: float) -> void:
	if c < 0.1: q.when = (3.0 if walks else 1.5) + randf() * 1.5      # at any moment of a stride
	q.kind = "pushed" if walks else "stand"; super(q, t, c); q.kind = "pushed"
	if c > q.when and not q.pushed: q.pushed = true; q.from = c; push(q.d, TAU * (q.n % 8) / 8.0, hard, part)

func _judge(q: Dictionary, _t: Array, c: float) -> void:
	if q.d.body.is_limp(): q.end = "fell" if q.pushed else "fell before the push"
	elif q.pushed and c > q.from + 5.0: q.end = "ok"

func _over(q: Dictionary, _t: Array, c: float) -> void: print("PUSH %s %.0f %d %s %.1f" % ["walk" if walks else "stand", hard, q.n % 8, q.end.replace(" ", "_"), c - q.from])
