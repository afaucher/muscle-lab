extends "res://scripts/stage.gd"
## Trailer shots, filmed with the real game running underneath. See tools/trailer.py.
##   Godot --path . --write-movie out.avi --fixed-fps 60 res://trailer/film.tscn -- hide <shot> [seed]
## Cinematic shots use a second camera (lens) and their own lamps; game shots are the real game with a bot aiming.
const SECS := {dark = 3.0, back = 3.0, snarl = 3.0, loom = 3.0, title = 3.0, load = 8.0, arm = 3.0, club = 3.0, pump = 8.0, scream = 3.0, skull = 3.0, cold = 7.5, low = 4.0, gun = 3.0, two = 3.0, onehead = 3.0, end = 6.0}
const LEAD := {loom = 1.2, low = 3.0, club = 1.0, arm = 1.0}      # seconds acted before the shot starts
const HALL := {back = 1, loom = 2, arm = 2, club = 1, pump = 1, cold = 2, low = 2, two = 3, onehead = 3}
const GAME := ["load", "pump", "cold"]
const COLD := Color(0.55, 0.7, 1.0); const WARM := Color(1.0, 0.78, 0.58); const RED := Color(1.0, 0.18, 0.1)
const TAIL := 0.4
var shot := ""; var lens: Camera3D; var ear: AudioListener3D; var lamps := []; var film := -99.0; var rolling := false; var began := false; var done := {}
var act := false            # the demons think for themselves
var m: DemonView; var gaze := Vector3.INF; var lens_at := Vector3.ZERO; var focus := Vector3.ZERO; var hand := 0.0

func _hide_pics(name_: String) -> void:
	var w := get_window(); w.content_scale_size = Vector2i(1600, 900)      # tools/trailer.py sets the film size; the lettering and hud keep their 900 line layout
	shot = name_; var a := OS.get_cmdline_user_args(); high = true; most = 6; shakes = 0.6
	fx.load_sounds(); DemonView.ready_cuts(); _hang(HALL.get(shot, 0)); _find_ways(); dock.quality = "high"; _same_glow(); _shards()
	for i in 6:
		var d := DemonView.new(); add_child(d); if not d.setup(): d.queue_free(); break
		pool.append(d); _hooks(d); _park(d)
	pool[0]._record(); seed(int(a[2]) if a.size() > 2 else 3); _fill(); way_in.slam(); way_out.slam()
	lens = Camera3D.new(); lens.near = 0.02; add_child(lens); ear = AudioListener3D.new(); lens.add_child(ear)
	eye = STAND; up = eye; dark.color.a = 0.0; clock = 1.0
	if shot in GAME: _game_start()
	else:
		left_here = 99; next_at = 1e9; hud.visible = false; gun.visible = false; you.visible = false; lens.make_current(); ear.make_current(); call("_set_" + shot)
	film = -LEAD.get(shot, 0.5) - 0.5; set_process(true); rolling = true

## Glow and blur are measured in pixels: move them up with the film size, so 4K looks as 900 lines does.
func _same_glow() -> void:
	var up_by := log(get_window().size.y / 900.0) / log(2.0); var was := range(7).map(func(i): return dock.env.get_glow_level(i)); print("glow ", dock.env.glow_enabled, was)
	for i in 7: var q := i - up_by; var a := floori(q); dock.env.set_glow_level(i, lerpf(was[a] if a in range(7) else 0.0, was[a + 1] if a + 1 in range(7) else 0.0, q - a))
	print("glow now ", range(7).map(func(i): return dock.env.get_glow_level(i)))

## Bone and stone chips are little bricks, which shows in 4K: a ragged splinter of the same size instead, turned the way it flies.
func _shard(size: Vector3, mat: Material) -> Mesh:
	var P := [Vector3(-0.35, -0.9, 0.1), Vector3(0.5, -0.55, -0.35), Vector3(0.3, -0.35, 0.5), Vector3(-0.55, 0.05, -0.4), Vector3(-0.4, 0.2, 0.45), Vector3(0.55, 0.25, 0.05), Vector3(0.12, 1.0, -0.1)]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in P.size(): for j in range(i + 1, P.size()): for k in range(j + 1, P.size()):      # its hull: every three corners with all the others on one side
		var n: Vector3 = (P[j] - P[i]).cross(P[k] - P[i]); var up_ := 0; var down_ := 0
		for q in P.size():
			if q in [i, j, k]: continue
			if n.dot(P[q] - P[i]) > 0.0: up_ += 1
			else: down_ += 1
		if up_ > 0 and down_ > 0: continue
		for c in ([i, k, j] if up_ == 0 else [i, j, k]): st.add_vertex(P[c] * size)
	st.generate_normals(); st.set_material(mat); return st.commit()
