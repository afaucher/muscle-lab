extends "res://scripts/grade.gd"
## Films the best try at each movement. Run with a screen:  godot --path godot res://clip.tscn -- clip <tries> <out folder> [ids]
## Every try is kept as a list of poses. The quickest one that worked is then played back in front of the camera, one picture at a time.
const EVERY := 0.04; const FPS := 15.0; const LONGEST := 6.0
var tapes := {}; var best := {}; var cam: Camera3D; var you: Node3D; var skin: StandardMaterial3D

func _seen(q: Dictionary, _t: Array, c: float) -> void:
	var d: DemonView = q.d; if c < 0.1: tapes[d] = {at = [], events = []}
	var tape: Dictionary = tapes[d]; if tape.at.size() and c - tape.at[-1].c < EVERY - 0.005: return
	var pose := []; for i in d.skel.get_bone_count(): pose.append(d.skel.get_bone_global_pose(i))
	var lost = null; if d.fighter.lost_kind != "" and is_instance_valid(d.fighter.lost): lost = d.global_transform.affine_inverse() * d.fighter.lost.global_transform
	tape.at.append({c = c, pose = pose, head = d.head.transform, prop = d.fighter._prop.transform if d.fighter._prop else null, lost = lost, state = d.body.state_bytes(false), feet = d.to_local(d.mind.feet), hurt = q.hurt, late = q.pushed, mid = d.body.bone_middle(d._bone("torso")), snarl = d.face._snarl, bite = d.fighter.doing == "bite"})

func _event(q: Dictionary, what: String, at: Vector3, dir: Vector3) -> void:
	if tapes.has(q.d): tapes[q.d].events.append({c = q.d.body.status().time, what = what, at = q.d.to_local(at), dir = dir})

func _over(q: Dictionary, t: Array, c: float) -> void:
	if q.end != "ok": return
	var took: float = c - q.from; if not best.has(t[0]) or took < best[t[0]].took: best[t[0]] = {took = took, from = q.from, tape = tapes[q.d], n = q.n}

func _ready() -> void:
	var a := OS.get_cmdline_user_args(); many = int(a[1]); var out: String = a[2]; var only: Array = Array(a[3].split(",")) if a.size() > 3 else []
	RenderingServer.render_loop_enabled = false; _set_up(); _room(); var list := []
	for t in TESTS:
		if only.size() and not only.has(t[0]) or t[8] == "run" and not ds[0].d.body.knows("run"): continue
		var r := _test(t); _line(r); for q in ds: q.d.body.sync()
		if not best.has(t[0]): print("  nothing to film"); continue
		list.append(await _film(t, best[t[0]], out)); best.erase(t[0])
	var f := FileAccess.open(out + "/clips.json", FileAccess.WRITE); f.store_string(JSON.stringify(list)); f.close(); get_tree().quit()

func _room() -> void:
	get_window().size = Vector2i(480, 360); cam = Camera3D.new(); cam.fov = 40.0; add_child(cam); cam.current = true
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.075, 0.08, 0.09); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6, 0.66, 0.78); e.ambient_light_energy = 0.45; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 1.1; e.fog_enabled = true; e.fog_light_color = Color(0.075, 0.08, 0.09); e.fog_density = 0.035; var w := WorldEnvironment.new(); w.environment = e; add_child(w)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, 35, 0); sun.light_energy = 1.7; sun.light_color = Color(1.0, 0.93, 0.84); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 14.0; add_child(sun)
	var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-25, -150, 0); rim.light_energy = 0.8; rim.light_color = Color(0.6, 0.75, 1.0); add_child(rim)
	var sh := Shader.new(); sh.code = "shader_type spatial; varying vec3 w; void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } void fragment(){ vec2 g = abs(fract(w.xz - 0.5) - 0.5) / fwidth(w.xz); float l = 1.0 - min(min(g.x, g.y), 1.0); ALBEDO = mix(vec3(0.035, 0.036, 0.04), vec3(0.10, 0.10, 0.11), l); ROUGHNESS = 0.85; }"
	var m := ShaderMaterial.new(); m.shader = sh; var p := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); p.mesh = pm; p.material_override = m; add_child(p)
	skin = StandardMaterial3D.new(); skin.albedo_color = Color(0.62, 0.78, 0.95, 0.5); skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; skin.roughness = 0.6; you = Node3D.new(); add_child(you)
	for k in [[Vector3(0, 1.05, 0), 0.2, 0.75], [Vector3(0, 1.62, 0), 0.12, 0.26], [Vector3(-0.1, 0.42, 0), 0.085, 0.84], [Vector3(0.1, 0.42, 0), 0.085, 0.84]]:
		var b := MeshInstance3D.new(); var c := CapsuleMesh.new(); c.radius = k[1]; c.height = k[2]; b.mesh = c; b.position = k[0]; b.material_override = skin; you.add_child(b)

