class_name WardProps
extends RefCounted
## What stands about in the hospital. Each function adds to a DockKit; the origin is on the floor. A bed's head is at its own -Z, against the wall.

const STEEL := Color(0.38, 0.39, 0.36, 0.52); const CREAM := Color(0.50, 0.49, 0.40, 0.50); const GREEN := Color(0.16, 0.27, 0.23, 0.45); const DARK := Color(0.05, 0.055, 0.055, 0.3)
const SHEET := Color(0.56, 0.55, 0.48, 0.1)
const UNDER := 0.62      # how much room there is under a bed

static func _p(x: Transform3D, v: Vector3) -> Transform3D: return x * Transform3D(Basis.IDENTITY, v)
static func _pipe(k: DockKit, x: Transform3D, pts: Array, r: float, col: Color, round_ := 0.06) -> void: k.tube("metal", x, DockKit.bend(pts, round_) if pts.size() > 2 else PackedVector3Array(pts), r, 7, col, 0.0)

static func frame(k: DockKit, x: Transform3D) -> void:
	for e in [[-1.04, 1.22], [1.04, 1.0]]:      # a hoop at each end, with bars
		_pipe(k, x, [Vector3(-0.46, 0.06, e[0]), Vector3(-0.46, e[1], e[0]), Vector3(0.46, e[1], e[0]), Vector3(0.46, 0.06, e[0])], 0.019, CREAM, 0.13); _pipe(k, x, [Vector3(-0.46, 0.72, e[0]), Vector3(0.46, 0.72, e[0])], 0.012, CREAM)
		for i in 5: var bx := -0.3 + 0.15 * i; _pipe(k, x, [Vector3(bx, 0.72, e[0]), Vector3(bx, e[1], e[0])], 0.007, CREAM)
		for s in [-0.46, 0.46]: k.lathe("metal", x * DockKit.at(Vector3(s - 0.014, 0.055, e[0]), 0, 0, -PI * 0.5), [Vector2(0.0, 0.0), Vector2(0.052, 0.0), Vector2(0.055, 0.014), Vector2(0.052, 0.028), Vector2(0.0, 0.028)], 12, DARK)      # castors
	for s in [-0.44, 0.44]: k.box("metal", _p(x, Vector3(s, UNDER + 0.03, 0)), Vector3(0.035, 0.05, 2.06), 0.004, CREAM)
	for i in 9: k.box("metal", _p(x, Vector3(0, UNDER + 0.04, -0.92 + 0.23 * i)), Vector3(0.88, 0.008, 0.035), 0.002, STEEL, 1.0)
static func bed(k: DockKit, x: Transform3D, blood := 0.0, body := false) -> void:
	frame(k, x)
	k.box("linen", _p(x, Vector3(0, UNDER + 0.125, 0)), Vector3(0.88, 0.14, 1.98), 0.035, Color(0.42, 0.43, 0.38, blood * 0.8), 2.0)
	var r1 := k.rng.randf() * 9.0; var slip := k.rng.randf_range(0.0, 0.5); var hang := k.rng.randf_range(0.06, 0.2)      # the sheet, half pulled off and hanging over the sides
	k.grid("linen", _p(x, Vector3(0, UNDER + 0.2, 0)), 26, 22, func(u: float, v: float) -> Vector3:
		var q := (u - 0.5) * 1.5; var z := lerpf(-0.5 + slip, 1.02, v); var y := 0.014 + 0.016 * sin(q * 9.0 + v * 7.0 + r1) * sin(v * 13.0 + r1) + 0.012 * sin(q * 21.0 + r1 + v * 3.0); var o := absf(q) - 0.45
		if body: y += 0.24 * exp(-pow(q / 0.23, 4.0)) * (0.78 + 0.22 * cos(v * 9.0 + 0.5)) * smoothstep(1.03, 0.93, v)
		if o > 0.0: y = -minf(o * 1.5, hang + 0.10 * sin(z * 5.0 + r1)) + 0.012 * sin(z * 24.0)
		return Vector3(clampf(q, -0.455, 0.455) + signf(q) * maxf(0.0, 0.016 * sin(z * 24.0 + 1.0) if o > 0.0 else 0.0), y, z), Vector2(1.5, 1.5), Color(SHEET, blood), 2.0)
	k.box("linen", x * DockKit.at(Vector3(k.rng.randf_range(-0.06, 0.06), UNDER + 0.26, -0.76), k.rng.randf_range(-0.2, 0.2), 0.12), Vector3(0.6, 0.11, 0.36), 0.05, Color(0.6, 0.59, 0.52, blood), 2.0)
	if body: k.grid("linen", _p(x, Vector3(0, UNDER + 0.33, -0.6)), 14, 10, func(u: float, v: float) -> Vector3: var a := u * TAU; var b := v * PI; return Vector3(0.095 * cos(a) * sin(b), 0.10 * cos(b), 0.13 * sin(a) * sin(b)), Vector2(0.5, 0.4), Color(0.5, 0.48, 0.42, 0.75), 2.0)
	k.box("metal", _p(x, Vector3(0.0, 0.88, 1.066)), Vector3(0.24, 0.32, 0.008), 0.003, Color(0.34, 0.33, 0.27, 0.35)); k.box("linen", _p(x, Vector3(0.0, 0.865, 1.073)), Vector3(0.2, 0.27, 0.004), 0.001, Color(0.6, 0.58, 0.49, 0.0), 2.0)      # the chart at its foot