func _shards() -> void:
	for g in fx._pools.chips: var b: Mesh = g.draw_pass_1; if b is BoxMesh: g.draw_pass_1 = _shard(Vector3(0.007, 0.010, 0.005), b.material); _fly_along(g.process_material)
func _fly_along(p: ParticleProcessMaterial) -> void: p.particle_flag_rotate_y = false; p.particle_flag_align_y = true; p.angle_min = 0; p.angle_max = 0; p.angular_velocity_min = 0; p.angular_velocity_max = 0

## A head shot (face.gd) still throws round beads: give them the drop shape Impact makes for all other blood, flying tail last.
func _drops() -> void:
	for d in demons:
		var faces := [d.face]; if d.twin: for N in d.twin.necks: faces.append(N.face)
		for f in faces:
			if f == null: continue
			for g in f._bits:
				if not is_instance_valid(g): continue
				if g.draw_pass_1 is BoxMesh: g.draw_pass_1 = _shard(Vector3(0.0018, 0.0028, 0.0012), g.draw_pass_1.material); _fly_along(g.process_material)
				if not g.draw_pass_1 is SphereMesh: continue
				var col: Color = g.draw_pass_1.material.albedo_color; g.draw_pass_1 = fx._drop(col.darkened(0.35)); var p: ParticleProcessMaterial = g.process_material
				_fly_along(p); p.scale_min = 0.2; p.scale_max = 0.85

func _process(dt: float) -> void:
	if not rolling: return
	film += dt / maxf(Engine.time_scale, 0.001)
	if not shot in GAME: life = 1.0; over = false; fade = 0.0
	else: _play_it(dt)
	super(dt)
	if not shot in GAME:
		if torch: torch.visible = false
		cross.visible = false
	if film >= 0.0 and not began: began = true; print("START ", Engine.get_process_frames(), " drawn ", get_viewport().get_texture().get_size(), " layout ", get_viewport().get_visible_rect().size, " window ", get_window().size)
	if shot in GAME and began and Engine.get_process_frames() % 30 == 0: print("%.1f" % film, " score %d life %.2f left %d mark %s" % [hud.score, life, left[tool], _mark != null], demons.map(func(d): return "%s %.1f%s" % [d.fighter.weapon, d.position.distance_to(eye), " DEAD" if d.dead else ""]))
	if film >= SECS[shot] + TAIL: rolling = false; Engine.time_scale = 1.0; print("END ", Engine.get_process_frames()); get_tree().quit()

## The bodies may only be touched here, between two steps of their physics.
func _between() -> void:
	super()
	if rolling and not shot in GAME: call("_do_" + shot, film)
	_drops()
func _lay_out() -> void: if shot in GAME: super()

func _drive(d: DemonView, dt: float) -> void:
	if act or shot in GAME: super(d, dt); return
	if d.dead or d.body.status().time < 0.35: return
	d.body.look_at_point(d.to_local(gaze if gaze != Vector3.INF else eye), 1.0)
func _hurt(much: float, from: Vector3) -> void: if shot in GAME: super(minf(much, 0.09), from); life = maxf(life, 0.25)
func _tell(_d: DemonView) -> void: pass

# ---- tools
func _once(k: String, at: float) -> bool:
	if film < at or done.has(k): return false
	done[k] = true; return true
func _h(d: DemonView, p: Vector3) -> Vector3: return d.to_global(d.head.transform * p)
func _lamp(at: Vector3, to: Vector3, col: Color, energy: float, angle := 28.0) -> SpotLight3D:
	var l := SpotLight3D.new(); add_child(l); l.look_at_from_position(at, to); l.light_color = col; l.light_energy = energy; l.spot_angle = angle; l.spot_range = 9; l.shadow_enabled = true; l.shadow_bias = 0.01; l.light_size = 0.03; l.set_meta("full", energy); lamps.append(l); return l
