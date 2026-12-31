class_name Gunner extends RefCounted
## A stand-in for a person at the mouse. It has the same view, the same trigger, the same cover key as you, and a person's limits:
##   it sees everything a quarter of a second late, and only what is in front of it; it needs a moment to choose; its hand gets there in a time that
##   grows with how far and how small the target is, lands a little off, and corrects; the gun kicks; it reloads, ducks, and sometimes does so too late.
## Its numbers are in `me`. The usual ones are a guess at an ordinary player; coach/player.json, learned from your own shots (AimLog.learn), replaces them.
const USUAL := {
	react = 0.25,          # how old what it sees is (s)
	choose = 0.15,         # to settle on somebody else (s)
	reach = [0.10, 0.11],  # time to move onto a target: a + b * log2(1 + how far / how wide) (s)
	off = 0.45,            # how unsteady the hand is (degrees, one standard deviation)
	flick = 0.07,          # and how much more after a big move, as a share of it
	care = 1.0,            # fires when it thinks it is this close: 1 = just on the edge of the part
	gap = [0.38, 0.50, 0.10, 0.95], jitter = 0.25,      # between shots with each gun (s), and how uneven that is
	burst = 6,             # rounds of the machine gun before it lets go
	top_up = 0.4,          # reloads when nobody is about and this little is left
	duck_shot = 0.45, duck_load = 0.35,      # how often it gets down when a gun is on it, and to reload with somebody near
	parts = {far = {head = 0.40, chest = 0.38, belly = 0.06, arm = 0.04, leg = 0.12}, near = {head = 0.55, chest = 0.30, belly = 0.05, arm = 0.05, leg = 0.05}, armed = {head = 0.40, chest = 0.35, belly = 0.05, arm = 0.15, leg = 0.05}, down = {head = 0.70, chest = 0.15, belly = 0.03, arm = 0.10, leg = 0.02}}}
var me := {}; var g: Node; var dice := RandomNumberGenerator.new()
var t := 0.0; var past := []      # what there was to see, oldest first: {t, seen: {demon: {...}}}
var on: DemonView = null; var part := ""; var along := 0.5; var switch_at := 0.0; var think_at := 0.0; var next_shot := 0.0; var shots_on := 0; var rounds := 0
var from_ := Vector2.ZERO; var to_ := Vector2.ZERO; var began := 0.0; var takes := 0.0; var judge := 0.0; var moving := false; var follow := Vector2.ZERO
var wants_down := false; var down_until := 0.0; var warned := {}; var pressed := false; var note := {}

func _init(stage: Node, who := {}) -> void: g = stage; me = USUAL.duplicate(true); me.merge(who, true)
func again(s: int) -> void: dice.seed = s; past.clear(); on = null; part = ""; switch_at = 0.0; think_at = 0.0; next_shot = 0.0; moving = false; wants_down = false; warned.clear(); follow = Vector2.ZERO; down_until = 0.0; _cover(false); _fire(false)

## Call before every frame of the game.
func step(dt: float) -> void:
	t += dt; _look(); var s := _seen(); _mind(s); _hand(s, dt); _finger(s)

func _view() -> Vector2: return Vector2(g.face_yaw, g.face_pitch + g.climb * 0.012)
func _look() -> void:
	var seen := {}; var fast := past.is_empty() or t - float(past[-1].get("full", -9.0)) > 0.06; var row := {t = t, seen = seen}
	for d: DemonView in g.demons:
		if not d.visible: continue
		var parts := Targets.of(d); var far: float = d.fighter.distance(Vector3(g.eye.x, 0, g.eye.z)); var old: Dictionary = past[-1].seen.get(d, {}) if past.size() else {}; var open: Dictionary = old.get("open", {})
		if fast or old.is_empty():
			open = {}
			for p in parts: var line: PackedVector3Array = parts[p]; open[p] = range(line.size()).filter(func(i): return g._wall(g.eye, (line[i] - g.eye).normalized(), line[i].distance_to(g.eye) - 0.08).is_empty())
		seen[d] = {parts = parts, open = open, far = far, threat = d.mind.threat, dead = d.dead, armed = d.fighter.weapon == "gun", low = d.body.is_limp() or d.body.crawl_state().doing != "off", holds = g.held_by == d}
	if fast: row.full = t
	else: row.full = past[-1].full
	past.append(row); while past.size() > 2 and past[1].t < t - me.react - 0.1: past.pop_front()