static func locker(k: DockKit, x: Transform3D) -> void:      # bedside cupboard with a drawer
	k.box("metal", _p(x, Vector3(0, 0.43, 0)), Vector3(0.44, 0.74, 0.4), 0.01, GREEN); k.box("metal", _p(x, Vector3(0, 0.815, 0)), Vector3(0.48, 0.03, 0.44), 0.008, CREAM)
	k.box("metal", _p(x, Vector3(0, 0.69, 0.203)), Vector3(0.40, 0.16, 0.012), 0.004, GREEN.lightened(0.08)); k.box("metal", _p(x, Vector3(0, 0.34, 0.203)), Vector3(0.40, 0.50, 0.012), 0.004, GREEN.lightened(0.08))
	for y in [0.69, 0.5]: _pipe(k, x, [Vector3(-0.05, y, 0.22), Vector3(0.05, y, 0.22)], 0.006, STEEL)
	for a in [-0.18, 0.18]: for b in [-0.16, 0.16]: _pipe(k, x, [Vector3(a, 0.0, b), Vector3(a, 0.07, b)], 0.014, DARK)

static func drip(k: DockKit, x: Transform3D, coat := false) -> void:      # a stand with bags; with a coat on it, it looks like somebody
	for i in 5: var a := TAU * i / 5.0; _pipe(k, x, [Vector3(0, 0.1, 0), Vector3(cos(a) * 0.27, 0.05, sin(a) * 0.27)], 0.011, STEEL)
	_pipe(k, x, [Vector3(0, 0.08, 0), Vector3(0, 1.86, 0)], 0.011, STEEL); _pipe(k, x, [Vector3(-0.15, 1.9, 0), Vector3(-0.13, 1.85, 0), Vector3(0.13, 1.85, 0), Vector3(0.15, 1.9, 0)], 0.006, STEEL, 0.02)
	for s in [-0.13, 0.12]: k.grid("linen", _p(x, Vector3(s, 1.70, 0)), 10, 8, func(u: float, v: float) -> Vector3: var a := u * TAU; return Vector3(0.055 * cos(a) * sin(v * PI * 0.8 + 0.3), 0.12 - v * 0.24, 0.018 * sin(a)), Vector2(0.3, 0.3), Color(0.42, 0.34, 0.20, 0.0) if s < 0.0 else Color(0.30, 0.03, 0.02, 0.5), 2.0)
	_pipe(k, x, [Vector3(0.12, 1.58, 0), Vector3(0.16, 1.2, 0.05), Vector3(0.05, 0.9, 0.1), Vector3(0.1, 0.55, 0.02)], 0.003, Color(0.4, 0.4, 0.35, 0.1), 0.2)
	if coat: k.grid("linen", x, 30, 16, func(u: float, v: float) -> Vector3: var a := u * TAU; var w := lerpf(0.11, 0.25, smoothstep(0.0, 0.16, v)) + 0.03 * v + 0.022 * sin(a * 5.0) * v; return Vector3(cos(a) * w, 1.66 - v * 1.12, sin(a) * w * 0.5), Vector2(1.4, 1.1), Color(0.36, 0.37, 0.33, 0.25), 2.0); k.lathe("linen", _p(x, Vector3(0, 1.64, 0)), [Vector2(0.10, 0.0), Vector2(0.125, 0.06), Vector2(0.12, 0.15), Vector2(0.06, 0.23), Vector2(0.0, 0.24)], 14, Color(0.3, 0.31, 0.28, 0.1), 2.0)

