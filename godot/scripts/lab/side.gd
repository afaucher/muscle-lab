extends VBoxContainer
## The panel on the right: what is chosen (a joint or a muscle), the few numbers that matter about it, and what the pose costs the body as a whole.
var lab: Node; var rows := {}; var top := VBoxContainer.new(); var hard := VBoxContainer.new(); var state := Label.new(); var filling := false
const DIM := Color(0.68, 0.72, 0.76)

func _label(p: Node, t: String, size := 15, col := Color(0.93, 0.93, 0.9)) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.add_child(l); return l
func _slider(p: Node, lo: float, hi: float, step: float, v: float, f: Callable) -> HSlider:
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = v; s.focus_mode = Control.FOCUS_NONE; s.custom_minimum_size = Vector2(0, 20); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(x: float) -> void: if not filling: f.call(x))
	p.add_child(s); return s
func _row() -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); top.add_child(h); return h

func _ready() -> void:
	add_theme_constant_override("separation", 8); add_child(top); add_child(HSeparator.new()); _label(self, "Whole body", 17); add_child(state); state.add_theme_color_override("font_color", DIM); state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); add_child(h)
	var pick := OptionButton.new(); pick.name = "Poses"; pick.focus_mode = Control.FOCUS_NONE; h.add_child(pick); pick.item_selected.connect(func(i: int) -> void:
		if i > 0: lab.take_pose(lab.poses[pick.get_item_text(i)], "pose")
		pick.select(0))
	rows.poses = pick; lab._button(h, "Balance", lab.settle, "Feet flat, weight well inside them. Moves the ankles and the lean of the body, and the hips and back when the ankles run out")
	var u := HBoxContainer.new(); u.add_theme_constant_override("separation", 6); add_child(u); lab._button(u, "Undo", func() -> void: lab.stop(); lab.file.undo(), "Ctrl+Z"); lab._button(u, "Redo", func() -> void: lab.stop(); lab.file.redo(), "Ctrl+Y")
	lab._button(u, "Shoot at it", _range, "Opens the test range in a window of its own: live physics, guns, breaking bones. It always uses the game's own body, not the one designed here")
	lab._tick(self, "Both sides together", true, func(on: bool) -> void: lab.both = on)
	add_child(HSeparator.new()); _label(self, "Working hardest now", 17); add_child(hard)
