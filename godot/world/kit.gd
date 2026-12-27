class_name DockKit
extends RefCounted
## Mesh builder for the dockyard: collects boxes, lathed shapes, tubes and sheets into one mesh per material.
## Every vertex carries: UV in metres along the surface, COLOR (paint, a = how rusty or worn), CUSTOM0 = place inside its own
## piece + a seed, CUSTOM1 = half size of the piece + a kind, so that the shaders can wear edges and paint corners.

class Buf:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var t := PackedFloat32Array(); var uv := PackedVector2Array()
	var c := PackedColorArray(); var a := PackedFloat32Array(); var b := PackedFloat32Array(); var i := PackedInt32Array()

	func vert(p: Vector3, nn: Vector3, tt: Vector3, q: Vector2, col: Color, lp: Vector3, sd: float, hs: Vector3, kind: float, hand := -1.0) -> int:
		v.append(p); n.append(nn); uv.append(q); c.append(col)
		t.append(tt.x); t.append(tt.y); t.append(tt.z); t.append(hand)
		a.append(lp.x); a.append(lp.y); a.append(lp.z); a.append(sd)
		b.append(hs.x); b.append(hs.y); b.append(hs.z); b.append(kind)
		return v.size() - 1

	func tri(x: int, y: int, z: int) -> void:   # turns it to face along its normals
		var g := (v[y] - v[x]).cross(v[z] - v[x])
		if g.length_squared() < 1e-16: return
		i.append(x)
		if g.dot(n[x] + n[y] + n[z]) > 0.0:
			i.append(z); i.append(y)
		else:
			i.append(y); i.append(z)

	func quad(x: int, y: int, z: int, w: int) -> void:
		tri(x, y, z); tri(x, z, w)

var bufs := {}
var rng := RandomNumberGenerator.new()

func buf(mat: String) -> Buf:
	if not bufs.has(mat): bufs[mat] = Buf.new()
	return bufs[mat]

static func at(p: Vector3, yaw := 0.0, pitch := 0.0, roll := 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), p)

## A box with cut edges. The normals stay those of the faces, so the cut edge shades like a worn, rounded one.
func box(mat: String, x: Transform3D, size: Vector3, bevel := 0.01, col := Color.WHITE, kind := 0.0, skew := 0.0) -> void:
	var m := buf(mat); var hs := size * 0.5; var sd := rng.randf(); var id := PackedInt32Array(); id.resize(24)
	bevel = minf(bevel, minf(hs.x, minf(hs.y, hs.z)) * 0.6)
	var nb := x.basis.inverse().transposed()
	for k in 8:
		var s := Vector3(1 if k & 1 else -1, 1 if k & 2 else -1, 1 if k & 4 else -1)
		var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * skew if skew > 0.0 else Vector3.ZERO
		for ax in 3:
			var lp := s * (hs - Vector3.ONE * bevel); lp[ax] = s[ax] * hs[ax]
			var ln := Vector3.ZERO; ln[ax] = s[ax]
			var ua := 2 if ax == 0 else 0; var va := 2 if ax == 1 else 1
			if mat == "wood" and hs[va] > hs[ua]: var h := ua; ua = va; va = h
			var lt := Vector3.ZERO; lt[ua] = 1.0; var lv := Vector3.ZERO; lv[va] = 1.0
			var w := lp + x.origin if mat != "wood" else lp
			id[k * 3 + ax] = m.vert(x * (lp + off * size), (nb * ln).normalized(), (x.basis * lt).normalized(), Vector2(w[ua], w[va]), col, lp, sd, hs, kind, signf(ln.cross(lt).dot(lv)))
	for ax in 3:
		var p := 1 << ax; var q := 1 << ((ax + 1) % 3); var r := 1 << ((ax + 2) % 3)
		for side in 2:
			var o := p * side; m.quad(id[o * 3 + ax], id[(o + q) * 3 + ax], id[(o + q + r) * 3 + ax], id[(o + r) * 3 + ax])
		for sq in 2:
			for sr in 2:
				var c0 := q * sq + r * sr; var c1 := c0 + p; var fa := (ax + 1) % 3; var fb := (ax + 2) % 3
				m.quad(id[c0 * 3 + fa], id[c1 * 3 + fa], id[c1 * 3 + fb], id[c0 * 3 + fb])
	for k in 8: m.tri(id[k * 3], id[k * 3 + 1], id[k * 3 + 2])