static func cart(k: DockKit, x: Transform3D, w := 2.0) -> void:      # a linen cart, piled up: w long, 1.1 high
	k.box("metal", _p(x, Vector3(0, 0.5, 0)), Vector3(w, 0.74, 0.62), 0.015, Color(0.36, 0.38, 0.34, 0.5)); for s in [-1.0, 1.0]: k.box("metal", _p(x, Vector3(0, 0.88, s * 0.31)), Vector3(w + 0.03, 0.04, 0.03), 0.008, STEEL)
	for s in [-1.0, 1.0]: k.box("metal", _p(x, Vector3(s * w * 0.5, 0.88, 0)), Vector3(0.03, 0.04, 0.64), 0.008, STEEL); for q in [-0.25, 0.25]: k.lathe("metal", x * DockKit.at(Vector3(s * (w * 0.5 - 0.14), 0.07, q), 0, 0, -PI * 0.5), [Vector2(0, 0), Vector2(0.066, 0.0), Vector2(0.07, 0.016), Vector2(0.066, 0.032), Vector2(0, 0.032)], 12, DARK)
	for i in int(w / 0.3) + 3:      # bundles tied up in sheets
		var r := k.rng.randf() * 9.0; var c := Vector3(-w * 0.5 + 0.17 + (w - 0.34) * i / (int(w / 0.3) + 2.0), 0.90 + k.rng.randf_range(-0.02, 0.07), k.rng.randf_range(-0.10, 0.10)); var b := Vector3(k.rng.randf_range(0.17, 0.23), k.rng.randf_range(0.12, 0.17), k.rng.randf_range(0.19, 0.26))
		k.grid("linen", x * DockKit.at(c, k.rng.randf() * 6.0), 22, 12, func(u: float, v: float) -> Vector3: var a := u * TAU; var q := v * PI; var f := 1.0 + 0.07 * sin(a * 3.0 + r + q * 2.0) + 0.05 * sin(a * 7.0 + r * 2.0) * sin(q * 3.0 + r); return Vector3(cos(a) * sin(q) * b.x, cos(q) * b.y, sin(a) * sin(q) * b.z) * f, Vector2(0.9, 0.6), Color(0.54, 0.53, 0.46, k.rng.randf_range(0.0, 0.45)), 2.0)

static func counter(k: DockKit, x: Transform3D, w: float, front := 1.0) -> void:      # the nurses' desk: panels outside (towards front * Z), shelves inside
	k.box("wood", _p(x, Vector3(0, 0.55, front * 0.27)), Vector3(w, 1.06, 0.05), 0.006, Color(0.42, 0.30, 0.20)); k.box("metal", _p(x, Vector3(0, 1.10, 0.0)), Vector3(w + 0.08, 0.045, 0.66), 0.01, Color(0.17, 0.20, 0.18, 0.02), 1.0); k.box("metal", _p(x, Vector3(0, 0.07, front * 0.3)), Vector3(w, 0.13, 0.02), 0.004, DARK)
	for s in [-1.0, 0.0, 1.0]: k.box("wood", _p(x, Vector3(s * (w * 0.5 - 0.02), 0.54, 0)), Vector3(0.04, 1.05, 0.58), 0.005, Color(0.36, 0.26, 0.18))
	k.box("wood", _p(x, Vector3(0, 0.6, -front * 0.04)), Vector3(w - 0.05, 0.025, 0.48), 0.004, Color(0.36, 0.26, 0.18))
	for i in int(w / 0.085): if k.rng.randf() < 0.62: var h := k.rng.randf_range(0.24, 0.31); k.box("metal", x * DockKit.at(Vector3(-w * 0.5 + 0.1 + 0.082 * i, 0.615 + h * 0.5, 0), 0, 0, k.rng.randf_range(-0.1, 0.1)), Vector3(0.05, h, 0.26), 0.003, [Color(0.2, 0.06, 0.05, 0.2), Color(0.05, 0.1, 0.17, 0.2), Color(0.32, 0.3, 0.22, 0.2), GREEN][k.rng.randi() % 4])      # files

