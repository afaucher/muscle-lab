extends Node3D
## The Lab: look at a body, turn its joints, see what every pose costs, change its bones, and string poses into a movement. Start it with lab.cmd.
## The body is a file (lab/bodies/*.json) that this window and Claude both edit; see body_file.gd. The sums are done by lab/brain.py; see helper.gd.
const Helper := preload("res://scripts/lab/helper.gd"); const BodyFile := preload("res://scripts/lab/body_file.gd"); const Figure := preload("res://scripts/lab/figure.gd"); const Marks := preload("res://scripts/lab/marks.gd"); const Timeline := preload("res://scripts/lab/timeline.gd"); const Side := preload("res://scripts/lab/side.gd")
var helper := Helper.new(); var file := BodyFile.new(); var figure := Figure.new(); var over := Marks.new(); var strip := Timeline.new(); var side := Side.new(); var cam := Camera3D.new(); var say := Label.new(); var home := ""
var joints: Array = []; var marks := {}; var loads := {}; var chosen := ""; var angle := ""; var part := -1; var show_marks := true; var both := true; var poses := {}; var mass := 0.0; var twin := {}
var frames: Array = []; var frame_worst: Array = []; var worst: Array = []; var now := 0.0; var playing := false; var baked := false; var bake_in := -1.0
var yaw := -0.6; var pitch := 0.12; var dist := 3.9; var look := Vector3(0, 0.95, 0); var hand := ""; var hand_far := 0.0; var pressed_at := Vector2.ZERO; var dragged := false; var note_for := 0.0; var ready_ok := false; var built_from := ""; var buttons := {}
var clip := {}; var fps := 30.0; var rate := 1.0; var ground := ShaderMaterial.new()      # clip: a movement done in the physics that is being shown instead of the file's own

func _ready() -> void:
	get_window().title = "Muscle Lab"; get_window().size_changed.connect(_aim); get_tree().auto_accept_quit = false; home = ProjectSettings.globalize_path("res://").path_join("../lab").simplify_path(); _room(); add_child(cam); cam.fov = 34; cam.current = true; _aim(); _screen()
	var a := OS.get_cmdline_user_args(); var which := a[0] if a.size() and not a[0].begins_with("-") else "human"
	if not file.open(home.path_join("bodies/%s.json" % which)): note("Could not read lab/bodies/%s.json" % which, 1e9); return
	if not figure.setup(): note("The body could not be loaded. Check that godot/data and godot/bin are complete.", 1e9); return
	add_child(figure); figure.visible = false; file.changed.connect(_changed)
	if not helper.start(): note(helper.why, 1e9); return
	note("Building the body..."); _build(); ready_ok = true
func _notification(what: int) -> void: if what == NOTIFICATION_WM_CLOSE_REQUEST: quit()
func quit() -> void:
	if ready_ok and file.save_in >= 0.0: file.save()
	helper.stop(); get_tree().quit()

# ---- the body
func _build() -> void:
	built_from = _shape(); helper.ask({do = "open", body = file.data}, func(r: Dictionary) -> void:
		if not r.ok: note("That body cannot be built: " + str(r.why), 8.0); return
		joints = r.joints; poses = r.poses; mass = r.mass; twin = r.twin; if r.has("mesh"): figure.wear(r.mesh, r.flesh, r.eyes)
		figure.order = r.parts; figure.scales = r.scale; figure.gone = file.data.get("cut", []); if chosen == "" or not joints.any(func(g): return g.id == chosen): choose("knee_r" if joints.any(func(g): return g.id == "knee_r") else joints[0].id)
		if r.has("mesh") and not buttons.shell.visible: buttons.shell.visible = true; dist = 4.4; look.y = 0.62; _aim()
		if pose().is_empty() and keys().is_empty() and poses.has("Stand"): file.data.pose = poses.Stand.duplicate()
		for c in buttons.moves.get_children(): c.queue_free()
		for n: String in r.get("moves", []): _button(buttons.moves, n, perform.bind(n), "Done in the physics by its own muscles")
		side.fill(); _pose())
