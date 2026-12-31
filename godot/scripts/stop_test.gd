extends "res://scripts/clip.gd"
## Does it stop when it gets to you at a run? 6 m, straight at someone who stands still: is it on its feet, near and facing you 3 s after it gets there?
## With FILM=<folder> (and a screen) the tries in PICK=1,2,3 are filmed from the side.
## godot --headless --path . res://stop_test.tscn -- <tries> [trace]. NATURE is how it is; it always runs.
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); many = int(a[0]) if a.size() else 24; var trace := a.size() > 1; _set_up(); var t := ["x", "", "", "", 20.0, "bare", "", "", "run", 6.0]; var begun := 0; var done := 0; var ends := {}; var ran := 0; var nears := []; var blows := []; var hards := []; var grabs := []; var offs := []
	if trace: for q in ds: q.d.fighter.struck.connect(func(a_: String, v_: float, _x: Vector3): print("BLOW #%d %s HIT %.1f m/s, %.2f s after 1.5 m, far %.2f" % [q.n, a_, v_, q.d.body.status().time - q.two, q.d.fighter.distance(q.d.mind.target)])); q.d.fighter.missed.connect(func(a_: String, by: float): print("BLOW #%d %s missed by %.2f, %.2f s after 1.5 m, blow time %.2f nearest at %.2f, holds %s side %d grip %d" % [q.n, a_, by, q.d.body.status().time - q.two, q.d.body.arm_state().time, q.d.body.arm_state().near_t, q.d.fighter.holding, q.d.fighter.side, q.d.fighter.grip_side]))
	for q in ds: q.n = -1; q.end = ""; q.d.mind.rammed.connect(func(v: float): q.rams = q.get("rams", 0) + 1; q.last_ram = v); q.d.fighter.struck.connect(func(a_: String, v_: float, _x: Vector3): if q.get("blow", -1.0) < 0.0 and q.get("two", -1.0) >= 0.0: q.blow = q.d.body.status().time - q.two; q.hard = v_; q.with = a_)
	var film := OS.get_environment("FILM"); var pick: Array = Array(OS.get_environment("PICK").split(",")).map(func(x): return int(x)); var kept := {}; var ends_at := {}
	if film != "": RenderingServer.render_loop_enabled = false; _room(); get_window().size = Vector2i(640, 400)
	while done < many:
		for q in ds:
			var d: DemonView = q.d; d.body.sync(); d.refresh(1.0); d.fighter.watch(); var c: float = d.body.status().time
			if q.n >= 0 and c > 0.6:
				var far: float = d.fighter.distance(d.mind.target); var off: float = d.body.off_heading(d.to_local(d.mind.target)); var at := d.to_global(d.body.position()); q.v = lerpf(q.v, at.distance_to(q.was) / 0.02, 0.1); q.was = at; var w := d.body.walking()
				if w.running: q.ran = true
				if trace and far < 2.0 and fmod(c, 0.1) < 0.02 and (q.there < 0.0 or c < q.there + 2.6): print("#%d %.1f far %.2f off %+.2f v %.2f %s%s hurry %s style %s doing %s %s limp %s grip %d hand %.2f from %.2f holds %s pace %.2f blow at %.2f fist %.2f" % [q.n, c, far, off, q.v, w.phase, " RUN" if w.running else " G" if w.gathering else "", d.manner.hurry, d.manner.now, d.mind.now, d.fighter.doing, d.body.is_limp(), d.fighter.grip_side, d.to_global(d.body.hand_pose(maxi(0, d.fighter.grip_side)).origin).distance_to(d.fighter.grip_at) if d.fighter.grip_side >= 0 else 9.9, d.to_global(d.body.hand_pose(maxi(0, d.fighter.grip_side)).origin).y, d.fighter.holding, d.mind._pace, d.body.arm_state().time, d.body.arm_state().nearest])
				if q.two < 0.0 and far < 1.5: q.two = c
				if q.caught < 0.0 and d.fighter.holding: q.caught = c - q.two; grabs.append(q.caught)
				if q.there < 0.0 and far < 1.0: q.there = c; q.vin = q.v
				q.least = minf(q.least, far); var end := ""
				if d.body.is_limp(): end = "fell on the way" if q.there < 0.0 else "fell %s" % ("at once" if c < q.there + 1.0 else "soon after" if c < q.there + 2.0 else "later")
				elif q.there > 0.0 and c > q.there + 3.0: end = "ok" if far < 1.1 and absf(off) < 0.6 else "past you or turned away"
				elif c > 25.0: end = "never came"
				if end != "": ends[end] = ends.get(end, 0) + 1; done += 1; blows.append(q.blow if q.blow >= 0.0 else 99.0); if q.blow >= 0.0: hards.append(q.hard)
				if end != "": ran += 1 if q.ran else 0; nears.append(far); offs.append(absf(off)); if trace: print("== #%d %s, ran %s, came in at %.2f m/s, now %.2f off %.2f, rams %d" % [q.n, end, q.ran, q.vin, far, off, q.get("rams", 0)])
				if end != "": q.n = -1
			if q.n < 0:
				if begun >= many: q.kind = "idle"; d.body.advance(0); continue
				q.n = begun; begun += 1; seed(q.n * 7919 + 13); d.restore(); d.position = q.at; d.rotation = Vector3.ZERO; d.beat = randf() * 20.0; d.gait_mix = 0.0; d.manner = Menace.Gait.new(); d.mind.forget(); d.mind.nature_name = OS.get_environment("NATURE") if OS.has_environment("NATURE") else "steady"; d.mind.nature = Mind.NATURES[d.mind.nature_name]; d.fighter.hold(OS.get_environment("HOLD") if OS.has_environment("HOLD") else "bare"); q.end = ""; q.kind = OS.get_environment("KIND") if OS.has_environment("KIND") else "run"; q.hurt = false; d.dead = false; q.from = 1.0; q.up = 0.0; c = 0.0; q.turn = randf_range(-0.5, 0.5); q.pushed = false; q.tries = 0; q.there = -1.0; q.vin = 0.0; q.v = 0.0; q.was = q.at; q.least = 9.0; q.ran = false; q.rams = 0; q.two = -1.0; q.caught = -1.0; q.blow = -1.0; q.hard = 0.0
			_live(q, t, c)
			if film != "" and q.n in pick: _seen(q, t, c); if q.there > 0.0: ends_at[q.n] = q.there; kept[q.n] = tapes[d]
		for q in ds: if q.n >= 0: q.d.body.advance(2)
	print("%d tries, %d ran: %s   ends %.2f m away, %.2f rad off" % [done, ran, ends, nears.reduce(func(x, y): return x + y, 0.0) / done, offs.reduce(func(x, y): return x + y, 0.0) / done])
	blows.sort(); hards.sort(); print("first blow landed in %d of %d, middle %.1f s after coming within 1.5 m, at %.1f m/s; within 1.5 s: %d; took hold in %d" % [hards.size(), done, blows[done / 2], hards[hards.size() / 2] if hards.size() else 0.0, blows.filter(func(x): return x < 1.5).size(), grabs.size()])
	for q in ds: q.d.body.sync()
	for n in pick: if film != "" and kept.has(n): await _show_try(kept[n].at, ends_at.get(n, 9.0), "%s/%02d" % [film, n])
	get_tree().quit()

