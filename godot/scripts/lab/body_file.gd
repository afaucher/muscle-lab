extends RefCounted
## The body being designed: one JSON file that the Lab and Claude both edit. A change made elsewhere is picked up within a moment; what you change
## here is saved shortly after, on top of whatever is in the file by then. "mine" lists what was set by hand, so that nobody else changes it.
signal changed(what: String)      # "outside", "here", "undo"
var path := ""; var data := {}; var on_disk := ""; var pending := {}; var save_in := -1.0; var look_in := 0.0; var past: Array[String] = []; var future: Array[String] = []; var last := ""; var last_at := 0; var broken := false

func open(p: String) -> bool:
	path = p; on_disk = FileAccess.get_file_as_string(p); var d: Variant = JSON.parse_string(on_disk)
	if d is Dictionary: data = _whole(d)
	return d is Dictionary
static func _whole(d: Dictionary) -> Dictionary:
	for k in ["size", "limits", "pose"]: if not d.get(k) is Dictionary: d[k] = {}
	if not d.get("motion") is Dictionary: d.motion = {}
	d.motion.merge({length = 2.0, loop = true, keys = []}); if not d.get("mine") is Array: d.mine = []
	return d
## where: "pose/knee_angle_r", "size/femur_r", "motion". A null takes it out. by_hand: remember that you set this.
func put(where: String, value: Variant, by_hand := true) -> void:
	if where != last or Time.get_ticks_msec() - last_at > 900: _remember()      # one drag is one step back
	last = where; last_at = Time.get_ticks_msec(); _assign(data, where, value); pending[where] = value
	if by_hand and value != null and not data.mine.has(where): data.mine.append(where)
	if value == null: data.mine.erase(where)
	save_in = 0.35; changed.emit("here")
func put_many(d: Dictionary, name: String) -> void:
	if name != last or Time.get_ticks_msec() - last_at > 900: _remember()
	last = name; last_at = Time.get_ticks_msec()
	for w: String in d: _mark(w, d[w])
	save_in = 0.35; changed.emit("here")
func _mark(w: String, v: Variant) -> void:
	_assign(data, w, v); pending[w] = v
	if v != null and not data.mine.has(w): data.mine.append(w)
static func _assign(d: Dictionary, where: String, v: Variant) -> void:
	var a := where.split("/"); if a.size() == 2: d = d[a[0]]
	if v == null: d.erase(a[-1])
	else: d[a[-1]] = v
func _remember() -> void: past.append(JSON.stringify(data)); future.clear(); if past.size() > 200: past.pop_front()
func undo() -> void: _step(past, future)
func redo() -> void: _step(future, past)
func _step(from: Array[String], to: Array[String]) -> void:
	if from.is_empty(): return
	to.append(JSON.stringify(data)); data = _whole(JSON.parse_string(from.pop_back())); pending = {"": true}; last = ""; save_in = 0.1; changed.emit("undo")
func step(dt: float) -> void:
	look_in -= dt; if look_in <= 0.0: look_in = 0.25; _look()
	if save_in >= 0.0: save_in -= dt; if save_in < 0.0: save()
func _look() -> void:
	var t := FileAccess.get_file_as_string(path); if t == on_disk or t == "": return
	var d: Variant = JSON.parse_string(t) if t.strip_edges().ends_with("}") else null; broken = not d is Dictionary; if broken: return      # half written, or a slip: wait for a good one
	_remember(); on_disk = t; data = _whole(d)
	if pending.has(""): pending.clear()
	for w: String in pending: _mark(w, pending[w])
	last = ""; changed.emit("outside")
func save() -> void:
	if not pending.has(""): _look()
	if broken: save_in = 0.5; return
	pending.clear(); save_in = -1.0; var t := JSON.stringify(data, "\t", false) + "\n"; if t == on_disk: return
	var f := FileAccess.open(path, FileAccess.WRITE); if f: f.store_string(t); f.close(); on_disk = t
