class_name DockProps
extends RefCounted
## The things standing about in the dockyard. Each function adds to a DockKit; the origin is on the floor under the middle of the thing.

const BLUE := Color(0.045, 0.13, 0.24)
const STEEL := Color(0.42, 0.44, 0.45, 0.35)

static func crate(k: DockKit, x: Transform3D, s: Vector3) -> void:
	var c := x * Transform3D(Basis.IDENTITY, Vector3(0, s.y * 0.5, 0)); var h := s * 0.5; var th := 0.022; var w := 0.095
	k.box("wood", c, s - Vector3.ONE * 0.06, 0.002, Color(0.3, 0.3, 0.3))   # dark inside, seen through the gaps
	for f in 4:   # four sides
		var b := Basis(Vector3.UP, PI * 0.5 * f); var wide: float = s.x if f % 2 == 0 else s.z; var out: float = (h.z if f % 2 == 0 else h.x) - 0.03; var n := maxi(4, roundi(s.y / 0.17)); var ph := s.y / n
		for i in n: k.box("wood", c * Transform3D(b * Basis(Vector3.BACK, k.rng.randf_range(-0.004, 0.004)), b * Vector3(0, -h.y + ph * (i + 0.5), out)), Vector3(wide - 0.03, ph - 0.008, th), 0.004)
		var o := out + th
		for e in [-1.0, 1.0]:
			k.box("wood", c * Transform3D(b, b * Vector3(e * (wide * 0.5 - w * 0.5 + 0.004), 0, o)), Vector3(w, s.y, th), 0.005)
			k.box("wood", c * Transform3D(b, b * Vector3(0, e * (h.y - w * 0.5), o + 0.002)), Vector3(wide - w * 2.0 + 0.004, w, th), 0.005)
		var dx := wide - w * 2.0; var dy := s.y - w * 2.0; k.box("wood", c * Transform3D(b * Basis(Vector3.BACK, atan2(dy, dx) * (1.0 if f % 2 == 0 else -1.0)), b * Vector3(0, 0, o - 0.002)), Vector3(sqrt(dx * dx + dy * dy) - 0.09, w * 0.95, th), 0.005)
	var m := maxi(4, roundi(s.z / 0.18)); var pd := s.z / m
	for i in m: k.box("wood", c * Transform3D(Basis.IDENTITY, Vector3(0, h.y - 0.008, -h.z + pd * (i + 0.5))), Vector3(s.x - 0.01, th, pd - 0.008), 0.004)
	for e in [-1.0, 1.0]: k.box("wood", c * Transform3D(Basis.IDENTITY, Vector3(e * (h.x - 0.06), h.y + 0.012, 0)), Vector3(w, th, s.z), 0.005)

static func pallet(k: DockKit, x: Transform3D) -> void:
	for i in 7: k.box("wood", x * Transform3D(Basis.IDENTITY, Vector3(0, 0.132, -0.36 + 0.12 * i)), Vector3(1.2, 0.02, 0.1), 0.003)
	for i in 3:
		k.box("wood", x * Transform3D(Basis.IDENTITY, Vector3(-0.55 + 0.55 * i, 0.066, 0)), Vector3(0.1, 0.09, 0.8), 0.005)
		k.box("wood", x * Transform3D(Basis.IDENTITY, Vector3(0, 0.011, -0.35 + 0.35 * i)), Vector3(1.2, 0.02, 0.1), 0.003)

