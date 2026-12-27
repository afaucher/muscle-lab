extends Node3D
## Shooting range: one free-standing demon, moved only by its muscles.

var demon := DemonView.new()
var cam := Camera3D.new(); var yaw := 0.35; var pitch := -0.02; var dist := 3.1; var look := Vector3(0, 1.0, 0); var shake := 0.0
var tool := 0; var scale_t := 1.0; var frozen := false; var layer := 1; var queue := []; var shots := []; var replay := []; var log_lines := []
var flash := OmniLight3D.new(); var spurts := []; var ui := {}; var fell_note := false; var snd := {}
const TOOLS := [["Tear", "Rips the muscle where you hit it"], ["Seize", "The muscle cramps and won't let go"], ["Shove", "Pushes without hurting. Hold Shift to shove hard"]]
const HOLE := 0.021

func _ready() -> void:
	_hall(); _hud(); add_child(cam); cam.fov = 38; cam.near = 0.05; cam.add_child(flash); flash.light_energy = 0; flash.omni_range = 9; flash.light_color = Color(1, 0.75, 0.45); flash.position = Vector3(0.12, -0.1, -0.4)
	add_child(demon)
	if not demon.setup(): ui.say.text = "The demon could not be loaded. Check that the data and bin folders are complete."; set_process(false); return
	_sounds(); _aim_cam()
	var a := OS.get_cmdline_user_args()
	if a.size() > 1 and a[1] == "play": _play_test(a[2] if a.size() > 2 else "user://")
	elif a.size() > 0 and a[0] == "test": set_process(false); _test(a)

func _hall() -> void:
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.006, 0.007, 0.009); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.5, 0.6, 0.75); env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.15; env.ssao_enabled = true; env.ssao_radius = 0.35; env.ssao_intensity = 2.0; env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_hdr_threshold = 1.4; env.fog_enabled = true; env.fog_light_color = Color(0.03, 0.035, 0.045); env.fog_density = 0.045
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/wet_room_sky.gdshader"); var sky := Sky.new(); sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_256; env.sky = sky; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); fl.mesh = pm; var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/floor.gdshader"); fl.material_override = fm; add_child(fl)
	var stone := StandardMaterial3D.new(); stone.albedo_color = Color(0.09, 0.085, 0.085); stone.roughness = 0.9
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0; var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.38; cm.bottom_radius = 0.45; cm.height = 7.0; c.mesh = cm; c.material_override = stone; c.position = Vector3(sin(a) * 6.2, 3.5, cos(a) * 6.2); add_child(c)
	for s in [[Vector3(-2.2, 3.6, 2.6), Color(1.0, 0.86, 0.68), 16.0, 28.0], [Vector3(2.4, 3.0, -2.6), Color(0.45, 0.65, 1.0), 13.0, 34.0], [Vector3(-2.6, 1.2, -2.0), Color(1.0, 0.32, 0.12), 5.0, 40.0], [Vector3(2.8, 1.6, 2.4), Color(0.7, 0.8, 1.0), 2.2, 40.0]]:
		var l := SpotLight3D.new(); add_child(l); l.look_at_from_position(s[0], Vector3(0, 0.95, 0)); l.light_color = s[1]; l.light_energy = s[2]; l.spot_angle = s[3]; l.spot_range = 12; l.shadow_enabled = s[2] > 4.0; l.shadow_bias = 0.02; l.light_size = 0.05

func _label(parent: Control, size: int, col := Color(0.93, 0.89, 0.82)) -> Label:
	var l := Label.new(); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); parent.add_child(l); return l

