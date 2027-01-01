extends Node3D
## Shows the mouth and the brain by itself:  godot --path . res://bench/face_test.tscn -- <picture folder> <what,what,...>
## what: closed half snarl scream bite dead (add _q for three-quarter view, _s for the side), hole, brain, or check (no pictures: tries every call)
var d: DemonView; var cam := Camera3D.new(); var out := "user://"

func _ready() -> void:
	var a := OS.get_cmdline_user_args(); if a.size() > 0: out = a[0]
	_room(); d = DemonView.new(); add_child(d)
	if not d.setup(): push_error("The demon could not be loaded"); get_tree().quit(1); return
	d.face.queue_free(); d.face = DemonFace.new(); d.head.add_child(d.face); d.face.setup(d, int(a[2]) if a.size() > 2 else 3)
	add_child(cam); cam.fov = 24; cam.near = 0.02
	for i in 60: d.body.sync(); d.body.set_pose({}, 0.0); d.body.advance(1)
	d.body.sync(); d.refresh(1.0); d.eyes.fear = 0.6
	for w in (a[1] if a.size() > 1 else "closed").split(","):
		if w == "check": _check()
		else: await _still(w)
	print("DONE"); get_tree().quit()

func _room() -> void:
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.006, 0.007, 0.009); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.5, 0.6, 0.75); env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.15; env.ssao_enabled = true; env.ssao_radius = 0.08; env.ssao_intensity = 2.0; env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_hdr_threshold = 1.4
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/wet_room_sky.gdshader"); var sky := Sky.new(); sky.sky_material = sm; env.sky = sky; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	for s in [[Vector3(-1.5, 2.6, 2.2), Color(1, 0.8, 0.6), 9.0], [Vector3(1.8, 1.9, 1.0), Color(0.5, 0.66, 1.0), 4.0], [Vector3(0.8, 2.4, -1.8), Color(0.5, 0.65, 1.0), 9.0]]:
		var l := SpotLight3D.new(); add_child(l); l.look_at_from_position(s[0], Vector3(0, 1.55, 0)); l.light_color = s[1]; l.light_energy = s[2]; l.spot_angle = 14; l.spot_range = 7; l.shadow_enabled = true; l.shadow_bias = 0.01; l.light_size = 0.02

func _run(sec: float) -> void: for i in int(sec / 0.01): d.face.step(0.01)

func _shoot(from: Vector3, at: Vector3, r: float) -> void:   # until it is through to the bone, as in the game
	var X := d.head.transform; var o := X * from; var dir := (X * at - o).normalized(); var h: Dictionary
	h = d.body.raycast(o, dir); d.face.shot(h, dir, r)   # as the game does it: the head takes the bullet whether it met scalp or bone
	print("shot: ", h.get("part"), " rest ", h.get("rest"), " gone %.1f%%" % (d.face.gone_share * 100))

