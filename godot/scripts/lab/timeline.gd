extends Control
## The movement as a strip: keys you can drag, a playhead, and behind it how hard each moment is on the worst joint, as if held still (nothing shown where that would fall over).
var lab: Node; var held := -1; var font := ThemeDB.fallback_font
const L := 14.0
func _ready() -> void: custom_minimum_size = Vector2(200, 62); mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
func wide() -> float: return size.x - 2.0 * L
func x_of(t: float) -> float: return L + wide() * t / maxf(0.01, lab.length())
func t_of(x: float) -> float: return clampf((x - L) / wide(), 0.0, 1.0) * lab.length()
func _draw() -> void:
	draw_rect(Rect2(L, 8, wide(), 34), Color(1, 1, 1, 0.06)); var fr: Array = lab.frames
	for i in fr.size(): var u: float = lab.frame_worst[i]; var h := clampf(u, 0.04, 1.0) * 34.0; var w := wide() / fr.size(); draw_rect(Rect2(L + i * w, 42.0 - h, w + 0.5, h), Color(lab.over.heat(u), 0.5) if u >= 0.0 else Color(1, 1, 1, 0.12))
	var every := 0.25 if lab.length() <= 3.0 else 0.5 if lab.length() <= 6.0 else 1.0; var t := 0.0
	while t <= lab.length() + 0.001:
		draw_line(Vector2(x_of(t), 42), Vector2(x_of(t), 47), Color(1, 1, 1, 0.3)); draw_string(font, Vector2(x_of(t) - 8, 60), "%.2f" % t if every < 0.5 else "%.1f" % t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.55)); t += every
	for i in lab.keys().size(): var k: Dictionary = lab.keys()[i]; var c := Vector2(x_of(k.t), 25); var on: bool = i == lab.key_here(); draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(8, 0), c + Vector2(0, 9), c + Vector2(-8, 0)]), Color(1.0, 0.62, 0.35) if on else Color(0.85, 0.82, 0.76))
	var x := x_of(lab.now); draw_line(Vector2(x, 3), Vector2(x, 46), Color.WHITE, 2.0)
	if lab.keys().is_empty() and lab.clip.is_empty(): draw_string(font, Vector2(L + 12, 30), "Pose the body, then press Set key to start a movement", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.55))
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		held = -1
		if e.pressed:
			for i in lab.keys().size(): if absf(x_of(lab.keys()[i].t) - e.position.x) < 9.0: held = i
			lab.go_to(lab.keys()[held].t if held >= 0 else t_of(e.position.x))
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if held >= 0: held = lab.move_key(held, snappedf(t_of(e.position.x), 0.05))
		else: lab.go_to(t_of(e.position.x))
