extends "res://scripts/stage.gd"
## Where the graphics card's time goes. The same view over and over, five demons in it, each time with one thing turned off.
##   gpu.cmd, or: godot --path godot res://gpu_test.tscn -- gpu        needs a window. A table, and ../coach/gpu.json
var LOOKS := int(OS.get_environment("LOOKS")) if OS.has_environment("LOOKS") else 45      # pictures for each: the middle one counts
var _row := {}
func _ready() -> void:
	watching = false; super()
	while not warmed: await get_tree().process_frame
	set_process(false); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; hud.visible = false; next_at = 1e12; left_here = 0; clear_at = 1e12
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0; dock.quality = "high"
	for i in 5: _enter("bare", Vector3(-2.0 + i, 0, -1.0 - (i % 2) * 1.4))
	for i in 20: for d in demons: d.gather(0.016); d.launch(func(_v, _t): pass)
	for d in demons: d.body.sync(); d.refresh(1.0); d.visible = true
	eye = Vector3(0, 1.5, 4.2); _aim_cam(); var root := get_tree().root; var e: Environment = dock.env; var lamps := dock.find_children("*", "Light3D", true, false).filter(func(l): return l.shadow_enabled)
	var was := [root.msaa_3d, root.scaling_3d_mode, root.scaling_3d_scale]
	print("%s, %s, %d x %d, edge smoothing %s" % [RenderingServer.get_video_adapter_name(), "high", root.size.x, root.size.y, ["off", "2x", "4x", "8x"][root.msaa_3d]])
	await _look_at("as it is", func(): pass, func(): pass)
	await _look_at("edge smoothing 2x", func(): root.msaa_3d = Viewport.MSAA_2X, func(): root.msaa_3d = was[0])
	await _look_at("edge smoothing off", func(): root.msaa_3d = Viewport.MSAA_DISABLED, func(): root.msaa_3d = was[0])
	for k in ["volumetric_fog_enabled", "ssr_enabled", "ssao_enabled", "ssil_enabled", "glow_enabled"]: if e.get(k): await _look_at("no " + k.trim_suffix("_enabled").replace("volumetric_fog", "fog").replace("ssr", "reflections").replace("ssao", "corner shading").replace("ssil", "bounced light"), e.set.bind(k, false), e.set.bind(k, true))
	await _look_at("no lamp shadows", func(): for l in lamps: l.shadow_enabled = false, func(): for l in lamps: l.shadow_enabled = true)
	await _look_at("no steam or rain", func(): for p in [dock._smoke, dock._steam, dock._rain]: p.visible = false, func(): for p in [dock._smoke, dock._steam, dock._rain]: p.visible = true)
	await _look_at("no demons", func(): for d in demons: d.visible = false, func(): for d in demons: d.visible = true)
	await _look_at("no hands or gun", func(): gun.visible = false, func(): gun.visible = true)
	await _look_at("drawn at 77%, sharpened", func(): root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = 0.77, func(): root.scaling_3d_mode = was[1]; root.scaling_3d_scale = was[2])
	await _look_at("drawn at 67%, sharpened", func(): root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = 0.67, func(): root.scaling_3d_mode = was[1]; root.scaling_3d_scale = was[2])
	await _look_at("low quality", func(): dock.quality = "low", func(): dock.quality = "high")
	await _look_at("as it is, again", func(): pass, func(): pass)
	var dir := ProjectSettings.globalize_path("res://").path_join("../coach"); var f := FileAccess.open(dir.path_join("gpu.json"), FileAccess.WRITE) if DirAccess.dir_exists_absolute(dir) else null
	if f: f.store_string(JSON.stringify({card = RenderingServer.get_video_adapter_name(), size = [root.size.x, root.size.y], ms = _row}, "  ", false)); f.close()
	for d in demons: d.body.sync()
	get_tree().quit()
func _look_at(what: String, on: Callable, off: Callable) -> void:
	on.call(); var id := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(id, true); var all := []
	for i in LOOKS + mini(12, LOOKS): await (RenderingServer.frame_post_draw if DisplayServer.get_name() != "headless" else get_tree().process_frame); if i >= mini(12, LOOKS): all.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
	all.sort(); _row[what] = snappedf(all[all.size() / 2], 0.01); print("%-26s %6.1f ms%s" % [what, _row[what], "" if _row.size() == 1 else "   (%+.1f)" % (_row[what] - _row["as it is"])]); off.call()