static func monitor(k: DockKit, x: Transform3D) -> void: k.box("metal", _p(x, Vector3(0, 0.21, 0)), Vector3(0.40, 0.34, 0.34), 0.03, Color(0.40, 0.39, 0.31, 0.25)); k.box("metal", _p(x, Vector3(0, 0.22, 0.172)), Vector3(0.31, 0.24, 0.008), 0.003, Color(0.012, 0.016, 0.015, 0.0)); k.box("metal", _p(x, Vector3(0, 0.02, 0)), Vector3(0.26, 0.04, 0.26), 0.01, Color(0.36, 0.35, 0.28, 0.25)); k.box("metal", _p(x, Vector3(0, 0.014, 0.32)), Vector3(0.42, 0.025, 0.15), 0.006, Color(0.37, 0.36, 0.29, 0.25))

static func chair(k: DockKit, x: Transform3D) -> void:
	for s in [-0.2, 0.2]: _pipe(k, x, [Vector3(s, 0, 0.2), Vector3(s, 0.45, 0.2), Vector3(s, 0.45, -0.2), Vector3(s, 0, -0.24)], 0.011, STEEL); _pipe(k, x, [Vector3(s, 0.45, -0.19), Vector3(s, 0.88, -0.27)], 0.011, STEEL)
	k.box("metal", _p(x, Vector3(0, 0.465, 0)), Vector3(0.44, 0.03, 0.42), 0.012, GREEN); k.box("metal", x * DockKit.at(Vector3(0, 0.74, -0.25), 0, -0.18), Vector3(0.42, 0.24, 0.02), 0.01, GREEN)

static func wheelchair(k: DockKit, x: Transform3D) -> void:
	for s in [-0.29, 0.29]:
		var ring := PackedVector3Array(); for i in 29: var a := TAU * i / 28.0; ring.append(Vector3(s, 0.31 + 0.30 * sin(a), -0.08 + 0.30 * cos(a)))
		k.tube("metal", x, ring, 0.013, 6, DARK); for i in 8: var a := TAU * i / 8.0; _pipe(k, x, [Vector3(s, 0.31, -0.08), Vector3(s, 0.31 + 0.29 * sin(a), -0.08 + 0.29 * cos(a))], 0.003, STEEL)
		_pipe(k, x, [Vector3(s * 0.86, 0.1, 0.42), Vector3(s * 0.86, 0.68, 0.3), Vector3(s * 0.86, 0.68, -0.2), Vector3(s * 0.86, 0.98, -0.28), Vector3(s * 0.86, 0.98, -0.42)], 0.012, STEEL); k.box("metal", _p(x, Vector3(s * 0.5, 0.1, 0.5)), Vector3(0.15, 0.015, 0.2), 0.004, STEEL)
	k.box("linen", _p(x, Vector3(0, 0.5, 0.04)), Vector3(0.48, 0.03, 0.44), 0.01, Color(0.08, 0.10, 0.09, 0.3), 2.0); k.box("linen", x * DockKit.at(Vector3(0, 0.78, -0.22), 0, -0.12), Vector3(0.48, 0.42, 0.025), 0.01, Color(0.08, 0.10, 0.09, 0.3), 2.0)

static func sink(k: DockKit, x: Transform3D) -> void:      # on the wall behind it (-Z), with a mirror and two taps
	k.box("plaster", _p(x, Vector3(0, 0.80, 0.24)), Vector3(0.62, 0.06, 0.46), 0.02, Color.WHITE, 6.0); for s in [-0.29, 0.29]: k.box("plaster", _p(x, Vector3(s, 0.9, 0.24)), Vector3(0.05, 0.16, 0.46), 0.02, Color.WHITE, 6.0)
	for z in [0.03, 0.455]: k.box("plaster", _p(x, Vector3(0, 0.9, z)), Vector3(0.62, 0.16, 0.05), 0.02, Color.WHITE, 6.0)
	_pipe(k, x, [Vector3(0, 0.78, 0.22), Vector3(0, 0.5, 0.22), Vector3(0, 0.5, 0.0)], 0.02, STEEL); for s in [-0.12, 0.12]: _pipe(k, x, [Vector3(s, 1.06, 0.0), Vector3(s, 1.06, 0.10), Vector3(s, 1.0, 0.13)], 0.01, STEEL, 0.03)
	k.box("metal", _p(x, Vector3(0, 1.55, 0.02)), Vector3(0.46, 0.62, 0.015), 0.004, Color(0.10, 0.12, 0.12, 0.3), 1.0)