func _hud() -> void:
	var c := CanvasLayer.new(); add_child(c); var r := Control.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(r); ui.root = r
	var tl := VBoxContainer.new(); tl.position = Vector2(28, 22); r.add_child(tl); ui.say = _label(tl, 30); ui.sub = _label(tl, 17, Color(0.72, 0.7, 0.66))
	var tr := VBoxContainer.new(); tr.set_anchors_preset(Control.PRESET_TOP_RIGHT); tr.offset_left = -400; tr.offset_top = 26; tr.offset_right = -28; r.add_child(tr); ui.hurt = _label(tr, 18); ui.hurt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; ui.hurt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bl := VBoxContainer.new(); bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); bl.offset_left = 28; bl.offset_top = -88; r.add_child(bl); ui.tools = _label(bl, 20); ui.keys = _label(bl, 15, Color(0.62, 0.6, 0.57))
	ui.keys.text = "Click to fire   Right-drag to look around   Wheel to zoom   1 2 3 effect   Space slow motion   F freeze   R reset   T same shots again   Tab peel a layer   G show effort"
	var x := Control.new(); x.set_script(load("res://scripts/crosshair.gd")); x.set_anchors_preset(Control.PRESET_FULL_RECT); x.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(x)

func _aim_cam() -> void:
	var d := Vector3(sin(yaw) * cos(pitch), sin(-pitch), cos(yaw) * cos(pitch)); cam.look_at_from_position(look + d * dist, look); if shake > 0.0: cam.rotate_object_local(Vector3.RIGHT, shake * 0.012)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		if e.button_mask & MOUSE_BUTTON_MASK_MIDDLE: look.y = clampf(look.y + e.relative.y * 0.002 * dist, 0.1, 1.8)
		else: yaw -= e.relative.x * 0.006; pitch = clampf(pitch - e.relative.y * 0.005, -1.2, 0.25)
	elif e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: fire(cam.project_ray_origin(e.position), cam.project_ray_normal(e.position), tool, Input.is_key_pressed(KEY_SHIFT))
			MOUSE_BUTTON_WHEEL_UP: dist = maxf(0.6, dist * 0.9)
			MOUSE_BUTTON_WHEEL_DOWN: dist = minf(6.0, dist * 1.1)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1, KEY_2, KEY_3: tool = e.keycode - KEY_1
			KEY_SPACE: scale_t = 1.0 if scale_t < 1.0 else 0.12
			KEY_F: frozen = not frozen
			KEY_G: demon.glow = not demon.glow
			KEY_TAB: layer = layer % 6 + 1; queue.append(func(): demon.peel(layer))
			KEY_R: replay = []; shots = []; queue.append(_reset)
			KEY_T: replay = shots.duplicate(); shots = []; queue.append(_reset)

func _reset() -> void: demon.restore(); fell_note = false; log_lines.clear(); for s in spurts: s[0].queue_free(); spurts.clear()

func fire(o: Vector3, d: Vector3, kind: int, hard := false) -> void: queue.append(func(): _hit(demon.shoot(o, d), d, kind, hard)); flash.light_energy = 3.0 if kind < 2 else 0.0; shake = 1.0 if kind == 0 else 0.3; _play("shot" if kind == 0 else "thump")

func _hit(h: Dictionary, d: Vector3, kind: int, hard: bool) -> void:
	if h.is_empty(): return
	shots.append({t = demon.body.status().time, h = h, d = d, k = kind, x = hard}); _apply(h, d, kind, hard)

func _apply(h: Dictionary, d: Vector3, kind: int, hard: bool) -> void:
	var p: int = h.part; demon.body.shove(h.bone, h.point, d * (420.0 if hard else 75.0) if kind == 2 else d * 190.0, 0.15 if kind == 2 else 0.03)
	if p >= 0: demon.body.kick(p, d * (1.6 if kind == 0 else 0.7))
	if kind == 2: return
	if p < 0: 
		if kind == 0: demon.bones[h.bone].set_instance_shader_parameter("chip", Vector4(h.rest.x, h.rest.y, h.rest.z, 0.016)); _burst(h, d, true)
		_note("Hit bone"); return
	if kind == 1: demon.cramp(p); _note(demon.title(p) + " seized"); return
	var left := demon.tear(h, HOLE); _burst(h, d, false); _note(demon.title(p) + (" torn through" if left <= 0.0 else ", %d%% left" % roundi(left * 100.0)))

func _note(s: String) -> void: log_lines.push_front(s); if log_lines.size() > 3: log_lines.pop_back()

