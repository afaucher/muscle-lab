extends "res://scripts/grade.gd"
## Does it stop when it gets to you at a run? 6 m, straight at someone who stands still: is it on its feet, near and facing you 3 s after it gets there?
## godot --headless --path . res://stop_test.tscn -- <tries> [trace]. NATURE is how it is; it always runs.
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); many = int(a[0]) if a.size() else 24; var trace := a.size() > 1; _set_up(); var t := ["x", "", "", "", 20.0, "bare", "", "", "run", 6.0]; var begun := 0; var done := 0; var ends := {}; var ran := 0; var nears := []; var offs := []
	for q in ds: q.n = -1; q.end = ""; q.d.mind.rammed.connect(func(v: float): q.rams = q.get("rams", 0) + 1; q.last_ram = v)
	while done < many:
		for q in ds:
			var d: DemonView = q.d; d.body.sync(); d.refresh(1.0); d.fighter.watch(); var c: float = d.body.status().time
			if q.n >= 0 and c > 0.6:
				var far: float = d.fighter.distance(d.mind.target); var off: float = d.body.off_heading(d.to_local(d.mind.target)); var at := d.to_global(d.body.position()); q.v = lerpf(q.v, at.distance_to(q.was) / 0.02, 0.1); q.was = at; var w := d.body.walking()
				if w.running: q.ran = true
				if trace and q.n < 6 and far < 2.6 and fmod(c, 0.1) < 0.02 and (q.there < 0.0 or c < q.there + 2.6): print("#%d %.1f far %.2f off %+.2f v %.2f %s%s hurry %s style %s doing %s %s limp %s" % [q.n, c, far, off, q.v, w.phase, " RUN" if w.running else "", d.manner.hurry, d.manner.now, d.mind.now, d.fighter.doing, d.body.is_limp()])
				if q.there < 0.0 and far < 1.0: q.there = c; q.vin = q.v
				q.least = minf(q.least, far); var end := ""
				if d.body.is_limp(): end = "fell on the way" if q.there < 0.0 else "fell %s" % ("at once" if c < q.there + 1.0 else "soon after" if c < q.there + 2.0 else "later")
				elif q.there > 0.0 and c > q.there + 3.0: end = "ok" if far < 1.1 and absf(off) < 0.6 else "past you or turned away"
				elif c > 25.0: end = "never came"
				if end != "": ends[end] = ends.get(end, 0) + 1; done += 1; ran += 1 if q.ran else 0; nears.append(far); offs.append(absf(off)); if trace: print("== #%d %s, ran %s, came in at %.2f m/s, now %.2f off %.2f, rams %d" % [q.n, end, q.ran, q.vin, far, off, q.get("rams", 0)])
				if end != "": q.n = -1
			if q.n < 0:
				if begun >= many: q.kind = "idle"; d.body.advance(0); continue
				q.n = begun; begun += 1; seed(q.n * 7919 + 13); d.restore(); d.position = q.at; d.rotation = Vector3.ZERO; d.beat = randf() * 20.0; d.gait_mix = 0.0; d.manner = Menace.Gait.new(); d.mind.forget(); d.mind.nature_name = OS.get_environment("NATURE") if OS.has_environment("NATURE") else "steady"; d.mind.nature = Mind.NATURES[d.mind.nature_name]; d.fighter.hold(OS.get_environment("HOLD") if OS.has_environment("HOLD") else "bare"); q.end = ""; q.kind = "run"; q.hurt = false; d.dead = false; q.from = 1.0; q.up = 0.0; c = 0.0; q.turn = randf_range(-0.5, 0.5); q.pushed = false; q.tries = 0; q.there = -1.0; q.vin = 0.0; q.v = 0.0; q.was = q.at; q.least = 9.0; q.ran = false; q.rams = 0
			_live(q, t, c)
		for q in ds: if q.n >= 0: q.d.body.advance(2)
	print("%d tries, %d ran: %s   ends %.2f m away, %.2f rad off" % [done, ran, ends, nears.reduce(func(x, y): return x + y, 0.0) / done, offs.reduce(func(x, y): return x + y, 0.0) / done]); get_tree().quit()
