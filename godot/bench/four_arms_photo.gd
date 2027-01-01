extends Node3D
## Four-armed man as a real enemy (physics, damage, face), in a hall: godot --path . res://bench/four_arms_photo.tscn -- out
var cam := Camera3D.new(); var d: DemonView; var out := ""; var n := 0
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]; DemonView.home = "res://bodies/four_arms"; seed(5); var h := Dockyard.new(); h.variant = 0; h.quality = "high"; add_child(h); add_child(cam); cam.fov = 40; cam.current = true; get_window().size = Vector2i(1200, 1200)
	d = DemonView.new(); add_child(d); if not d.setup(): get_tree().quit(1); return
	d.position = Vector3(0.3, 0, -3.2); d.fighter.hold("bare"); print("lights ", d.outer.mesh.get_aabb())
	await _run(1.6); await _shot("stand", Vector3(-0.7, 1.5, 0.0), 1.05); await _shot("side", Vector3(3.0, 1.4, -3.0), 1.05); await _shot("back", Vector3(0.9, 1.5, -6.2), 1.05); await _shot("chest", Vector3(-0.2, 1.45, -1.7), 1.3)
	d.body.walk_to(Vector3(0, 0, 4), 0.0, 0.3); await _run(2.4); await _shot("walk", Vector3(-1.0, 1.3, 1.2), 1.0); print("walking ", d.body.walking().phase, " ms ", d.body.status().ms_per_tick)
	for q in [["low arm", "low_ulna_r"], ["chest", "torso"], ["low chest", "chest_low_l"]]:
		var i := d._bone(q[1]); var c := d.to_global(d.body.bone_pose(i) * (d.body.bind(i) * (Vector3(-0.23, 1.12, -0.03) if q[1] == "low_ulna_r" else Vector3(0.07, 1.33, 0.06)))); var o := cam.global_position; var hit := d.shoot(o, (c - o).normalized())
		print(q[0], " hit: ", {} if hit.is_empty() else {name = d.title(hit.part) if hit.has("part") else "bone", low = d.parts[hit.part].get("low", 0) if hit.has("part") else -1, far = hit.distance})
		if hit.has("part"): for k in 3: d.tear(hit, 0.035)
	await _run(0.5); await _shot("shot", cam.global_position, 1.0)
	d.body.limp(true); await _run(1.5); await _shot("down", Vector3(-1.4, 1.3, 1.6), 0.3); get_tree().quit()
func _run(s: float) -> void:
	for k in int(s / 0.02): d.gather(0.02); d.launch(func(v, t): v.body.set_pose(Menace.pose(t, 0.0, true, 1.0 if v.body.walking().going else 0.0, true), 0.05)); if k % 5 == 0: await get_tree().process_frame
	d.body.sync(); d.refresh(1.0)
func _shot(name_: String, from: Vector3, up: float) -> void:
	var at := d.to_global(d.body.bone_middle(0)); at.y = up; cam.position = from; cam.look_at(at); d.eyes.look = from
	for k in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/four_%d_%s.png" % [out, n, name_]); n += 1