func _shape() -> String: return JSON.stringify([file.data.size, file.data.limits, file.data.get("cut", []), file.data.get("curl"), file.data.get("build")])
func _changed(what: String) -> void:
	if what == "outside": note("The body file was changed: updated"); 
	leave()
	if what != "here": now = minf(now, length()); if keys().size() and what == "outside" and key_here() < 0: go_to(now)
	if _shape() != built_from: _build()
	else: _pose()
	baked = false; bake_in = 0.4; strip.queue_redraw()
func pose() -> Dictionary: return file.data.pose
func _pose() -> void:
	if playing or clip.size(): return
	helper.ask({do = "pose", pose = shown_pose()}, _show); side.refresh()
func shown_pose() -> Dictionary: return pose()
func _show(r: Dictionary) -> void:
	if not r.ok: note(str(r.why), 6.0); return
	if r.has("bones") and not playing and clip.is_empty(): _put(r)
	side.refresh()
func _put(r: Dictionary) -> void:
	marks = r.marks; if r.has("loads"): loads = r.loads
	if not figure.visible: note_for = 0.0      # it is built
	figure.visible = true; figure.show_bones(r.bones, r.work); over.queue_redraw()
## Turn one angle. With "both sides" on, the other side does the same.
func turn(joint: String, v: float) -> void: _write_pose({joint: snappedf(v, 0.1)}, joint)
func other(j: String) -> String: var n := j.get_slice("/", j.get_slice_count("/") - 1); return j.left(-n.length()) + twin[n] if both and twin.has(n) else ""
func _write_pose(p: Dictionary, name: String) -> void:
	leave(); stop(); var d := {}
	for j: String in p: d["pose/" + j] = p[j]; if other(j) != "": d["pose/" + other(j)] = p[j]
	var k := key_here()
	if k >= 0:
		var ks: Array = keys().duplicate(true)
		for w: String in d: ks[k].pose[w.get_slice("/", 1)] = d[w]
		_keep_keys(ks, d, name); return
	file.put_many(d, name)
func take_pose(p: Dictionary, name: String) -> void:
	leave(); stop(); var d := {pose = p.duplicate()}; var k := key_here()
	if k >= 0: var ks: Array = keys().duplicate(true); ks[k].pose = p.duplicate(); _keep_keys(ks, d, name)
	else: file.put_many(d, name)
func settle() -> void: helper.ask({do = "settle", pose = pose()}, func(r: Dictionary) -> void: if r.ok: take_pose(r.pose, "settle"))
func cut(p: int) -> void:
	var c: Array = file.data.get("cut", []).map(func(x): return int(x))
	if c.has(p): c.erase(p)
	else: c.append(p)
	file.put("cut", c if c.size() else null)
func part_name(p: int) -> String: var q: Dictionary = figure.parts[p]; return q.n + ("" if q.side == "mid" else ", " + q.side)

# ---- joints
func group(id := "") -> Dictionary:
	for g in joints:
		if g.id == (chosen if id == "" else id): return g
	return {}
func angle_info() -> Dictionary:
	for a in group().get("angles", []): if a.joint == angle: return a
	return {}
func joint_at(g: Dictionary) -> Vector3: var m: Dictionary = marks.get(g.angles[0].joint, {at = [0, -99, 0]}); return Vector3(m.at[0], m.at[1], m.at[2])
func steady() -> bool: return not loads.is_empty() and loads.off <= 0.03
func hardest(g: Dictionary) -> float:
	var u := 0.0
	for a in g.angles: if loads.has("joints") and loads.joints.has(a.joint) and loads.joints[a.joint].need != 0: u = maxf(u, loads.joints[a.joint].use if absf(loads.joints[a.joint].need) > 1.0 else 0.0)
	return u
func choose(id: String, a := "") -> void: chosen = id; part = -1; angle = a if a != "" else group().angles[0].joint; side.fill(); over.queue_redraw()

