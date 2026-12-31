class_name AimLog extends RefCounted
## Records how you play, to give the stand-in player (Gunner) your hand and your habits. Nothing leaves this PC: lines go to ../coach/aim.jsonl, only when
## that folder is there (a developer's copy, never a released game).
##   shot   gun, rounds left, where the aim was off each part of whoever was nearest to it, whether that hit, how long since the last shot and the last enemy
##   new    somebody comes into view: how far off the aim was;   down / up   you duck, and why;   load   you reload, with how many left
## learn() turns the lines into Gunner's numbers. Which part you were going for is worked out, not assumed: see _parts().
var g: Node; var f: FileAccess; var t := 0.0; var seen := {}; var last_shot := -9.0; var last_on := 0; var was_down := false; var was_loading := false; var turned := 0.0; var was := Vector2.ZERO; var hit := ""; var shot := {}; var checked := 0.0

func _init(stage: Node, path := "") -> void:
	g = stage
	if path == "":
		var dir := ProjectSettings.globalize_path("res://").path_join("../coach"); if OS.has_feature("template") or DisplayServer.get_name() == "headless" or not DirAccess.dir_exists_absolute(dir): return
	var p := path if path != "" else file(); f = FileAccess.open(p, FileAccess.READ_WRITE if FileAccess.file_exists(p) else FileAccess.WRITE)
	if f: f.seek_end(); _line({e = "start", at = Time.get_datetime_string_from_system()})
static func file() -> String: return ProjectSettings.globalize_path("res://").path_join("../coach/aim.jsonl")
func _line(q: Dictionary) -> void: if f: f.store_line(JSON.stringify(q)); f.flush()
func _view() -> Vector2: return Vector2(g.face_yaw, g.face_pitch + g.climb * 0.012)
static func _deg(v: Vector2) -> Array: return [snappedf(rad_to_deg(v.x), 0.01), snappedf(rad_to_deg(v.y), 0.01)]

func step(dt: float) -> void:
	if f == null: return
	t += dt; if not shot.is_empty(): shot.hit = hit; _line(shot); shot = {}
	var v := _view(); turned += Targets.from(was, v).length(); was = v; var threat := 0.0; var gun := 0.0; var near := 9.0
	if t > checked:
		checked = t + 0.05
		for d: DemonView in g.demons:
			if d.dead or not d.visible: seen.erase(d); continue
			if seen.has(d): continue
			var at := d.to_global(d.body.bone_middle(d.head_bone)); var off := Targets.from(v, Targets.bearing(g.eye, at)); if absf(off.x) > 0.75 or absf(off.y) > 0.5 or not g._wall(g.eye, (at - g.eye).normalized(), at.distance_to(g.eye) - 0.1).is_empty(): continue
			seen[d] = t; _line({e = "new", t = snappedf(t, 0.01), who = d.get_instance_id() % 100000, kind = Targets.kind(d), far = snappedf(at.distance_to(g.eye), 0.01), off = _deg(off), others = g.demons.filter(func(o): return not o.dead and o != d).size()})
	if g.ducking != was_down or (g.reloading > 0.0) != was_loading:
		for d: DemonView in g.demons: if not d.dead: near = minf(near, d.fighter.distance(Vector3(g.eye.x, 0, g.eye.z))); if d.fighter.weapon == "gun": gun = maxf(gun, d.mind.threat)
		else: threat = maxf(threat, d.mind.threat)
		var q := {t = snappedf(t, 0.01), left = g.left[g.tool], gun = g.tool, near = snappedf(near, 0.01), aimed_at = snappedf(gun, 0.01), threat = snappedf(threat, 0.01), loading = g.reloading > 0.0}
		if g.ducking != was_down: was_down = g.ducking; q.e = "down" if was_down else "up"; _line(q)
		if (g.reloading > 0.0) != was_loading: was_loading = g.reloading > 0.0; if was_loading: q.e = "load"; _line(q)