func _black() -> void:
	dock.visible = false; way_in.visible = false; way_out.visible = false; var e := dock.env; e.volumetric_fog_enabled = false; e.fog_enabled = false; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.BLACK; e.ambient_light_energy = 0.0; e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK
func _wave(t: float, k: float) -> float: return sin(t * 1.9 + k) * 0.55 + sin(t * 4.3 + k * 2.1) * 0.3 + sin(t * 9.7 + k * 3.7) * 0.15
func _frame_on(from: Vector3, to: Vector3, fov: float, blur := 0.3, rough := 0.0) -> void:
	lens_at = from; focus = to; lens.fov = fov; var t := film + 20.0; var l := from.distance_to(to); var n := Vector3(_wave(t, 0.3), _wave(t, 1.7), _wave(t, 4.1)) * (0.004 + 0.02 * rough) * l
	lens.look_at_from_position(from + n * 0.6, to + n); var a: CameraAttributesPractical = lens.attributes if lens.attributes else CameraAttributesPractical.new(); a.dof_blur_far_enabled = blur > 0.0; a.dof_blur_far_distance = l + blur; a.dof_blur_far_transition = blur * 4.0; a.dof_blur_amount = 0.1 * pow(get_window().size.y / 900.0, 1.3); lens.attributes = a
func _ease(t: float, a: float, b: float) -> float: return smoothstep(a, b, t)
func _stand(what: String, at: Vector3, gait := false) -> DemonView:
	act = gait; _enter(what, at); m = demons[-1]; m.scale = Vector3.ONE; m.set_eyes("frantic"); m.eyes.fear = 0.6; return m
func _face_lamps(h: Vector3) -> void: _lamp(_h(m, Vector3(-1.4, 2.5, 1.6)), h, WARM, 7.0, 16); _lamp(_h(m, Vector3(1.2, 1.9, -1.3)), h, COLD, 14.0, 18); _lamp(_h(m, Vector3(1.5, 1.3, 0.8)), h, RED, 2.5, 18)
func _shake(k: float) -> Vector3: return Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * k
var _soft := Vector3.INF
func _follow(p: Vector3, k := 6.0) -> Vector3: _soft = p if _soft == Vector3.INF else _soft.lerp(p, 1.0 - exp(-k / 60.0)); return _soft

# ---- faces: the demon stands at a fixed place, turned to +z
const SPOT := Vector3(0.4, 0, 0.6)
var base := Transform3D.IDENTITY      # lens_at its head is at rest
func _pin() -> void: if film < 0.0 or base == Transform3D.IDENTITY: base = Transform3D(m.global_basis.orthonormalized(), _h(m, Vector3(0, 1.56, 0.03)))
func _p(v: Vector3) -> Vector3: return base * (v - Vector3(0, 1.56, 0.03))

func _set_dark() -> void: _stand("bare", SPOT); _black(); eye = Vector3(0.4, 1.6, 3.0); up = eye
func _do_dark(t: float) -> void:
	_pin(); if lamps.is_empty() and t > -0.3: var h := _p(Vector3(0, 1.58, 0.03)); _lamp(_p(Vector3(1.3, 2.2, -1.2)), h, COLD, 16.0, 18); _lamp(_p(Vector3(-1.5, 1.75, 0.35)), h, WARM, 6.0, 9)
	if lamps.size(): lamps[0].light_energy = 16.0 * _ease(t, 0.9, 2.4); lamps[1].light_energy = 6.0 * _ease(t, 0.15, 1.3)
	var f := _p(Vector3(-0.115, 1.60, 0.40 - 0.05 * clampf(t / 3.0, 0, 1))); up = f + (_p(Vector3(-0.7, 1.7, 0.6)) - f if t < 1.6 else Vector3.ZERO); m.eyes.aiming = t > 1.6; gaze = f
	if _once("breath", 0.2): m.voice.stream = m.recorded.hiss[0]; m.voice.pitch_scale = 0.7; m.voice.volume_db = -14; m.voice.play()
	_frame_on(f, _follow(_h(m, Vector3(-0.012, 1.588, 0.05))), 17.0, 0.0)

