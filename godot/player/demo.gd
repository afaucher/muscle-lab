extends Node3D
## Shows the player's side. Run it to play with it, or with `-- demo <out dir> [only]` to save stills. `only` is part of a still's name.
## 1-4 gun, click or hold to fire, R reload, H hurt.
var cam := Camera3D.new()
var hud := Hud.new()
var warn := Warning.new()
var me := FirstPerson.new()
var left := 6; var full := Guns.each("rounds"); var wait := 0.0; var busy := 0.0; var clock := 0.0
var out := ""
var only := ""

func _ready() -> void:
	_room()
	add_child(cam); cam.position = Vector3(0, 1.6, 0); cam.near = 0.05; cam.fov = 38
	cam.add_child(me)
	add_child(hud); hud.add_child(warn); hud.move_child(warn, 1)
	hud.stage = "Stage 1: Dockyard"; hud.score = 184200; hud.combo = 14; hud.health = 0.94
	var a := OS.get_cmdline_user_args()
	if a.size() > 1 and a[0] == "demo":
		out = a[1]; only = a[2] if a.size() > 2 else ""
		DirAccess.make_dir_recursive_absolute(out)
		await _stills()
		get_tree().quit()

func _room() -> void:
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.006, 0.007, 0.009)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.5, 0.6, 0.75); env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.15; env.ssao_enabled = true; env.ssao_radius = 0.35; env.ssao_intensity = 2.0
	env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_hdr_threshold = 1.4; env.fog_enabled = true; env.fog_light_color = Color(0.03, 0.035, 0.045); env.fog_density = 0.045
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/wet_room_sky.gdshader"); var sky := Sky.new(); sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_256; env.sky = sky; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var grey := StandardMaterial3D.new(); grey.albedo_color = Color(0.20, 0.21, 0.21); grey.roughness = 0.75
	for b in [[Vector3(0, -0.05, -9), Vector3(16, 0.1, 22)], [Vector3(0, 3.6, -9), Vector3(16, 0.1, 22)], [Vector3(0, 1.8, -18), Vector3(16, 3.6, 0.2)], [Vector3(-1.7, 1.8, -6), Vector3(0.7, 3.6, 0.7)], [Vector3(2.3, 1.8, -9), Vector3(0.7, 3.6, 0.7)], [Vector3(-5, 1.8, -12), Vector3(0.7, 3.6, 0.7)], [Vector3(8, 1.8, -9), Vector3(0.2, 3.6, 22)], [Vector3(-8, 1.8, -9), Vector3(0.2, 3.6, 22)]]:
		var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = b[1]; m.mesh = bm; m.material_override = grey; m.position = b[0]; add_child(m)
	for l in [[Vector3(-1.5, 3.3, -3), Color(0.85, 0.93, 1.0), 3.0], [Vector3(2.0, 3.3, -7), Color(0.85, 0.93, 1.0), 3.0], [Vector3(-3, 3.3, -11), Color(0.85, 0.93, 1.0), 3.0], [Vector3(4.5, 2.2, -8), Color(1.0, 0.10, 0.05), 2.5]]:
		var o := OmniLight3D.new(); o.position = l[0]; o.light_color = l[1]; o.light_energy = l[2]; o.omni_range = 9.0; add_child(o)

func _snap(name_: String) -> void:
	hud.settle()
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name_ + ".png")
	print("saved ", name_)

func _wants(n: String) -> bool:
	return only == "" or only in n