func _film(t: Array, b: Dictionary, out: String) -> Dictionary:
	var d: DemonView = ds[0].d; for q in ds: q.d.visible = q.d == d
	var at: Array = b.tape.at; var last: float = at[-1].c; var first: float = maxf(0.35, b.from - 0.6 if t[8] in ["shove", "up"] or t[6].ends_with("+") else 0.35)
	if t[8] == "stand": last = minf(last, first + 4.0)
	var long: float = last - first; var fast := 1.0 if long <= LONGEST else ceilf(long / LONGEST); var many_ := int(long / fast * FPS)
	d.restore(); d.position = Vector3.ZERO; d.rotation = Vector3.ZERO; d.fighter.hold(t[5]); d.body.sync(); var gun := Fighter._make("gun"); add_child(gun); gun.visible = false; var ray := MeshInstance3D.new(); var im := ImmediateMesh.new(); ray.mesh = im; var rm := StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.albedo_color = Color(1.0, 0.85, 0.45); ray.material_override = rm; add_child(ray)
	var low: bool = t[1] == "On the floor"; var near: bool = t[8] in ["hit", "grab"]; var eye := Vector3.INF; var see := Vector3.ZERO; var cut := false; var cut2 := false; var j := 0; DirAccess.make_dir_recursive_absolute(out + "/" + t[0]); you.visible = not t[8] in ["stand", "shove"]
	RenderingServer.render_loop_enabled = true
	for k in many_:
		var c: float = first + k * fast / FPS; while j < at.size() - 1 and at[j + 1].c <= c: j += 1
		var s: Dictionary = at[j]
		if s.hurt and not cut: cut = true; if not t[6].ends_with("+"): _cripple(d, t[6], "right"); _cripple(d, t[7], "left")
		if s.late and not cut2 and t[6].ends_with("+"): cut2 = true; _cripple(d, t[6], "right")
		d.refresh(1.0); for i in s.pose.size(): d.skel.set_bone_global_pose(i, s.pose[i])
		d.head.transform = s.head; d.state.update(Image.create_from_data(d.parts.size(), 2, false, Image.FORMAT_RGBAF, s.state)); d.face._snarl = s.snarl; d.face.step(1.0 / FPS); d.face.push(); d.eyes.look = s.feet + Vector3(0, 1.4, 0)
		if d.fighter._prop: d.fighter._prop.visible = s.prop != null; if s.prop != null: d.fighter._prop.transform = s.prop
		gun.visible = s.lost != null; if s.lost != null: gun.transform = s.lost
		you.position = s.feet; you.rotation.y = atan2(-s.feet.x, -s.feet.z); var hit := false; im.clear_surfaces()
		for e in b.tape.events:
			if c >= e.c and c < e.c + 0.22 * fast:
				if e.what == "hit": hit = true
				else: im.surface_begin(Mesh.PRIMITIVE_LINES); im.surface_add_vertex(e.at); im.surface_add_vertex(e.at + e.dir * 8.0); im.surface_end()
		skin.albedo_color = Color(1.0, 0.25, 0.2, 0.75) if hit else Color(0.62, 0.78, 0.95, 0.45)
		var f: Vector3 = s.feet - s.mid; f.y = 0.0; f = f.normalized() if f.length() > 0.4 else Vector3(0, 0, 1); f = Vector3(0, 0, 1).slerp(f, 0.0 if low else 0.3); var side := Vector3(f.z, 0, -f.x); var mid: Vector3 = Vector3(s.mid.x, 0, s.mid.z)
		if near: mid = mid.lerp(s.feet, 0.35)
		var want := mid + side * (2.9 if low else 3.0) + f * (0.9 if low or near else 2.0) + Vector3(0, 1.25 if low else 1.35, 0); var to := mid + Vector3(0, 0.3 if low else 0.92, 0)
		if t[8] == "up": want = mid + side * 3.6 + f * 1.4 + Vector3(0, 1.3, 0); to = mid + Vector3(0, 0.75, 0)
		if eye == Vector3.INF: eye = want; see = to
		eye = eye.lerp(want, 0.15 if fast < 2.0 else 0.4); see = see.lerp(to, 0.2 if fast < 2.0 else 0.5); cam.look_at_from_position(eye, see)
		await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s/%03d.jpg" % [out, t[0], k], 0.93)
	RenderingServer.render_loop_enabled = false; gun.queue_free(); ray.queue_free(); d.restore(); for q in ds: q.d.visible = true
	print("  filmed %s: try %d, %.1f s, %d pictures, %.0fx" % [t[0], b.n, b.took, many_, fast]); return {id = t[0], took = snappedf(b.took, 0.1), speed = fast, pictures = many_}
