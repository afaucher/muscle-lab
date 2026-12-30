extends "res://scripts/stage.gd"
## What is drawn in front of what: guns lying about, supplies, bottles, crates, bullet marks and steam, and a gun in the next hall behind a shut door.
##   order_test.tscn -- trial <folder>     two pictures each, from a little to the left and to the right, because sorting by distance flips as you move
func _ready() -> void:
	super(); set_process(false); var out := OS.get_cmdline_user_args()[1]; DirAccess.make_dir_recursive_absolute(out); await _pics(out); get_tree().quit()
func _still(b: RigidBody3D) -> void: b.freeze = true
func _pics(out: String) -> void:
	RenderingServer.render_loop_enabled = false; next_at = 1e9; clock = 3.0; hud.visible = false; for d in pool: _park(d)
	loose.empty(); for i in 3: await get_tree().physics_frame
	for q in [["shotgun", Vector3(-1.15, 0.45, 0.6)], ["mg", Vector3(1.45, 1.0, -1.2)], ["medkit", Vector3(-0.55, 0.3, 0.7)]]: loose.find(q[0], q[1], _shape_of(q[0]))
	for q in [["box", Vector3(-1.1, 0, 1.5)], ["box", Vector3(-1.1, 0.365, 1.5)], ["box", Vector3(-0.6, 0, 1.5)], ["box", Vector3(0.55, 0, 1.6)], ["bottle", Vector3(0.45, 0.365, 1.6)], ["jar", Vector3(0.62, 0.365, 1.6)], ["box", Vector3(0.75, 0, -1.6)], ["box", Vector3(0.75, 0.365, -1.6)], ["bottle", Vector3(0.62, 0.73, -1.6)], ["jar", Vector3(0.85, 0.73, -1.6)], ["bottle", Vector3(-0.6, 0.365, 1.5)]]: _still(loose.add(q[0], q[1]))
	var st: Node3D = load("res://world/steam.gd").make([[Vector3(0.7, 0.0, -0.3), 2.6, 1.0, 0.95]], Vector3(1.5, 3.0, -2.5), Color(0.75, 0.9, 1.0)); add_child(st)
	for p in [Vector3(0.62, 0.55, -1.40), Vector3(0.86, 0.25, -1.40), Vector3(0.72, 0.42, -1.40)]: fx.mark("wood", p, Vector3(0, 0, 1), 0.10)
	for v in [["crates_a", Vector3(-0.25, 1.35, 4.0), Vector3(0.05, 0.55, 0.0)], ["crates_b", Vector3(0.9, 1.35, 4.0), Vector3(0.2, 0.55, 0.0)]]: await _pic(out, v)
	st.visible = false; loose.empty(); _go_to(1); loose.empty(); for i in 2: await get_tree().physics_frame
	loose.find("shotgun", Vector3(-0.3, 1.3, 4.0), _shape_of("shotgun")); loose.find("mg", Vector3(0.45, 1.5, 2.0), _shape_of("mg"))
	await _pic(out, ["door", Vector3(0.1, 1.55, 8.4 + 5.5), Vector3(0.0, 1.35, 8.0)])
func _pic(out: String, v: Array) -> void:
	eye = v[1]; var d: Vector3 = (v[2] - v[1]).normalized(); face_yaw = atan2(-d.x, -d.z); face_pitch = asin(d.y); _aim_cam(); _shine(0.1); RenderingServer.render_loop_enabled = true
	for i in 5: _aim_cam(); fx.step(0.02); await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, v[0]]); print("saved ", v[0]); RenderingServer.render_loop_enabled = false
