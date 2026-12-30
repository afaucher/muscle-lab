extends "res://scripts/beast_photo.gd"
## A head shot, a bullet on stone and an arm coming off, close to and a sixtieth of a second apart:   --fixed-fps 60 hits_test.tscn -- trial <folder>      or: -- time   (what one spray costs)
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; var a := OS.get_cmdline_user_args(); stage(); seed(8); for l in lamps.slice(1): l[0].shadow_enabled = false
	var fx := Impact.new(); add_child(fx); var d := DemonView.new(); add_child(d); d.setup(); d.restore(); for i in 12: d.gather(0.016); d.launch(func(_v, _t): pass); d.body.sync()
	d.refresh(1.0)
	if a[0] == "time":
		var worst := 0; var all := 0
		for i in 200: var t := Time.get_ticks_usec(); d.face._spray(Vector3(0, 1.6, 0.1), Vector3.UP, i % 2 == 0, 1.0); t = Time.get_ticks_usec() - t; all += t; worst = maxi(worst, t)
		print("one head-shot spray: %.3f ms, worst %.3f ms" % [all / 200000.0, worst / 1000.0]); d.body.sync(); get_tree().quit(); return
	DirAccess.make_dir_recursive_absolute(a[1]); var wall := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(1, 1, 0.3); wall.mesh = b; wall.position = Vector3(3, 0.5, 0); add_child(wall)
	for what in ["head", "stone", "arm"]:
		var at: Vector3 = {head = d.body.bone_middle(d._bone("head")), stone = Vector3(3, 0.6, 0.15), arm = d.body.bone_middle(d._bone("humerus_r"))}[what]; var near: float = {head = 0.75, stone = 0.6, arm = 1.1}[what]
		var dir := Vector3(0.1, -0.05, -1).normalized(); cam.position = at + Vector3(0.75, 0.25, 0.75) * near; cam.look_at(at + Vector3(0, 0.03, 0.03)); for l in lamps: l[0].position = l[1] + Vector3(at.x, 0, 0)
		RenderingServer.render_loop_enabled = true; await get_tree().process_frame
		match what:
			"head": var h := d.shoot(at - dir * 2.0, dir); d.face.shot(h, dir, 0.012); fx.blood(h.point, h.normal, dir, 1.0, func(_a, _b, _c): return {})
			"stone": fx.hit("stone", at, Vector3(0, 0, 1), dir)
			"arm":
				for i in 8: d.limb_shot(d.limb_on(at - dir * 2.0, dir, 9.0), dir, 1.3, 3.0)
				var bit := d.come_apart(dir, 3.0); if bit: at = bit.global_position
				fx.blood(at, Vector3.UP, dir, 2.0, func(_a, _b, _c): return {}); fx.throw("chips", at, (Vector3.UP - dir).normalized(), Color(0.75, 0.66, 0.55), 1.0); print("arm off: ", bit != null)
		for i in 5:
			await get_tree().process_frame; await RenderingServer.frame_post_draw
			if i in [1, 4]: get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [a[1], what, i])
		RenderingServer.render_loop_enabled = false
	d.body.sync(); get_tree().quit()