func _burst(h: Dictionary, d: Vector3, chips: bool) -> void:
	var g := GPUParticles3D.new(); var m := ParticleProcessMaterial.new(); m.direction = (h.normal * 0.8 - d * 0.6).normalized(); m.spread = 32; m.initial_velocity_min = 0.6; m.initial_velocity_max = 3.4; m.gravity = Vector3(0, -9.8, 0); m.scale_min = 0.3; m.scale_max = 1.3; m.damping_min = 0.2; m.damping_max = 1.2; g.process_material = m
	var q := SphereMesh.new(); q.radius = 0.0042; q.height = 0.0084; q.radial_segments = 8; q.rings = 4; var s := StandardMaterial3D.new(); s.albedo_color = Color(0.75, 0.66, 0.55) if chips else Color(0.22, 0.004, 0.006); s.roughness = 0.12; q.material = s; g.draw_pass_1 = q
	g.amount = 26 if chips else 110; g.lifetime = 0.9; g.one_shot = true; g.explosiveness = 0.94; g.position = h.point; g.collision_base_size = 0.004; add_child(g); g.emitting = true; spurts.append([g, 1.6])

func _pose(t: float) -> void: var q := Menace.pose(t); var low: float = q.lower; q.erase("lower"); demon.body.set_pose(q, low)

func _process(dt: float) -> void:
	var s := 0.0 if frozen else scale_t; shake = maxf(0.0, shake - dt * 7.0); flash.light_energy = maxf(0.0, flash.light_energy - dt * 40.0); _aim_cam()
	for p in spurts.duplicate(): p[0].speed_scale = maxf(0.0001, s); p[1] -= dt * s; if p[1] <= 0.0: p[0].queue_free(); spurts.erase(p)
	demon.step(dt * s, _pose, _between); _show()

func _between() -> void:
	for c in queue: c.call()
	queue.clear(); var t: float = demon.body.status().time
	while replay.size() > 0 and replay[0].t <= t + 0.001: var r = replay.pop_front(); shots.append(r); _apply(r.h, r.d, r.k, r.x); flash.light_energy = 3.0; _play("shot" if r.k == 0 else "thump")

func _show() -> void:
	var st := demon.body.status(); var hp := demon.body.health(); var L := []
	for i in demon.wounded:
		var seized: bool = demon.flesh[i].get_instance_shader_parameter("seized") == 1.0; if hp[i] < 1.0 or seized: L.append([hp[i], demon.title(i) + ("  seized" if seized and hp[i] >= 1.0 else ("  gone" if hp[i] <= 0.0 else "  %d%%" % roundi(hp[i] * 100.0)))])
	L.sort_custom(func(a, b): return a[0] < b[0]); ui.hurt.text = "\n".join(L.slice(0, 14).map(func(a): return a[1])) + ("\nand %d more" % (L.size() - 14) if L.size() > 14 else "")
	ui.say.text = "Standing" if st.standing else "Down"; if st.standing and st.sway > 0.05: ui.say.text = "Losing its balance"
	ui.sub.text = ("Average muscle effort %.0f%%" % (st.effort * 100.0) if st.standing else "Fell %.1f seconds in. Press R to stand it up again, or T to fire the same shots." % st.fell_at) + ("\n" + log_lines[0] if log_lines.size() else "") + "\nPhysics %.1f ms per 10 ms, %d frames per second" % [st.ms_per_tick, Engine.get_frames_per_second()] + ("   Slow motion" if scale_t < 1.0 else "") + ("   Frozen" if frozen else "") + ("   Peeled to layer %d" % layer if layer > 1 else "")
	ui.tools.text = "   ".join(range(3).map(func(i): return ("[ %d %s ]" if i == tool else "  %d %s  ") % [i + 1, TOOLS[i][0]])) + "      " + TOOLS[tool][1]

func _play(n: String) -> void: if snd.has(n): snd[n].pitch_scale = randf_range(0.92, 1.08) * lerpf(0.5, 1.0, scale_t); snd[n].play()