func _show_try(at: Array, there: float, out: String) -> void:
	var d: DemonView = ds[0].d; for q in ds: q.d.visible = q.d == d
	DirAccess.make_dir_recursive_absolute(out); d.restore(); d.position = Vector3.ZERO; d.rotation = Vector3.ZERO; d.body.sync(); you.visible = true; you._begun = false; var j := 0; var k := 0; var c := there - 1.8; RenderingServer.render_loop_enabled = true
	while c < minf(at[-1].c, there + 3.0):
		while j < at.size() - 1 and at[j + 1].c <= c: j += 1
		var s: Dictionary = at[j]; var u: Dictionary = at[mini(j + 1, at.size() - 1)]; var w := clampf((c - s.c) / maxf(0.01, u.c - s.c), 0.0, 1.0); d.refresh(1.0)
		for i in s.pose.size(): d.skel.set_bone_global_pose(i, (s.pose[i] as Transform3D).interpolate_with(u.pose[i], w))
		d.head.transform = (s.head as Transform3D).interpolate_with(u.head, w); d.state.update(Image.create_from_data(d.parts.size(), 2, false, Image.FORMAT_RGBAF, s.state)); d.face._snarl = s.snarl; d.face.step(0.04); d.face.push(); d.eyes.look = s.feet + Vector3(0, 1.4, 0)
		you.stand(s.feet + Vector3(0, 1.55, 0), atan2(s.feet.x, s.feet.z), 0.04); var f: Vector3 = (s.feet * Vector3(1, 0, 1)).normalized(); var side := Vector3(f.z, 0, -f.x); var to: Vector3 = s.feet * Vector3(1, 0, 1) - f * 1.0 + Vector3(0, 0.9, 0); cam.look_at_from_position(to + side * 4.6 + f * -0.6 + Vector3(0, 0.45, 0), to)
		await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [out, k], 0.93); k += 1; c += 0.04
	RenderingServer.render_loop_enabled = false; print("filmed %s: %d pictures" % [out, k])

