extends "res://bench/beast_photo.gd"
## Stills of the two-headed demon: godot --path . res://bench/two_photo.tscn -- out [close|all]
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; stage(); var a := OS.get_cmdline_user_args(); var out := a[0]
	var d := DemonView.new(); add_child(d); d.setup(); d.fighter.hold("bare"); d.body.advance(60); d.body.sync(); d.refresh(1.0)
	var t0 := Time.get_ticks_msec(); d.grow_head(); var th := d.twin; print("built in %d ms" % (Time.get_ticks_msec() - t0))
	for i in 40:
		d.refresh(1.0)
		d.eyes.look = Vector3(-0.5, 1.55, 1.5)
		th.show_now(0.05)
	if OS.has_environment("DEAD"):
		var k := int(OS.get_environment("DEAD")); var N = th.necks[k]; th.lose(k); N.face.crack(Vector3(0.02, 1.655, 0.055), 0.017, Vector3(0, 0, -1)); N.face.brain_hit(Vector3(0.02, 1.655, 0.03), 0.02)
		for i in int(OS.get_environment("AFTER") if OS.has_environment("AFTER") else "70"): d.refresh(1.0); th.show_now(0.03); if i % 40 == 0: th.necks[1 - k].face.scream(1.6)
	var m := Vector3(0, 1.50, 0); var V := [[Vector3(0, 0.05, 1.75), m], [Vector3(-1.15, 0.12, 1.25), m], [Vector3(0.55, 0.45, -1.6), m], [Vector3(-0.9, -0.2, 3.9), Vector3(0, 0.95, 0)]]
	if a.size() > 1 and a[1] == "dead": V = [[Vector3(-0.2, 0.02, 0.85), m], [Vector3(0.5, 0.1, 0.65), m], [Vector3(-0.65, 0.1, 0.55), m], [Vector3(-0.3, 0.0, 2.6), Vector3(0, 1.1, 0)]]
	if a.size() > 1 and a[1] == "close": V = [[Vector3(-0.2, 0.02, 0.85), m], [Vector3(0.04, 0.16, 0.42), m + Vector3(0.01, 0.0, 0)], [Vector3(0.0, 0.3, -0.85), m], [Vector3(0.65, 0.15, 0.6), m]]
	for v in V.size():
		cam.position = V[v][1] + V[v][0]; cam.look_at(V[v][1]); RenderingServer.render_loop_enabled = true
		for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/two%d.png" % [out, v]); RenderingServer.render_loop_enabled = false
	d.body.sync(); get_tree().quit()