func _sounds() -> void:   # made from noise, so there are no sound files to ship
	for k in ["shot", "thump"]:
		var n := 22050 / 2; var b := PackedByteArray(); b.resize(n * 2); var lp := 0.0; var rng := RandomNumberGenerator.new(); rng.seed = 3
		for i in n:
			var t := i / 22050.0; var w := rng.randf_range(-1, 1); lp += (w - lp) * (0.5 * exp(-t * 14.0) + 0.03); var v := lp * exp(-t * 9.0) * 1.6 + w * exp(-t * 90.0) * 0.7 + sin(TAU * 62.0 * t * exp(-t * 3.0)) * exp(-t * 16.0) * 0.8
			if k == "thump": v = sin(TAU * 78.0 * t * exp(-t * 4.0)) * exp(-t * 20.0) * 0.8 + lp * exp(-t * 40.0) * 0.5
			b.encode_s16(i * 2, int(clampf(v, -1, 1) * 26000))
		var a := AudioStreamWAV.new(); a.format = AudioStreamWAV.FORMAT_16_BITS; a.mix_rate = 22050; a.data = b; var p := AudioStreamPlayer.new(); p.stream = a; p.volume_db = -9; add_child(p); snd[k] = p

# ---- hands-off checks:  godot --path . -- test <scenario> [picture folder]
func _run(secs: float) -> void:
	for i in int(secs / 0.01): demon.body.sync(); _between(); _pose(demon.body.status().time); demon.body.advance(1)
	demon.body.sync()
func _snap(f: String) -> void:
	demon.refresh(1.0); _show(); _aim_cam()
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(f)
func _find(n: String, side := "right") -> int:
	for i in demon.parts.size(): if demon.parts[i].n == n and demon.parts[i].side == side: return i
	return -1
func _key(k: int) -> void: var e := InputEventKey.new(); e.keycode = k; e.pressed = true; Input.parse_input_event(e); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e)
func _click(at: Vector2) -> void: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = at; e.global_position = at; e.pressed = true; Input.parse_input_event(e); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e)
func _play_test(out: String) -> void:   # presses the real keys and buttons
	var w := func(sec: float): await get_tree().create_timer(sec).timeout
	var pic := func(n: String): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/" + n)
	var at := func(b: String) -> Vector2:
		var i := demon.body.bones().find_custom(func(x): return x.n == b)
		return get_viewport().get_screen_transform() * cam.unproject_position(demon.bones[i].global_transform * demon.bones[i].mesh.get_aabb().get_center())
	await w.call(3.0); _click(at.call("femur_r")); await w.call(1.0); _click(at.call("femur_r")); await w.call(1.0); _key(KEY_2); await w.call(0.3); _click(at.call("humerus_r")); await w.call(1.0); print("log ", log_lines, " shots ", shots.size()); await pic.call("p0.png")
	_key(KEY_G); _key(KEY_TAB); _key(KEY_SPACE); await w.call(1.5); print("glow ", demon.glow, " layer ", layer, " speed ", scale_t); await pic.call("p1.png"); _key(KEY_SPACE); _key(KEY_T); await w.call(8.0); print("replayed ", shots.size(), " left ", replay.size(), " ", log_lines); _key(KEY_F); await w.call(1.0); var t0: float = demon.body.status().time; await w.call(1.0); print("frozen ", demon.body.status().time == t0); _key(KEY_F); _key(KEY_R); await w.call(1.0); print("after reset ", demon.wounded.size(), " ", ui.say.text); get_tree().quit()