func _set_back() -> void: _stand("bare", SPOT); eye = Vector3(3, 1.4, 3.4); up = eye
func _do_back(t: float) -> void:
	if lamps.is_empty(): var at0 := m.to_global(Vector3(0, 1.32, 0)); _lamp(m.to_global(Vector3(1.9, 2.3, -0.2)), at0, WARM, 10.0, 24); _lamp(m.to_global(Vector3(-1.6, 1.8, 0.6)), at0, COLD, 12.0, 24)
	var k := _ease(t, -0.4, 3.4); gaze = m.to_global(Vector3(lerpf(-1.5, 1.8, _ease(t, 0.4, 2.2)), 1.3, 1.5))
	if _once("roll", 0.5): m.fighter.start("backhand", 0, m.to_global(Vector3(0.3, 1.2, 0.6)), 0.55)
	lamps[0].global_position = m.to_global(Vector3(lerpf(2.1, 1.3, k), 2.3, lerpf(-0.1, -1.0, k))); lamps[0].look_at(m.to_global(Vector3(0, 1.32, 0)))
	_frame_on(m.to_global(Vector3(lerpf(0.95, 0.15, k), lerpf(1.36, 1.6, k), -1.15)), m.to_global(Vector3(lerpf(0.08, -0.02, k), 1.36, 0)), 32, 0.5)

func _set_snarl() -> void: _stand("bare", SPOT); eye = Vector3(3.0, 1.3, 1.6); up = eye
func _do_snarl(t: float) -> void:
	_pin(); var f := _p(Vector3(-0.42, 1.55, 0.62)); if lamps.is_empty() and t > -0.3: _face_lamps(_p(Vector3(0, 1.56, 0.02))); lamps[0].light_energy = 5.0
	var away := _p(Vector3(1.4, 1.35, 0.9)); gaze = away.lerp(f, _ease(t, 0.7, 1.25)); up = away if t < 0.75 else f; m.eyes.aiming = t > 0.8
	if _once("growl", 1.0): m.voice.stream = m.recorded.rasp[1]; m.voice.pitch_scale = 0.85; m.voice.volume_db = -3; m.voice.play()
	m.face.snarl(_ease(t, 1.1, 1.8)); _frame_on(f, _follow(_h(m, Vector3(0, 1.55, 0.03)), 4.0), 27.0 - 2.0 * clampf(t / 3.0, 0, 1), 0.25)

func _set_scream() -> void: _stand("bare", SPOT); eye = Vector3(0.4, 1.5, 2.0); up = eye; m.eyes.fear = 1.0
func _do_scream(t: float) -> void:
	_pin(); if lamps.is_empty() and t > -0.3: _face_lamps(_p(Vector3(0, 1.56, 0.02)))
	var f := _p(Vector3(0.10, 1.50, 0.66)); up = f; gaze = f; m.eyes.aiming = true; m.face.snarl(1.0)
	if _once("scream", 0.35): m.face.scream(9.0); m.voice.stream = load("res://sound/scream2.wav"); m.voice.pitch_scale = 0.9; m.voice.volume_db = 0; m.voice.play()
	var k := _ease(t, 0.35, 0.6); f = f.lerp(_h(m, Vector3(0.02, 1.52, 0.1)), 0.18 * _ease(t, 0.3, 3.0)); _frame_on(f + _shake(0.004 * k), _follow(_h(m, Vector3(0, 1.553, 0.02)), 9.0) + _shake(0.003 * k), 24, 0.25, 0.5 * k)

func _set_skull() -> void: _set_scream()
func _do_skull(t: float) -> void:
	_pin(); if lamps.is_empty() and t > -0.3: _face_lamps(_p(Vector3(0, 1.56, 0.02)))
	var f := _p(Vector3(-0.30, 1.62, 0.70)); up = f; gaze = f; m.eyes.aiming = t < 0.4
	if _once("scream", -0.6): m.face.scream(9.0); m.voice.stream = load("res://sound/scream2.wav"); m.voice.pitch_scale = 0.9; m.voice.play(0.9)
	if _once("shot", 0.4):
		scale_t = 0.12; demon = m; m.voice.stop(); _play("shot"); fx.light(_p(Vector3(-0.5, 1.8, 0.9)), Color(1, 0.75, 0.4), 6.0, 0.03, 3.0)
		for q in [Vector3(-0.35, 1.72, 0.45), Vector3(-0.42, 1.80, 0.30), Vector3(-0.22, 1.86, 0.42)]:
			var o := _h(m, q); var dir := (_h(m, Vector3(-0.003, 1.648, 0.0)) - o).normalized(); var hit := m.shoot(o, dir)
			if not hit.is_empty(): m.face.shot(hit, m.global_basis.inverse() * dir, 0.015)
		m.voice.stop()
	_frame_on(f, _follow(_h(m, Vector3(-0.01, 1.60, 0.02)), 5.0), 25, 0.25)

