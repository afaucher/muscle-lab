class_name DemonEyes
extends Node3D
## Both eyes of one demon. Add it under the head bone; call step() once a frame with game time (0 when frozen).
##   look       where it is looking, in world space
##   fear       0..1: pupils open, eyes bulge and dart faster
##   alive      false once it goes limp: frantic eyes roll up and dry out, smoky ones go dull and stop smoking
##   hurt(x)    a pulse when it is hit: eyes roll back, or the ember flares
##   attack()   a flare as it strikes (smoky)
##   stun(sec)  dazed and slightly cross-eyed

@export_enum("frantic", "smoky") var style := "frantic": set = _set_style
var look := Vector3(0, 1.5, 3)
var fear := 0.35
var alive := true

# Where the eyeballs sit, measured from the muscles that move them: a sphere through the ends of the four recti.
const CENTRE := Vector3(0.0303, 1.5905, 0.0641)
var aiming := false      # a fixed stare: no darting, no shake
var _pain := 0.0; var _flare := 0.0; var _daze := 0.0; var _life := 1.0; var _clock := 0.0; var _pupil := 0.4; var _next := 0.0
var _dart := Vector2.ZERO; var _now := Vector2.ZERO; var _roll := 0.0; var _balls: Array[MeshInstance3D] = []; var _smoke: Array[GPUParticles3D] = []; var _rng := RandomNumberGenerator.new(); var _sent := {}
static var _shared := {}

func _init() -> void:
	_rng.randomize(); _clock = _rng.randf() * 50.0
	if _shared.is_empty():
		var b := SphereMesh.new(); b.radius = 1.0; b.height = 2.0; b.radial_segments = 48; b.rings = 32; b.custom_aabb = AABB(Vector3.ONE * -0.016, Vector3.ONE * 0.032)
		var f := ShaderMaterial.new(); f.shader = load("res://shaders/eye_frantic.gdshader"); var s := ShaderMaterial.new(); s.shader = load("res://shaders/eye_smoky.gdshader")
		var q := QuadMesh.new(); q.size = Vector2.ONE; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/eye_smoke.gdshader"); q.material = sm
		var g := Gradient.new(); g.set_color(0, Color.WHITE); var grow := CurveTexture.new(); var c := Curve.new(); c.add_point(Vector2(0, 0.28)); c.add_point(Vector2(0.35, 0.6)); c.add_point(Vector2(1, 1)); grow.curve = c
		var p := ParticleProcessMaterial.new(); p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.005; p.direction = Vector3(0, 0.45, 1); p.spread = 14.0; p.initial_velocity_min = 0.07; p.initial_velocity_max = 0.13; p.gravity = Vector3(0, 0.30, 0); p.damping_min = 0.08; p.damping_max = 0.16   # out past the brow first, then up
		p.scale_min = 0.05; p.scale_max = 0.085; p.scale_curve = grow; p.angle_min = -25.0; p.angle_max = 25.0; p.turbulence_enabled = true; p.turbulence_noise_strength = 0.35; p.turbulence_noise_scale = 5.0; p.turbulence_influence_min = 0.03; p.turbulence_influence_max = 0.10
		_shared = {ball = b, frantic = f, smoky = s, wisp = q, process = p}
	for side in [-1.0, 1.0]:
		var o := MeshInstance3D.new(); o.mesh = _shared.ball; o.position = CENTRE * Vector3(side, 1, 1); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); _balls.append(o)
	_set_style(style)

func _set_style(s: String) -> void:
	style = s; if _balls.is_empty(): return
	_sent.clear()
	for i in 2: _balls[i].material_override = _shared[s]; _balls[i].set_instance_shader_parameter("inner", 1.0 if i == 0 else -1.0)
	for p in _smoke: p.queue_free()
	_smoke.clear()
	if s == "smoky":
		for o in _balls:
			var p := GPUParticles3D.new(); p.amount = 26; p.lifetime = 1.3; p.preprocess = 1.0; p.randomness = 0.5; p.process_material = _shared.process; p.draw_pass_1 = _shared.wisp; p.local_coords = false; p.fixed_fps = 0; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_aabb = AABB(Vector3(-0.4, -0.3, -0.4), Vector3(0.8, 1.0, 0.8)); p.position = o.position + Vector3(0, 0.008, 0.012); add_child(p); _smoke.append(p)

func hurt(amount := 1.0) -> void: _pain = clampf(_pain + amount, 0.0, 1.0); _flare = maxf(_flare, amount); _next = 0.0
func attack() -> void: _flare = maxf(_flare, 0.8)
func stun(sec := 1.5) -> void: _daze = maxf(_daze, sec)

