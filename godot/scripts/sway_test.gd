extends "res://scripts/grade.gd"
## How a walker's head moves on its way to you: how far to the sides, and how far off a straight guess is, 0.4 s ahead, seen from where it is going.
##   godot --headless --path . res://sway_test.tscn -- <tries> [trace]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var many := int(a[0]) if a.size() else 16; _set_up(); var t := ["x", "", "", "", 20.0, "bare", "", "", "walk", float(OS.get_environment("FAR")) if OS.has_environment("FAR") else 7.0]; var begun := 0; var done := 0; var arrived := 0; var fell := 0; var guess := []; var wide := []; var secs := []; var lost := []
	for q in ds: q.n = -1; q.end = ""
	while done < many:
		for q in ds:
			var d: DemonView = q.d; d.body.sync(); d.refresh(1.0); d.fighter.watch(); var c: float = d.body.status().time
			if q.n >= 0 and c > 0.6:
				var eye: Vector3 = d.mind.feet + Vector3(0, 1.55, 0); var head := d.to_global(d.body.bone_middle(d.head_bone)); var far: float = d.fighter.distance(d.mind.target); var b := Targets.bearing(eye, head); q.track.append([b, atan(0.085 / eye.distance_to(head)), head, d.to_global(d.body.position())]); var l: Array = q.track; var n := l.size()
				if n > 31 and n % 5 == 0 and far > 1.2: var v: Vector2 = Targets.from(l[n - 31][0], l[n - 21][0]) / 0.2; guess.append((Targets.from(l[n - 21][0], l[n - 1][0]) - v * 0.4).length() / l[n - 1][1])
				var side := Vector3(cos(q.turn), 0, -sin(q.turn)); if far > 1.2: wide.append((head - d.to_global(d.body.position())).dot(side))
				if a.size() > 1 and q.n == 0 and n % 5 == 0: print("%.1f far %.1f head %+.2f of hips, wants lat %+.0f dip %+.0f, has lat %+.0f dip %+.0f, stride %.2f, %s" % [c, far, (head - d.to_global(d.body.position())).dot(side), d.manner.sway.x, d.manner.sway.y, rad_to_deg(d.body.joint("lat_bending")) if d.body.has_method("joint") else 0.0, 0.0, d.manner.stride, d.body.walking().phase])
				if d.body.is_limp(): fell += 1; q.n = -1; done += 1
				elif far < 0.9: arrived += 1; secs.append(c); q.n = -1; done += 1
				elif c > 45.0: q.n = -1; done += 1
			if q.n < 0:
				if begun >= many: q.kind = "idle"; d.body.advance(0); continue
				q.n = begun; begun += 1; seed(q.n * 7919 + 13); d.restore(); d.position = q.at; d.rotation = Vector3.ZERO; d.beat = randf() * 20.0; d.gait_mix = 0.0; d.manner = Menace.Gait.new(); d.mind.forget(); d.mind.nature_name = "steady"; d.mind.nature = Mind.NATURES.steady; d.fighter.hold("bare"); q.end = ""; q.kind = "walk"; q.hurt = false; d.dead = false; q.from = 1.0; q.up = 0.0; c = 0.0; q.turn = randf_range(-0.5, 0.5); q.pushed = false; q.tries = 0; q.track = []
			_live(q, t, c); d.manner.fast = false
		for q in ds: if q.n >= 0: q.d.body.advance(2)
	guess.sort()
	var mean := func(x: Array) -> float: return x.reduce(func(p, r): return p + r, 0.0) / maxf(1, x.size())
	var m: float = mean.call(wide); var sd := sqrt(mean.call(wide.map(func(x): return (x - m) * (x - m))))
	print("%d walkers: %d arrive, %d fall, %.0f s; head %.1f cm to either side of the hips; a straight guess is off by %.2f half-widths (middle), %.2f on average, and misses %d%% of the time" % [many, arrived, fell, mean.call(secs), 100 * sd, guess[guess.size() / 2], mean.call(guess), roundi(100.0 * guess.filter(func(x): return x > 1.0).size() / guess.size())])
	for q in ds: q.d.body.sync()
	get_tree().quit()
