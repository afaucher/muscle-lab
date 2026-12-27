extends Node3D
## Test: a demon with limbs off, nothing else in the scene. -- <picture folder>
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]; var cam := Camera3D.new(); add_child(cam); cam.fov = 40; var sun := DirectionalLight3D.new(); add_child(sun); sun.rotation_degrees = Vector3(-35, 25, 0); var fill := OmniLight3D.new(); add_child(fill); fill.position = Vector3(-1.5, 1.6, 2); fill.light_energy = 1.5
	var w := WorldEnvironment.new(); w.environment = Environment.new(); w.environment.background_mode = Environment.BG_COLOR; w.environment.background_color = Color(0.05, 0.06, 0.07); w.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; w.environment.ambient_light_color = Color(0.5, 0.55, 0.6); w.environment.ambient_light_energy = 0.4; add_child(w)
	var d := DemonView.new(); add_child(d); d.setup(); d.fighter.hold("club"); d.body.advance(20); d.body.sync(); d.refresh(1.0); var pic := 0
	for q in [["", 0], ["humerus_l", 1], ["tibia_r", 1], ["neck", 1]]:
		if q[0] != "":
			var i := d._bone(q[0]); var at: Vector3 = d.body.bind(i).affine_inverse() * (d.body.bone_pose(i).affine_inverse() * d.body.bone_middle(i)); var l := d.body.level(i, at); print(q[0], " ", l)
			for k in d.body.blast(d.body.bone_pose(i) * d.body.bind(i) * at, 0.05): d.tear(k, 0.02)
			var piece := d._off(i, at, l, Vector3(0, 0, -1), 0.0); piece.freeze = true; piece.position += Vector3(0.25 if l.limb % 2 == 0 else -0.25, 0.1, 0.15); d.body.sync(); d.refresh(1.0)
		if OS.has_environment("ZOOM"):
			for v in [["outer", d.outer], ["inner", d.inner], ["bone", d.bone]]: v[1].visible = OS.get_environment("ZOOM") == v[0]
		if OS.has_environment("HIDE") and pic == 1:
			var ms := get_tree().root.find_children("*", "GeometryInstance3D", true, false); var k := OS.get_environment("HIDE"); print(ms.map(func(m): return str(m.get_parent()).left(30) + " " + str(m.get_path()).right(60)) if k == "-1" else "")
			for m in ms.size(): if k != "-1" and m != int(k): ms[m].visible = false
		if pic > 1: break
		if OS.has_environment("CLOSE") and pic > 0: cam.fov = 14; cam.look_at_from_position(Vector3(1.6, 1.0, 2.2), Vector3(0.28, 1.25, 0.05)); for k in 3: await get_tree().process_frame
		if OS.has_environment("CLOSE") and pic > 0: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/close.png"); break
		cam.fov = 40 if not OS.has_environment("ZOOM") else 14
		cam.look_at_from_position(Vector3(0.7, 1.35, 2.6), Vector3(0, 0.95, 0) if not OS.has_environment("ZOOM") else Vector3(0.28, 0.95, 0.0)); for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/cut%d.png" % pic); print("saved ", pic); pic += 1
	get_tree().quit()
