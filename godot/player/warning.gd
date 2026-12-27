class_name Warning extends Control
## Target rings on enemies about to hurt you. Call track() every frame for each one; the ring closes in and turns from gold to red.
## A ring that is no longer tracked lets go by itself.
const REACH := 2.2
const LEAST := 26.0        # never smaller than this, in units of a 900-high window

var _rings := {}
var _shader: Shader = load("res://player/warning.gdshader")

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)

## id: any number of your own for that enemy. screen: where on the screen. radius: how big it is there. urgency: 0 just begun .. 1 the blow lands.
func track(id: int, screen: Vector2, radius: float, urgency: float) -> void:
	var r: Dictionary = _rings.get(id, {})
	if r.is_empty():
		var q := ColorRect.new(); var m := ShaderMaterial.new()
		m.shader = _shader; m.set_shader_parameter("reach", REACH)
		q.material = m; q.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(q)
		r = {node = q, ink = m, turn = float(id % 7) * 0.9, beat = 0.0, faint = 0.0, gone = 0.0, show = 0.0, seen = 0.0}
		_rings[id] = r
	r.at = screen; r.radius = radius; r.urgency = clampf(urgency, 0.0, 1.0); r.seen = 0.0; r.gone = 0.0

## The danger has passed: the ring opens and fades.
func drop(id: int) -> void:
	if _rings.has(id) and _rings[id].gone <= 0.0:
		_rings[id].gone = 0.01

func _process(dt: float) -> void:
	var u := size.y / 900.0
	var worst := 0.0
	for r: Dictionary in _rings.values():
		if r.gone <= 0.0:
			worst = maxf(worst, r.urgency)
	for id: int in _rings.keys():
		var r: Dictionary = _rings[id]
		r.seen += dt
		if r.seen > 0.2 and r.gone <= 0.0:
			r.gone = 0.01
		if r.gone > 0.0:
			r.gone += dt * 5.0
			if r.gone >= 1.0:
				r.node.queue_free(); _rings.erase(id)
				continue
		var g: float = r.urgency
		r.show = minf(1.0, r.show + dt * 10.0) if dt > 0.0 else 1.0
		r.turn += dt * lerpf(0.35, 2.6, g * g)
		r.beat = fmod(r.beat + dt * lerpf(2.0, 7.0, smoothstep(0.7, 1.0, g)), 1.0)
		# the most urgent stands out, the rest step back
		var quiet := 1.0 if g < worst - 0.12 else 0.0
		r.faint = move_toward(r.faint, quiet, dt * 5.0) if dt > 0.0 else quiet
		var radius: float = maxf(r.radius, LEAST * u)
		var half := radius * REACH
		var q: ColorRect = r.node; var m: ShaderMaterial = r.ink
		q.size = Vector2.ONE * half * 2.0; q.position = r.at - q.size * 0.5
		q.z_index = int(g * 100.0)
		m.set_shader_parameter("urgency", g); m.set_shader_parameter("show", r.show); m.set_shader_parameter("turn", r.turn)
		m.set_shader_parameter("beat", 0.5 + 0.5 * cos(r.beat * TAU)); m.set_shader_parameter("faint", r.faint); m.set_shader_parameter("gone", r.gone)
		m.set_shader_parameter("bold", clampf(sqrt(95.0 * u / radius), 0.75, 1.9))
