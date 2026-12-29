class_name Guts
extends Node3D
## What hangs out of a body cut at the waist: a wet heap packed into the opening, loops of gut that trail behind over the floor, and rags of torn flesh.
## Purely for show. The loops are strings of points that keep their distance, fall, and drag; nothing here pushes back on the body.
## Lives under the DemonView, in its space. The view calls step().

const RING := 8
var view: DemonView; var cut := 1.07; var ropes := []; var plug := MeshInstance3D.new(); var _mesh := ArrayMesh.new(); var _strings := MeshInstance3D.new(); var _from := 0; var _smear := Vector3.INF
signal smeared(from: Vector3, to: Vector3, wide: float)      # it leaves a trail
static var _wet: ShaderMaterial; static var _heap: ArrayMesh

const LOOK := "shader_type spatial;
render_mode cull_back;
varying vec3 v_p;
float h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() { v_p = CUSTOM0.xyz; }
void fragment() {
	float a = n3(v_p * 55.0), b = n3(v_p * 190.0), vein = 1.0 - smoothstep(0.02, 0.10, abs(n3(v_p * vec3(70.0, 34.0, 70.0) + 9.0) - 0.5));
	vec3 c = mix(vec3(0.34, 0.075, 0.062), vec3(0.50, 0.20, 0.16), a); c = mix(c, vec3(0.20, 0.018, 0.022), vein * 0.55); c = mix(c, vec3(0.13, 0.006, 0.008), smoothstep(0.45, 0.8, n3(v_p * 21.0 + 3.0)) * 0.85);
	ALBEDO = mix(vec3(0.11, 0.005, 0.006), c, COLOR.r); ROUGHNESS = mix(0.10, 0.30, b); SPECULAR = 0.62; CLEARCOAT = 0.7; CLEARCOAT_ROUGHNESS = 0.08; SSS_STRENGTH = 0.25;
	NORMAL = normalize(NORMAL + 0.22 * (vec3(b, n3(v_p * 190.0 + 5.0), n3(v_p * 190.0 + 11.0)) - 0.5));
}"

func setup(v: DemonView, y: float) -> void:
	view = v; cut = y; add_child(plug); add_child(_strings); _strings.mesh = _mesh; _from = v._bone("lumbar2")
	if _wet == null: _wet = ShaderMaterial.new(); var s := Shader.new(); s.code = LOOK; _wet.shader = s
	if _heap == null: _heap = _pack()
	plug.mesh = _heap; plug.material_override = _wet; _strings.material_override = _wet; _strings.custom_aabb = AABB(Vector3(-12, -0.3, -12), Vector3(24, 2.8, 24))
	var rng := RandomNumberGenerator.new(); rng.seed = 5 + get_instance_id() % 97
	# {root: where it hangs from (rest space), p: points, was: points a step ago, gap, thick, lumpy, flat}
	for q in [[Vector3(0.045, 0, 0.035), 22, 0.042, 0.0145, 0.22], [Vector3(-0.05, 0, 0.02), 16, 0.042, 0.0135, 0.22], [Vector3(0.0, 0, 0.05), 11, 0.040, 0.0155, 0.25], [Vector3(0.02, 0, -0.03), 9, 0.036, 0.0100, 0.05],
			[Vector3(0.105, 0, 0.03), 5, 0.035, 0.008, -0.6], [Vector3(-0.108, 0, 0.02), 4, 0.038, 0.009, -0.6], [Vector3(-0.055, 0, 0.085), 5, 0.034, 0.007, -0.6], [Vector3(0.06, 0, 0.082), 4, 0.034, 0.008, -0.6], [Vector3(0.07, 0, -0.075), 4, 0.036, 0.009, -0.6], [Vector3(-0.06, 0, -0.08), 5, 0.032, 0.008, -0.6]]:
		var p := PackedVector3Array(); var r: Vector3 = _hang(q[0]); for i in q[1]: p.append(r + Vector3(rng.randf_range(-0.02, 0.02), -0.004 * i, rng.randf_range(-0.02, 0.02)))
		ropes.append({root = q[0], p = p, was = p.duplicate(), gap = q[2], thick = q[3], lumpy = q[4], bend = rng.randf() * TAU})
	for i in 60: _swing(1.0 / 60.0)
	_draw()

func _place() -> Transform3D: return view.body.bone_pose(_from) * view.body.bind(_from)
func _hang(root: Vector3) -> Vector3: return _place() * (root + Vector3(0, cut + 0.015, -0.02))

func step(dt: float) -> void:
	plug.transform = _place(); if not is_visible_in_tree(): return
	var n := clampi(ceili(dt * 60.0), 1, 3); for i in n: _swing(minf(dt / n, 1.0 / 50.0))
	_draw(); var at: Vector3 = ropes[0].p[4]; at.y = 0.0
	if ropes[0].p[4].y > 0.12: _smear = Vector3.INF
	elif _smear == Vector3.INF: _smear = at
	elif at.distance_to(_smear) > 0.24: smeared.emit(view.to_global(_smear), view.to_global(at), 0.2 + 0.08 * sin(at.x * 9.0 + at.z * 7.0)); _smear = at

