extends "res://scripts/stage.gd"
## The threat test: a stand-in player (Gunner) plays the real game against one kind of enemy at a time, first alone, then as a wave.
##   godot --headless --path . res://bench/trial.tscn -- trial [kinds, or all] [rounds] [how many in the wave] [gun 0..3]
## Per kind: how often it would have killed you, the share of your life each one takes, how long and how many shots it takes to put down,
## and how far off a straight guess at its head is. A line for each wave goes to ../coach/trials.jsonl when that folder is there.
## To add an enemy: a line in KINDS.
var KINDS := {
	"claws": func(): _enter("bare"),
	"pipe": func(): _enter("club"),
	"pistol": func(): _enter("gun"),
	"rifle": func(): _enter("rifle"),
	"shotgun": func(): _enter("shotgun"),
	"half": func(): _enter_torn("bare"),
	"half, pistol": func(): _enter_torn("gun"),
	"two-headed": func(): _enter_two("bare"),
	"four arms": func(): _enter("bare", null, FOUR),
	"four pipes": func(): _enter("pipes", null, FOUR),
	"four pistols": func(): _enter("pistols", null, FOUR),
	"pistols and pipes": func(): _enter("both", null, FOUR)}
const FOUR := "res://bodies/four_arms"
const LIMIT := 90.0      # seconds, and it is called off
var man: Gunner; var bill := 0.0; var how := {}; var born_at := {}; var gone := []; var to_come := 0; var kind := ""; var up_to := 3; var died_at := -1.0; var began_at := 0.0; var heads := {}; var guess := []

func _ready() -> void:
	if OS.get_cmdline_user_args().size() > 2 and OS.get_cmdline_user_args()[1] == "learn": print(JSON.stringify(AimLog.learn(OS.get_cmdline_user_args()[2]))); get_tree().quit(); return      # what the stand-in would make of these shots
	super(); watching = false; set_process(false); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; dock.quality = "low"; _find_ways()
	var a := OS.get_cmdline_user_args(); var want: Array = KINDS.keys() if a.size() < 2 or a[1] == "all" else Array(a[1].split("+")); var rounds := int(a[2]) if a.size() > 2 else 6; var many := int(a[3]) if a.size() > 3 else 5; var with := int(a[4]) if a.size() > 4 else 0
	var who := AimLog.player(); man = Gunner.new(self, who); print("the stand-in is %s" % ("you, from %d shots" % int(who.get("shots", 0)) if who.size() else "an ordinary player (no recording of you yet)"))
	if OS.has_environment("AIMLOG"): aims = AimLog.new(self, OS.get_environment("AIMLOG"))
	print("%-13s| %-34s| %s" % ["", "alone", "%d of them, up to %d at once" % [many, up_to]]); print("%-13s| %6s %6s %6s %6s %6s| %6s %6s %6s %6s %6s %6s %6s | guess" % ["enemy", "takes", "secs", "shots", "hit%", "head%", "kills", "takes", "secs", "shots", "hit%", "head%", "lives"])
	for k: String in want:
		var one := []; var lot := []
		for r in rounds: if not OS.has_environment("WAVES"): one.append(await _wave(k, 1, 1000 * r + 7, with))
		for r in rounds: lot.append(await _wave(k, many, 1000 * r + 11, with))
		print("%-13s| %s| %5d%% %s %5.1f | %.2f" % [k, _row(one), roundi(100.0 * lot.filter(func(w): return w.died >= 0.0).size() / rounds), _row(lot), _mean(lot, "damage"), _mean(one + lot, "guess")])
	for d in demons: d.body.sync()
	_cover_up(); get_tree().quit()
func _cover_up() -> void: Input.action_release("cover")
func _mean(w: Array, k: String) -> float: return w.reduce(func(x, y): return x + float(y[k]), 0.0) / maxf(1, w.size())
func _row(w: Array) -> String:
	var n := maxf(1.0, w.reduce(func(x, y): return x + y.down, 0)); var s: float = w.reduce(func(x, y): return x + y.shots, 0); var h: float = w.reduce(func(x, y): return x + y.hits, 0); var hd: float = w.reduce(func(x, y): return x + y.heads, 0)
	return "%5.0f%% %6.1f %6.1f %5.0f%% %5.0f%% " % [100.0 * w.reduce(func(x, y): return x + y.damage, 0.0) / n, w.reduce(func(x, y): return x + y.secs, 0.0) / n, s / n, 100.0 * h / maxf(1, s), 100.0 * hd / maxf(1, h)]

