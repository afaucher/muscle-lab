extends Node3D
## Test: a body cut at the waist (or, for comparison, with both legs off) dragging itself along. -- <half|legs|whole> <tries> [picture folder]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var out := a[2] if a.size() > 2 else ""; var cam: Camera3D
	if out:
		cam = Camera3D.new(); add_child(cam); cam.fov = 40; var sun := DirectionalLight3D.new(); add_child(sun); sun.rotation_degrees = Vector3(-50, 35, 0); sun.shadow_enabled = true; var w := WorldEnvironment.new(); w.environment = Environment.new(); w.environment.background_mode = Environment.BG_COLOR; w.environment.background_color = Color(0.05, 0.06, 0.07); w.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; w.environment.ambient_light_color = Color(0.55, 0.6, 0.7); w.environment.ambient_light_energy = 0.5; add_child(w)
		var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(30, 30); var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.22, 0.22, 0.21); fm.roughness = 0.8; fl.material_override = fm; add_child(fl)
	var d := DemonView.new(); add_child(d); d.setup(); var secs := []
	if a[0] == "split":      # blown in two while standing
		var fb := StaticBody3D.new(); var fs := CollisionShape3D.new(); fs.shape = WorldBoundaryShape3D.new(); fb.add_child(fs); add_child(fb)
		d.fighter.hold("bare"); d.body.advance(30); d.body.sync(); d.refresh(1.0); d.ripped["waist"] = 2.0; var bit := d.come_apart(Vector3(0, 0, -1), 20.0); print("piece ", bit != null, " plan ", d.plan.name)
		for i in 130:
			d.body.advance(2); d.body.sync(); d.refresh(1.0); d.guts.step(0.02); await get_tree().physics_frame
			if i in [3, 16, 40, 128]: cam.look_at_from_position(Vector3(1.9, 1.1, 2.2), Vector3(0, 0.5, 0)); for k in 4: await get_tree().process_frame
			if i in [3, 16, 40, 128]: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/half%d.png" % [3, 16, 40, 128].find(i))
		get_tree().quit(); return
	for n in int(a[1]):
		seed(n * 77 + 5); d.restore(); d.body.sync()
		if a[0] == "half": d.halve()
		if a[0] == "legs":
			for m in ["femur_r", "femur_l"]: var b := d._bone(m); var at: Vector3 = (d.body.bone_pose(b) * d.body.bind(b)).affine_inverse() * d.body.bone_middle(b); var l: Dictionary = d.body.level(b, at); d.broken[m] = {bone = b, at = at, i = -1, off = true}; d.body.break_bone(b, 0.0); var piece := d._off(b, at, l, Vector3.BACK, 0.0); d.pieces.erase(piece); piece.queue_free()
		d.body.lay(); d.body.sync(); var s := d.body.position(); var to := s + Vector3(randf_range(-2.0, 2.0), 0, 5.0); var t := 0.0; var got := -1.0; var shot := 0
		while t < 45.0:
			d.body.crawl_to(to); d.body.advance(2); d.body.sync(); t += 0.02; if d.guts: d.refresh(1.0); d.guts.step(0.02)
			var h: Vector3 = d.body.crawl_state().head; if Vector2(h.x - to.x, h.z - to.z).length() < 0.8: got = t; break
			if out and t > 4.0 + shot * 0.9:
				d.refresh(1.0); var m: Vector3 = d.body.bone_pose(d._bone("torso")).origin; var v: Vector3 = [Vector3(1.5, 0.9, 0.2), Vector3(0.7, 0.7, -1.5), Vector3(-0.3, 0.45, 1.7), Vector3(0.5, 0.35, -0.9)][shot]; cam.look_at_from_position(m + v, m + Vector3(0, -0.05, -0.15)); for k in 4: await get_tree().process_frame
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/half%d.png" % shot); shot += 1; if shot > 3: get_tree().quit(); return
		secs.append(got); var c: Dictionary = d.body.crawl_state(); print("%s %d: %s  can: reach %.2f %.2f  doing %s chest %.2f  lost %.2f" % [a[0], n, "there in %.1f s" % got if got > 0 else "not there", d.can().reach_r, d.can().reach_l, c.doing, c.chest_down, d.lost_flesh()])
	var ok := secs.filter(func(x): return x > 0); print("%s: %d of %d, %.1f s" % [a[0], ok.size(), secs.size(), ok.reduce(func(x, y): return x + y, 0.0) / maxf(1, ok.size())]); get_tree().quit()