func _swing(dt: float) -> void:
	for r in ropes:
		var p: PackedVector3Array = r.p; var was: PackedVector3Array = r.was; var floor_: float = r.thick * 0.9; p[0] = _hang(r.root); was[0] = p[0]
		if p[0].distance_to(p[1]) > 0.5: for i in p.size(): p[i] = p[0] - Vector3(0, 0.004 * i, 0); was[i] = p[i]      # it was picked up and put somewhere else
		for i in range(1, p.size()):
			var v := (p[i] - was[i]) * 0.985; if p[i].y <= floor_ + 0.004: v.x *= 0.55; v.z *= 0.55      # wet, but it drags
			was[i] = p[i]; p[i] += v.limit_length(0.12) + Vector3(0, -9.8 * dt * dt, 0)
		for k in 7:
			for i in p.size() - 1:
				var d := p[i + 1] - p[i]; var l := d.length(); if l < 1e-6: continue
				var e: Vector3 = d * ((l - r.gap) / l); if i == 0: p[1] -= e
				else: p[i] += e * 0.5; p[i + 1] -= e * 0.5
			for i in range(1, p.size()): if p[i].y < floor_: p[i].y = floor_
			for i in p.size() - 2: var d := p[i + 2] - p[i]; var l := d.length(); if l > 1e-6 and l < r.gap * 1.15: var e: Vector3 = d * ((r.gap * 1.15 - l) / l * 0.3); p[i + 2] += e; if i: p[i] -= e      # a gut does not fold flat
		r.p = p; r.was = was

func _draw() -> void:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var I := PackedInt32Array(); var R := PackedFloat32Array(); var k := 0
	for r in ropes:
		_tube(r.p, r.thick, r.lumpy, r.bend, float(k) * 0.37, V, N, C, I, R); k += 1
	_mesh.clear_surfaces(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_INDEX] = I; a[Mesh.ARRAY_CUSTOM0] = R
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)

## A soft tube through these points. lumpy > 0: gathered into bulges like a gut; < 0: a flat rag that thins out towards its end.
static func _tube(p: PackedVector3Array, thick: float, lumpy: float, bend: float, seed_: float, V: PackedVector3Array, N: PackedVector3Array, C: PackedColorArray, I: PackedInt32Array, R: PackedFloat32Array) -> void:
	var fine := 3 if lumpy > 0.0 else 2; var many := (p.size() - 1) * fine + 1; var base := V.size(); var up := Vector3(sin(bend), 0.3, cos(bend)).normalized()
	for j in many:
		var u := float(j) / fine; var i := mini(int(u), p.size() - 2); var f := u - i; var a := p[maxi(i - 1, 0)]; var b := p[i]; var c := p[i + 1]; var d := p[mini(i + 2, p.size() - 1)]
		var q := b.cubic_interpolate(c, a, d, f); var t := (b.cubic_interpolate(c, a, d, minf(f + 0.05, 1.0)) - b.cubic_interpolate(c, a, d, maxf(f - 0.05, 0.0))); t = t.normalized() if t.length() > 1e-7 else Vector3.DOWN
		up = (up - t * up.dot(t)); up = up.normalized() if up.length() > 1e-4 else t.cross(Vector3.RIGHT).normalized(); var side := t.cross(up); var end := float(j) / (many - 1)
		var w := thick * (1.0 + lumpy * sin(u * 5.1 + seed_ * 9.0) + 0.10 * sin(u * 2.3 + 1.0)) if lumpy > 0.0 else thick * lerpf(1.5, 0.35, end); if j == 0 or j == many - 1: w *= 0.25 if lumpy > 0.0 else 0.6
		for m in RING:
			var g := TAU * m / RING; var o := up * cos(g) + side * sin(g); var flat := 1.0 if lumpy > 0.0 else lerpf(1.6, 0.28, absf(cos(g))); V.append(q + o * w * flat); N.append(o)
			C.append(Color(lerpf(0.35, 1.0, smoothstep(0.0, 0.25, end)) if lumpy > 0.0 else 0.25, 0, 0)); R.append_array([seed_ + 0.04 * cos(g), u * 0.042, 0.04 * sin(g), 0.0])
	for j in many - 1: for m in RING: var a := base + j * RING + m; var b := base + j * RING + (m + 1) % RING; I.append_array([a, a + RING, b, b, a + RING, b + RING])

## The heap in the opening: one long gut wound round and round, in rest space.
func _pack() -> ArrayMesh:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var I := PackedInt32Array(); var R := PackedFloat32Array()
	for q in [[0.066, 0.049, 0.026, 13], [0.092, 0.068, 0.056, 17], [0.034, 0.026, 0.004, 8], [0.090, 0.068, 0.088, 17], [0.060, 0.045, 0.10, 12]]:
		var p := PackedVector3Array(); for i in q[3] + 1: var g: float = TAU * i / q[3]; var wob := 1.0 + 0.13 * sin(g * 5.0 + q[0] * 90.0); p.append(Vector3(cos(g) * q[0] * wob, cut + q[2] + 0.011 * sin(g * 4.0 + q[1] * 70.0), sin(g) * q[1] * wob - 0.012))
		_tube(p, 0.0185, 0.16, q[0] * 40.0, q[0] * 11.0, V, N, C, I, R)
	var m := ArrayMesh.new(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_INDEX] = I; a[Mesh.ARRAY_CUSTOM0] = R; m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); return m