# ---- the movement
func keys() -> Array: return [] if clip.size() else file.data.motion.keys if file.data.has("motion") else []
func length() -> float: return float(clip.length) if clip.size() else float(file.data.motion.length) if file.data.has("motion") else 2.0
func key_here() -> int:
	for i in keys().size(): if absf(keys()[i].t - now) < 0.026: return i
	return -1
func _keep_keys(ks: Array, more := {}, name := "keys") -> void: var m: Dictionary = file.data.motion.duplicate(true); m.keys = ks; more.motion = m; file.put_many(more, name)
func set_key() -> void:
	leave(); stop(); now = snappedf(now, 0.05); if file.data.motion.loop and now > length() - 0.03: now = 0.0      # in a loop the end is the beginning
	var ks: Array = keys().duplicate(true); var k := key_here()
	if k >= 0: ks[k].pose = pose().duplicate()
	else: ks.append({t = now, pose = pose().duplicate()}); ks.sort_custom(func(x, y): return x.t < y.t)
	_keep_keys(ks)
func drop_key() -> void: var k := key_here(); if k >= 0: var ks: Array = keys().duplicate(true); ks.remove_at(k); _keep_keys(ks)
func move_key(i: int, t: float) -> int:
	var ks: Array = keys().duplicate(true); var k: Dictionary = ks[i]; if ks.any(func(q): return q != k and absf(q.t - t) < 0.04): return i
	k.t = t; ks.sort_custom(func(x, y): return x.t < y.t); now = t; _keep_keys(ks, {}, "move key"); return ks.find(k)
func set_length(v: float) -> void:
	if clip.size(): side.refresh(); return
	var m: Dictionary = file.data.motion.duplicate(true); var f: float = v / m.length
	for k in m.keys: k.t = snappedf(k.t * f, 0.01)
	now *= f; m.length = v; file.put("motion", m)
func looping() -> bool: return clip.loop if clip.size() else file.data.motion.loop
func set_loop(on: bool) -> void:
	if clip.size(): clip.loop = on; return
	var m: Dictionary = file.data.motion.duplicate(true); m.loop = on; file.put("motion", m)
## Show a movement that the body does with its own muscles. The helper works it out the first time, which takes a while.
func perform(n: String) -> void:
	leave(); stop(); note("Working out \"%s\" for this body. About 20 seconds the first time..." % n.to_lower(), 1e9); helper.ask({do = "clip", name = n}, func(r: Dictionary) -> void:
		note_for = 0.0
		if not r.ok: note(str(r.why), 8.0); return
		stop(); clip = r; clip.name = n; frames = r.frames; fps = r.fps; worst = r.worst; baked = true; frame_worst = []; now = 0.0; buttons.length.editable = false
		for f in frames: frame_worst.append(f.loads.joints.values().reduce(func(u, j): return maxf(u, j.use if absf(j.need) > 1.0 else 0.0), 0.0))
		if not r.stands: note(r.about, 6.0)
		play(); strip.queue_redraw())
## Back to the body file's own pose and movement.
func leave() -> void:
	if clip.is_empty(): return
	stop(); clip = {}; frames = []; frame_worst = []; worst = []; fps = 30.0; baked = false; bake_in = 0.4; now = 0.0; buttons.length.editable = true; ground.set_shader_parameter("gone", Vector2.ZERO); strip.queue_redraw(); _pose()
func _moment() -> void:
	_put(frames[clampi(int(now * fps + 0.01), 0, frames.size() - 1)])
	if clip.size(): ground.set_shader_parameter("gone", Vector2(clip.go[0], clip.go[1]) * travel)
var travel := 0.0
func _bake() -> void:
	if clip.size(): return
	if keys().size() < 2: frames = []; frame_worst = []; worst = []; strip.queue_redraw(); return
	helper.ask({do = "bake", motion = file.data.motion}, func(r: Dictionary) -> void:
		if clip.size(): return
		if not r.ok: note(str(r.why), 6.0); return
		frames = r.frames; worst = r.worst; baked = true; frame_worst = []
		for f in frames: frame_worst.append(-1.0 if f.loads.off > 0.03 else f.loads.joints.values().reduce(func(u, j): return maxf(u, j.use if absf(j.need) > 1.0 else 0.0), 0.0))
		strip.queue_redraw(); side.refresh())
