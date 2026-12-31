extends Control
## Drawn over the picture: a dot on every joint (its colour says how hard the pose is on it), the chosen joint's range as a fan, the weight and the floor's push.
var lab: Node; var hover := ""; var font := ThemeDB.fallback_font
static func heat(u: float) -> Color: return Color(0.45, 0.80, 0.62).lerp(Color(0.98, 0.78, 0.30), clampf(u * 2.2, 0.0, 1.0)).lerp(Color(1.0, 0.27, 0.16), clampf((u - 0.5) * 2.2, 0.0, 1.0))
func at(p: Vector3) -> Vector2: return lab.cam.unproject_position(p)
func behind(p: Vector3) -> bool: return lab.cam.is_position_behind(p)
func near(m: Vector2) -> String:
	var best := ""; var d := 15.0
	for g in lab.joints: var p: Vector3 = lab.joint_at(g); if not behind(p) and at(p).distance_to(m) < d: d = at(p).distance_to(m); best = g.id
	return best
func _draw() -> void:
	if lab.marks.is_empty() or not lab.show_marks: return
	var L: Dictionary = lab.loads
	if L.has("com"):
		var c := _v(L.com); var f := Vector3(c.x, 0, c.z); var bad: bool = L.off > 0.03; var col := Color(1.0, 0.35, 0.2) if bad else Color(0.75, 0.88, 1.0, 0.8); draw_dashed_line(at(c), at(f), col, 1.5, 6.0); draw_arc(at(c), 6.0, 0, TAU, 20, col, 2.0, true); draw_circle(at(f), 3.5, col, true, -1.0, true)
		for q in L.push: var p := Vector3(q[0], q[1], q[2]); var u := p + Vector3(0, q[3] / 2500.0, 0); draw_line(at(p), at(u), Color(0.55, 0.85, 1.0, 0.75), 2.0, true)
	_fan()
	for g in lab.joints:
		var p: Vector3 = lab.joint_at(g); if behind(p): continue
		var on: bool = g.id == lab.chosen; var u: float = lab.hardest(g); var s := at(p); draw_circle(s, 8.0 if on else 6.0, Color(0, 0, 0, 0.55), true, -1.0, true); draw_circle(s, 6.0 if on else 4.5, heat(u) if lab.steady() else Color(0.62, 0.64, 0.68), true, -1.0, true)
		if on: draw_arc(s, 11.0, 0, TAU, 28, Color.WHITE, 2.0, true)
		if g.id == hover: var t: String = "%s   %d%%" % [g.name, roundi(u * 100.0)] if lab.steady() else g.name; var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x; draw_rect(Rect2(s + Vector2(14, -25), Vector2(w + 14, 23)), Color(0.05, 0.06, 0.07, 0.9)); draw_string(font, s + Vector2(21, -9), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
func _fan() -> void:
	     # from one end of the angle's range to the other, about its own axis
	var a: Dictionary = lab.angle_info(); if a.is_empty() or not lab.marks.has(a.joint): return
	var m: Dictionary = lab.marks[a.joint]; var o := _v(m.at); var x := _v(m.axis).normalized(); var arm := _v(m.tip) - o; var flat := arm - x * arm.dot(x)
	if flat.length() < 0.35 * arm.length(): flat = x.cross(Vector3.UP if absf(x.y) < 0.8 else Vector3.RIGHT).normalized() * 0.16      # it turns about its own length: a ring says more
	else: flat = flat.normalized() * clampf(flat.length(), 0.14, 0.34)
	if behind(o): return
	var pts := PackedVector2Array([at(o)]); var n := 28
	for i in n + 1: pts.append(at(o + flat.rotated(x, deg_to_rad(lerpf(a.lo, a.hi, float(i) / n) - m.now))))
	for i in range(1, n + 1):
		if absf((pts[i] - pts[0]).cross(pts[i + 1] - pts[0])) > 0.5: draw_colored_polygon(PackedVector2Array([pts[0], pts[i], pts[i + 1]]), Color(0.45, 0.75, 1.0, 0.16))
	draw_polyline(pts.slice(1), Color(0.55, 0.82, 1.0, 0.95), 2.0, true); draw_line(pts[0], pts[1], Color(0.55, 0.82, 1.0, 0.6), 1.0, true); draw_line(pts[0], pts[-1], Color(0.55, 0.82, 1.0, 0.6), 1.0, true); draw_line(pts[0], at(o + flat * 1.06), Color.WHITE, 2.5, true)
	draw_string(font, pts[1] + Vector2(5, 4), "%d°" % roundi(a.lo), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.9, 1.0)); draw_string(font, pts[-1] + Vector2(5, 4), "%d°" % roundi(a.hi), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.9, 1.0))