static func panel_light(k: DockKit, x: Transform3D, mat: String) -> void:      # two tubes behind a grille, let into the ceiling
	k.box("metal", _p(x, Vector3(0, 0.03, 0)), Vector3(1.2, 0.08, 0.58), 0.006, Color(0.42, 0.42, 0.37, 0.4)); k.box(mat, _p(x, Vector3(0, -0.018, 0)), Vector3(1.10, 0.012, 0.48), 0.002)
	for i in 11: k.box("metal", _p(x, Vector3(-0.5 + 0.1 * i, -0.03, 0)), Vector3(0.006, 0.025, 0.48), 0.001, Color(0.40, 0.40, 0.36, 0.4))

static func mattress(k: DockKit, x: Transform3D, blood := 0.0) -> void:      # striped, stained, with a sag; lies along its own Z
	k.box("linen", _p(x, Vector3(0, 0.07, 0)), Vector3(0.88, 0.14, 1.94), 0.045, Color(0.47, 0.46, 0.39, blood), 2.0)
	for i in 7: k.box("linen", _p(x, Vector3(-0.36 + 0.12 * i, 0.07, 0)), Vector3(0.018, 0.1425, 1.85), 0.002, Color(0.16, 0.20, 0.25, blood), 2.0)
	for i in 3: for q in 5: k.box("linen", _p(x, Vector3(-0.3 + 0.3 * i, 0.07, -0.76 + 0.38 * q)), Vector3(0.03, 0.147, 0.03), 0.01, Color(0.3, 0.29, 0.24, 0.1), 2.0)

static func files(k: DockKit, x: Transform3D, n := 4, col := GREEN, open := -1) -> void:      # a filing cabinet, n drawers high, fronts to +Z
	var h := 0.33 * n + 0.04; k.box("metal", _p(x, Vector3(0, h * 0.5, 0)), Vector3(0.46, h, 0.62), 0.008, col)
	for i in n:
		var z := 0.314 + (0.34 if i == open else 0.0); var y := 0.02 + 0.33 * (i + 0.5); k.box("metal", _p(x, Vector3(0, y, z)), Vector3(0.42, 0.305, 0.014), 0.004, col.lightened(0.05)); _pipe(k, x, [Vector3(-0.07, y - 0.02, z + 0.006), Vector3(-0.07, y - 0.02, z + 0.035), Vector3(0.07, y - 0.02, z + 0.035), Vector3(0.07, y - 0.02, z + 0.006)], 0.005, STEEL, 0.01); k.box("linen", _p(x, Vector3(0, y + 0.08, z + 0.009)), Vector3(0.1, 0.045, 0.003), 0.0, Color(0.6, 0.58, 0.48, 0.2), 2.0)
		if i == open: for s in [-0.2, 0.2]: k.box("metal", _p(x, Vector3(s, y - 0.03, 0.15)), Vector3(0.012, 0.22, 0.34), 0.002, col)

static func cupboard(k: DockKit, x: Transform3D, size: Vector3, col := CREAM) -> void:      # a steel cupboard with two doors towards +Z; its back is a plain sheet with two ribs
	k.box("metal", _p(x, Vector3(0, size.y * 0.5, 0)), size, 0.01, col)
	for s in [-1.0, 1.0]: k.box("metal", _p(x, Vector3(s * size.x * 0.25, size.y * 0.5 + 0.03, size.z * 0.5 + 0.006)), Vector3(size.x * 0.5 - 0.02, size.y - 0.12, 0.014), 0.005, col.lightened(0.04)); k.box("metal", _p(x, Vector3(s * 0.045, size.y * 0.52, size.z * 0.5 + 0.025)), Vector3(0.018, 0.13, 0.025), 0.004, DARK)
	for f in [0.28, 0.72]: k.box("metal", _p(x, Vector3(0, size.y * f, -size.z * 0.5 - 0.004)), Vector3(size.x - 0.05, 0.05, 0.012), 0.004, col.darkened(0.12))
	for y in [0.05, size.y - 0.05]: for s in [-1.0, 1.0]: k.box("metal", _p(x, Vector3(s * (size.x * 0.5 - 0.05), y, -size.z * 0.5 - 0.003)), Vector3(0.03, 0.03, 0.008), 0.003, DARK)