## Any surface p = f(u, v), u and v from 0 to 1. closed joins the two ends of u.
func grid(mat: String, x: Transform3D, nu: int, nv: int, f: Callable, scale: Vector2, col := Color.WHITE, kind := 0.0, wear := Callable()) -> void:
	var m := buf(mat); var sd := rng.randf(); var base := m.v.size(); var e := 0.002
	for j in nv + 1:
		for k in nu + 1:
			var u := float(k) / nu; var v := float(j) / nv; var p: Vector3 = f.call(u, v)
			var du: Vector3 = f.call(u + e, v) - f.call(u - e, v); var dv: Vector3 = f.call(u, v + e) - f.call(u, v - e)
			var nn := dv.cross(du).normalized(); var cc := col
			if wear.is_valid(): cc.a = clampf(wear.call(u, v), 0.0, 1.0)
			m.vert(x * p, (x.basis * nn).normalized(), (x.basis * du).normalized(), Vector2(u, v) * scale, cc, p, sd, Vector3.ZERO, kind)
	for j in nv:
		for k in nu:
			var o := base + j * (nu + 1) + k; m.quad(o, o + 1, o + nu + 2, o + nu + 1)

## A turned shape around Y from a profile of (radius, height) points, listed so that the outside is on the right going up.
func lathe(mat: String, x: Transform3D, prof: Array, seg := 16, col := Color.WHITE, kind := 0.0) -> void:
	var m := buf(mat); var sd := rng.randf(); var ns: Array[Vector2] = []; var run := 0.0; var rmax := 0.0
	for p in prof: rmax = maxf(rmax, p.x)
	for k in prof.size() - 1: var d: Vector2 = prof[k + 1] - prof[k]; ns.append(Vector2(d.y, -d.x).normalized())
	for k in ns.size():
		var a: Vector2 = ns[k]; var b: Vector2 = ns[k]
		if k > 0 and ns[k].dot(ns[k - 1]) > 0.6: a = (ns[k] + ns[k - 1]).normalized()
		if k < ns.size() - 1 and ns[k].dot(ns[k + 1]) > 0.6: b = (ns[k] + ns[k + 1]).normalized()
		var base := m.v.size(); var next: float = run + prof[k].distance_to(prof[k + 1])
		for s in seg + 1:
			var g := TAU * s / seg; var o := Vector3(cos(g), 0, sin(g)); var tn := Vector3(-sin(g), 0, cos(g))
			for e in 2:
				var pr: Vector2 = prof[k + e]; var nr := a if e == 0 else b; var lp := o * pr.x + Vector3(0, pr.y, 0)
				m.vert(x * lp, (x.basis * (o * nr.x + Vector3(0, nr.y, 0))).normalized(), (x.basis * tn).normalized(), Vector2(g * rmax, run if e == 0 else next), col, lp, sd, Vector3.ZERO, kind)
		for s in seg: var o := base + s * 2; m.quad(o, o + 2, o + 3, o + 1)
		run = next

## Rounds the corners of a path.
static func bend(pts: Array, radius: float, steps := 5) -> PackedVector3Array:
	var out := PackedVector3Array(); out.append(pts[0])
	for k in range(1, pts.size() - 1):
		var a: Vector3 = pts[k - 1] - pts[k]; var b: Vector3 = pts[k + 1] - pts[k]; var r := minf(radius, minf(a.length(), b.length()) * 0.49)
		var p: Vector3 = pts[k] + a.normalized() * r; var q: Vector3 = pts[k] + b.normalized() * r
		for s in steps + 1: var f := float(s) / steps; out.append(p.lerp(pts[k], f).lerp((pts[k] as Vector3).lerp(q, f), f))
	out.append(pts[-1]); return out

