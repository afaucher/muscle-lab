extends SceneTree
## Turns the .bin meshes and .png grains made by the python files beside this into player/mesh/*.res. First: python3 grain.py, pistol.py, long_guns.py, hands.py (about 4 minutes; they write to /home/claude/pbuild, set in solid.py, grain.py and here). Then: godot --headless --path . -s player/make/pack.gd
func _init() -> void:
	var from := "/home/claude/pbuild/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://player/mesh"))
	for f in DirAccess.get_files_at(from):
		if f.ends_with(".png"):
			var i := Image.load_from_file(from + f)
			i.convert(Image.FORMAT_RGBA8); i.generate_mipmaps()
			ResourceSaver.save(ImageTexture.create_from_image(i), "res://player/mesh/" + f.get_basename() + ".res", ResourceSaver.FLAG_COMPRESS)
			continue
		if not f.ends_with(".bin"):
			continue
		var b := FileAccess.get_file_as_bytes(from + f)
		var nv := b.decode_s32(0); var ni := b.decode_s32(4); var o := 8
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(b.slice(o, o + nv * 12)); o += nv * 12
		a[Mesh.ARRAY_NORMAL] = _v3(b.slice(o, o + nv * 12)); o += nv * 12
		var c := PackedColorArray(); c.resize(nv)
		for i in nv:
			c[i] = Color8(b[o + i * 4], b[o + i * 4 + 1], b[o + i * 4 + 2], b[o + i * 4 + 3])
		o += nv * 4
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = b.slice(o, o + ni * 4).to_int32_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		ResourceSaver.save(m, "res://player/mesh/" + f.get_basename() + ".res", ResourceSaver.FLAG_COMPRESS)
	quit()

func _v3(b: PackedByteArray) -> PackedVector3Array:
	return b.to_vector3_array()