func _test(a: PackedStringArray) -> void:
	var out: String = a[2] if a.size() > 2 else "user://"
	match a[1]:
		"steady":
			for k in 12: _run(5.0); var s := demon.body.status(); print("%.0fs standing=%s sway=%.1fcm effort=%.1f%% ms=%.2f" % [s.time, s.standing, s.sway * 100, s.effort * 100, s.ms_per_tick])
		"look":
			_run(1.0); await _snap(out + "/g0.png"); _run(4.75); await _snap(out + "/g1.png"); _run(0.55); await _snap(out + "/g2.png"); yaw = PI + 0.4; await _snap(out + "/g3.png"); yaw = 0.5; dist = 1.1; look = Vector3(-0.1, 0.62, 0); await _snap(out + "/g4.png")
		"check":   # the same standing tests as trials.py, now on the moving demon
			for c in [["both quads torn", ["Rectus femoris", "Vastus lateralis", "Vastus medialis", "Vastus intermedius"], ["left", "right"], 0], ["right quads torn", ["Rectus femoris", "Vastus lateralis", "Vastus medialis", "Vastus intermedius"], ["right"], 0], ["right calf seized", ["Medial head of gastrocnemius", "Lateral head of gastrocnemius", "Soleus"], ["right"], 1], ["right calf torn", ["Medial head of gastrocnemius", "Lateral head of gastrocnemius", "Soleus"], ["right"], 0], ["one shot, right deltoid", ["Acromial part of deltoid"], ["right"], 0]]:
				demon.restore(); _run(4.0); var miss := []
				for n in c[1]: for z in c[2]:
					var i := _find(n, z)
					if i < 0: miss.append(n); continue
					if c[3] == 1: demon.cramp(i)
					else: for k in 4: demon.body.wound(i, demon.flesh[i].mesh.get_aabb().get_center(), 0.0, HOLE)
				_run(5.0); var s := demon.body.status(); print("%-26s standing=%s fell=%.2f sway=%.1f effort=%.1f%% %s" % [c[0], s.standing, s.fell_at, s.sway * 100, s.effort * 100, miss])
			var r := []
			for n in 2:
				demon.restore(); _run(4.0); var h := demon.shoot(Vector3(0.3, 1.2, 3), (Vector3(-0.08, 0.7, 0) - Vector3(0.3, 1.2, 3)).normalized()); _hit(h, Vector3(0, 0, -1), 0, false); _run(1.0); r.append(demon.body.bone_pose(8).origin)
			print("same shot twice, head ends up ", r[0].distance_to(r[1]) * 1000.0, " mm apart"); var t0 := Time.get_ticks_usec()
			for k in 20: demon.shoot(Vector3(0.3, 1.2, 3), Vector3(-0.1, -0.1, -1).normalized())
			print("one shot test takes %.1f ms" % ((Time.get_ticks_usec() - t0) / 20000.0))
			for f in [75.0, 420.0]: demon.restore(); _run(4.0); demon.body.shove(6, demon.body.bone_pose(6).origin, Vector3(0, 0, -f), 0.15); _run(3.0); print("shove %d N standing=%s" % [f, demon.body.status().standing])
		"arms":
			var n := 0
			for v in [{shoulder_rot = 20.0}, {shoulder_rot = 55.0}, {shoulder_rot = 20.0, elv_angle = 85.0, pro_sup = -40.0}, {shoulder_rot = 55.0, elv_angle = 85.0, pro_sup = -40.0}, {shoulder_rot = -20.0, elv_angle = 85.0, pro_sup = -40.0}, {shoulder_rot = 35.0, elv_angle = 70.0, pro_sup = -70.0, flexion = 25.0}]:
				Menace.trial = v; demon.restore(); _run(2.6); dist = 2.2; yaw = 0.6; look = Vector3(0, 1.15, 0); await _snap(out + "/a%d.png" % n); n += 1
		"shoot":
			_run(4.0); dist = 1.7; look = Vector3(0, 0.62, 0); _aim_cam()
			for n in 7:
				var i := _find(["Rectus femoris", "Vastus lateralis", "Vastus medialis", "Vastus intermedius", "Rectus femoris", "Vastus lateralis", "Vastus intermedius"][n]); var h := {}
				for tries in 400:
					var q := Vector3(randf_range(-0.28, 0.02), randf_range(0.45, 0.85), 0); var o := cam.global_position; h = demon.shoot(o, (q - o).normalized()); if not h.is_empty() and h.part == i: break
				if h.is_empty(): continue
				var d: Vector3 = (h.point - cam.global_position).normalized(); _hit(h, d, 0, false); demon.refresh(1.0); print(log_lines[0], " standing=", demon.body.status().standing); _run(0.25)
				if n in [0, 3, 6]: await _snap(out + "/s%d.png" % n)
			_run(1.0); dist = 3.4; look = Vector3(0, 0.8, 0); await _snap(out + "/s8.png"); print(demon.body.status()); _run(1.5); await _snap(out + "/s9.png")
	get_tree().quit()
