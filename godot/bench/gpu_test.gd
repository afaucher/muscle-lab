extends "res://scripts/stage.gd"
## Where the graphics card's time goes. The same view over and over, five demons in it, each time with one thing turned off.
## At the window size and edge smoothing you play with (SIZE=1600x900 for another; VIEW=close for a demon in your face; ONLY=smoothing,shapes for some of the rows), the lamp under the gun lit.
##   launch/gpu.cmd, or: godot --path godot res://bench/gpu_test.tscn -- gpu        needs a window. A table, and ../coach/gpu.json
var LOOKS := int(OS.get_environment("LOOKS")) if OS.has_environment("LOOKS") else 30      # pictures for each: the middle one counts
var _row := {}; var _plain := []      # _plain: "as it is", measured again after every change, so another program getting in the way shows
func _ready() -> void:
	watching = false; super()
	while not warmed: await get_tree().process_frame
	set_process(false); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; hud.visible = false; next_at = 1e12; left_here = 0; clear_at = 1e12
	var play := GameSettings.load_settings(); if OS.has_environment("SIZE"): play.fullscreen = false; play.resolution = OS.get_environment("SIZE")
	GameSettings.apply(play); for i in 20: await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0; dock.quality = "high"
	for i in 5: _enter("bare", Vector3(-2.0 + i, 0, -1.0 - (i % 2) * 1.4))
	for i in 20: for d in demons: d.gather(0.016); d.launch(func(_v, _t): pass)
	for d in demons: d.body.sync(); d.refresh(1.0); d.visible = true
	eye = Vector3(0, 1.5, 0.0 if OS.get_environment("VIEW") == "close" else 4.2); _aim_cam(); you.stand(eye, face_yaw, 1.0, 0.0); _shine(1.0); var root := get_tree().root; var e: Environment = dock.env; var lamps := dock.find_children("*", "Light3D", true, false).filter(func(l): return l.shadow_enabled)
	var was := [root.msaa_3d, root.scaling_3d_mode, root.scaling_3d_scale]
	print("%s, %s, %d x %d, edge smoothing %s" % [RenderingServer.get_video_adapter_name(), "high", root.size.x, root.size.y, ["off", "2x", "4x", "8x"][root.msaa_3d]])
	_plain.append(await _middle()); _keep("as it is")
	await _look_at("edge smoothing 2x", func(): root.msaa_3d = Viewport.MSAA_2X, func(): root.msaa_3d = was[0])
	await _look_at("edge smoothing off", func(): root.msaa_3d = Viewport.MSAA_DISABLED, func(): root.msaa_3d = was[0])
	for k in ["volumetric_fog_enabled", "ssr_enabled", "ssao_enabled", "ssil_enabled", "glow_enabled"]: if e.get(k): await _look_at("no " + k.trim_suffix("_enabled").replace("volumetric_fog", "fog").replace("ssr", "reflections").replace("ssao", "corner shading").replace("ssil", "bounced light"), e.set.bind(k, false), e.set.bind(k, true))
	await _look_at("no gun lamp shadow", func(): torch.shadow_enabled = false, func(): torch.shadow_enabled = true)
	await _look_at("no lamp shadows", func(): for l in lamps: l.shadow_enabled = false, func(): for l in lamps: l.shadow_enabled = true)
	for px in [2.0, 4.0, 8.0]: await _look_at("shapes simpler, %d px" % px, func(): root.mesh_lod_threshold = px, func(): root.mesh_lod_threshold = 1.0)
	await _look_at("shadow maps half size", func(): root.positional_shadow_atlas_size = 2048, func(): root.positional_shadow_atlas_size = 4096)
	await _look_at("shadow edges plainer", func(): RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW), func(): RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW))
	await _look_at("demons cast no shadow", _cast.bind(false), _cast.bind(true))
	await _look_at("no steam or rain", func(): for p in [dock._smoke, dock._steam, dock._rain]: p.visible = false, func(): for p in [dock._smoke, dock._steam, dock._rain]: p.visible = true)
	await _look_at("no demons", func(): for d in demons: d.visible = false, func(): for d in demons: d.visible = true)
	await _look_at("no hands or gun", func(): gun.visible = false, func(): gun.visible = true)
	await _look_at("drawn at 77%, sharpened", func(): root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = 0.77, func(): root.scaling_3d_mode = was[1]; root.scaling_3d_scale = was[2])
	await _look_at("drawn at 67%, sharpened", func(): root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = 0.67, func(): root.scaling_3d_mode = was[1]; root.scaling_3d_scale = was[2])
	await _look_at("low quality", func(): dock.quality = "low", func(): dock.quality = "high")
	await _look_at("drawn at 50%, sharpened", func(): root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = 0.5, func(): root.scaling_3d_mode = was[1]; root.scaling_3d_scale = was[2])
	await _look_at("67% and smoothing 2x", func(): root.msaa_3d = Viewport.MSAA_2X; root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = 0.67, func(): root.msaa_3d = was[0]; root.scaling_3d_mode = was[1]; root.scaling_3d_scale = was[2])
	_plain.sort(); print("as it is: %.1f ms, between %.1f and %.1f over the run%s" % [_plain[_plain.size() / 2], _plain[0], _plain[-1], "" if _plain[-1] < _plain[0] * 1.15 else ". Something else was using the card: run it again"])
	var dir := ProjectSettings.globalize_path("res://").path_join("../coach"); var f := FileAccess.open(dir.path_join("gpu.json"), FileAccess.WRITE) if DirAccess.dir_exists_absolute(dir) else null
	if f: f.store_string(JSON.stringify({card = RenderingServer.get_video_adapter_name(), size = [root.size.x, root.size.y], smoothing = was[0], as_it_is = _plain, saves = _row}, "  ", false)); f.close()
	for d in demons: d.body.sync()
	get_tree().quit()
