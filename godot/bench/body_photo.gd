extends Node3D
## Pictures of the mixed bodies in the game's halls, with its own shaders and lamps. The bodies are not in the game.
## godot --path . res://bench/body_photo.tscn -- out 1,7,14 [views]      reads tmp/art/bNN.pose, written by creatures/posed.py
const SHOTS := {      # hall, where it stands, turned by (degrees), camera from the body's middle (in body sizes), up or down
	1: [0, Vector3(0.3, 0, -1.6), 18.0, Vector3(-0.35, -0.10, 1.35)], 2: [2, Vector3(0.2, 0, -1.2), 32.0, Vector3(0.25, -0.12, 1.30)], 3: [3, Vector3(0.2, 0, -1.3), -14.0, Vector3(0.22, -0.05, 1.25)], 4: [1, Vector3(0.1, 0, -1.0), 25.0, Vector3(-0.2, 0.05, 1.05)],
	6: [0, Vector3(0.3, 0, -1.4), 35.0, Vector3(-0.1, 0.12, 1.15)], 7: [1, Vector3(0.1, 0, -1.2), 30.0, Vector3(-0.05, 0.02, 0.72)], 11: [0, Vector3(0.3, 0, -2.0), 35.0, Vector3(-0.15, -0.12, 1.15)], 13: [3, Vector3(0.1, 0, -1.2), 38.0, Vector3(-0.1, 0.02, 1.10)],
	14: [0, Vector3(0.3, 0, -2.0), 28.0, Vector3(-0.15, -0.20, 1.15)], 15: [2, Vector3(0.2, 0, -1.6), 20.0, Vector3(-0.3, -0.10, 1.25)], 16: [1, Vector3(0.1, 1.0, -1.6), 25.0, Vector3(-0.2, -0.30, 1.20)], 18: [3, Vector3(0.2, 0, -1.6), 0.0, Vector3(0.2, -0.10, 1.25)], 20: [2, Vector3(0.2, 0, -1.6), 24.0, Vector3(-0.15, -0.12, 1.15)]}
var cam := Camera3D.new(); var air := WorldEnvironment.new(); var halls := {}
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); add_child(cam); cam.fov = 38; cam.current = true; add_child(air); get_window().size = Vector2i(1600, 1200)
	for n in a[1].split(","):
		var s: Array = SHOTS[int(n)]; for h in halls.values(): h.visible = false
		if not halls.has(s[0]): var d := Dockyard.new(); d.variant = s[0]; d.shared_world = true; d.quality = "high"; add_child(d); halls[s[0]] = d
		var dock: Dockyard = halls[s[0]]; dock.visible = true; air.environment = dock.env; dock.env.fog_light_color = Dockyard.TINT[s[0]][2]
		var b := body(int(n)); if b == null: continue
		add_child(b); b.rotation.y = deg_to_rad(s[2]); b.position = s[1]; var i: Dictionary = b.get_meta("info"); var lo := Vector3(i.lo[0], i.lo[1], i.lo[2]); var hi := Vector3(i.hi[0], i.hi[1], i.hi[2]); var mid := (lo + hi) * 0.5; b.position -= b.basis * Vector3(mid.x, 0, mid.z)
		if i.pipe: _pipes(b, i.pipe)
		var c := b.transform * mid; var way := (s[3] as Vector3).normalized(); var far := 0.6; var eye := c
		while far < 6.0:      # back off until the whole body is in the picture
			eye = c + way * far; eye.y = clampf(eye.y, 0.35, 3.0); cam.position = eye; cam.look_at(c); far += 0.05; var all := true
			for q in 8:
				var v := cam.global_transform.affine_inverse() * (b.transform * Vector3(lo.x if q & 1 else hi.x, lo.y if q & 2 else hi.y, lo.z if q & 4 else hi.z)); var h := tan(deg_to_rad(cam.fov * 0.5)) * -v.z * 0.93
				if v.z > -0.2 or absf(v.y) > h or absf(v.x) > h * 1.333: all = false
			if all: break
		for e: DemonEyes in b.get_meta("eyes"): e.look = eye; e.aiming = true
		for k in 40: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/body%02d.png" % [a[0], int(n)]); print("took ", n, " ", i.name, " from ", eye); b.queue_free()
	get_tree().quit()
func _process(dt: float) -> void:
	for b in get_children(): if b.has_meta("eyes"): for e: DemonEyes in b.get_meta("eyes"): e.step(Time.get_ticks_msec() * 0.001)
func body(n: int) -> Node3D:
	var f := FileAccess.open("res://tmp/art/b%02d.pose" % n, FileAccess.READ); if f == null: push_error("no pose for body %d: run creatures/posed.py" % n); return null
	var i: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8()); var root := Node3D.new(); root.set_meta("info", i); var eyes := []; var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
	for p in i.parts:
		var v := int(p[1]); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = f.get_buffer(12 * v).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(12 * v).to_vector3_array(); a[Mesh.ARRAY_TANGENT] = f.get_buffer(16 * v).to_float32_array(); a[Mesh.ARRAY_COLOR] = f.get_buffer(16 * v).to_color_array()
		for k in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2]: a[k] = f.get_buffer(16 * v).to_float32_array()
		var uv := PackedVector2Array(); uv.resize(v); a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = f.get_buffer(12 * int(p[2])).to_int32_array(); var me := ArrayMesh.new()
		me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (fl << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (fl << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (fl << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)); var m := ShaderMaterial.new()
		if p[0] == "flesh":
			m.shader = Shader.new(); m.shader.code = load("res://shaders/muscle.gdshader").code.replace("#define WOUNDS", "#define MERGED"); m.set_shader_parameter("state", ImageTexture.create_from_image(Image.create_from_data(1, 2, false, Image.FORMAT_RGBAF, PackedFloat32Array([0, 0, 0, 0, 0.03, 0, 0, 0]).to_byte_array())))
		else: m.shader = load("res://shaders/bone.gdshader")
		var o := MeshInstance3D.new(); o.mesh = me; o.material_override = m; root.add_child(o)
	for q in i.eyes:
		var e := DemonEyes.new(); e.style = "frantic"; root.add_child(e); e.transform = Transform3D(Basis(Vector3(q[0], q[3], q[6]), Vector3(q[1], q[4], q[7]), Vector3(q[2], q[5], q[8])), Vector3(q[9], q[10], q[11])); eyes.append(e)
	root.set_meta("eyes", eyes); return root
## What the ceiling hanger holds on to.
func _pipes(b: Node3D, at: Array) -> void:
	for p in at:
		var o := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.045; c.bottom_radius = 0.045; c.height = 9.0; o.mesh = c; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.20, 0.10, 0.06); m.metallic = 0.6; m.roughness = 0.55; o.material_override = m; o.rotation.x = PI * 0.5; o.position = Vector3(p[0], p[1], 0); b.add_child(o)
