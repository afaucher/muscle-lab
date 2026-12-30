extends Node3D
## Everything that flies off when something is hit, seen close to: blood, the two kinds of head-shot spray, bone, stone, sparks, embers.   drop_test.tscn -- trial <png>
func _ready() -> void:
	seed(3); var fx := Impact.new(); add_child(fx); var c := Camera3D.new(); c.fov = 22; add_child(c); c.current = true; var d := DemonView.new(); add_child(d); d.setup(); d.visible = true; d.outer.visible = false; d.position.y = -50.0
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.5, 0.5, 0.52); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.6, 0.6, 0.65); add_child(e)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-50, 30, 0); l.light_energy = 2.0; add_child(l); for i in 4: await get_tree().process_frame
	var n := 0; var out: String = OS.get_cmdline_user_args()[1]
	for what in ["blood", "head_blood", "head_bone", "bone", "stone", "sparks", "embers"]:
		var o := Vector3(n * 12.0, 0, 0); n += 1; var near := 0.55 if what.begins_with("head") else 1.0; c.position = o + Vector3(0, 0.12, near); c.look_at(o + Vector3(0, 0.12, 0))
		match what:
			"blood": for x in [0.3, -0.3]: fx.throw("drops", o, Vector3(x, 1, 0), null, 1.0)
			"head_blood", "head_bone": for i in 3: d.face._spray(d.to_local(o), Vector3.UP, what == "head_bone", 1.5)
			"bone", "stone": for x in [0.3, -0.3, 0.0]: fx.throw("chips", o, Vector3(x, 1, 0), Color(0.75, 0.66, 0.55) if what == "bone" else Impact.CHIP.stone, 1.0)
			_: fx.throw(what, o, Vector3.UP, null, 1.0)
		for i in 7: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, what])
	d.body.sync(); get_tree().quit()
