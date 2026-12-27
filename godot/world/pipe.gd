class_name DockPipe
extends RefCounted
## A length of rusty steel water pipe with an elbow at the end, held like the club: along the same axis, 0.62 m, 1.7 kg.
## Hand frame: +X to the thumb, +Z along the fingers. The elbow's mouth points the way a downward blow lands.

const AXIS := Vector3(0.85, 0, 0.5)
const MASS := 1.7

static var _mesh: ArrayMesh
static var _mat: ShaderMaterial

static func make() -> Node3D:
	if _mesh == null:
		var k := DockKit.new(); k.rng.seed = 5; var ax := AXIS.normalized(); var out := ax.cross(Vector3.UP).normalized() * -1.0
		if out.z < 0.0: out = -out
		var x := Transform3D(Basis(out, ax, out.cross(ax)), Vector3.ZERO); var r := 0.0167; var c := Color(0.17, 0.165, 0.155, 0.47); var fit := Color(0.15, 0.13, 0.115, 0.56)
		# the pipe itself, open and threaded at the hand end (Y = along the pipe, X = the way the elbow turns)
		k.lathe("metal", x, [Vector2(0.0125, -0.02), Vector2(0.0125, -0.088), Vector2(0.0155, -0.090), Vector2(0.0160, -0.086), Vector2(0.0148, -0.084), Vector2(0.0160, -0.082), Vector2(0.0148, -0.080), Vector2(0.0160, -0.078), Vector2(0.0148, -0.076), Vector2(0.0160, -0.074), Vector2(0.0148, -0.072), Vector2(0.0160, -0.070), Vector2(r, -0.067), Vector2(r, 0.06), Vector2(r, 0.2), Vector2(r, 0.33), Vector2(r, 0.45)], 20, c, 1.0)
		k.lathe("metal", x, [Vector2(0.0, -0.022), Vector2(0.013, -0.022)], 12, Color(0.01, 0.01, 0.01, 0.6))
		# elbow: a thick cast fitting, a collar on each side
		var ring := func(t: Transform3D): k.lathe("metal", t, [Vector2(r, 0.0), Vector2(0.0225, 0.001), Vector2(0.0245, 0.004), Vector2(0.0245, 0.017), Vector2(0.0225, 0.021), Vector2(0.0205, 0.023)], 20, fit)
		ring.call(x * DockKit.at(Vector3(0, 0.442, 0)))
		k.tube("metal", x, DockKit.bend([Vector3(0, 0.455, 0), Vector3(0, 0.508, 0), Vector3(0.055, 0.508, 0)], 0.038, 9), 0.0208, 20, fit)
		var mouth := x * Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)), Vector3(0.074, 0.508, 0)); var back := mouth * Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO); ring.call(back)
		k.lathe("metal", mouth, [Vector2(0.0225, -0.003), Vector2(0.022, 0.001), Vector2(0.0165, 0.001), Vector2(0.0155, -0.004), Vector2(0.0155, -0.045)], 20, fit)
		k.lathe("metal", mouth, [Vector2(0.0155, -0.04), Vector2(0.0, -0.04)], 12, Color(0.01, 0.01, 0.01, 0.6))
		_mesh = k.mesh("metal"); _mat = ShaderMaterial.new(); _mat.shader = load("res://world/pipe.gdshader"); _mat.set_shader_parameter("tex", DockKit.noise())
	var n := Node3D.new(); n.name = "Pipe"; var m := MeshInstance3D.new(); m.mesh = _mesh; m.material_override = _mat; n.add_child(m); return n