## A dented oil drum, 0.58 across and 0.88 high.
static func drum(k: DockKit, x: Transform3D, col := BLUE, wear := 0.42) -> void:
	var dents := []
	for i in 5: dents.append([k.rng.randf(), k.rng.randf_range(0.12, 0.9), k.rng.randf_range(0.012, 0.045), k.rng.randf_range(0.05, 0.11)])
	var f := func(u: float, v: float) -> Vector3:
		var r := 0.285; var rib := 0.0
		for y in [0.335, 0.665]: rib += 0.011 * exp(-pow((v - y) / 0.014, 2.0))
		for d in dents: var du := absf(fposmod(u - d[0] + 0.5, 1.0) - 0.5); r -= d[2] * exp(-(du * du + pow((v - d[1]) * 0.55, 2.0)) / (d[3] * d[3]))
		return Vector3(cos(u * TAU) * (r + rib), v * 0.86 + 0.01, sin(u * TAU) * (r + rib))
	col.a = wear; k.grid("metal", x, 28, 36, f, Vector2(1.8, 0.88), col, 0.0, func(_u: float, v: float) -> float: return wear + 0.16 * maxf(exp(-pow((v - 0.335) / 0.03, 2.0)), exp(-pow((v - 0.665) / 0.03, 2.0))) + 0.2 * smoothstep(0.12, 0.0, v) + 0.12 * smoothstep(0.9, 1.0, v))
	k.lathe("metal", x, [Vector2(0.283, 0.862), Vector2(0.297, 0.862), Vector2(0.299, 0.873), Vector2(0.294, 0.884), Vector2(0.284, 0.884), Vector2(0.279, 0.868), Vector2(0.262, 0.862), Vector2(0.0, 0.864)], 28, Color(col, wear + 0.14))
	k.lathe("metal", x, [Vector2(0.0, 0.004), Vector2(0.28, 0.004), Vector2(0.297, 0.0), Vector2(0.298, 0.012), Vector2(0.285, 0.02)], 28, Color(col, 0.8))
	k.lathe("metal", x * Transform3D(Basis.IDENTITY, Vector3(0.17, 0.864, 0.05)), [Vector2(0.034, 0.0), Vector2(0.034, 0.012), Vector2(0.028, 0.017), Vector2(0.0, 0.017)], 12, Color(0.3, 0.3, 0.3, 0.5), 1.0)

## A roller shutter: slats, side rails and the box it rolls up into. up = how far it is open, in metres.
static func shutter(k: DockKit, x: Transform3D, w: float, h: float, up := 0.0, col := Color(0.20, 0.25, 0.27, 0.36)) -> void:
	var prof := []; var y := up; var p := 0.088
	while y < h - 0.01:
		for q in [[0.0, 0.0], [0.006, 0.006], [0.026, 0.022], [0.032, 0.044], [0.026, 0.066], [0.006, 0.080]]: prof.append(Vector2(q[0], y + q[1]))
		y += p
	prof.append(Vector2(0.0, y)); k.sheet("metal", x, prof, w, col)
	k.box("metal", x * Transform3D(Basis.IDENTITY, Vector3(0, up + 0.03, 0.018)), Vector3(w, 0.075, 0.05), 0.008, Color(0.16, 0.17, 0.17, 0.6))
	for s in [-1.0, 1.0]: k.box("metal", x * Transform3D(Basis.IDENTITY, Vector3(s * (w * 0.5 + 0.03), h * 0.5, 0.03)), Vector3(0.10, h, 0.11), 0.008, Color(0.17, 0.19, 0.2, 0.5))
	k.box("metal", x * Transform3D(Basis.IDENTITY, Vector3(0, h + 0.17, 0.12)), Vector3(w + 0.24, 0.38, 0.36), 0.02, Color(0.18, 0.22, 0.24, 0.45))

## A steel door in its frame, hinged at -X, open by an angle.
static func door(k: DockKit, x: Transform3D, open := 0.0) -> void: door_frame(k, x); door_leaf(k, x * Transform3D(Basis(Vector3.UP, -open), Vector3(-0.49, 0, 0.06)))
static func door_frame(k: DockKit, x: Transform3D) -> void:
	var c := Color(0.13, 0.19, 0.20, 0.22)
	for s in [-1.0, 1.0]: k.box("metal", x * Transform3D(Basis.IDENTITY, Vector3(s * 0.53, 1.06, 0)), Vector3(0.08, 2.12, 0.2), 0.008, c)
	k.box("metal", x * Transform3D(Basis.IDENTITY, Vector3(0, 2.15, 0)), Vector3(1.14, 0.08, 0.2), 0.008, c)
static func door_leaf(k: DockKit, d: Transform3D) -> void:   # hangs from its hinge
	var c := Color(0.13, 0.19, 0.20, 0.22); k.box("metal", d * Transform3D(Basis.IDENTITY, Vector3(0.49, 1.06, 0)), Vector3(0.97, 2.08, 0.045), 0.006, c)
	for y in [0.55, 1.5]: k.box("metal", d * Transform3D(Basis.IDENTITY, Vector3(0.49, y, 0.022)), Vector3(0.7, 0.72, 0.012), 0.005, Color(0.11, 0.165, 0.175, 0.26))
	k.tube("metal", d, DockKit.bend([Vector3(0.88, 1.02, 0.02), Vector3(0.88, 1.02, 0.07), Vector3(0.76, 1.02, 0.07)], 0.02), 0.009, 6, Color(0.5, 0.5, 0.5, 0.3), 1.0)