func _seen() -> Dictionary:
	for i in range(past.size() - 1, -1, -1): if past[i].t <= t - me.react: return past[i].seen
	return {}

## Seen or heard: in view, or so near or so threatening that you know it is there (the red marks at the edge of the screen).
func _knows(q: Dictionary) -> bool:
	if q.threat > 0.05 or q.far < 2.0 or q.holds: return true
	if g._hidden() or not q.open.values().any(func(a): return a.size() > 0): return false
	var a := Targets.from(_view(), Targets.bearing(g.eye, q.parts.chest[2])); return absf(a.x) < 0.75 and absf(a.y) < 0.5

func _mind(s: Dictionary) -> void:
	var near := 9.0; var shot_at := false
	for d in s:
		var q: Dictionary = s[d]; if q.dead: continue
		near = minf(near, q.far)
		if q.armed and q.threat > 0.5:
			if not warned.has(d): warned[d] = true; if dice.randf() < me.duck_shot and near > 1.8: wants_down = true; down_until = t + dice.randf_range(0.7, 1.6)
		elif q.threat < 0.2: warned.erase(d)
	if g.reloading > 0.0 and near < 6.0 and near > 1.8 and not wants_down and note.get("load") != true: note.load = true; if dice.randf() < me.duck_load: wants_down = true; down_until = t + g.reloading + 0.1
	if g.reloading <= 0.0: note.load = false
	if wants_down and (t > down_until or near < 1.2): wants_down = false
	_cover(wants_down)
	if t < think_at: return
	think_at = t + 0.1; var best: DemonView = null; var top := 0.0
	for d in s:
		var q: Dictionary = s[d]; if q.dead or not _knows(q) or not is_instance_valid(d): continue
		var a := Targets.from(_view(), Targets.bearing(g.eye, q.parts.chest[2])); var v: float = 1.0 + 2.0 * q.threat + 3.0 / (0.6 + q.far) + (5.0 if q.holds else 0.0) + (0.5 if q.armed else 0.0) - 0.5 * a.length() - (0.8 if q.low else 0.0) + (0.7 if d == on else 0.0)
		if v > top: top = v; best = d
	if best != on: on = best; shots_on = 0; part = ""; switch_at = t + me.choose * dice.randf_range(0.6, 1.5) if best else 0.0; moving = false
	if on and s.has(on):
		var q: Dictionary = s[on]; var ok: bool = part != "" and q.open.get(part, []).size() > 0
		if not ok or shots_on >= 2 and dice.randf() < 0.3: part = _pick(q); along = dice.randf_range(0.0, 0.8); if part != "": shots_on = 0
	elif g.left[g.tool] < me.top_up * Guns.ALL[g.tool].rounds: _key("reload")
	if g.left[g.tool] == 0 and g.reloading <= 0.0 and not note.has("dry"): note.dry = t + me.react * dice.randf_range(0.8, 1.4)
	if note.has("dry") and t > note.dry: note.erase("dry"); if g.left[g.tool] == 0: _key("reload")

func _pick(q: Dictionary) -> String:
	var odds: Dictionary = me.parts[Targets.case_(q.far, q.armed, q.low)]; var can := {}; var all := 0.0
	for p: String in q.parts: if q.open.get(p, []).size() > 0: var o: float = odds.get(p.get_slice("_", 0).trim_suffix("2"), 0.0) * (0.5 if p.contains("_") or q.parts.has("head2") and p.begins_with("head") else 1.0) + 0.002; can[p] = o; all += o
	var r := dice.randf() * all
	for p in can: r -= can[p]; if r <= 0.0: return p
	return ""

