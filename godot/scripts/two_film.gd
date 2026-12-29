extends "res://scripts/two_photo.gd"
## The two-headed demon alive, then with one head shot out: -- out seconds fps which
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; stage(); var a := OS.get_cmdline_user_args(); var fps := float(a[2]); var k := int(a[3]); seed(4)
	var d := DemonView.new(); add_child(d); d.setup(); d.fighter.hold("bare"); d.body.advance(80); d.body.sync(); d.refresh(1.0); d.grow_head(); var th := d.twin
	var dt := 1.0 / fps; var shot_at := 4.0; var hit := false; var called := 0
	for i in 30: th.show_now(0.05)
	for i in int(float(a[1]) * fps):
		var t := i * dt; d.body.advance(roundi(dt * 100.0)); d.body.sync(); d.refresh(1.0); var u := smoothstep(0.0, 1.0, t / float(a[1])); var g := lerpf(-0.75, 0.55, u)
		cam.position = Vector3(sin(g) * 1.28, 1.56 + 0.05 * sin(t * 0.5), cos(g) * 1.28); cam.look_at(Vector3(0, 1.47, 0))
		for n in th.necks: n.look = cam.position + (Vector3(0.9, 0.0, 0) if n.k == 1 and t > 1.3 and t < 2.3 else Vector3.ZERO); n.face.snarl(0.55 if t > 1.0 + n.k * 0.7 and t < 3.0 else 0.0)
		if t >= shot_at and not hit:
			hit = true; var N = th.necks[k]; var at := Vector3(-0.022, 1.652, 0.057); N.face.crack(at, 0.016, Vector3(0, 0, -1)); N.face.brain_hit(at - Vector3(0, 0, 0.025), 0.02); var p: Vector3 = N.head.transform * at; N.face._spray(p, Vector3(0, 0.5, 0.9), true, 1.6); N.face._spray(p, Vector3(0, 0.4, 0.9), false, 2.4); N._speed = Vector3(-9.0, 1.0, -3.0 * N.carry.side); N.die(); th.necks[1 - k].eyes.hurt(1.0)
		if hit and called == 0 and t > shot_at + 0.45: called = 1; th.necks[1 - k].enrage()
		if called == 1 and t > shot_at + 3.2: called = 2; th.necks[1 - k].face.scream(1.5)
		th.show_now(dt); RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [a[0], i], 0.93); RenderingServer.render_loop_enabled = false
	d.body.sync(); get_tree().quit()
