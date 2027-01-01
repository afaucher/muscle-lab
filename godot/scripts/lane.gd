extends Node3D
## Test: which walks last. -- <style or none or any> <metres before the turn> <turn degrees> <metres after> <how many> [weapon] [head]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var ds := []; var style := a[0]; var m1 := float(a[1]); var deg := deg_to_rad(float(a[2])); var m2 := float(a[3]); var many := int(a[4]); var weapon := a[5] if a.size() > 5 else "bare"; var good := 0; var done := 0; var falls := []; var each := {}
	Menace.styles = JSON.parse_string(FileAccess.get_file_as_string("res://data/styles.json")); var over = JSON.parse_string(OS.get_environment("SET")) if OS.has_environment("SET") else null
	for i in 4: var d := DemonView.new(); add_child(d); d.setup(); d.position = Vector3(i * 30, 0, 0); ds.append({d = d, n = -1})
	while done < many:
		for q in ds:
			var d: DemonView = q.d; d.body.sync(); d.fighter.watch(); var t: float = d.body.status().time
			if q.n < 0 or q.end != "":
				if q.n >= 0:
					done += 1; if q.end == "ok": good += 1
					else: falls.append("%.1fs@%.1fm %s" % [t - 1.0, q.far, d.manner.now])
					var k: String = d.manner.now; if not each.has(k): each[k] = [0, 0]
					each[k][0] += int(q.end == "ok"); each[k][1] += 1
				d.restore(); d.fighter.hold(weapon); d.beat = randf() * 20.0; d.manner = Menace.Gait.new(); d.manner.fast = style == "hurrying"; d.gait_mix = 0.0; q.n = 1; q.end = ""; q.leg = 0; q.far = 0.0; t = 0.0; q.s = 1.0 if randf() < 0.5 else -1.0; if style != "none" and style != "any": d.manner.now = style; d.manner.change_at = 1e9; d.manner.cur = {}; q.sent = false
			var p: Vector3 = d.body.position(); p.y = 0.0; q.far = p.length(); var c1 := Vector3(0, 0, m1); var c2 := c1 + Vector3(sin(deg) * q.s, 0, cos(deg)) * m2
			if t > 1.0:
				if q.leg == 0 and p.distance_to(c1) < 0.35: q.leg = 1
				var to := c1 if q.leg == 0 else c2; if q.leg == 1 and p.distance_to(c2) < 0.6: q.end = "ok"
				d.body.walk_to(to, 0.0, 0.15); d.body.look_at_point(c2 + Vector3(0, 1.4, 0), 1.0)
				if d.body.is_limp(): q.end = "fell"
				elif t > 60.0: q.end = "slow"
			d.gait_mix = 1.0 if t > 1.0 else 0.0; var w: Dictionary = Menace.pose(t, d.beat, true, d.gait_mix, d.four_arms())
			if style != "none":
				var walk: Dictionary = d.manner.add(w, t, 0.02, d, 5.0, 1.0); if walk.size(): d.body.set_walk(walk)
				elif style != "any" and not q.sent: q.sent = true; var wk: Dictionary = Menace.styles[style].walk.duplicate(); if over: wk.merge(over, true); wk["_"] = 0; d.body.set_walk(wk)
			elif not q.get("sent2", false) and over: q.sent2 = true; over["_"] = 0; d.body.set_walk(over)
			var low: float = w.lower; w.erase("lower"); d.body.set_pose(w, low)
		for q in ds: q.d.body.advance(2)
	print("%s %s turn %s: %d of %d   " % [style, weapon, a[2], good, done], each, "  ", falls.slice(0, 8)); for q in ds: q.d.body.sync()
	get_tree().quit()