func _set_end() -> void: _stand("bare", SPOT); _black(); eye = Vector3(0.4, 1.6, 3.0); up = eye; m.eyes.fear = 0.3
func _do_end(t: float) -> void:
	_pin(); if lamps.is_empty() and t > -0.3: var h := _p(Vector3(0, 1.56, 0.03)); _lamp(_p(Vector3(1.3, 2.2, -1.2)), h, COLD, 16.0, 20); _lamp(_p(Vector3(-1.5, 1.75, 0.6)), h, WARM, 5.0, 10)
	var f := _p(Vector3(0, 1.575, lerpf(0.62, 1.05, _ease(t, 0.0, 4.5)))); up = f; gaze = f; m.eyes.aiming = true; m.face.snarl(_ease(t, 1.6, 3.0))
	if _once("breath", 0.3): m.voice.stream = m.recorded.hiss[1]; m.voice.pitch_scale = 0.7; m.voice.volume_db = -10; m.voice.play()
	if _once("bite", 5.05): m.face.bite(); m.voice.stream = load("res://sound/bite.wav"); m.voice.pitch_scale = 0.9; m.voice.volume_db = 3; m.voice.play(); m.body.shove(m._bone("torso"), m.body.bone_middle(m._bone("torso")), Vector3(0, 0, 700), 0.12)
	var head := _h(m, Vector3(0, 1.56, 0.03)); if t > 5.05: f = f.lerp(head, 0.62 * _ease(t, 5.05, 5.38))
	_frame_on(f, _follow(head, 6.0), 26, 0.0); _letters(_ease(t, 2.6, 3.4) * (1.0 - _ease(t, 4.9, 5.05)), 0.84, 0.10); dark.color.a = 1.0 if t > 5.42 else 0.0; hud.visible = true; _bare_hud()

func _set_title() -> void: _black()
func _do_title(t: float) -> void:
	_frame_on(Vector3(0, 1, 3), Vector3(0, 1, 0), 40, 0.0); hud.visible = true; _bare_hud(); _letters(1.0 if t > 0.55 else 0.0, 0.5, 0.15)
	if _once("rack", 2.1): _play("clack")
	if _once("rack2", 2.35): _play("clack")

# ---- bodies
func _live(at: Vector3) -> void: up = at; eye = at
func _set_loom() -> void: _live(Vector3(0.7, 1.2, 4.4)); loose.empty(); _stand("bare", Vector3(0.6, 0, -2.9), true); m.scale = Vector3.ONE * 1.05
func _do_loom(t: float) -> void:
	var c := _follow(m.to_global(m.body.position()), 5.0); if lamps.is_empty(): _lamp(Vector3(1.0, 2.9, -4.6), Vector3(0.6, 1.0, 0.0), COLD, 34.0, 44); _lamp(Vector3(-1.4, 1.2, 2.6), Vector3(0.6, 1.4, 0.4), RED, 7.0, 34); _lamp(Vector3(2.4, 1.0, 2.8), Vector3(0.6, 1.4, 0.2), WARM, 4.0, 34)
	if t < 0.0 or done.is_empty(): base.origin = Vector3(c.x + 0.30, 0.22, c.z + 2.35)
	if _once("growl", 0.2): done.go = true; m.voice.stream = m.recorded.moan[0]; m.voice.pitch_scale = 0.8; m.voice.play()
	m.face.snarl(1.0); var h := _h(m, Vector3(0, 1.5, 0)); _frame_on(base.origin, Vector3(c.x, lerpf(1.0, h.y - 0.1, _ease(t, 0.8, 3.0)), c.z), 52, 0.0, 0.3)

