extends Node3D
## Stills of the spliced creatures: godot --path . res://bench/beast_photo.tscn -- out names [seconds,...]
var cam: Camera3D; var lamps := []
func stage() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.030, 0.034, 0.040); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.62, 0.72, 0.85); e.ambient_light_energy = 0.35; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.ssao_enabled = true; e.ssao_radius = 0.3; e.ssao_intensity = 2.5; e.ssao_light_affect = 0.4; we.environment = e; add_child(we)
	for l in [[Vector3(-3.0, 4.0, 4.0), Color(1.0, 0.86, 0.70), 9.0], [Vector3(4.0, 3.0, 2.0), Color(0.55, 0.72, 1.0), 4.0], [Vector3(1.5, 3.5, -4.0), Color(0.75, 0.88, 1.0), 12.0]]:
		var s := SpotLight3D.new(); add_child(s); s.position = l[0]; s.look_at(Vector3(0, 0.9, 0)); s.light_color = l[1]; s.light_energy = l[2]; s.spot_range = 14; s.spot_angle = 34; s.shadow_enabled = true; s.light_size = 0.1; lamps.append([s, l[0]])
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); fl.mesh = pm; var fm := ShaderMaterial.new(); var fs := Shader.new(); fs.code = "shader_type spatial; varying vec3 w; void vertex() { w = VERTEX; } void fragment() { vec2 g = abs(fract(w.xz * 2.0) - 0.5); float l = smoothstep(0.485, 0.495, max(g.x, g.y)); ALBEDO = mix(vec3(0.030), vec3(0.075), l); ROUGHNESS = 0.85; SPECULAR = 0.2; }"; fm.shader = fs; fl.material_override = fm; add_child(fl)
	cam = Camera3D.new(); add_child(cam); cam.fov = 32; cam.current = true

func _ready() -> void:
	RenderingServer.render_loop_enabled = false; stage(); var a := OS.get_cmdline_user_args(); var ts := a[2].split_floats(",") if a.size() > 2 else PackedFloat64Array([0.0])
	for n in a[1].split(","):
		var b := Beast.new(); add_child(b); b.setup(n)
		for i in ts.size():
			b.show_at(ts[i]); var lo := Vector3(9, 9, 9); var hi := -lo
			for s in b.skels.size(): for j in b.bones: if b.info.pieces[s].keep[j]: var p: Vector3 = b.skels[s].get_bone_global_pose(j).origin; lo = lo.min(p); hi = hi.max(p)
			var mid := (lo + hi) * 0.5; var far := maxf((hi - lo).length(), 1.2) * 1.85
			for v in (3 if ts.size() == 1 else 1):
				cam.position = mid + [Vector3(-0.72, 0.22, 0.78), Vector3(-1.0, 0.12, 0.0), Vector3(0.75, 0.35, -0.72)][v] * far; cam.look_at(mid + Vector3(0, 0.03, 0)); RenderingServer.render_loop_enabled = true
				for k in 3: await get_tree().process_frame
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s_%d_%d.png" % [a[0], n, i, v]); RenderingServer.render_loop_enabled = false; print(n, i, v)
		b.queue_free()
	get_tree().quit()