## Where it believes its target is now: where it saw it, carried on the way it was going.
func _mark(s: Dictionary) -> Vector2:
	var q: Dictionary = s[on]; var line: PackedVector3Array = q.parts[part]; var o: Array = q.open.get(part, []); var i: int = o[clampi(int(along * o.size()), 0, o.size() - 1)] if o.size() else line.size() / 2
	var now_ := line[mini(i, line.size() - 1)]; var then := now_; var gone := 0.0
	for r in past: if r.seen.has(on) and r.seen[on].parts.has(part): var l2: PackedVector3Array = r.seen[on].parts[part]; then = l2[mini(i, l2.size() - 1)]; gone = t - me.react - r.t; break
	var v := (now_ - then) / gone if gone > 0.05 else Vector3.ZERO; return Targets.bearing(g.eye, now_ + v * me.react * 0.8)
func _size(s: Dictionary) -> float: var q: Dictionary = s[on]; return atan(Targets.wide(part) / maxf(0.35, q.parts[part][0].distance_to(g.eye)))

func _hand(s: Dictionary, _dt: float) -> void:
	if on == null or part == "" or not s.has(on) or not s[on].parts.has(part) or t < switch_at: return
	var mark := _mark(s); var v := _view(); var gap := Targets.from(v, mark)
	if not moving:
		if t < judge: return
		moving = true; began = t; var kick: float = g.climb * 0.012; from_ = Vector2(g.face_yaw, g.face_pitch); var a := gap.length(); takes = me.reach[0] + me.reach[1] * log(1.0 + a / (2.0 * _size(s))) / log(2.0); takes *= dice.randf_range(0.85, 1.2)
		var off := sqrt(pow(deg_to_rad(me.off), 2.0) + pow(me.flick * a, 2.0)); to_ = Vector2(mark.x + dice.randfn(0.0, off), mark.y - kick * 0.3 + dice.randfn(0.0, off * 0.85)); follow = mark
	var x := clampf((t - began) / takes, 0.0, 1.0); var e := x * x * x * (10.0 - 15.0 * x + 6.0 * x * x); var carry := Targets.from(follow, mark)      # and the hand goes along with whoever is moving
	g.face_yaw = wrapf(from_.x + angle_difference(from_.x, to_.x) * e + carry.x * e, -PI, PI); g.face_pitch = clampf(lerpf(from_.y, to_.y, e) + carry.y * e, -1.45, 1.45); g.since_mouse = 0.0
	if x >= 1.0: moving = false; judge = t + 0.06

func _finger(s: Dictionary) -> void:
	var can_: bool = on != null and part != "" and s.has(on) and s[on].parts.has(part) and t >= switch_at and g.reloading <= 0.0 and g.tuck < 0.3 and not s[on].dead and g.left[g.tool] > 0
	if Guns.ALL[g.tool].rate > 0.0 and pressed:
		if not can_ or g.left[g.tool] <= rounds: _fire(false); next_shot = t + 0.25
		return
	if pressed: _fire(false)
	if not can_ or t < next_shot or moving and t - began < takes * 0.85: return
	var miss := Targets.from(_view(), _mark(s)); miss += Vector2(dice.randfn(0.0, 0.0025), dice.randfn(0.0, 0.0025)); var lost: bool = s[on].open.get(part, []).is_empty()
	if lost or miss.length() > me.care * maxf(_size(s), 0.004) + 0.003: return
	rounds = maxi(0, g.left[g.tool] - me.burst); _fire(true); shots_on += 1; next_shot = t + me.gap[g.tool] * exp(dice.randfn(0.0, me.jitter)); judge = t + 0.05

# the same keys and buttons as yours
func _key(n: String) -> void: var e := InputEventAction.new(); e.action = n; e.pressed = true; g._unhandled_input(e)
func _fire(down: bool) -> void:
	if down == pressed: return
	pressed = down; var e := InputEventAction.new(); e.action = "fire"; e.pressed = down; g._unhandled_input(e)
func _cover(down: bool) -> void:
	if down != Input.is_action_pressed("cover"):
		if down: Input.action_press("cover")
		else: Input.action_release("cover")