func _set_arm() -> void: _live(Vector3(0.5, 1.55, 4.0)); _stand("bare", Vector3(0.3, 0, -1.6), true)
func _do_arm(t: float) -> void:
	var c := _follow(m.to_global(m.body.position())); c.y = 1.3
	if lamps.is_empty(): _lamp(Vector3(-1.4, 2.8, 2.4), Vector3(0.3, 1.3, 0), WARM, 9.0, 40); _lamp(Vector3(1.7, 2.7, -2.6), Vector3(0.3, 1.2, -0.4), COLD, 20.0, 44)
	m.face.snarl(1.0)
	if _once("off", 0.35):
		scale_t = 0.16; demon = m; var b := m._bone("humerus_r"); var at: Vector3 = m.body.bind(b).affine_inverse() * (m.body.bone_pose(b).affine_inverse() * m.body.bone_middle(b)); var dir := Vector3(-0.35, 0.25, -0.9).normalized(); var p := m.to_global(m.body.bone_middle(b))
		_play("blast"); fx.light(p + Vector3(0, 0.1, 0.8), Color(1, 0.75, 0.4), 10.0, 0.05, 4.0); fx.blood(p, -dir, dir, 2.0, _wall); fx.throw("chips", p, -dir, Color(0.75, 0.66, 0.55), 0.4); var bit := m._off(b, at, m.body.level(b, at), dir, 14.0); _off_it(bit, dir); m.body.shove(m._bone("torso"), m.body.bone_middle(m._bone("torso")), m.global_basis.inverse() * dir * 500.0, 0.05); m.face.scream(3.0)
	if t > 2.2: scale_t = lerpf(0.16, 0.7, _ease(t, 2.2, 2.8))
	_frame_on(c + Vector3(-1.0 + 0.2 * clampf(t, 0, 3), -0.12, 1.45), c + Vector3(-0.12, 0.02, 0), 44, 0.8)

func _set_club() -> void: _live(Vector3(0.2, 1.5, 1.9)); _stand("club", Vector3(0.3, 0, 0.2), false); m.eyes.fear = 0.4
func _do_club(t: float) -> void:
	var c := _follow(m.to_global(m.body.position()), 4.0); c.y = 1.15; if lamps.is_empty(): _lamp(c + Vector3(-1.5, 1.7, 1.7), c, WARM, 8.0, 32); _lamp(c + Vector3(1.4, 1.4, -1.8), c, COLD, 16.0, 34)
	m.face.snarl(1.0); gaze = lens_at if lens_at != Vector3.ZERO else eye
	if _once("growl", 0.3): m.say("growl")
	if _once("swing", 0.45): m.fighter.start("club", m.body.arm_state().weapon_side, m.to_global(Vector3(0, 1.25, 0.95)), 0.9)
	if t > 1.0 and t < 2.0: scale_t = 0.5
	elif t >= 2.0: scale_t = 1.0
	var a := lerpf(-0.75, -0.15, _ease(t, -0.3, 2.6)); _frame_on(c + Vector3(sin(a) * 1.55, -0.45, cos(a) * 1.55), c + Vector3(0, 0.22, 0), 48, 0.7, 0.2)

func _set_gun() -> void: _live(Vector3(0.45, 1.35, 2.6)); _stand("gun", Vector3(0.3, 0, 0.2), false)
func _do_gun(t: float) -> void:
	var c := _follow(m.to_global(m.body.position()), 4.0); c.y = 1.2; if lamps.is_empty(): _lamp(c + Vector3(-1.5, 1.7, 1.7), c, WARM, 8.0, 32); _lamp(c + Vector3(1.4, 1.4, -1.8), c, COLD, 16.0, 34); _lamp(c + Vector3(1.6, 0.3, 1.6), c, RED, 2.0, 30)
	var f := c + Vector3(0.02, 0.10, lerpf(1.95, 1.45, _ease(t, 0, 3.0))); gaze = f; m.face.snarl(_ease(t, 1.0, 2.0)); if t > 0.4: m.fighter.aim(f, true)
	if _once("cock", 2.1): _play("clack")
	if _once("fire", 2.85): m.fighter.shoot()
	_frame_on(f, c + Vector3(-0.03, 0.22, 0), 31, 0.6)

func _set_low() -> void: _live(Vector3(0.2, 1.55, 4.2)); act = true; _enter_torn("bare", Vector3(0.0, 0, -0.6)); m = demons[-1]
func _do_low(t: float) -> void:
	m.visible = true; var h := _follow(_h(m, Vector3(0, 1.56, 0.05)), 4.0); var ahead := (Vector3(eye.x, 0, eye.z) - Vector3(h.x, 0, h.z)).normalized()
	if lamps.is_empty(): _lamp(h, h + Vector3.ONE, WARM, 7.0, 34); _lamp(h, h + Vector3.ONE, COLD, 14.0, 38)
	lamps[0].light_energy = 13.0; lamps[0].look_at_from_position(h + ahead * 1.5 + Vector3(0.9, 0.75, 0), h); lamps[1].look_at_from_position(h - ahead * 2.2 + Vector3(0.2, 1.4, 0), h); m.face.snarl(1.0)
	if _once("moan", 0.2) or _once("moan2", 2.3): m.say("growl")
	_frame_on(Vector3(h.x, 0.14, h.z) + ahead * lerpf(1.45, 1.0, _ease(t, 0, 4)) + Vector3(0.3, 0, 0), h - Vector3(0, 0.04, 0), 42, 0.6, 0.2)