## Stand at a moment of the movement; its pose becomes the one you are working on.
func go_to(t: float) -> void:
	stop(); now = t; strip.queue_redraw(); if clip.size(): travel = now; _moment(); side.refresh(); return
	if keys().is_empty(): return
	var k := key_here()
	if k >= 0: file.data.pose = keys()[k].pose.duplicate(); now = keys()[k].t
	else: file.data.pose = _between(now)
	_pose()
func _between(t: float) -> Dictionary:
	     # the same curve as in brain.py
	var ks: Array = keys().duplicate(); var n := ks.size(); if n == 1: return ks[0].pose.duplicate()
	if file.data.motion.loop: ks = [{t = ks[-1].t - length(), pose = ks[-1].pose}] + ks + [{t = ks[0].t + length(), pose = ks[0].pose}]
	var i := 0; while i < ks.size() - 2 and ks[i + 1].t <= t: i += 1
	var u := clampf((t - ks[i].t) / maxf(1e-6, ks[i + 1].t - ks[i].t), 0.0, 1.0); u = u * u * (3.0 - 2.0 * u); var p := {}
	for j in ks[i].pose: p[j] = snappedf(lerpf(ks[i].pose[j], ks[i + 1].pose.get(j, 0.0), u), 0.1)
	for j in ks[i + 1].pose: if not p.has(j): p[j] = snappedf(ks[i + 1].pose[j] * u, 0.1)
	return p
func play() -> void:
	if playing: go_to(now); return
	if clip.size(): playing = true; buttons.play.text = "Pause"; if now >= length() - 0.02: now = 0.0
	if playing: return
	if keys().size() < 2: note("A movement needs at least two keys"); return
	if not baked: _bake(); bake_in = -1.0
	playing = true; buttons.play.text = "Pause"
func stop() -> void:
	if playing: playing = false; buttons.play.text = "Play"

func _process(dt: float) -> void:
	note_for -= dt; say.visible = note_for > 0.0; if not ready_ok: return
	file.step(dt); helper.step(); if not helper.alive and not helper.why.begins_with("The helper stopped"): helper.why = "The helper stopped. lab/out/brain.log says why. Close the Lab and start it again."; note(helper.why, 1e9)
	if file.broken: note("The body file has a slip in it, so I am waiting for a good version", 0.5)
	if bake_in >= 0.0: bake_in -= dt; if bake_in < 0.0: _bake()
	if playing and baked and frames.size():
		now += dt * rate; travel += dt * rate; if now >= length(): now = fmod(now, length()) if looping() else length()
		_moment(); strip.queue_redraw(); if now >= length(): stop()
		side.refresh()
	_asked()