## Low concrete barrier.
static func barrier(k: DockKit, x: Transform3D, w := 1.9) -> void:
	k.box("concrete", x * Transform3D(Basis.IDENTITY, Vector3(0, 0.13, 0)), Vector3(w, 0.26, 0.58), 0.04, Color.WHITE, 0.0)
	k.box("concrete", x * Transform3D(Basis.IDENTITY, Vector3(0, 0.58, 0)), Vector3(w - 0.05, 0.66, 0.26), 0.05, Color.WHITE, 5.0)

## Twin tube light, 1.3 m long along X; the origin is where it hangs. mat = which emissive material the tubes use.
static func tube_light(k: DockKit, x: Transform3D, mat: String) -> void:
	var white := Color(0.55, 0.57, 0.55, 0.22)
	k.box("metal", x, Vector3(1.34, 0.05, 0.11), 0.012, white)
	for s in [-1.0, 1.0]: k.box("metal", x * DockKit.at(Vector3(0, -0.012, s * 0.095), 0, s * -0.55), Vector3(1.32, 0.006, 0.10), 0.002, white)
	for s in [-1.0, 1.0]:
		k.box("metal", x * DockKit.at(Vector3(s * 0.645, -0.045, 0)), Vector3(0.03, 0.06, 0.15), 0.004, white)
		k.lathe(mat, x * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.62, -0.055, s * 0.042)), [Vector2(0.0, 0.0), Vector2(0.013, 0.0), Vector2(0.015, 0.02), Vector2(0.015, 1.22), Vector2(0.013, 1.24), Vector2(0.0, 1.24)], 8)

## Work light on a bracket; it shines along its own -Z. up: how far above it the cable is fixed.
static func flood(k: DockKit, x: Transform3D, mat: String, back: Vector3) -> void:
	var dark := Color(0.13, 0.13, 0.12, 0.4); var yellow := Color(0.42, 0.27, 0.03, 0.40)
	k.box("metal", x * DockKit.at(Vector3(0, 0, 0.065)), Vector3(0.36, 0.25, 0.09), 0.014, yellow); k.box(mat, x * DockKit.at(Vector3(0, 0, 0.018)), Vector3(0.31, 0.20, 0.01), 0.003)
	for s in [-1.0, 1.0]: k.box("metal", x * DockKit.at(Vector3(s * 0.175, 0, -0.012)), Vector3(0.012, 0.25, 0.08), 0.003, dark); k.box("metal", x * DockKit.at(Vector3(s * 0.20, 0, 0.09)), Vector3(0.016, 0.035, 0.14), 0.004, dark, 1.0)
	k.box("metal", x * DockKit.at(Vector3(0, 0.128, -0.022)), Vector3(0.36, 0.010, 0.10), 0.003, dark)
	for i in 5: k.box("metal", x * DockKit.at(Vector3(-0.12 + 0.06 * i, 0, 0.12)), Vector3(0.010, 0.20, 0.03), 0.002, dark)
	for i in 3: k.tube("metal", x, PackedVector3Array([Vector3(-0.10 + 0.10 * i, -0.115, -0.012), Vector3(-0.10 + 0.10 * i, 0.115, -0.012)]), 0.003, 5, dark, 1.0)
	k.box("metal", x * DockKit.at(Vector3(0, 0, 0.165)), Vector3(0.416, 0.035, 0.016), 0.004, dark, 1.0); var y := x * Vector3(0, 0, 0.17); k.tube("metal", DockKit.at(Vector3.ZERO), PackedVector3Array([y, back]), 0.014, 7, dark, 1.0)
	k.tube("metal", DockKit.at(Vector3.ZERO), DockKit.bend([x * Vector3(0.05, -0.05, 0.11), x * Vector3(0.05, -0.22, 0.20), back + Vector3(0, -0.10, 0), Vector3(back.x, 4.15, back.z)], 0.08), 0.007, 5, Color(0.03, 0.03, 0.03, 0.05))

