extends Node3D
## Pictures of your own body. -- body <dir>: standing, ducked, walking, looking down, and what a bullet is measured against
var cam := Camera3D.new(); var body := PlayerBody.new(); var gun: FirstPerson; var held := Node3D.new(); var out := ""
func _ready() -> void:
	out = OS.get_cmdline_user_args()[1]; DirAccess.make_dir_recursive_absolute(out); RenderingServer.render_loop_enabled = false
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.10, 0.11, 0.13); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.6, 0.65, 0.75); e.environment.ambient_light_energy = 0.8; e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC; add_child(e)
	for q in [[Vector3(-40, 35, 0), 2.2], [Vector3(-15, -120, 0), 0.9]]: var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_energy = q[1]; l.shadow_enabled = q[1] > 2.0; add_child(l)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(8, 8); var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.16, 0.17, 0.18); fm.roughness = 0.9; pm.material = fm; fl.mesh = pm; add_child(fl)
	cam.fov = 34; cam.near = 0.03; add_child(cam); add_child(body); gun = FirstPerson.new(); add_child(gun); gun.scale = Vector3.ONE * 0.8; gun.set_process(false); hide_sleeves(gun, true)
	var eye := Vector3(0, 1.55, 0); body.seen(true); _settle(eye, 0.0, 0.0)
	await _snap("front", Vector3(0.9, 1.35, -3.6), Vector3(0, 0.84, 0)); await _snap("side", Vector3(3.7, 1.2, -0.3), Vector3(0, 0.84, 0)); await _snap("back", Vector3(-1.4, 1.4, 3.4), Vector3(0, 0.84, 0))
	_shapes(); await _snap("hit_front", Vector3(0.9, 1.35, -3.6), Vector3(0, 0.84, 0)); await _snap("hit_side", Vector3(3.7, 1.2, -0.3), Vector3(0, 0.84, 0)); _clear()
	_old(eye); await _snap("old_front", Vector3(0.9, 1.35, -3.6), Vector3(0, 0.84, 0)); await _snap("old_side", Vector3(3.7, 1.2, -0.3), Vector3(0, 0.84, 0)); _clear()
	for i in 30: eye.y = lerpf(1.55, 0.83, i / 29.0); _settle(eye, 0.0, i / 29.0, 1)
	_settle(eye, 0.0, 1.0); await _snap("duck", Vector3(2.4, 1.1, -2.6), Vector3(0, 0.5, 0))
	eye = Vector3(0, 1.55, 0); for i in 60: eye.z -= 0.03; _settle(eye, 0.0, 0.0, 1)
	await _snap("walk", Vector3(3.6, 1.2, -2.0), Vector3(0, 0.84, -1.8))
	_settle(eye, 0.0, 0.0); body.seen(false); hide_sleeves(gun, false); gun.scale = Vector3.ONE; cam.fov = 70
	for q in [["down", -1.4, 0.0], ["down2", -0.95, 0.3]]:
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(q[1], q[2], 0)), eye); gun.global_transform = cam.global_transform; gun.aim(cam.global_position + cam.global_basis * Vector3(0, 0, -12)); gun.sway(0.02); body.elbows(gun.elbows()); body.stand(eye, q[2], 0.02); await _shot(q[0])
	get_tree().quit()
func hide_sleeves(g: Node, off: bool) -> void:
	for c in g.get_children():
		if c is MeshInstance3D and c.mesh and c.mesh.resource_path.contains("_sleeve"): c.visible = not off
		hide_sleeves(c, off)
func _settle(eye: Vector3, yaw: float, down: float, n := 90) -> void:
	for i in n:
		var b := Basis(Vector3.UP, yaw); gun.global_transform = Transform3D(b.scaled(Vector3.ONE * 0.8), eye + b * Vector3(-0.09, -0.05, -0.07)); gun.aim(gun.global_position + b * Vector3(0, 0, -12)); gun.sway(0.02); body.arms(gun.wrists()); body.stand(eye, yaw, 0.02, down)
func _snap(n: String, from: Vector3, at: Vector3) -> void: cam.look_at_from_position(from, at); await _shot(n)
func _shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png"); RenderingServer.render_loop_enabled = false
func _pill(a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var o := MeshInstance3D.new(); var c := CapsuleMesh.new(); c.radius = r; c.height = a.distance_to(b) + 2.0 * r; var m := StandardMaterial3D.new(); m.albedo_color = col; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.rim_enabled = true; c.material = m; o.mesh = c; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); o.add_to_group("pill")
	var y := (a - b).normalized(); var x := y.cross(Vector3.FORWARD).normalized() if absf(y.z) < 0.9 else y.cross(Vector3.UP).normalized(); o.global_transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
func _shapes() -> void:
	for s in body.shapes(): _pill(s[0], s[1], s[2], Color(0.2, 0.9, 1.0, 0.30))
func _old(eye: Vector3) -> void: _pill(eye, Vector3(eye.x, eye.y - 1.05, eye.z), 0.23, Color(1.0, 0.45, 0.1, 0.38))
func _clear() -> void:
	for n in get_tree().get_nodes_in_group("pill"): n.remove_from_group("pill"); n.queue_free()