static func table(k: DockKit, x: Transform3D, w := 1.5, d := 0.75, wood := Color(0.34, 0.24, 0.15)) -> void:
	k.box("wood", _p(x, Vector3(0, 0.74, 0)), Vector3(w, 0.035, d), 0.006, wood); for s in [-1.0, 1.0]: k.box("wood", _p(x, Vector3(0, 0.68, s * (d * 0.5 - 0.06))), Vector3(w - 0.16, 0.08, 0.02), 0.003, wood.darkened(0.15))
	for a in [-1.0, 1.0]: for b in [-1.0, 1.0]: k.box("wood", _p(x, Vector3(a * (w * 0.5 - 0.06), 0.36, b * (d * 0.5 - 0.06))), Vector3(0.05, 0.72, 0.05), 0.005, wood.darkened(0.15))

static func trolley(k: DockKit, x: Transform3D, w := 1.8) -> void:      # a patient trolley along its own X, loaded with steel cases: 1.05 m high
	for s in [-1.0, 1.0]:
		_pipe(k, x, [Vector3(s * (w * 0.5 - 0.15), 0.12, -0.24), Vector3(s * (w * 0.5 - 0.15), 0.62, -0.24), Vector3(s * (w * 0.5 - 0.15), 0.62, 0.24), Vector3(s * (w * 0.5 - 0.15), 0.12, 0.24)], 0.016, STEEL, 0.05); _pipe(k, x, [Vector3(-w * 0.5, 0.66, s * 0.3), Vector3(w * 0.5, 0.66, s * 0.3)], 0.018, STEEL)
		for q in [-0.24, 0.24]: k.lathe("metal", x * DockKit.at(Vector3(s * (w * 0.5 - 0.15) - 0.016, 0.075, q), 0, 0, -PI * 0.5), [Vector2(0, 0), Vector2(0.07, 0.0), Vector2(0.075, 0.016), Vector2(0.07, 0.032), Vector2(0, 0.032)], 12, DARK)
	k.box("metal", _p(x, Vector3(0, 0.28, 0)), Vector3(w - 0.34, 0.025, 0.5), 0.006, STEEL, 1.0); k.box("metal", _p(x, Vector3(0, 0.655, 0)), Vector3(w, 0.03, 0.6), 0.006, STEEL); k.box("linen", _p(x, Vector3(0, 0.71, 0)), Vector3(w - 0.04, 0.08, 0.58), 0.03, Color(0.08, 0.10, 0.09, 0.3), 2.0)
	var at := -w * 0.5 + 0.03; var i := 0
	while at < w * 0.5 - 0.25:      # cases, side by side
		var c: float = [0.46, 0.34, 0.52, 0.4][i % 4]; c = minf(c, w * 0.5 - at); var h: float = [0.29, 0.31, 0.27, 0.30][i % 4]; var cx := x * DockKit.at(Vector3(at + c * 0.5, 0.75 + h * 0.5, 0.02 * (i % 2)), k.rng.randf_range(-0.03, 0.03)); var col: Color = Color([STEEL, GREEN, CREAM, STEEL][i % 4], 0.24)
		k.box("metal", cx, Vector3(c - 0.015, h, 0.44), 0.012, col); k.box("metal", _p(cx, Vector3(0, h * 0.18, 0)), Vector3(c - 0.005, 0.012, 0.452), 0.003, col.darkened(0.3)); _pipe(k, cx, [Vector3(-0.07, -0.02, 0.222), Vector3(-0.07, -0.02, 0.25), Vector3(0.07, -0.02, 0.25), Vector3(0.07, -0.02, 0.222)], 0.006, DARK, 0.01); at += c; i += 1
	for y in [0.16, 0.22]: k.box("linen", _p(x, Vector3(0.1, y + 0.18, 0.0)), Vector3(0.7, 0.06, 0.4), 0.025, Color(0.54, 0.53, 0.46, 0.3), 2.0)

static func case_(k: DockKit, x: Transform3D, size := Vector3(0.62, 0.42, 0.2), col := Color(0.20, 0.11, 0.06, 0.2)) -> void:      # a patient's suitcase
	k.box("metal", _p(x, Vector3(0, size.y * 0.5, 0)), size, 0.03, col); for s in [-0.3, 0.3]: k.box("metal", _p(x, Vector3(s * size.x, size.y * 0.5, 0)), Vector3(0.03, size.y + 0.006, size.z + 0.006), 0.006, col.darkened(0.35)); _pipe(k, x, [Vector3(-0.06, size.y, 0), Vector3(-0.06, size.y + 0.03, 0), Vector3(0.06, size.y + 0.03, 0), Vector3(0.06, size.y, 0)], 0.007, DARK, 0.02)