func _stills() -> void:
	set_process(false); await get_tree().process_frame
	seed(7)
	for g in [["pistol", 0, 6, 6], ["exploding", 1, 6, 6], ["machinegun", 2, 30, 30], ["shotgun", 3, 8, 8]]:
		hud.ammo(g[2], g[3], g[1]); me.hold(g[1], true); me.aim(cam.global_transform * Vector3(0, 0, -8))
		me.sway(0.0)
		if _wants("gun_" + g[0]):
			await _snap("gun_" + g[0])
		if _wants("fire_" + g[0]):
			hud.ammo(g[2] - 1, g[3], g[1]); me.fire(); me.sway(0.016); me.sway(0.010); await _snap("fire_" + g[0])
			if g[1] == 3:
				me.sway(0.18); me.sway(0.06); me.sway(0.06); me.sway(0.03); await _snap("fire_shotgun_pump")
		if g[1] != 1 and _wants("reload_" + g[0]):
			hud.ammo(0, g[3], g[1]); hud.reload(false)
			for t in ([0.16, 0.50, 0.63, 0.76] if g[1] != 3 else [0.24, 0.90]):
				me.hold(g[1], true); me._locked = g[1] == 0; me.reload(2.0)
				for i in int(t * 100.0):
					me.sway(0.02)
				await _snap("reload_%s_%02d" % [g[0], roundi(t * 100.0)])
	me.hold(0, true); me.sway(0.0)
	if _wants("stock"):
		for v in [["start", 0, 5, 6, -1, [5, -1, -1, -1]], ["plenty", 3, 6, 8, 40, [6, 18, 210, 46]], ["last_reload", 1, 4, 6, 6, [6, 10, 84, -1]], ["none", 2, 9, 30, 0, [6, 0, 9, 24]]]:
			me.hold(v[1], true); me.sway(0.0); hud.stock(v[4], v[5]); hud.ammo(v[2], v[3], v[1]); await _snap("stock_" + v[0])
	if _wants("aim"):
		hud.ammo(6, 6, 0)
		for v in [["left", Vector3(-3.0, 0.8, -8)], ["right", Vector3(3.4, -0.9, -8)]]:
			me.aim(cam.global_transform * v[1]); me.sway(0.0); await _snap("aim_" + v[0])
		me.aim(cam.global_transform * Vector3(0, 0, -8)); me.sway(0.0)
		cam.fov = 60; me.sway(0.0); await _snap("aim_fov60"); cam.fov = 38; me.sway(0.0)
	if only.begins_with("look"):
		await _look()
	for s in [["hud_6of6", 6, 6, 0], ["hud_2of6", 2, 6, 0], ["hud_0of6", 0, 6, 0], ["hud_7of12_exploding", 7, 12, 1], ["hud_17of30", 17, 30, 2], ["hud_5of8_shells", 5, 8, 3]]:
		if _wants(s[0]):
			hud.ammo(s[1], s[2], s[3]); await _snap(s[0])
	if _wants("hud_hurt"):
		hud.ammo(4, 6, 0); hud.health = 0.33; hud.settle(); hud.health = 0.14; hud.hurt(-1.0); hud._process(0.08); hud.set_process(false)
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/hud_hurt.png"); hud.set_process(true); hud.health = 0.94
	if _wants("warning"):
		hud.ammo(4, 6, 0)
		var s := get_viewport().get_visible_rect().size
		for i in 4:
			warn.track(1, s * Vector2(0.24, 0.45), s.y * 0.11, 0.1); warn.track(2, s * Vector2(0.50, 0.45), s.y * 0.11, 0.5); warn.track(3, s * Vector2(0.76, 0.45), s.y * 0.11, 0.95); warn._process(0.05)
		warn.set_process(false); await _snap("warning_10_50_95"); warn.set_process(true)
		for i in 12:
			warn.track(1, s * Vector2(0.42, 0.42), s.y * 0.08, 0.35); warn.track(2, s * Vector2(0.50, 0.47), s.y * 0.11, 0.9); warn.track(3, s * Vector2(0.60, 0.40), s.y * 0.035, 0.6); warn._process(0.05)
		warn.set_process(false); await _snap("warning_crowd"); warn.set_process(true)

## Close looks at the rig from other sides, to judge the modelling.
func _look() -> void:
	hud.visible = false
	for g in [["", 0], ["mg_", 2], ["sg_", 3]]:
		me.hold(g[1], true); me.sway(0.0)
		if only == "look" or (g[0] != "" and only.begins_with("look_" + g[0])):
			await _round(g[0])
	hud.visible = true; me.hold(0, true)

func _round(tag: String) -> void:
	var c := Camera3D.new(); add_child(c); c.near = 0.01; c.fov = 30; c.current = true
	var lit := OmniLight3D.new(); lit.position = Vector3(-0.25, 0.35, 0.1); lit.light_energy = 0.5; lit.omni_range = 3.0; c.add_child(lit)
	var at := me._rig.global_transform * Vector3(0, -0.01, -0.06)
	for v in [["left", Vector3(-0.42, 0.10, 0.05)], ["right", Vector3(0.42, 0.10, 0.0)], ["back", Vector3(-0.22, 0.16, 0.42)], ["front", Vector3(-0.24, 0.06, -0.42)], ["under", Vector3(-0.35, -0.25, 0.1)]]:
		if true:
			c.look_at_from_position(at + v[1], at); await _snap("look_" + tag + v[0])
	cam.current = true; c.queue_free()

func _process(dt: float) -> void:
	if out != "":
		return
	clock += dt; wait -= dt; busy -= dt
	var m := get_viewport().get_mouse_position()
	me.aim(cam.project_position(m, 9.0))
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and wait <= 0.0 and busy <= 0.0 and left > 0:
		left -= 1; hud.ammo(left, full[me.kind], me.kind); me.fire(left == 0); hud.score += 100; hud.combo += 1
		wait = [0.22, 0.45, 0.09, 0.65][me.kind]
	var s := get_viewport().get_visible_rect().size
	for i in 2:
		var u := fmod(clock * 0.4 + i * 0.37, 1.25)
		if u < 1.0:
			warn.track(i, s * Vector2(0.36 + 0.2 * i, 0.42), s.y * (0.09 - 0.03 * i), u)

func _input(e: InputEvent) -> void:
	if out == "" and e is InputEventKey and e.pressed and not e.echo:
		if e.keycode >= KEY_1 and e.keycode <= KEY_4:
			me.hold(e.keycode - KEY_1); left = full[e.keycode - KEY_1]; busy = 0.45; hud.ammo(left, left, e.keycode - KEY_1)
		elif e.keycode == KEY_R and busy <= 0.0:
			busy = 1.7; me.reload(busy); hud.reload(false)
			await get_tree().create_timer(busy).timeout
			left = full[me.kind]; hud.ammo(left, left, me.kind)
		elif e.keycode == KEY_H:
			hud.health -= 0.07; hud.hurt([-1.0, 0.0, 1.0].pick_random())
