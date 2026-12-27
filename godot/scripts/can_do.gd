extends Control
## What this body can still do, from the muscles it has left. Bars are measured against the unhurt body.

const ROWS := [["Hold weight", "leg"], ["Swing the leg", "step"], ["Raise the arm", "reach"], ["Swipe", "swing"], ["Grip", "grip"]]
var can := {}; var shown := {}; var font := ThemeDB.fallback_font

func show_for(a: Dictionary, _standing: bool) -> void:
	can = a
	for k in a: shown[k] = lerpf(shown.get(k, a[k]), a[k], 0.2)
	queue_redraw()

func _bar(x: float, y: float, v: float) -> void:
	v = clampf(v, 0.0, 1.0); var c := Color(0.55, 0.78, 0.6).lerp(Color(0.95, 0.75, 0.3), clampf((0.9 - v) * 2.5, 0.0, 1.0)).lerp(Color(0.9, 0.22, 0.12), clampf((0.5 - v) * 2.5, 0.0, 1.0))
	draw_rect(Rect2(x, y, 74, 7), Color(0, 0, 0, 0.45)); draw_rect(Rect2(x, y, 74 * v, 7), c)
	if v < 0.03: draw_line(Vector2(x, y + 3.5), Vector2(x + 74, y + 3.5), Color(0.9, 0.22, 0.12, 0.8), 1.5)

func _draw() -> void:
	if can.is_empty(): return
	var dim := Color(0.72, 0.7, 0.66); draw_string(font, Vector2(0, 0), "Can still", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.93, 0.89, 0.82)); draw_string(font, Vector2(130, 0), "Right", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, dim); draw_string(font, Vector2(216, 0), "Left", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, dim)
	for i in ROWS.size(): var y := 24.0 + i * 22.0; draw_string(font, Vector2(0, y), ROWS[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, dim); _bar(130, y - 8, shown[ROWS[i][1] + "_r"]); _bar(216, y - 8, shown[ROWS[i][1] + "_l"])
	draw_string(font, Vector2(0, 134), "Stay upright", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, dim); _bar(130, 126, shown.upright)
	draw_string(font, Vector2(0, 162), "Right leg holds %.1f body weights, left %.1f" % [can.support_r, can.support_l], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, dim); draw_string(font, Vector2(0, 181), "Grip %d kg right, %d kg left" % [can.grip_n_r / 9.81, can.grip_n_l / 9.81], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, dim)