# ---- mouse and keys
func _aim() -> void: var d := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)); cam.look_at_from_position(look + d * dist, look, Vector3.UP if absf(pitch) < 1.5 else Vector3.BACK); var px := dist * tan(deg_to_rad(cam.fov * 0.5)) * 2.0 / maxf(1.0, get_viewport().get_visible_rect().size.y); cam.h_offset = 165.0 * px; cam.v_offset = -50.0 * px; over.queue_redraw()      # the middle of what the panels leave free
func view(n: String) -> void: var v: Array = {front = [0.0, 0.03], quarter = [-0.6, 0.12], side = [-PI / 2, 0.03], back = [PI, 0.03], top = [0.0, 1.55]}.get(n, [-0.6, 0.12]); yaw = v[0]; pitch = v[1]; _aim()
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: dist = maxf(0.5, dist * 0.9); _aim()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: dist = minf(9.0, dist * 1.1); _aim()
		elif e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			pressed_at = e.position; dragged = false; hand = over.near(e.position) if show_marks else ""; get_viewport().gui_release_focus()
			if hand != "": choose(hand); hand_far = -(cam.global_transform.affine_inverse() * joint_at(group())).z
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if not dragged and hand == "": _pick(e.position)
			hand = ""
	elif e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_RIGHT: yaw -= e.relative.x * 0.007; pitch = clampf(pitch + e.relative.y * 0.006, -1.2, 1.55); _aim()
		elif e.button_mask & MOUSE_BUTTON_MASK_MIDDLE: look += (-cam.global_basis.x * e.relative.x + cam.global_basis.y * e.relative.y) * dist * 0.0009; _aim()
		elif e.button_mask & MOUSE_BUTTON_MASK_LEFT and hand != "":
			if e.position.distance_to(pressed_at) > 4.0: dragged = true
			if dragged: _pull(e.position)
		else: var h := over.near(e.position) if show_marks else ""; if h != over.hover: over.hover = h; over.queue_redraw()
	elif e is InputEventKey and e.pressed:
		if e.ctrl_pressed and e.keycode == KEY_Z:
			stop()
			if e.shift_pressed: file.redo()
			else: file.undo()
		elif e.ctrl_pressed and e.keycode == KEY_Y: stop(); file.redo()
		elif e.echo: return
		match e.keycode:
			KEY_SPACE: play()
			KEY_K: set_key()
			KEY_DELETE: drop_key()
			KEY_1: view("front")
			KEY_2: view("quarter")
			KEY_3: view("side")
			KEY_4: view("back")
			KEY_5: view("top")
func _pull(m: Vector2) -> void:
	stop(); var to := cam.project_position(m, hand_far); var was := shown_pose().duplicate(); var id := hand
	helper.ask({do = "pull", pose = was, bone = group(id).bone, to = [to.x, to.y, to.z], both = both}, func(r: Dictionary) -> void:
		if not r.ok: note(str(r.why)); return
		var d := {}
		for j in r.pose: if r.pose[j] != was.get(j): d[j] = r.pose[j]
		if d.size(): var b := both; both = false; _write_pose(d, "pull " + id); both = b)
func _pick(m: Vector2) -> void:
	if not figure.flesh.visible: return
	var o := cam.project_ray_origin(m); var d := cam.project_ray_normal(m)
	helper.ask({do = "pick", pose = shown_pose(), from = [o.x, o.y, o.z], dir = [d.x, d.y, d.z], peel = figure.peel}, func(r: Dictionary) -> void: if r.ok and int(r.part) >= 0: part = int(r.part); side.fill())

