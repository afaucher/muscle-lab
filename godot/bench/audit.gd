extends "res://scripts/range.gd"
## Goes through the plan line by line and prints what it finds: godot --headless --path . res://bench/audit.tscn -- test audit
## The range, three side by side, the abilities, and every branch of the tree. A line that fails starts with NO.
var bad := 0; var good := 0
func _at(b: int) -> Vector3: demon.body.sync(); demon.refresh(1.0); return demon.body.bone_middle(b)
func _ok(what: String, yes: bool, seen := "") -> void:
	if yes: good += 1
	else: bad += 1
	print("%s %-62s %s" % ["yes" if yes else "NO ", what, seen])

func _test(_a: PackedStringArray) -> void:
	print("-- The range"); _run(4.0); _ok("One demon stands on its own muscles, crouching", demons.size() == 1 and demon.body.status().standing, "effort %.0f%%" % (demon.body.status().effort * 100.0))
	var lo := Vector3(9, 9, 9); var hi := -lo
	for i in 60: _run(0.1); var h: Vector3 = demon.body.hand_pose(0).origin; lo = lo.min(h); hi = hi.max(h)
	_ok("It sways and swipes its arms", (hi - lo).length() > 0.25, "right hand ranges over %.2f m" % (hi - lo).length())
	demon.body.sync(); var b := demon.body.bones().find_custom(func(x): return x.n == "femur_r"); var o := Vector3(-0.2, 1.0, 3.0); var d := (where(b) + Vector3(0, 0.05, 0) - o).normalized(); var got := []
	for i in 6:
		var h := demon.shoot(o, d); if h.is_empty(): got.append("air"); break
		got.append(demon.title(h.part) if h.part >= 0 else "bone"); _hit(h, d, 0, false); _run(0.05)
	var layers := {}; for g in got: layers[g] = true
	_ok("The first shot tears the outer muscle, later ones go on through the hole", layers.size() >= 2 and got[0] != "bone", " > ".join(got))
	_reset(); _run(3.0); var m := _find("Rectus femoris"); var h2 := {part = m, bone = b, i = -1, rest = demon.centre(m), point = demon.to_local(where(b)), normal = Vector3(0, 0, 1), distance = 3.0}; _apply(h2, d, SEIZE, false); _run(0.1); _ok("Seize: a muscle cramps", demon.body.seized()[m] > 0.0, demon.title(m))
	_reset(); _run(3.0); var p0: Vector3 = _at(demon._bone("torso")); var before := demon.lost_flesh(); var hs := demon.shoot(Vector3(0.1, 1.25, 3.0), (demon.to_global(p0) - Vector3(0.1, 1.25, 3.0)).normalized()); _apply(hs, Vector3(0, 0, -1), SHOVE, false); _run(0.25)
	_ok("Shove: pushes without hurting", demon.lost_flesh() == before and _at(demon._bone("torso")).distance_to(p0) > 0.01, "chest moved %.0f mm" % (1000.0 * _at(demon._bone("torso")).distance_to(p0)))
	var press := func(k: int) -> void: var e := InputEventKey.new(); e.keycode = k; e.pressed = true; _unhandled_input(e); _between()
	press.call(KEY_SPACE); _ok("Slow motion", scale_t < 0.2, "%.2f of full speed" % scale_t); press.call(KEY_SPACE); press.call(KEY_F); _ok("Freeze", frozen); press.call(KEY_F)
	press.call(KEY_TAB); _ok("Peel a layer", layer == 2 and demon.layer == 2); layer = 1; demon.peel(1); press.call(KEY_G); _ok("Glow with effort", demon.glow); press.call(KEY_G)
	_reset(); shots = []; replay = []; _run(4.0); var h3 := demon.shoot(o, d); _hit(h3, d, 0, false); _run(1.0); var one: Vector3 = _at(demon.head_bone); var t1: float = shots[0].t; var end: float = demon.body.status().time; press.call(KEY_T); while demon.body.status().time < end - 0.001: _run(0.01)
	var two: Vector3 = _at(demon.head_bone)
	_ok("Repeat the same shot at the same moment, for a fair comparison", shots.size() == 1 and is_equal_approx(shots[0].t, t1) and one.distance_to(two) < 0.001, "head ends up %.2f mm apart" % (one.distance_to(two) * 1000.0))
	_show(); _ok("Readout: which muscles are gone, and whether it still stands", ui.hurt.text != "" and ui.say.text != "", "\"%s\", \"%s\"" % [ui.say.text, ui.hurt.text.split("\n")[0]])
	print("-- Three side by side"); add_demon(); add_demon(); var t0 := Time.get_ticks_usec()
	for i in 500:
		for q in demons: q.body.sync()
		for q in demons: _pose(q, q.body.status().time); q.body.advance(1)
	for q in demons: q.body.sync()
	_ok("Three stand at once, five seconds", demons.all(func(q): return q.body.status().standing), "%.1f s of work on %d cores; %.1f ms per 10 ms step each" % [(Time.get_ticks_usec() - t0) / 1e6, OS.get_processor_count(), demons[0].body.status().ms_per_tick]); drop_demon(); drop_demon()
	press.call(KEY_C); _ok("A counter for how many a PC can run", counting >= 0.0); counting = -1.0
	print("-- Abilities, from the muscles that are left")
	var cut := func(names: String, side := "right", seize := false) -> Dictionary:
		demon.restore(); var r := RegEx.create_from_string("(?i)" + names); var n := 0
		for i in demon.parts.size():
			var p: Dictionary = demon.parts[i]
			if p.k == "muscle" and (side == "" or p.side == side) and r.search(p.n): n += 1
			else: continue
			if seize: demon.body.seize(i, true)
			else: demon.body.wound(i, Vector3.ZERO, 0.5, 1.0)
		_run(0.6); return demon.can()
	var a0: Dictionary = cut.call("nothing at all"); _ok("Unhurt leg holds nearly twice its weight or more", a0.support_r > 1.5, "%.2f body weights" % a0.support_r)
	var a: Dictionary = cut.call("Vastus|Rectus femoris"); _ok("Quads gone: that leg holds far less", a.support_r < 0.5 * a0.support_r and a.support_l > 0.9 * a0.support_l, "%.2f, other leg %.2f" % [a.support_r, a.support_l])
	a = cut.call("Iliacus|Psoas|Rectus femoris|Sartorius|Tensor fasciae|Pectineus"); _ok("Hip flexors gone: can't swing the leg", a.step_r < 0.35 and a.step_l > 0.8, "%.2f, other leg %.2f" % [a.step_r, a.step_l])
	a = cut.call("Biceps femoris|Semimembranosus|Semitendinosus", "right", true); _ok("Hamstrings seized: the step suffers too", a.step_r < 0.75, "%.2f" % a.step_r)
	a = cut.call("deltoid|Supraspinatus|Infraspinatus"); _ok("Side of the shoulder gone: can't raise the arm", a.reach_r < 0.35, "%.2f, other arm %.2f" % [a.reach_r, a.reach_l])
	demon.fighter.hold("club"); demon.restore(); demon.fighter.hold("club"); var r2 := RegEx.create_from_string("(?i)flexor|Palmaris|Lumbrical|pollicis|interosse")
	for i in demon.parts.size(): if demon.parts[i].k == "muscle" and demon.parts[i].side == "right" and r2.search(demon.parts[i].n): demon.body.wound(i, Vector3.ZERO, 0.5, 1.0)
	_run(0.5); for i in 40: demon.body.sync(); demon.fighter.watch(); _run(0.02)
	_ok("Forearm gone: it drops the weapon", demon.fighter.weapon == "bare", "grip %.2f" % demon.can().grip_r); carry = "bare"
	a = cut.call("Iliocostalis|Longissimus|Spinalis|Multifidus|Semispinalis|Quadratus lumborum", ""); _ok("Back cut: it can no longer hold itself upright", a.upright < 0.5, "%.2f" % a.upright); demon.restore()
	print("%d of %d" % [good, good + bad]); get_tree().quit()