## Call as the trigger is pulled, before the bullet flies.
func fired() -> void:
	if f == null: return
	var v := _view(); var best: DemonView = null; var close := 0.5; var all := {}
	for d: DemonView in g.demons:
		if not d.visible or d.dead and t - g.gone_at.get(d, 0.0) > 1.0 and d.dead and g.clock - g.gone_at.get(d, 0.0) > 0.8: continue
		var parts := Targets.of(d); for p in parts: for at in parts[p]: var a := Targets.from(v, Targets.bearing(g.eye, at)).length(); if a < close: close = a; best = d; all = parts
	if best == null: return
	var off := {}; for p in all: off[p] = Array(all[p]).map(func(at): return _deg(Targets.from(v, Targets.bearing(g.eye, at))))
	var id := best.get_instance_id() % 100000; hit = ""; shot = {e = "shot", t = snappedf(t, 0.01), gun = g.tool, left = g.left[g.tool], who = id, kind = Targets.kind(best), far = snappedf(best.fighter.distance(Vector3(g.eye.x, 0, g.eye.z)), 0.01), armed = best.fighter.weapon == "gun", low = best.body.is_limp() or best.body.crawl_state().doing != "off", first = id != last_on, gap = snappedf(t - last_shot, 0.01), since = snappedf(t - seen.get(best, t), 0.01), turned = snappedf(rad_to_deg(turned), 0.1), off = off}
	last_shot = t; last_on = id; turned = 0.0
func landed(d: DemonView, h: Dictionary) -> void:
	if hit != "" or h.get("bone", -1) < 0: return
	hit = String(d.body.bones()[h.bone].n)

# ---- from shots to a player

static func player() -> Dictionary:
	var p := file().get_base_dir().path_join("player.json"); if OS.has_environment("PLAYER"): p = OS.get_environment("PLAYER")
	if FileAccess.file_exists(file()) and not OS.has_environment("PLAYER"): var q := learn(file()); if q.size(): _save(p, q); return q
	if not FileAccess.file_exists(p): return {}
	var r = JSON.parse_string(FileAccess.get_file_as_string(p)); return r if r is Dictionary else {}
static func _save(p: String, q: Dictionary) -> void: var o := FileAccess.open(p, FileAccess.WRITE); if o: o.store_string(JSON.stringify(q, "  "))
static func _mid(a: Array, u := 0.5) -> float: a.sort(); return a[clampi(int(u * a.size()), 0, a.size() - 1)] if a.size() else 0.0

const ENOUGH := 60      # shots at somebody; with fewer it stays with the usual numbers
static func learn(path: String) -> Dictionary:
	var shots := []; var news := {}; var ducks := []; var loads := []; var from := {}
	var o := FileAccess.open(path, FileAccess.READ); if o == null: return {}
	var round_ := 0
	while not o.eof_reached():
		var l := o.get_line(); if l == "": continue
		var q = JSON.parse_string(l); if not q is Dictionary: continue
		match q.e:
			"start": round_ += 1
			"new": from[[round_, int(q.who)]] = q
			"shot": q.n = round_; shots.append(q)
			"down": ducks.append(q)
			"load": loads.append(q)
	if shots.size() < ENOUGH: return {}
	var me: Dictionary = Gunner.USUAL.duplicate(true); me.shots = shots.size(); _parts(shots, me); _pace(shots, from, me)
	var under: Array = loads.filter(func(q): return q.near < 6.0); if under.size() >= 5: me.duck_load = float(under.filter(func(q): return ducks.any(func(d): return absf(d.t - q.t) < 0.6)).size()) / under.size()
	var early: Array = loads.filter(func(q): return q.left > 0 and q.near > 8.0).map(func(q): return float(q.left) / Guns.ALL[int(q.gun)].rounds); if early.size() >= 4: me.top_up = _mid(early, 0.7)
	return me