func _set_two() -> void: _live(Vector3(0.0, 1.5, 3.0)); act = false; _enter_two("bare", Vector3(0.3, 0, 0.6)); m = demons[-1]; m.scale = Vector3.ONE
func _neck(k: int) -> Vector3: var N = m.twin.necks[k]; return m.to_global(N.H * N.S * Vector3(0, 1.56, 0.05))
func _twin_lamps() -> void: if lamps.is_empty(): var at := m.to_global(Vector3(0, 1.45, 0)); _lamp(m.to_global(Vector3(-1.5, 2.6, 1.6)), at, WARM, 8.0, 24); _lamp(m.to_global(Vector3(1.3, 2.2, -1.5)), at, COLD, 16.0, 26)
func _do_two(t: float) -> void:
	_twin_lamps(); var k := _ease(t, 0.7, 2.0); var one := _neck(0); var both := (_neck(0) + _neck(1)) * 0.5
	for N in m.twin.necks: N.face.snarl(0.8)
	if _once("a", 0.25): m.twin.necks[0].face.scream(2.4); _voice("res://sound/scream0.wav", 0.95)
	if _once("b", 1.25): m.twin.necks[1].face.scream(2.4); _voice("res://sound/scream3.wav", 0.8)
	var f := one + Vector3(-0.24, -0.02, 0.50); gaze = f; _frame_on(f.lerp(both + Vector3(-0.22, -0.14, 1.12), k), _follow(one.lerp(both - Vector3(0, 0.05, 0), k), 10.0), lerpf(24, 34, k), 0.5, 0.25)
func _voice(s: String, pitch: float) -> void: var p := AudioStreamPlayer3D.new(); add_child(p); p.stream = load(s); p.pitch_scale = pitch; p.bus = "SFX"; p.global_position = _neck(0); p.play()

func _set_onehead() -> void: _set_two()
func _do_onehead(t: float) -> void:
	_twin_lamps()
	for N in m.twin.necks: N.face.snarl(1.0)
	if _once("hit", 0.35):
		scale_t = 0.3; demon = m; var N = m.twin.necks[0]; _play("shot"); var p := _neck(0) + Vector3(0, 0.08, 0.05); fx.light(p + Vector3(0, 0, 0.6), Color(1, 0.75, 0.4), 6.0, 0.05, 3.0); fx.blood(p, Vector3(0, 0.3, 1), Vector3(0, 0, -1), 1.6, _wall); fx.throw("chips", p, Vector3(0, 0.4, 1), Color(0.75, 0.66, 0.55), 0.35); N.face.crack(Vector3(-0.022, 1.652, 0.057), 0.016, Vector3(0, 0, -1)); N.face.brain_hit(Vector3(-0.022, 1.652, 0.03), 0.02); m.twin.lose(0)
	if t > 1.0: scale_t = 1.0
	if _once("rage", 1.2): m.twin.necks[1].face.scream(3.0); _voice("res://sound/scream1.wav", 0.85)
	var at := m.to_global(Vector3(0, 1.52, 0)); var a := lerpf(-0.45, 0.25, _ease(t, 0, 3.2)); var f := at + Vector3(sin(a), -0.05, cos(a)) * lerpf(1.1, 0.8, _ease(t, 0.8, 3.0)); gaze = f; _frame_on(f, _follow(at, 6.0), 36, 0.5, 0.3)

# ---- lettering
var _title: Control; var _title_a := 0.0; var _title_y := 0.5; var _title_h := 0.15
func _bare_hud() -> void: for c in hud.get_children(): if c is CanvasItem and c != dark and c != _title: c.visible = false
func _letters(a: float, y: float, h: float) -> void:
	if _title == null: _title = Control.new(); _title.set_anchors_preset(Control.PRESET_FULL_RECT); hud.add_child(_title); _title.draw.connect(_draw_title); hud.move_child(dark, -1)
	_title_a = a; _title_y = y; _title_h = h; _title.queue_redraw()
