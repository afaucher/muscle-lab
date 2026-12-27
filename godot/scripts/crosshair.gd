extends Control
## The aiming mark, in the middle of the screen. Opens up as you fire; turns red over an enemy.
var spread := 0.0; var on_target := false; var middle := false   # middle: the game. Otherwise it follows the mouse, as in the test range
func _process(d: float) -> void: spread = maxf(0.0, spread - d * 40.0); queue_redraw()
func _draw() -> void:
	var p := size * 0.5 if middle else get_local_mouse_position(); var c := Color(1, 0.3, 0.2, 0.95) if on_target else Color(1, 0.86, 0.7, 0.9)
	for a in 4: var d := Vector2.RIGHT.rotated(a * PI / 2); draw_line(p + d * (7 + spread), p + d * (15 + spread), Color(0, 0, 0, 0.5), 4.0, true); draw_line(p + d * (7 + spread), p + d * (15 + spread), c, 2.0, true)
	draw_circle(p, 1.6, c)
