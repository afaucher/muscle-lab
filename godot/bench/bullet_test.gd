extends "res://scripts/range.gd"
## What bullets really do. Shots at the middle of a part, each on a walking body that has already taken the ones before, and what came of every one.
##   godot --headless --path . res://bench/bullet_test.tscn -- <bodies> <shots each> [gun 0..3]
const AT := {"head" = "head", "chest" = "torso", "belly" = "lumbar3", "upper arm" = "humerus_r", "thigh" = "femur_r"}
var slow := 0.0
func _ready() -> void:
	super(); set_process(false); var a := OS.get_cmdline_user_args(); var bodies := int(a[0]) if a.size() else 6; var many := int(a[1]) if a.size() > 1 else 10; tool = int(a[2]) if a.size() > 2 else 0; add_demon(); demon = demons[0]; for d in demons.duplicate(): if d != demon: d.visible = false; demons.erase(d)
	print("%s. Of every 100 shots, aimed within half a width of the middle:" % TOOLS[tool].n); print("%-10s %8s %8s %8s %8s %8s | %10s %10s %10s %10s" % ["at", "nothing", "no harm", "muscle", "bone", "brain", "muscles/shot", "dead after", "destroyed", "out back"])
	for what in AT: _case(what, bodies, many)
	print("slowest shot: %.1f ms" % slow)
	for d in demons: d.body.sync()
	get_tree().quit()
func _case(what: String, bodies: int, many: int) -> void:
	var n := 0; var got := {nothing = 0, none = 0, muscle = 0, bone = 0, brain = 0}; var lost_ := 0.0; var outs := 0; var tore := 0.0; var dead := []
	for b in bodies:
		seed(100 + b); dice.seed = 100 + b; demon.restore(); demon.position = Vector3(0, 0, -1.0); demon.rotation.y = randf_range(-0.6, 0.6); demon.dead = false; var o := Vector3(0, 1.55, 4.3); for i in 40: _go()
		var died := 99
		for k in many:
			for i in 15: _go()
			demon.body.sync(); demon.refresh(1.0); var at: Vector3 = demon.to_global(demon.body.bone_middle(demon._bone(AT[what]))); var w := Targets.wide({"upper arm" = "arm_r", "thigh" = "leg_r"}.get(what, what)); at += Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), 0) * w; var dir := (at - o).normalized()
			var gone_limb: bool = demon.cuts.size() > 0; var why := ""; var hp0: PackedFloat32Array = demon.body.health(); var harm0: float = demon.harm.values().reduce(func(x, y): return x + y, 0.0); var brain0: float = demon.face.gone_share; var h := demon.shoot(o, dir); n += 1
			var t0 := Time.get_ticks_usec(); for pellet in TOOLS[tool].pellets: _aimed(o, (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * TOOLS[tool].spread * (0.0 if pellet == 0 else 0.7)).normalized(), tool, false)
			slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0); outs += int(_left_over > 0.0); _between(); var hp1: PackedFloat32Array = demon.body.health(); var torn := 0; for i in hp0.size(): if hp1[i] < hp0[i] - 0.001: torn += 1; lost_ += hp0[i] - hp1[i]
			var harm1: float = demon.harm.values().reduce(func(x, y): return x + y, 0.0); tore += torn
			if OS.has_environment("WHY") and (h.is_empty() or torn == 0 and harm1 <= harm0 and demon.face.gone_share <= brain0): why = ("miss " if h.is_empty() else "%s left %.2f " % [demon.title(h.part) if h.part >= 0 else demon.body.bones()[h.bone].n, hp0[h.part] if h.part >= 0 else -1.0]) + ("limb off " if gone_limb else "") + str(demon.harm); print("   b", b, " k", k, " ", why)
			if h.is_empty(): got.nothing += 1
			elif demon.face.gone_share > brain0: got.brain += 1
			elif torn > 0: got.muscle += 1
			elif harm1 > harm0: got.bone += 1
			else: got.none += 1
			if demon.dead and died == 99: died = k + 1
			if demon.dead or demon.cuts.size() > 0: break      # dead, or the limb is off: nothing left to aim at
		dead.append(died)
	dead.sort(); print("%-10s %7d%% %7d%% %7d%% %7d%% %7d%% | %10.1f %10s %10.1f %9d%%" % [what, 100 * got.nothing / n, 100 * got.none / n, 100 * got.muscle / n, 100 * got.bone / n, 100 * got.brain / n, tore / n, str(dead[dead.size() / 2]) if dead[dead.size() / 2] < 99 else "-", lost_ / n, 100 * outs / n])
func _go() -> void: demon.body.sync(); demon.refresh(1.0); _pose(demon, demon.body.status().time); demon.body.advance(2)