func _range() -> void: OS.create_process(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://"), "res://scenes/range.tscn"])

func fill() -> void:
	for c in top.get_children(): top.remove_child(c); c.queue_free()
	for k in rows.keys(): if k != "poses": rows.erase(k)
	if rows.poses.item_count == 0 and lab.poses.size():
		rows.poses.add_item("Start from a pose")
		for n in lab.poses: rows.poses.add_item(n)
	if lab.part >= 0: _muscle()
	else: _joint()
	refresh()

func _muscle() -> void:
	var p: Dictionary = lab.figure.parts[lab.part]; var out: bool = lab.file.data.get("cut", []).any(func(x) -> bool: return int(x) == lab.part)
	_label(top, lab.part_name(lab.part), 20); rows.about = _label(top, "", 15, DIM)
	if p.c.is_empty(): rows.about.text = "Drawn, but it does nothing in the simulation."
	var h := _row(); lab._button(h, "Heal" if out else "Shoot out", func() -> void: lab.cut(lab.part); fill(), "What the body can hold changes at once"); lab._button(h, "Back to the joint", func() -> void: lab.part = -1; fill())
	if lab.file.data.get("cut", []).size(): lab._button(top, "Heal everything", func() -> void: lab.file.put("cut", null); fill())

func _joint() -> void:
	var g: Dictionary = lab.group(); if g.is_empty(): return
	_label(top, g.name, 20)
	for a in g.angles:
		var h := _row(); var b: Button = lab._button(h, a.name, func() -> void: lab.angle = a.joint; lab.over.queue_redraw(); refresh(), "Show this range on the body"); b.toggle_mode = true; b.custom_minimum_size = Vector2(104, 0); b.clip_text = true
		var s := _slider(h, a.lo, a.hi, 0.5, 0.0, func(x: float) -> void: lab.angle = a.joint; lab.turn(a.joint, x)); var v := _label(h, "", 15); v.custom_minimum_size = Vector2(44, 0); v.size_flags_horizontal = Control.SIZE_SHRINK_END; v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; v.autowrap_mode = TextServer.AUTOWRAP_OFF
		var bar := ProgressBar.new(); bar.max_value = 1.0; bar.step = 0.001; bar.show_percentage = false; bar.custom_minimum_size = Vector2(0, 7); top.add_child(bar); var box := StyleBoxFlat.new(); box.set_corner_radius_all(3); bar.add_theme_stylebox_override("fill", box); var back := StyleBoxFlat.new(); back.bg_color = Color(1, 1, 1, 0.08); back.set_corner_radius_all(3); bar.add_theme_stylebox_override("background", back)
		rows[a.joint] = [b, s, v, bar, box, _label(top, "", 13, DIM)]
	_label(top, "Range of the marked angle", 13, DIM); var r := _row(); var a0: Dictionary = lab.angle_info(); rows.lo = _spin(r, a0.get("lo", 0.0)); rows.hi = _spin(r, a0.get("hi", 0.0)); rows.hi.value_changed.connect(func(_x: float) -> void: _limits()); rows.lo.value_changed.connect(func(_x: float) -> void: _limits())
	lab._button(r, "Reset", func() -> void: _both("limits/" + lab.angle, null, true))
	_label(top, "Size from here down", 13, DIM); var q := _row(); rows.size = _slider(q, 0.5, 2.0, 0.01, 1.0, func(x: float) -> void: _both("size/" + lab.group().bone, x, false)); rows.size_v = _label(q, ""); rows.size_v.size_flags_horizontal = Control.SIZE_SHRINK_END; rows.size_v.autowrap_mode = TextServer.AUTOWRAP_OFF
	lab._button(q, "Reset", func() -> void: _both("size/" + lab.group().bone, null, true))
func _spin(p: Node, v: float) -> SpinBox:
	var s := SpinBox.new(); s.min_value = -180; s.max_value = 180; s.step = 1; s.value = v; s.suffix = "°"; p.add_child(s); return s
func _both(where: String, v: Variant, _reset: bool) -> void:
	lab.stop(); lab.file.put(where, v); var o: String = lab.other(where); if o != "": lab.file.last = o; lab.file.last_at = Time.get_ticks_msec(); lab.file.put(o, v)
	lab.file.last = where; refresh()
func _limits() -> void:
	if filling or rows.hi.value <= rows.lo.value: return
	_both("limits/" + lab.angle, [rows.lo.value, rows.hi.value], false)

## New numbers for the same choice.
func refresh() -> void:
	if not is_inside_tree() or lab.joints.is_empty(): return
	filling = true; var L: Dictionary = lab.loads.get("joints", {}); var P: Dictionary = lab.marks
	for j in rows:
		if not rows[j] is Array: continue
		var r: Array = rows[j]; r[0].set_pressed_no_signal(j == lab.angle)
		if P.has(j): r[1].set_value_no_signal(P[j].now); r[2].text = "%d°" % roundi(P[j].now)
		if L.has(j):
			var q: Dictionary = L[j]; var can: float = q.can[1] if q.need > 0 else -q.can[0]; var u: float = q.use if absf(q.need) > 1.0 else 0.0; r[3].value = minf(1.0, u); r[4].bg_color = lab.over.heat(u) if lab.steady() else Color(0.5, 0.52, 0.56)
			r[5].text = "Holds %d of %d Nm" % [roundi(absf(q.need)), roundi(can)] + ("" if u <= 1.0 else ". Too much: it gives way") if absf(q.need) > 1.0 else "Carries almost nothing"
	if rows.has("lo"):
		var a: Dictionary = lab.angle_info(); if a.size() and not rows.lo.get_line_edit().has_focus() and not rows.hi.get_line_edit().has_focus(): rows.lo.value = a.lo; rows.hi.value = a.hi
		var z: float = lab.file.data.size.get(lab.group().bone, 1.0); rows.size.set_value_no_signal(z); rows.size_v.text = "%d%%" % roundi(z * 100.0)
	if lab.part >= 0 and rows.has("about") and not lab.figure.parts[lab.part].c.is_empty(): var i: int = lab.figure.order.map(func(x) -> int: return int(x)).find(lab.part); rows.about.text = "Working at %d%%" % roundi(lab.figure.work[i] / 2.55) if i >= 0 and i < lab.figure.work.size() else ""
	lab.buttons.length.value = lab.length(); filling = false; _whole(); lab.buttons.loop.set_pressed_no_signal(lab.looping())
	lab.buttons.worst.text = "Hardest: %s, %d%% at %.1f s" % [_name(lab.worst[1]).to_lower(), roundi(lab.worst[0] * 100.0), lab.worst[2]] if lab.worst.size() and lab.worst[1] != "" and lab.frames.size() else ("Never in balance if held still" if lab.frames.size() else "")
func _name(joint: String) -> String:
	for g in lab.joints: for a in g.angles: if a.joint == joint: return g.name
	return joint
func _whole() -> void:
	var l: Dictionary = lab.loads; if l.is_empty(): return
	var t := "%d kg. " % roundi(lab.mass)
	if l.push.is_empty() and not l.has("moving"): t += "In the air."
	elif l.has("moving"): t += str(lab.clip.get("about", ""))
	elif l.off > 0.03: t += "Falling over: its weight is %d cm outside what it stands on. Joint loads mean little until it is balanced." % roundi(l.off * 100.0)
	else: t += "Balanced."
	state.text = t; var w := []; var f: Node = lab.figure
	for i in mini(f.order.size(), f.work.size()): if f.work[i] > 12 and f.parts[int(f.order[i])].c.size(): w.append([f.work[i], int(f.order[i])])
	w.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0]); w = w.slice(0, 7)
	while hard.get_child_count() < 7: var b := Button.new(); b.flat = true; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.focus_mode = Control.FOCUS_NONE; b.clip_text = true; hard.add_child(b); b.pressed.connect(func() -> void: lab.part = b.get_meta("part"); fill())
	for i in 7:
		var b: Button = hard.get_child(i); b.visible = i < w.size()
		if b.visible: b.text = "%d%%  %s" % [roundi(w[i][0] / 2.55), lab.part_name(w[i][1])]; b.set_meta("part", w[i][1])