func step(dt: float) -> void:
	_clock += dt; _pain = maxf(0.0, _pain - dt * 1.1); _flare = maxf(0.0, _flare - dt * 1.6); _daze = maxf(0.0, _daze - dt); _life = move_toward(_life, 1.0 if alive else 0.0, dt * (1.5 if alive else 0.45))
	_next -= dt
	if aiming and _pain < 0.3: _dart = Vector2.ZERO; _next = maxf(_next, 0.2)
	if _next <= 0.0 and alive:   # dart somewhere, then usually snap back to what it was watching
		var wild := lerpf(0.35, 0.8, fear); _next = _rng.randf_range(0.10, 0.75) * lerpf(1.5, 0.5, fear)
		_dart = Vector2.ZERO if _dart != Vector2.ZERO and _rng.randf() < 0.75 or _rng.randf() > wild else Vector2(_rng.randf_range(-0.42, 0.42), _rng.randf_range(-0.16, 0.18)); if _dart != Vector2.ZERO: _next *= 0.55
	var quick := 1.0 - exp(-dt * 75.0); _now = _now.lerp(_dart if alive else Vector2(0.06, 0.0), quick if alive else 1.0 - exp(-dt * 2.0))
	_roll = lerpf(_roll, 0.95 if not alive else 0.85 * smoothstep(0.35, 0.9, _pain), 1.0 - exp(-dt * (6.0 if alive else 3.0)))
	var want := clampf(0.22 + 0.55 * fear + 0.35 * _pain, 0.0, 1.0) if alive else 0.95; want += 0.04 * sin(_clock * 5.3) * _life; _pupil = lerpf(_pupil, want, 1.0 - exp(-dt * (5.0 if alive else 1.2)))
	var shake := (0.006 + 0.016 * fear + 0.03 * _pain) * _life * (0.15 if aiming else 1.0); var ball_out := 0.0018 * clampf(fear + _pain, 0.0, 1.0); var to_head := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	for i in 2:
		var o := _balls[i]; var side := -1.0 if i == 0 else 1.0; var home := CENTRE * Vector3(side, 1, 1); var d := to_head * look - home; if d.z < 0.05: d = Vector3(0, 0, 1)
		var yaw := atan2(d.x, d.z) * _life + _now.x; var tip := atan2(d.y, Vector2(d.x, d.z).length()) * _life + _now.y
		yaw += shake * (sin(_clock * 61.0) + 0.7 * sin(_clock * 97.0 + 1.3)) * 0.6; tip += shake * (sin(_clock * 73.0 + 0.7) + 0.6 * sin(_clock * 113.0)) * 0.6
		if _daze > 0.0: var k := minf(_daze, 1.0); yaw = lerpf(yaw, -side * 0.30 + 0.05 * sin(_clock * 3.0), 0.85 * k); tip = lerpf(tip, -0.05 + 0.06 * sin(_clock * 2.3 + side), 0.8 * k)
		yaw = clampf(yaw, -0.62, 0.62); tip = clampf(tip, -0.5, 0.45); tip = lerpf(tip, 1.0, _roll); yaw *= 1.0 - 0.6 * _roll
		var q := Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, -tip); _put(o, "gaze", Vector4(q.x, q.y, q.z, q.w)); _put(o, "life", _life)
		if style == "frantic": o.position = home + Vector3(0, 0, ball_out * _life); _put(o, "pupil", clampf(_pupil, 0.0, 1.0)); _put(o, "blood", clampf(0.35 + 0.3 * fear + 0.35 * _pain, 0.0, 1.0))
		else:
			var hot := (0.62 + 0.07 * sin(_clock * 7.1) * sin(_clock * 2.7) + 0.35 * fear) * _life + 2.6 * _flare; _put(o, "ember", hot); _put(o, "swirl", _clock * 1.0)
			var p := _smoke[i]; p.speed_scale = maxf(dt / maxf(get_process_delta_time(), 0.0005), 0.0) if is_inside_tree() else 1.0; p.emitting = _life > 0.35; p.amount_ratio = clampf(0.55 + 0.45 * maxf(fear, _flare), 0.0, 1.0); p.set_instance_shader_parameter("hot", hot)

func _put(o: MeshInstance3D, k: String, v: Variant) -> void:
	var id := [o, k]; if _sent.get(id) != v: _sent[id] = v; o.set_instance_shader_parameter(k, v)
