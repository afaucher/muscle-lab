extends "res://scripts/beast_photo.gd"
## Frames of one creature moving, camera going along: -- film out name from to fps angle0 angle1 distance
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; var a := OS.get_cmdline_user_args(); stage()
	for l in lamps.slice(1): l[0].shadow_enabled = false
	var b := Beast.new(); add_child(b); b.setup(a[2])
	var t0 := float(a[3]); var n := int((float(a[4]) - t0) * float(a[5])); var at := Vector3.ZERO; var tall := 0.0
	for i in n:
		b.show_at(t0 + i / float(a[5])); var lo := Vector3(9, 9, 9); var hi := -lo
		for s in b.skels.size(): for j in b.bones: if b.info.pieces[s].keep[j]: var p: Vector3 = b.skels[s].get_bone_global_pose(j).origin; lo = lo.min(p); hi = hi.max(p)
		var mid := (lo + hi) * 0.5; at = mid if i == 0 else at.lerp(mid, 0.08); if i == 0: tall = hi.y
		at.y = tall * (0.52 if a.size() < 10 else float(a[9])); for l in lamps: l[0].position = l[1] + Vector3(at.x, 0, at.z)
		var g := deg_to_rad(lerpf(float(a[6]), float(a[7]), i / float(n))); cam.position = at + Vector3(sin(g), 0.24, cos(g)) * float(a[8]); cam.look_at(at)
		RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [a[1], a[2], i], 0.93); RenderingServer.render_loop_enabled = false
	get_tree().quit()