func tube(mat: String, x: Transform3D, pts: PackedVector3Array, r: float, seg := 8, col := Color.WHITE, kind := 0.0) -> void:
	var m := buf(mat); var sd := rng.randf(); var base := m.v.size(); var up := Vector3.UP; var run := 0.0
	for k in pts.size():
		var d := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		if absf(d.dot(up)) > 0.98: up = Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.BACK
		var s := d.cross(up).normalized(); up = s.cross(d).normalized()
		if k > 0: run += pts[k].distance_to(pts[k - 1])
		for j in seg + 1:
			var g := TAU * j / seg; var o := s * cos(g) + up * sin(g); var tn := up * cos(g) - s * sin(g)
			m.vert(x * (pts[k] + o * r), (x.basis * o).normalized(), (x.basis * tn).normalized(), Vector2(g * r, run), col, pts[k], sd, Vector3.ZERO, kind)
	for k in pts.size() - 1:
		for j in seg: var o := base + k * (seg + 1) + j; m.quad(o, o + 1, o + seg + 2, o + seg + 1)

## A folded sheet: profile of (out, up) points, stretched over a width along X, facing +Z.
func sheet(mat: String, x: Transform3D, prof: Array, width: float, col := Color.WHITE, kind := 0.0) -> void:
	var m := buf(mat); var sd := rng.randf(); var run := 0.0
	for k in prof.size() - 1:
		var d: Vector2 = prof[k + 1] - prof[k]; var nn := Vector3(0, -d.x, d.y).normalized(); var next := run + d.length(); var id := []
		for e in 2:
			for s in [-0.5, 0.5]:
				var p: Vector2 = prof[k + e]; var lp := Vector3(s * width, p.y, p.x); id.append(m.vert(x * lp, (x.basis * nn).normalized(), x.basis.x, Vector2(s * width, run if e == 0 else next), col, lp, sd, Vector3.ZERO, kind, 1.0))
		m.quad(id[0], id[1], id[3], id[2]); run = next

func mesh(mat: String) -> ArrayMesh:
	var m := buf(mat); var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = m.v; a[Mesh.ARRAY_NORMAL] = m.n; a[Mesh.ARRAY_TANGENT] = m.t; a[Mesh.ARRAY_TEX_UV] = m.uv; a[Mesh.ARRAY_COLOR] = m.c; a[Mesh.ARRAY_CUSTOM0] = m.a; a[Mesh.ARRAY_CUSTOM1] = m.b; a[Mesh.ARRAY_INDEX] = m.i
	var out := ArrayMesh.new(); var fl := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | fl << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT); return out

## One MeshInstance3D per material.
func build(parent: Node3D, mats: Dictionary, layers := 1) -> void:
	for k in bufs:
		if bufs[k].i.is_empty(): continue
		var o := MeshInstance3D.new(); o.name = k.capitalize().replace(" ", ""); o.mesh = mesh(k); o.material_override = mats[k]; o.layers = layers; parent.add_child(o)

static var _noise: ImageTexture
## The one texture everything is made from, computed here: r = clouds, g = grain, b = thin cracks, a = pits.
static func noise() -> ImageTexture:
	if _noise: return _noise
	var n := 512; var ch := []
	for k in 4:
		var f := FastNoiseLite.new(); f.seed = 11 + k * 7
		match k:
			0: f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; f.frequency = 0.008; f.fractal_octaves = 5; f.fractal_gain = 0.55
			1: f.noise_type = FastNoiseLite.TYPE_SIMPLEX; f.frequency = 0.06; f.fractal_octaves = 4; f.fractal_gain = 0.7
			2:
				f.noise_type = FastNoiseLite.TYPE_CELLULAR; f.frequency = 0.012; f.fractal_type = FastNoiseLite.FRACTAL_NONE; f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
				f.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN; f.domain_warp_enabled = true; f.domain_warp_amplitude = 34.0; f.domain_warp_frequency = 0.016; f.domain_warp_fractal_octaves = 4
			3: f.noise_type = FastNoiseLite.TYPE_CELLULAR; f.frequency = 0.05; f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE; f.fractal_type = FastNoiseLite.FRACTAL_NONE
		var im := f.get_seamless_image(n, n, false, false, 0.12, true); im.convert(Image.FORMAT_L8); ch.append(im.get_data())
	var out := PackedByteArray(); out.resize(n * n * 4); var a: PackedByteArray = ch[0]; var b: PackedByteArray = ch[1]; var c: PackedByteArray = ch[2]; var d: PackedByteArray = ch[3]; var o := 0
	for k in n * n:
		out[o] = a[k]; out[o + 1] = b[k]; out[o + 2] = c[k]; out[o + 3] = d[k]; o += 4
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, out); img.generate_mipmaps(); _noise = ImageTexture.create_from_image(img); return _noise
