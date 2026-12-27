class_name Steam
extends RefCounted
## Escaping steam: a tight jet that rises, rolls and tears into rags. Each jet is a few quads at slightly different depths, so it has body when you walk past.

## jets: [where it leaks, how tall (m), how wide at the top (m), how thick]. lamp: the light that shines through it.
static func make(jets: Array, lamp: Vector3, tint: Color, sheets := 3) -> MultiMeshInstance3D:
	var q := QuadMesh.new(); q.subdivide_depth = 0; var m := ShaderMaterial.new(); m.shader = load("res://world/steam.gdshader"); m.set_shader_parameter("tex", DockKit.noise()); m.set_shader_parameter("lamp", lamp); m.set_shader_parameter("lit", Vector3(tint.r, tint.g, tint.b)); q.material = m
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = jets.size() * sheets; var r := RandomNumberGenerator.new(); r.seed = 8; var n := 0; var box := AABB(jets[0][0], Vector3.ZERO)
	for j in jets:
		for i in sheets:
			var tall: float = j[1] * r.randf_range(0.85, 1.12); var wide: float = j[2] * 2.6; var at: Vector3 = j[0] + Vector3(r.randf_range(-0.05, 0.05), tall * 0.5, r.randf_range(-0.12, 0.12) * (i - 1)); box = box.expand(at + Vector3(wide, tall, wide)).expand(at - Vector3(wide, tall, wide))
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(wide, tall, 1)), at)); mm.set_instance_color(n, Color(1, 1, 1, float(j[3]) / sqrt(float(sheets)) * 1.25)); mm.set_instance_custom_data(n, Color(r.randf(), r.randf_range(0.8, 1.25), float(j[2]) / wide, 0)); n += 1
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.layers = 4; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.custom_aabb = box; return o