func _look_at(what: String, on: Callable, off: Callable) -> void:
	if OS.has_environment("ONLY") and not Array(OS.get_environment("ONLY").split(",")).any(func(w): return what.contains(w)): return
	on.call(); var ms: float = await _middle(); _keep(what); var pic := _picture(); off.call(); _plain.append(await _middle()); var here: float = (_plain[-1] + _plain[-2]) * 0.5
	_row[what] = snappedf(here - ms, 0.01); print("%-26s %6.1f ms   saves %5.1f of %.1f%s" % [what, ms, here - ms, here, _differs(pic, _picture())])
var _casting := []
func _cast(yes: bool) -> void:
	if not yes: _casting = demons.map(func(d): return d.find_children("*", "GeometryInstance3D", true, false).filter(func(g): return g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)).reduce(func(a, b): return a + b, [])
	for g in _casting: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if yes else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _middle() -> float:
	var id := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(id, true); var all := []
	for i in LOOKS + mini(12, LOOKS): await (RenderingServer.frame_post_draw if DisplayServer.get_name() != "headless" else get_tree().process_frame); if i >= mini(12, LOOKS): all.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
	all.sort(); return all[all.size() / 2]
## CHECK=1: how far the picture changed, out of 255, to see that a switch does anything at all.
func _keep(what: String) -> void:      # PICS=<folder>: a full-size picture of each
	if OS.has_environment("PICS"): get_viewport().get_texture().get_image().save_png(OS.get_environment("PICS").path_join(what.validate_filename().replace(" ", "_").replace("%", "") + ".png"))
func _picture() -> Image:
	if not OS.has_environment("CHECK"): return null
	var p := get_viewport().get_texture().get_image(); p.resize(320, 180, Image.INTERPOLATE_BILINEAR); p.convert(Image.FORMAT_RGB8); return p
func _differs(a: Image, b: Image) -> String:
	if a == null or b == null: return ""
	var x := a.get_data(); var y := b.get_data(); var sum := 0
	for i in x.size(): sum += absi(x[i] - y[i])
	return "   picture changed %.2f" % (float(sum) / x.size())
