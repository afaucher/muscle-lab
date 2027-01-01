class_name Curtain
extends MeshInstance3D
## One side of a drawn bay. Nothing stops at it: bullets leave a hole, light shines through, and somebody behind it shows as a shadow. It faces its own +Z; it opens towards its own -X.

const SHADE := 1 << 9      # the layer that is in the way of the ceiling lights and not of the lamp behind it, or that lamp's light would never reach its front
const HIGH := 1.95; const HEM := 0.3      # how tall the cloth is, and how far it ends above the floor: you can see feet
var wide := 2.7; var across := 1.0; var _want := 1.0; var _stir := 0.0; var _holes := PackedVector4Array(); var _next := 0; var _m := ShaderMaterial.new()

static func make(x: Transform3D, w: float, seed_: float, col: Color) -> Curtain:
	var c := Curtain.new(); c.wide = w; c.transform = x * Transform3D(Basis.IDENTITY, Vector3(0, HEM + HIGH * 0.5, 0)); var p := PlaneMesh.new(); p.orientation = PlaneMesh.FACE_Z; p.size = Vector2(w, HIGH); p.subdivide_width = int(w * 90.0); p.subdivide_depth = 9; c.mesh = p
	c.layers = 2 | SHADE; c.extra_cull_margin = 0.3; c._holes.resize(24); c._m.shader = load("res://world/curtain.gdshader"); c.material_override = c._m
	for q in [["tex", DockKit.noise()], ["size", Vector2(w, HIGH)], ["seed", seed_], ["cloth", col], ["holes", c._holes]]: c._m.set_shader_parameter(q[0], q[1])
	return c

func open(on := true) -> void: _want = 0.14 if on else 1.0; _stir = 1.0; set_process(true)
func reset() -> void: _want = 1.0; across = 1.0; _stir = 0.0; _next = 0; _holes.fill(Vector4.ZERO); _m.set_shader_parameter("holes", _holes); _show()
func stir(much: float) -> void: _stir = maxf(_stir, much); set_process(true)
func is_open() -> bool: return _want < 1.0

## Where a line crosses the cloth, in its own space, or null.
func _cross(from: Vector3, dir: Vector3, far: float) -> Variant:
	var o := global_transform.affine_inverse() * from; var d := global_basis.inverse() * dir; if absf(d.z) < 1e-5: return null
	var t := -o.z / d.z; var p := o + d * t; if t <= 0.0 or t > far or absf(p.y) > HIGH * 0.5 or p.x < -wide * 0.5 or p.x > wide * (across - 0.5): return null
	return Vector3(p.x, p.y, t)
func blocks(from: Vector3, dir: Vector3, far: float) -> bool: return _cross(from, dir, far) != null
## A bullet goes through: a hole, and where it was, or null.
func pierce(from: Vector3, dir: Vector3, far: float) -> Variant:
	var p = _cross(from, dir, far); if p == null: return null
	_holes[_next % 24] = Vector4((p.x + wide * 0.5) / across - wide * 0.5, p.y, randf_range(0.011, 0.018), 0); _next += 1; _m.set_shader_parameter("holes", _holes); stir(0.35); return from + dir * p.z

func _ready() -> void: set_process(false)
func _process(dt: float) -> void:
	across = move_toward(across, _want, dt * 2.1); _stir = move_toward(_stir, 0.0, dt * 0.55); _show()
	if across == _want and _stir == 0.0: set_process(false)
func _show() -> void: _m.set_shader_parameter("drawn", across); _m.set_shader_parameter("stir", _stir)