## Which part each shot was meant for, and how far off the hand is. Nobody can see that directly: a shot over the shoulder may have been meant for the head
## or for the arm. So both are found together: given how unsteady the hand is, how likely was each part meant; given that, how unsteady is the hand; and round again.
static func _parts(shots: Array, me: Dictionary) -> void:
	var odds: Dictionary = me.parts.duplicate(true); var off: float = me.off + 0.2; var kinds := ["head", "chest", "belly", "arm", "leg"]
	for turn in 30:
		var sum := 0.0; var all := 0.0; var count := {}
		for c in odds: count[c] = {}; for k in kinds: count[c][k] = 4.0 * Gunner.USUAL.parts[c][k]      # a few shots' worth of the usual, for the cases you have hardly met
		for q in shots:
			var c := Targets.case_(q.far, q.armed, q.low); var like := {}; var whole := 0.0; var err := {}; var alone := {}; for p: String in q.off: var k0 := p.get_slice("_", 0).trim_suffix("2"); alone[k0] = alone.get(k0, 0) + 1
			for p: String in q.off:
				var k := p.get_slice("_", 0).trim_suffix("2"); var s := 0.0; var e := 0.0
				for a in q.off[p]: var r2: float = a[0] * a[0] + a[1] * a[1]; var v := exp(-r2 / (2.0 * off * off)) / (off * off); s += v; e += v * r2
				like[p] = odds[c][k] / alone[k] * s / q.off[p].size(); err[p] = e / s if s > 1e-30 else 0.0; whole += like[p]
			var stray := 0.02 * 0.02; whole += stray      # a shot at nothing in particular
			for p: String in like: var w: float = like[p] / whole; count[c][p.get_slice("_", 0).trim_suffix("2")] += w; sum += w * err[p]; all += w
		if all > 0.0: off = clampf(sqrt(sum / (2.0 * all)), 0.1, 4.0)
		for c in odds: var n := 0.0; for k in kinds: n += count[c][k]
		for c in odds: var n: float = kinds.reduce(func(x, k): return x + count[c][k], 0.0); for k in kinds: odds[c][k] = count[c][k] / n
	me.parts = odds; me.aim = off; me.off = clampf(off * 0.55, 0.1, 3.0)      # a shot is further off than the hand is unsteady: the target has moved, the gun has kicked. Two stand-ins of 0.45 and 0.8 degrees were recorded at 0.82 and 1.46

static func _pace(shots: Array, from: Dictionary, me: Dictionary) -> void:
	for k in Guns.ALL.size():
		var gaps := shots.filter(func(q): return int(q.gun) == k and not q.first and q.gap < 2.5 and q.turned < 6.0).map(func(q): return q.gap)
		if gaps.size() >= 12 and Guns.ALL[k].rate == 0.0: me.gap[k] = clampf(_mid(gaps) * 0.83, 0.12, 2.0); me.jitter = clampf(0.5 * log(maxf(1.05, _mid(gaps, 0.84) / maxf(0.05, _mid(gaps, 0.16)))), 0.08, 0.7)
	# from seeing somebody new, with nobody else about, to the first shot at them: a wait, and then a move that takes longer the further and smaller it is
	var xs := []; var ys := []; var done := {}
	for q in shots:
		var id := [q.n, int(q.who)]; if done.has(id) or not from.has(id): continue
		done[id] = true; var n: Dictionary = from[id]; if n.others > 0 or q.t - n.t > 2.5: continue
		var a := Vector2(n.off[0], n.off[1]).length(); var w := 2.0 * rad_to_deg(atan(0.1 / maxf(0.5, n.far))); xs.append(log(1.0 + a / w) / log(2.0)); ys.append(q.t - n.t)
	if xs.size() < 12: return
	var mx: float = xs.reduce(func(x, y): return x + y, 0.0) / xs.size(); var my: float = _mid(ys.duplicate()); var sxy := 0.0; var sxx := 0.0
	for i in xs.size(): sxy += (xs[i] - mx) * (ys[i] - my); sxx += pow(xs[i] - mx, 2.0)
	var b := clampf((sxy + 0.11 * 4.0) / (sxx + 4.0), 0.03, 0.4); var wait := clampf(my - b * mx, 0.2, 1.4)
	me.reach = [0.08, b]; me.react = clampf((wait - 0.08) * 0.6, 0.15, 0.6); me.choose = clampf((wait - 0.08) * 0.4, 0.05, 0.6)
