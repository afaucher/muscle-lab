extends SceneTree
## player/make/body.py -> player/mesh/body.res. Run: godot --headless --path . -s player/make/pack_body.gd
func _init() -> void:
	var from := "/home/claude/pbuild/body/"; var J: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + "body.json")); var m := ArrayMesh.new(); var fl := Mesh.ARRAY_CUSTOM_RGB_FLOAT
	for name in J.inks:
		var b := FileAccess.get_file_as_bytes(from + name + ".bin"); var nv := b.decode_s32(0); var ni := b.decode_s32(4); var o := 8; var a := []; a.resize(Mesh.ARRAY_MAX)
		var P := b.slice(o, o + nv * 12); o += nv * 12; var N := b.slice(o, o + nv * 12); o += nv * 12; a[Mesh.ARRAY_VERTEX] = P.to_vector3_array(); a[Mesh.ARRAY_NORMAL] = N.to_vector3_array(); a[Mesh.ARRAY_CUSTOM0] = P.to_float32_array(); a[Mesh.ARRAY_CUSTOM1] = N.to_float32_array()
		var c := PackedColorArray(); c.resize(nv); for i in nv: c[i] = Color8(b[o + i * 4], b[o + i * 4 + 1], b[o + i * 4 + 2], b[o + i * 4 + 3])
		o += nv * 4; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = b.slice(o, o + ni * 4).to_int32_array(); o += ni * 4
		a[Mesh.ARRAY_BONES] = b.slice(o, o + nv * 16).to_int32_array(); o += nv * 16; a[Mesh.ARRAY_WEIGHTS] = b.slice(o, o + nv * 16).to_float32_array()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (fl << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (fl << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)); m.surface_set_name(m.get_surface_count() - 1, name)
	m.set_meta("bones", J.bones); m.set_meta("inks", J.inks); print(ResourceSaver.save(m, "res://player/mesh/body.res", ResourceSaver.FLAG_COMPRESS), " ", m.get_surface_count()); quit()