# ---- the window
func note(t: String, secs := 3.0) -> void: say.text = t; note_for = secs
func _button(p: Node, t: String, f: Callable, tip := "") -> Button: var b := Button.new(); b.text = t; b.tooltip_text = tip; b.focus_mode = Control.FOCUS_NONE; b.pressed.connect(f); p.add_child(b); return b
func _tick(p: Node, t: String, on: bool, f: Callable, tip := "") -> CheckBox: var b := CheckBox.new(); b.text = t; b.button_pressed = on; b.tooltip_text = tip; b.focus_mode = Control.FOCUS_NONE; b.toggled.connect(f); p.add_child(b); return b
func _screen() -> void:
	var layer := CanvasLayer.new(); add_child(layer); var root := Control.new(); root.theme = UiKit.theme().duplicate(); root.theme.default_font_size = 15; root.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(root); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for c in ["Button", "CheckBox", "OptionButton"]: for s in ["normal", "hover", "pressed", "disabled"]: _slim(root.theme, s, c)
	over.lab = self; over.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(over); over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var top := HBoxContainer.new(); top.position = Vector2(14, 12); top.add_theme_constant_override("separation", 6); root.add_child(top)
	_tick(top, "Muscles", true, func(on): figure.flesh.visible = on; figure.paint(); figure.eyes.visible = on); _tick(top, "Bones", true, func(on): figure.hard.visible = on); buttons.shell = _tick(top, "Shell", true, func(on): figure.shell.visible = on); buttons.shell.visible = false; _tick(top, "Joints", true, func(on): show_marks = on; over.queue_redraw()); _tick(top, "Effort", true, func(on): figure.effort = on; figure.paint(), "Muscles glow with how hard they work to hold this pose")
	var pl := Label.new(); pl.text = "Peel"; top.add_child(pl); var ps := HSlider.new(); ps.min_value = 1; ps.max_value = 6; ps.custom_minimum_size = Vector2(90, 0); ps.size_flags_vertical = Control.SIZE_SHRINK_CENTER; ps.focus_mode = Control.FOCUS_NONE; ps.tooltip_text = "Take muscles off layer by layer, outermost first"; ps.value_changed.connect(func(v): figure.peel = int(v); figure.paint()); top.add_child(ps); buttons.peel = ps
	for n in ["Front", "Quarter", "Side", "Back", "Top"]: _button(top, n, view.bind(n.to_lower()))
	say.position = Vector2(18, 56); say.add_theme_font_size_override("font_size", 17); say.add_theme_color_override("font_color", Color(1.0, 0.85, 0.6)); root.add_child(say)
	var right := PanelContainer.new(); root.add_child(right); right.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE); right.offset_left = -330; right.offset_bottom = -112; var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; right.add_child(sc); side.lab = self; side.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var mg := MarginContainer.new(); mg.add_theme_constant_override("margin_right", 12); mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(mg); mg.add_child(side)
	var low := PanelContainer.new(); root.add_child(low); low.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); low.offset_top = -112; var v := VBoxContainer.new(); low.add_child(v); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); v.add_child(h)
	buttons.play = _button(h, "Play", play, "Space"); _button(h, "Set key", set_key, "K: keep this pose at this moment"); _button(h, "Remove key", drop_key, "Delete")
	var ln := SpinBox.new(); ln.min_value = 0.2; ln.max_value = 20; ln.step = 0.1; ln.suffix = "s long"; ln.custom_minimum_size = Vector2(132, 0); ln.value_changed.connect(func(x): if not side.filling and absf(x - length()) > 0.001: set_length(x)); h.add_child(ln); buttons.length = ln; buttons.loop = _tick(h, "Loop", true, func(on): if on != looping(): set_loop(on)); _tick(h, "Slow", false, func(on): rate = 0.25 if on else 1.0, "A quarter of the speed"); buttons.moves = HBoxContainer.new(); buttons.moves.add_theme_constant_override("separation", 6); h.add_child(buttons.moves)
	buttons.worst = Label.new(); buttons.worst.size_flags_horizontal = Control.SIZE_EXPAND_FILL; buttons.worst.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; buttons.worst.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; h.add_child(buttons.worst); strip.lab = self; v.add_child(strip)
func _slim(t: Theme, s: String, c: String) -> void:
	var b: StyleBoxFlat = t.get_stylebox(s, c).duplicate(); b.content_margin_top = 4; b.content_margin_bottom = 4; b.content_margin_left = 9; b.content_margin_right = 9; t.set_stylebox(s, c, b)
	if c == "CheckBox": b.bg_color.a = 0.0
func _room() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.050, 0.056, 0.064); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.66, 0.74, 0.85); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.ssao_enabled = true; e.ssao_radius = 0.25; e.ssao_intensity = 2.0; we.environment = e; add_child(we)
	for l in [[Vector3(-3.0, 4.0, 4.0), Color(1.0, 0.88, 0.74), 9.0], [Vector3(4.0, 3.0, 2.5), Color(0.6, 0.75, 1.0), 5.0], [Vector3(1.5, 3.5, -4.0), Color(0.8, 0.9, 1.0), 9.0]]: var s := SpotLight3D.new(); add_child(s); s.look_at_from_position(l[0], Vector3(0, 0.9, 0)); s.light_color = l[1]; s.light_energy = l[2]; s.spot_range = 14; s.spot_angle = 36; s.shadow_enabled = l[2] > 6.0
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; var fm := ground; fm.shader = Shader.new(); fm.shader.code = "shader_type spatial; varying vec3 w; uniform vec2 gone; void vertex() { w = VERTEX; } void fragment() { vec2 g = abs(fract((w.xz + gone) * 2.0) - 0.5); vec2 f = fwidth(w.xz * 2.0); float l = max(smoothstep(0.5 - f.x * 1.5, 0.5, g.x), smoothstep(0.5 - f.y * 1.5, 0.5, g.y)); float far = smoothstep(9.0, 2.0, length(w.xz)); ALBEDO = mix(vec3(0.045), vec3(0.12), l * far); ROUGHNESS = 0.9; SPECULAR = 0.15; }"; fl.material_override = fm; add_child(fl)