func _still(w: String) -> void:
	var f := d.face; f.restore(); var from := Vector3(0, 1.545, 0.62); var at := Vector3(0, 1.545, 0.02); var n := w.get_slice("_", 0)
	if w.contains("_q"): from = Vector3(-0.42, 1.56, 0.46)
	elif w.contains("_s"): from = Vector3(-0.62, 1.55, 0.06)
	cam.fov = 24
	if w.ends_with("c") and n != "hole" and n != "brain" and n != "wide": cam.fov = 10; from.y = 1.555; at.y = 1.525   # close on the mouth
	match n:
		"closed": _run(1.0)
		"half": f.scream(9.0); _run(0.09)
		"snarl": f.snarl(1.0); _run(0.6)
		"scream": f.scream(9.0); _run(0.7)
		"bite": f.bite(); _run(0.36)
		"open": f.bite(); _run(0.24)
		"dead": f.dead(); _run(2.0)
		"cheek":   # hurt muscles are drawn separately and must follow the jaw too
			for i in d.parts.size(): if d.parts[i].side == "right" and (d.parts[i].n.begins_with("Superficial part of mass") or d.parts[i].n.begins_with("Orbicularis oris") or d.parts[i].n.begins_with("Platysma")): d.tear({part = i, rest = d.centre(i), s = 0.0}, 0.008)
			f.scream(9.0); _run(0.7)
		"fallen":   # the head a long way from upright
			d.body.limp(true)
			for i in 150: d.body.advance(1); d.body.sync()
			d.refresh(1.0); f.scream(9.0); _run(0.7)
		"hole", "brain", "wide":
			if n == "wide": f.crack(Vector3(-0.045, 1.660, 0.060), 0.030)   # a hole and nothing else
			else: _shoot(Vector3(-0.35, 1.72, 0.45), Vector3(0.0, 1.645, 0.0), 0.015)
			if n == "brain": for q in [Vector3(-0.42, 1.80, 0.30), Vector3(-0.22, 1.86, 0.42), Vector3(-0.30, 1.64, 0.55)]: _shoot(q, Vector3(-0.005, 1.65, 0.0), 0.016)
			for g in f._bits: g.visible = w.contains("_b")   # the drops would hide what this picture is for
			_run(0.3); from = Vector3(-0.33, 1.78, 0.46); at = Vector3(-0.02, 1.62, 0.02); if w.contains("_c"): from = Vector3(-0.21, 1.725, 0.29); at = Vector3(-0.035, 1.665, 0.045)
	var X := d.head.transform; cam.look_at_from_position(X * from, X * at); d.refresh(1.0); d.eyes.look = cam.global_position; d.eyes.step(0.02); if n == "dead": d.eyes.alive = false; d.eyes.step(3.0)
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/" + w + ".png"); print("saved ", w, " jaw ", f.jaw); if n == "dead": d.eyes.alive = true

func _check() -> void:
	var f := d.face; var log_ := []; f.bitten.connect(func(): log_.append("bitten at %.2f s" % _t)); f.brain_gone.connect(func(): log_.append("brain gone at %.0f%%" % (f.gone_share * 100)))
	f.bite(); _t = 0.0
	for i in 100: _t += 0.01; f.step(0.01)
	print("after a bite: ", log_, " jaw ", f.jaw); f.scream(1.0); var top := 0.0
	for i in 200: f.step(0.01); top = maxf(top, f.jaw.x)
	print("scream opens to %.1f degrees, ends at %.1f" % [rad_to_deg(top), rad_to_deg(f.jaw.x)]); f.gasp(); f.hurt(0.7); f.snarl(0.5); _run(3.0); f.snarl(0.0)
	print("crack on the chin: ", f.crack(Vector3(0, 1.505, 0.08), 0.01), "  on the brow: ", f.crack(Vector3(-0.02, 1.65, 0.082), 0.012)); log_.clear(); f.restore(); var n := 0
	while not f._over and n < 12: n += 1; var y := 1.63 + 0.012 * n; _shoot(Vector3(-0.1 + 0.02 * n, y, 0.6), Vector3(-0.035 + 0.012 * n, y, 0.0), 0.0126)
	print("pistol shots to the forehead before it dies: ", n, " ", log_); log_.clear(); f.restore(); _shoot(Vector3(0, 1.585, -0.6), Vector3(0, 1.585, 0.0), 0.0126); print("one at the base of the skull: ", log_)
	var t0 := Time.get_ticks_usec(); for i in 100: f.step(0.001)
	print("step %.3f ms" % ((Time.get_ticks_usec() - t0) / 100000.0)); f.restore(); t0 = Time.get_ticks_usec(); _shoot(Vector3(-0.05, 1.66, 0.6), Vector3(-0.03, 1.66, 0.0), 0.0126); print("a head shot, all in, %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0)); f.dead(); _run(2.0); print("dead: ", f.jaw); d.restore(); print("restored: ", f.holes, " ", f.gone_share, " ", f.alive)
var _t := 0.0