## Caged warning lamp on a wall; +Z points away from the wall.
static func red_lamp(k: DockKit, x: Transform3D) -> void:
	var dark := Color(0.12, 0.12, 0.12, 0.45)
	k.box("metal", x * DockKit.at(Vector3(0, 0, 0.02)), Vector3(0.15, 0.22, 0.04), 0.01, dark); k.box("metal", x * DockKit.at(Vector3(0, 0.10, 0.09)), Vector3(0.11, 0.05, 0.16), 0.01, dark)
	var o := x * DockKit.at(Vector3(0, 0.075, 0.11)) * Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
	k.lathe("red", o, [Vector2(0.044, 0.0), Vector2(0.046, 0.06), Vector2(0.043, 0.10), Vector2(0.032, 0.13), Vector2(0.0, 0.142)], 14)
	for y in [0.045, 0.10]: k.lathe("metal", o, [Vector2(0.058, y), Vector2(0.062, y), Vector2(0.062, y + 0.006), Vector2(0.058, y + 0.006), Vector2(0.058, y)], 14, dark, 1.0)
	for i in 6: var a := TAU * i / 6.0; var d := Vector3(cos(a), 0, sin(a)); k.tube("metal", o, DockKit.bend([d * 0.06, d * 0.06 + Vector3(0, 0.15, 0), Vector3(0, 0.165, 0)], 0.03, 3), 0.0032, 5, dark, 1.0)

static func cabinet(k: DockKit, x: Transform3D, s: Vector3, col := Color(0.24, 0.27, 0.27, 0.36)) -> void:
	k.box("metal", x * DockKit.at(Vector3(0, 0, s.z * 0.5)), s, 0.01, col); k.box("metal", x * DockKit.at(Vector3(0, 0, s.z + 0.006)), Vector3(s.x - 0.05, s.y - 0.05, 0.014), 0.005, col)
	k.box("metal", x * DockKit.at(Vector3(s.x * 0.34, 0, s.z + 0.022)), Vector3(0.02, 0.09, 0.02), 0.004, Color(0.1, 0.1, 0.1, 0.4))

## Rubbish and broken concrete, scattered where it does not get in the way.
static func litter(k: DockKit, n: int, area: Rect2, keep_out: Callable) -> void:
	for i in n:
		var p := Vector3(k.rng.randf_range(area.position.x, area.end.x), 0, k.rng.randf_range(area.position.y, area.end.y)); var y := k.rng.randf() * TAU; var r := k.rng.randf()
		if keep_out.call(p): continue
		if r < 0.45:   # stones
			for j in k.rng.randi_range(1, 5): var s := k.rng.randf_range(0.015, 0.06) * (2.2 if k.rng.randf() < 0.12 else 1.0); k.box("concrete", DockKit.at(p + Vector3(k.rng.randfn() * 0.2, s * 0.3, k.rng.randfn() * 0.2), y + j, k.rng.randf_range(-0.3, 0.3), k.rng.randf_range(-0.3, 0.3)), Vector3(s * 1.5, s * 0.9, s), s * 0.12, Color.WHITE, 4.0, 0.22)
		elif r < 0.75:   # paper, curled and wet
			var a := k.rng.randf_range(0.004, 0.022); var b := k.rng.randf_range(-3.0, 3.0); var w := k.rng.randf_range(0.10, 0.22); var h := w * k.rng.randf_range(0.6, 1.45); var g := k.rng.randf_range(0.10, 0.27)
			k.grid("metal", DockKit.at(p, y), 6, 6, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * w, 0.004 + a * pow(absf(u - 0.5 + (v - 0.5) * 0.6), 2.0) * 3.0 + 0.006 * (1.0 + sin(u * 5.0 + v * b)), (v - 0.5) * h), Vector2(w, h), Color(g, g * 0.95, g * 0.85), 2.0)
		elif r < 0.88:   # tins and bottles
			var gl := Color(0.35, 0.09, 0.06, 0.45) if k.rng.randf() < 0.5 else Color(0.42, 0.42, 0.42, 0.3); k.lathe("metal", DockKit.at(p + Vector3(0, 0.033, 0), y) * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), [Vector2(0.0, 0.004), Vector2(0.026, 0.0), Vector2(0.033, 0.008), Vector2(0.033, 0.108), Vector2(0.027, 0.118), Vector2(0.0, 0.114)], 12, gl)
		else:   # bits of board and bent bar
			if k.rng.randf() < 0.5: k.box("wood", DockKit.at(p + Vector3(0, 0.014, 0), y, 0.02), Vector3(k.rng.randf_range(0.2, 0.6), 0.02, k.rng.randf_range(0.04, 0.09)), 0.003)
			else: k.tube("metal", DockKit.at(p + Vector3(0, 0.008, 0), y), DockKit.bend([Vector3(-0.3, 0, 0), Vector3(0.05, 0, 0.04), Vector3(0.25, 0.05, -0.05)], 0.1), 0.006, 6, Color(0.2, 0.1, 0.07, 0.9))