# ---- Claude looking over your shoulder: lab/ask.py leaves a request, this answers it and takes the request away
var _look_at := 0.0
func _asked() -> void:
	_look_at -= get_process_delta_time(); if _look_at > 0.0 or helper.busy(): return
	_look_at = 0.2; var p := home.path_join("out/ask.json"); if not FileAccess.file_exists(p): return
	var q: Variant = JSON.parse_string(FileAccess.get_file_as_string(p)); if not q is Dictionary: return
	DirAccess.remove_absolute(p); if q.has("view"): view(q.view)
	if q.has("joint"): choose(q.joint, q.get("angle", ""))
	if q.has("part"): part = int(q.part); side.fill()
	if q.has("peel"): buttons.peel.value = q.peel
	if q.has("zoom"): dist = q.zoom; _aim()
	if q.has("turn"): yaw = deg_to_rad(q.turn[0]); pitch = deg_to_rad(q.turn[1]); _aim()
	if q.has("look"): look = Vector3(q.look[0], q.look[1], q.look[2]); _aim()
	for w: String in ["flesh", "hard", "shell"]: if q.has(w): figure.get(w).visible = q[w]
	if q.has("dots"): show_marks = q.dots; over.queue_redraw()
	if q.has("start"): take_pose(poses[q.start], "pose")
	if q.has("move"):
		perform(q.move)
		while helper.busy(): await get_tree().process_frame
		if not q.get("play", false): stop()
	if q.has("film"):
		for i in int(q.film[0]):      # [how many, first moment, seconds between]
			go_to(q.film[1] + i * q.film[2])
			for k in 2: await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(home.path_join("out/film_%s_%02d.png" % [q.get("name", "view"), i]))
	if q.has("time"): go_to(q.time)
	if q.has("click"): for down in [true, false]: var c := InputEventMouseButton.new(); c.button_index = MOUSE_BUTTON_LEFT; c.pressed = down; c.position = Vector2(q.click[0], q.click[1]); _unhandled_input(c)
	if q.has("drag"): await _drag(q.drag)
	match q.get("press", ""):
		"undo": file.undo()
		"redo": file.redo()
		"balance": settle()
		"key": set_key()
	if q.get("play", false) and not playing: play()
	for i in 6: await get_tree().process_frame
	while helper.busy(): await get_tree().process_frame
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.save_png(home.path_join("out/%s.png" % q.get("name", "view")))
	var f := FileAccess.open(home.path_join("out/state.json"), FileAccess.WRITE); f.store_string(JSON.stringify({body = file.path.get_file(), pose = pose(), chosen = chosen, angle = angle, part = part_name(part) if part >= 0 else "", mass = mass, loads = loads, worst = worst, now = now, camera = {yaw = yaw, pitch = pitch, dist = dist}, note = say.text if say.visible else ""}, "\t")); f.close()
func _drag(d: Array) -> void:
	     # [x0, y0, x1, y1], as a mouse would
	var a := Vector2(d[0], d[1]); var b := Vector2(d[2], d[3]); var c := InputEventMouseButton.new(); c.button_index = MOUSE_BUTTON_LEFT; c.pressed = true; c.position = a; _unhandled_input(c)
	for i in 10: var m := InputEventMouseMotion.new(); m.button_mask = MOUSE_BUTTON_MASK_LEFT; m.position = a.lerp(b, (i + 1) / 10.0); _unhandled_input(m); await get_tree().process_frame
	c = c.duplicate(); c.pressed = false; c.position = b; _unhandled_input(c)