func _draw_title() -> void:
	if _title_a > 0.0: var z := _title.size; var h := z.y * _title_h; Letters.put(_title, "MUSCLE LAB", Vector2(z.x * 0.5, z.y * _title_y - h * 0.5), h, Color(0.93, 0.89, 0.82, _title_a), 0.5, 1.75, 0.0, Color(0, 0, 0, 0), 3.4)

# ---- the game, played by a bot
var _mark: DemonView; var _since := 0.0; var _part_aim := "torso"; var _v := Vector2.ZERO; var _react := 0.0
func _game_start() -> void:
	hall = HALL.get(shot, 0); owned = [true, true, true, true]; spare = [-1, 60, 300, 60]; tool = {load = 3, pump = 2, cold = 2}[shot]; gun.hold(tool, true); left = Guns.each("rounds"); _count_rounds(); hud_name()
	left_here = 99; next_at = 1e9; hud.score = {load = 1200, pump = 14600, cold = 38200}[shot]; lap = 0; cam.make_current()
	for q in {load = [["bare", 0.7, 0.6], ["bare", -1.3, -0.6], ["club", 1.7, -1.6]], pump = [["bare", 0.4, 0.0], ["club", 1.6, -1.0], ["bare", -1.2, -1.4], ["bare", 0.6, -3.0]], cold = [["club", 0.8, 0.6], ["bare", -1.4, -0.4], ["shotgun", 1.9, -1.8], ["bare", 0.2, -2.6], ["bare", -0.6, -3.6], ["club", 1.0, -4.2]]}[shot]:
		_enter(q[0], Vector3(q[1] + randf_range(-0.2, 0.2), 0, q[2])); demons[-1].mind.nature_name = "reckless"; demons[-1].mind.nature = Mind.NATURES.reckless
func _play_it(dt: float) -> void:
	_since += dt; var best: DemonView = null; var bs := 1e9
	for d in demons:
		if d.dead or not d.visible: continue
		var p := d.to_global(d.body.bone_middle(d._bone("torso"))); var s := p.distance_to(eye); if not _look_for(d): s += 9.0
		if d.body.is_limp(): s += 1.0
		if d == _mark: s -= 1.2
		if s < bs: bs = s; best = d
	if best != _mark: _mark = best; _react = 0.16; _part_aim = ["torso", "head", "head", "femur_r", "humerus_l"].pick_random()
	_react -= dt; if left[tool] <= 0 and reloading <= 0.0: _reload()
	if _mark == null: _v = _v.lerp(Vector2(angle_difference(face_yaw, 0.0), -0.04 - face_pitch) * 1.5, 0.05); face_yaw += _v.x * dt; face_pitch += _v.y * dt; trigger = false; return
	var at := _mark.to_global(_mark.body.bone_middle(_mark._bone(_part_aim))); if _part_aim == "head": at.y += 0.03
	var to := at - eye; var e := Vector2(angle_difference(face_yaw, atan2(-to.x, -to.z)), atan2(to.y, Vector2(to.x, to.z).length()) - climb * 0.012 - face_pitch)
	if _react < 0.0: var w := 9.0; _v += (e * w * w - _v * 2.0 * 0.82 * w) * dt      # a hand: quick, a touch of overshoot
	else: _v *= exp(-dt * 6.0)
	_v += Vector2(_wave(clock, 2.0), _wave(clock, 7.0)) * 0.10 * dt * 9.0; face_yaw += _v.x * dt; face_pitch += _v.y * dt
	var seen_ := _look_for(_mark); var close: bool = bs < {load = 2.7, pump = 3.9, cold = 4.4}[shot]; var on: bool = e.length() < 0.05 and seen_ and close and _react < 0.0 and reloading <= 0.0
	if TOOLS[tool].rate > 0.0:
		if on and not trigger: trigger = true; _since = 0.0
		elif trigger and (_since > 0.55 and randf() < 0.05 or e.length() > 0.12 or not seen_): trigger = false; _react = 0.18
	elif on and _since > 0.75: _since = 0.0; _pull(); _part_aim = ["torso", "head", "tibia_r", "femur_l"].pick_random()