func _wave(k: String, many: int, s: int, with: int) -> Dictionary:
	for d in demons.duplicate(): _leave(d)
	seed(s); dice.seed = s; man.again(s); kind = k; to_come = many; bill = 0.0; gone = []; born_at = {}; died_at = -1.0; began_at = clock; guess = []; heads = {}; tally = {score = 0, killed = 0, halls = 0, shots = 0, hits = 0, heads = 0}
	owned.fill(true); spare = _spare(999); left = Guns.each("rounds"); reloading = 0.0; tool = with; gun.hold(with, true); eye = STAND; up = STAND; tuck = 0.0; face_yaw = 0.0; face_pitch = -0.04; climb = 0.0; held_by = null; over = false; life = 1.0; next_at = clock + 0.3; rising.clear(); idle_since.clear(); gone_at.clear()
	while clock - began_at < LIMIT and (to_come > 0 or demons.any(func(d): return not d.dead)):
		man.step(0.02)
		_process(0.02); _guess()
		if OS.has_environment("TALK") and int(clock * 50.0) % 50 == 0:
			for d in demons: if not d.dead: var q: Dictionary = man._seen().get(d, {}); print("  %.0f %s visible %s at %.1f,%.1f far %.1f threat %.2f doing %s open %s | on it %s part %s reload %.1f left %d tuck %.1f view %.2f,%.2f needs %s" % [clock - began_at, Targets.kind(d), d.visible, d.to_global(d.body.position()).x, d.to_global(d.body.position()).z, q.get("far", -1.0), d.mind.threat, d.mind.now, q.get("open", {}).values().map(func(x): return x.size()), man.on == d, man.part, reloading, left[tool], tuck, face_yaw, face_pitch, Targets.bearing(eye, q.parts.chest[2]) if q.has("parts") else 0])
		if int(clock * 50.0) % 100 == 0: await get_tree().process_frame      # lets go of what has been thrown away
	var w := {kind = k, many = many, seed = s, gun = with, secs = clock - began_at, down = many - to_come - demons.filter(func(d): return not d.dead).size(), shots = tally.shots, hits = tally.hits, heads = tally.heads, damage = bill, died = died_at, guess = guess.reduce(func(x, y): return x + y, 0.0) / maxf(1, guess.size()), ends = gone}
	if OS.has_environment("WAYS"): print("WAYS ", many, " ", gone, " bill %.2f" % bill)
	w.down = maxi(w.down, 1) if w.secs >= LIMIT else w.down; var dir := ProjectSettings.globalize_path("res://").path_join("../coach"); if DirAccess.dir_exists_absolute(dir): var p := dir.path_join("trials.jsonl"); var f := FileAccess.open(p, FileAccess.READ_WRITE if FileAccess.file_exists(p) else FileAccess.WRITE); f.seek_end(); f.store_line(JSON.stringify(w)); f.close()
	return w

## The director of the game looks after the dead and the helpless; who comes, and when, is up to the test.
func _direct() -> void:
	left_here = 0; clear_at = 1e12; super()
	var up_ := demons.filter(func(d): return not d.dead).size(); if to_come <= 0 or up_ >= up_to or clock < next_at: return
	var had := demons.duplicate(); KINDS[kind].call()
	for d in demons: if not had.has(d): to_come -= 1; born_at[d] = clock; next_at = clock + randf_range(0.4, 1.6)
func _kill(d: DemonView, way: String) -> void:
	if not d.dead: gone.append([way, snappedf(clock - born_at.get(d, clock) - (5.0 if way == "helpless" else 0.0), 0.1)])
	super(d, way)
func _hurt(much: float, _from: Vector3) -> void:
	if much <= 0.0: return
	bill += much; shake = maxf(shake, 2.0)
	if died_at < 0.0 and bill >= 1.0: died_at = clock - began_at
func _apply(h: Dictionary, d: Vector3, k: int, hard: bool) -> void:
	if h.get("bone", -1) == demon.head_bone and not _headed: tally.heads += 1; _headed = true
	super(h, d, k, hard)
var _headed := false
func _pull(at = null) -> void: _headed = false; super(at)
func _write(_q: Dictionary) -> void: pass
func _frame() -> void: pass

## How far off you are if you aim where its head will be in 0.4 s, going on in a straight line: in half-widths of the head. Below 1 you hit.
const AHEAD := 0.4
func _guess() -> void:
	for d in demons:
		if d.dead or not d.visible or d.body.is_limp() or not d.body.walking().going: heads.erase(d); continue
		var q := Targets.bearing(eye, d.to_global(d.body.bone_middle(d.head_bone))); var l: Array = heads.get_or_add(d, []); l.append([clock, q, atan(0.085 / eye.distance_to(d.to_global(d.body.bone_middle(d.head_bone))))])
		var n := int(AHEAD / 0.02); if tuck > 0.0 or l.size() > 3 * n: l.pop_front() if tuck <= 0.0 else l.clear()
		if l.size() > n + 10 and int(clock * 50.0) % 5 == 0: var i := l.size() - 1 - n; var v: Vector2 = Targets.from(l[i - 10][1], l[i][1]) / 0.2; guess.append((Targets.from(l[i][1], l[-1][1]) - v * AHEAD).length() / l[-1][2])
