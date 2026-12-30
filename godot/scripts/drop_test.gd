extends Node3D
## A splash of blood seen close to, for looking at the shape of the drops.   drop_test.tscn -- trial <png>
func _ready() -> void:
	var fx := Impact.new(); add_child(fx); var c := Camera3D.new(); c.fov = 22; c.position = Vector3(0, 0.12, 1.3); add_child(c); c.look_at(Vector3(0, 0.12, 0)); c.current = true
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.5, 0.5, 0.52); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.6, 0.6, 0.65); add_child(e)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-50, 30, 0); l.light_energy = 2.0; add_child(l)
	for i in 6: await get_tree().process_frame
	fx.throw("drops", Vector3.ZERO, Vector3(0.3, 1, 0), null, 1.0); fx.throw("drops", Vector3.ZERO, Vector3(-0.3, 1, 0), null, 1.0)
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[1]); get_tree().quit()
