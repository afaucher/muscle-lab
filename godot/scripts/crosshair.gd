extends Control
func _process(_d: float) -> void: queue_redraw()
func _draw() -> void:
	var p := get_local_mouse_position(); var c := Color(1, 0.86, 0.7, 0.9)
	for a in 4: var d := Vector2.RIGHT.rotated(a * PI / 2); draw_line(p + d * 7, p + d * 15, Color(0, 0, 0, 0.5), 4.0, true); draw_line(p + d * 7, p + d * 15, c, 2.0, true)
	draw_circle(p, 1.6, c)
