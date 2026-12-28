extends Node3D
## How much of the skin changes hands from one picture to the next as it walks: muscles showing through each other. -- flicker <dir>
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var out: String = a[1]; DirAccess.make_dir_recursive_absolute(out); RenderingServer.render_loop_enabled = false
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.02, 0.02, 0.025); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.6, 0.65, 0.7); e.environment.ambient_light_energy = 0.5; add_child(e)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, 40, 0); l.light_energy = 1.6; add_child(l); var cam := Camera3D.new(); cam.fov = 14; add_child(cam)
	seed(4); var d := DemonView.new(); add_child(d); d.setup(); d.body.walk_to(Vector3(0, 0, 9), 0.0, 0.3); var n := 0
	for i in 900:
		d.body.sync(); d.body.advance(1)
		if i < 500 or i % 50: continue
		d.body.sync(); d.refresh(1.0); d.face.step(0.02); var p: Vector3 = d.body.bone_middle(d._bone("torso")) + Vector3(0, [-0.1, -0.35, -0.6, 0.15][n % 4], 0); RenderingServer.render_loop_enabled = true
		for v in 2:
			cam.look_at_from_position(p + (Vector3(1.0, 0.1, 1.9) if v == 0 else Vector3(-0.9, 0.3, -1.4)), p + Vector3(0, -0.12 if v == 0 else 0.1, 0)); await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%d_%02d.png" % [out, v, n])
		n += 1; RenderingServer.render_loop_enabled = false
	get_tree().quit()
