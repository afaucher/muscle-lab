extends Node3D
## The report card: every movement, tried the same way each time, by the very body and mind that are in the game.
##   godot --path godot --headless res://grade.tscn -- grade [tries, 20] [out folder] [only these, by id]
## Writes grades.json, adds a line to history.jsonl, and prints a table. An empty floor, nobody shooting, you standing still.
const SHOVE := 40.0      # N s on the chest, in a tenth of a second: sets a man of 84 kg moving at half a metre a second
const LEG := "Vastus|Rectus femoris|Biceps femoris|Semimembranosus|Semitendinosus|Gluteus|Gastrocnemius|Soleus|Tibialis|Adductor|Extensor digitorum longus|Extensor hallucis longus|Fibularis|Peroneus|Iliacus|Psoas"
const HURT := {quads = "Vastus|Rectus femoris", thigh = "Vastus|Rectus femoris|Biceps femoris|Semimembranosus|Semitendinosus", hams = "Biceps femoris|Semimembranosus|Semitendinosus", glutes = "Gluteus medius|Gluteus minimus", shin = "Tibialis anterior|Extensor digitorum longus|Extensor hallucis longus", calf = "Gastrocnemius|Soleus", leg = LEG, arm = "Deltoid|Supraspinatus|Infraspinatus|Subscapularis|Teres|Pectoralis major|Latissimus|Biceps brachii|Triceps|Brachialis|Coracobrachialis|Brachioradialis|Flexor digitorum|Extensor carpi|Flexor carpi"}
## id, group, what it is, a pass is..., seconds allowed, what it holds, hurt right, hurt left, kind of test, metres away
const TESTS := [
	["stand", "On its feet", "Standing still", "ten seconds without falling", 10, "bare", "", "", "stand", 9.0],
	["shoved", "On its feet", "Catching its balance", "a hard shove from any side, still up five seconds later", 8, "bare", "", "", "shove", 9.0],
	["walk", "On its feet", "Walking at you", "seven metres, weaving, without a fall", 40, "bare", "", "", "walk", 7.0],
	["walk_club", "On its feet", "Walking with an iron bar", "seven metres without a fall", 40, "club", "", "", "walk", 7.0],
	["hurry", "On its feet", "Hurrying at you", "seven metres without a fall", 30, "bare", "", "", "hurry", 7.0],
	["run", "On its feet", "Running at you", "seven metres without a fall", 20, "bare", "", "", "run", 7.0],
	["limp_glutes", "Walking hurt", "Side of one hip gone", "four metres without a fall", 45, "bare", "glutes", "", "walk", 4.0],
	["limp_shin", "Walking hurt", "One shin gone", "four metres without a fall", 45, "bare", "shin", "", "walk", 4.0],
	["limp_calf", "Walking hurt", "One calf gone", "four metres without a fall", 45, "bare", "calf", "", "walk", 4.0],
	["limp_hams", "Walking hurt", "Back of one thigh cramped", "four metres without a fall", 45, "bare", "hams*", "", "walk", 4.0],
	["limp_quads", "Walking hurt", "Front of one thigh gone", "four metres without a fall", 45, "bare", "quads", "", "walk", 4.0],
	["limp_thigh", "Walking hurt", "One whole thigh gone", "four metres without a fall", 45, "bare", "thigh", "", "walk", 4.0],
	["up", "On the floor", "Getting back up", "knocked flat, then up and staying up within 40 seconds", 40, "bare", "", "", "up", 9.0],
	["crawl", "On the floor", "Crawling, both legs dead", "falls, rolls over and reaches you from four metres", 75, "bare", "thigh glutes", "thigh glutes", "crawl", 4.0],
	["crawl_one", "On the floor", "Crawling with one arm", "the same with one arm dead as well", 90, "bare", "thigh arm", "thigh", "crawl", 4.0],
	["grab", "On the floor", "Grabbing your ankle", "crawls up and its hand gets there", 45, "bare", "thigh glutes", "thigh glutes", "grab", 1.6],
	["pickup", "On the floor", "Picking its gun back up", "the fall knocks it away; it gets it back within 30 seconds", 32, "gun", "thigh glutes", "thigh glutes", "pickup", 5.0],
	["prone", "On the floor", "Shooting from the floor", "a shot that hits you at five metres", 40, "gun", "thigh glutes", "thigh glutes", "shoot", 5.0],
	["swipe", "Attacks", "Clawing and grabbing", "its first blow lands", 25, "bare", "", "", "hit", 1.4],
	["haul", "Attacks", "Holding on as you pull away", "takes hold of you and still has you three seconds after you back off", 40, "bare", "", "", "haul", 1.4],
	["haul_low", "On the floor", "Holding your ankle as you pull away", "the same from the floor, hauled along by the hand", 50, "bare", "thigh glutes", "thigh glutes", "haul", 1.6],
	["swing", "Attacks", "Swinging the iron bar", "its first blow lands", 25, "club", "", "", "hit", 1.8],
	["one_arm", "Attacks", "Clawing with one arm dead", "its first blow lands, with the other arm", 25, "bare", "arm", "", "hit", 1.4],
	["bite", "Attacks", "Biting with both arms dead", "its first bite lands", 25, "bare", "arm", "arm", "hit", 1.2],
	["aim", "Attacks", "Aiming a pistol", "its first shot hits you at six metres", 25, "gun", "", "", "shoot", 6.0],
	["rifle", "Attacks", "Firing a rifle", "one of its first burst of four hits you at six metres", 25, "rifle", "", "", "shoot", 6.0],
	["shotgun", "Attacks", "Firing a shotgun", "its first blast hits you at four metres", 25, "shotgun", "", "", "shoot", 4.0],
	["aim_one", "Attacks", "Aiming with one arm dead", "its first shot hits you at six metres", 25, "gun", "", "arm", "shoot", 6.0],
	["switch", "Attacks", "Changing hands", "gun arm dies; it changes hands and hits you", 30, "gun", "arm+", "", "switch", 6.0]]
var blows := []; var rows := []; var ds := []; var many := 20

func _ready() -> void: _run_all()

func _set_up() -> void:
	Menace.styles = JSON.parse_string(FileAccess.get_file_as_string("res://data/styles.json"))
	var floor_ := StaticBody3D.new(); var s := CollisionShape3D.new(); s.shape = WorldBoundaryShape3D.new(); floor_.add_child(s); add_child(floor_)
	Crowd.map([], Rect2(-12, -12, 24, 150))
	for i in 4:
		var d := DemonView.new(); add_child(d); if not d.setup(): print("no body"); get_tree().quit(1); return
		d.position = Vector3(0, 0, i * 40); var q := {d = d, end = "", at = Vector3(0, 0, i * 40), n = -1, held = -1.0, back = 0.0, you = PlayerBody.new()}; add_child(q.you); q.you.visible = false; ds.append(q)
		d.fighter.struck.connect(func(what, _v, _p):
			if OS.has_environment("TALK"): print("     struck %s far %.2f off %.2f" % [what, d.fighter.distance(d.mind.feet), d.body.off_heading(d.to_local(d.mind.feet))])
			if q.end == "" and q.kind in ["hit", "grab"]: q.end = "ok")
		d.fighter.missed.connect(func(what, by):
			if OS.has_environment("TALK"): print("     missed %s by %.2f, far %.2f, pelvis height, off heading %.2f, reached %.2f" % [what, by, d.fighter.distance(d.mind.feet), d.body.off_heading(d.to_local(d.mind.feet)), d.body.arm_state().get("top_speed", 0.0)])
			if q.end == "" and q.kind == "hit": q.end = "missed by %d cm" % roundi(100 * by) if by < 5.0 else "knocked out of the blow")
		d.fighter.fired.connect(func(from: Vector3, dir: Vector3, _e): _event(q, "shot", from, dir))
		d.fighter.struck.connect(func(a_, v_, p): _event(q, "hit", p, Vector3.ZERO); if q.kind == "hit" and not a_ in ["bite", "grab"]: blows.append(v_); if OS.has_environment("BLOWS"): print("      %s %.1f m/s top %.1f" % [a_, v_, d.body.arm_state().get("top_speed", 0.0)]))
		d.fighter.fired.connect(func(from: Vector3, dir: Vector3, _e):
			if q.end != "" or not q.kind in ["shoot", "switch"] or q.kind == "switch" and d.body.arm_state().weapon_side == 0: return
			var g_: Dictionary = Fighter.GUNS[d.fighter.kind]; var by: float = q.you.hit(from, dir); 
			if g_.pellets > 1:
				for k_ in 40: var o_ := dir.rotated(Vector3.UP, deg_to_rad(g_.spread) * randf_range(-0.7, 0.7)).rotated(dir.cross(Vector3.UP).normalized(), deg_to_rad(g_.spread) * randf_range(-0.7, 0.7)); by = maxf(by, q.you.hit(from, o_))
			if g_.burst > 1 and by <= 0.0 and d.fighter._left > 0: return
			var c_: Vector3 = q.you.axis(1.2); q.end = "ok" if by > 0.0 else "wide by %d cm" % roundi(100 * maxf(0.0, (c_ - from - dir * (c_ - from).dot(dir)).length() - 0.17)))

func _run_all() -> void:
	var a := OS.get_cmdline_user_args(); many = int(a[1]) if a.size() > 1 else 20; var out: String = a[2] if a.size() > 2 else "-"; var only: Array = Array(a[3].split(",")) if a.size() > 3 else []
	_set_up()
	for t in TESTS:
		if only.size() and not only.has(t[0]): continue
		if t[8] == "run" and not ds[0].d.body.knows("run"): rows.append({id = t[0], group = t[1], what = t[2], pass_is = t[3], ok = 0, of = 0, secs = 0.0, why = {"not in the game yet" = 1}}); _line(rows[-1]); continue
		rows.append(_test(t)); _line(rows[-1])
	for q in ds: q.d.body.sync()
	if out != "-":
		var stamp := Time.get_datetime_string_from_system(true); var f := FileAccess.open(out + "/grades.json", FileAccess.WRITE); f.store_string(JSON.stringify({at = stamp, tries = many, build = OS.get_environment("BUILD"), rows = rows}, " ")); f.close()
		var h := FileAccess.open(out + "/history.jsonl", FileAccess.READ_WRITE if FileAccess.file_exists(out + "/history.jsonl") else FileAccess.WRITE); h.seek_end(); var brief := {}
		for r in rows: brief[r.id] = [r.ok, r.of]
		h.store_line(JSON.stringify({at = stamp, build = OS.get_environment("BUILD"), got = brief})); h.close()
	get_tree().quit()

func _seen(_q: Dictionary, _t: Array, _c: float) -> void: pass      # for clip.gd, which films the best try
func _over(_q: Dictionary, _t: Array, _c: float) -> void: pass
func _event(_q: Dictionary, _what: String, _at: Vector3, _dir: Vector3) -> void: pass

func _line(r: Dictionary) -> void:
	if r.get("blow", 0.0) > 0.0: r.why["lands at %.1f m/s" % r.blow] = 0
	var worst := []; for k in r.why: worst.append([r.why[k], k])
	worst.sort_custom(func(x, y): return x[0] > y[0]); print("%-13s %-32s %3d of %-3d %s  %5.1f s   %s" % [r.id, r.what, r.ok, r.of, _grade(r.ok, r.of), r.secs, ", ".join(worst.slice(0, 3).map(func(w): return "%s%s" % [w[1], " x%d" % w[0] if w[0] > 0 else ""]))])
static func _grade(ok: int, of: int) -> String:
	if of == 0: return "-"
	var p := float(ok) / of; return "A" if p >= 0.9 else "B" if p >= 0.75 else "C" if p >= 0.55 else "D" if p >= 0.3 else "F"

func _cripple(d: DemonView, what: String, side: String) -> void:
	for w in what.split(" ", false):
		var r := RegEx.create_from_string("(?i)" + str(HURT[w.rstrip("*+")])); for i in d.parts.size():
			var p: Dictionary = d.parts[i]; if p.k != "muscle" or p.get("side", "") != side or r.search(p.n) == null: continue
			if w.ends_with("*"): d.body.seize(i, true)
			else: d.body.wound(i, Vector3.ZERO, 0.5, 1.0)

func _test(t: Array) -> Dictionary:
	var ok := 0; var why := {}; var secs := []; var begun := 0; var done := 0
	for q in ds: q.n = -1; q.end = ""
	blows.clear()
	while done < many:
		for q in ds:
			var d: DemonView = q.d; d.body.sync(); d.refresh(1.0); d.fighter.watch(); var c: float = d.body.status().time
			if q.n >= 0 and c > 0.0: _seen(q, t, c)
			if q.n >= 0 and q.end == "" : _judge(q, t, c)
			if q.n >= 0 and q.end != "":
				if OS.has_environment("WHY") and q.end != "ok": print("   #%d %s: %s, aside %.2f, %s, did %s, tries %s" % [q.n, q.end, _gun(d), d.mind.aside(d.fighter.lost.global_position if d.fighter.lost_kind != "" and is_instance_valid(d.fighter.lost) else d.mind.feet), d.body.crawl_state(), d.mind.trail, q.get("log", [])])
				_over(q, t, c); done += 1; if q.end == "ok": ok += 1; secs.append(c - q.get("from", 1.0))
				else: why[q.end] = why.get(q.end, 0) + 1
				q.n = -1
			if q.n < 0:
				if begun >= many: q.kind = "idle"; d.body.advance(0); continue
				q.n = begun; begun += 1; seed(q.n * 7919 + 13); d.restore(); d.position = q.at; d.rotation = Vector3.ZERO; d.beat = randf() * 20.0; d.gait_mix = 0.0; d.manner = Menace.Gait.new(); d.mind.forget(); d.mind.falls = 0; d.mind.nature_name = "steady"; d.mind.nature = Mind.NATURES.steady; d.mind.walk_to_shoot = 9.0; d.fighter.hold(t[5], 1 if OS.has_environment("LEFT") else 0); q.end = ""; q.kind = t[8]; q.hurt = false; d.dead = false; q.from = 1.0; q.up = 0.0; c = 0.0; q.turn = randf_range(-0.5, 0.5) if t[9] > 2.5 else 0.0; q.pushed = false; q.tries = 0
			_live(q, t, c)
		for q in ds: if q.n >= 0: q.d.body.advance(2)
	var mean := 0.0; for x in secs: mean += x / secs.size()
	return {id = t[0], group = t[1], what = t[2], pass_is = t[3], ok = ok, of = done, secs = snappedf(mean, 0.1), metres = t[9], why = why, blow = snappedf(blows.reduce(func(x, y): return x + y, 0.0) / maxf(1.0, blows.size()), 0.1)}

func _live(q: Dictionary, t: Array, c: float) -> void:
	if OS.has_environment("WHY") and c > 0.5: var g_: Dictionary = q.d.body.crawl_state(); if g_.doing != q.get("was_", ""): q.was_ = g_.doing; q.log = q.get("log", []) + ["%.0f %s%s" % [c, g_.doing, " near %.2f" % g_.nearest if g_.nearest < 5 else ""]]
	if OS.get_environment("SEL") == str(q.n) and fmod(c + 0.001, 0.2) < 0.02 and c < 9.0 and c > 0.8: var gg: Dictionary = q.d.body.crawl_state(); print("   %.1f %s chest %.2f rolls %d off %.2f" % [c, gg.doing, gg.chest_down, gg.rolls, gg.off])
	if c < 0.1: q.log = []; q.was_ = ""
	if OS.has_environment("TALK") and q.n == 0 and fmod(c, 0.5) < 0.02: var s_: Dictionary = q.d.body.arm_state(); print("   %.1f %s  far %.2f floor %.2f lost %.2f head %.2f, arm side %d aim off %.0f, crawl %s, near %.2f can %s %s" % [c, q.d.mind.now, q.d.fighter.distance(q.d.mind.feet), q.d.mind.floor_distance(), q.d.lost_flesh(), q.d.body.status().head_height, s_.weapon_side, s_.aim_error, q.d.body.crawl_state().doing, s_.nearest, str(["reach_r","reach_l","swing_r","swing_l","grip_r","grip_l","upright"].map(func(k): return snappedf(q.d.can()[k], 0.01))), _gun(q.d)])
	var d: DemonView = q.d; var far: float = t[9]; if c < 0.1: q.held = -1.0; q.back = 0.0; q.you._begun = false
	if q.kind == "haul" and d.fighter.holding and q.held < 0.0: q.held = c; q.from = c
	if q.kind == "haul" and q.held > 0.0 and c > q.held + 0.5: q.back += 0.02 * 0.55
	var feet: Vector3 = q.at + Vector3(sin(q.turn), 0, cos(q.turn)) * (far + q.back); d.mind.yours = q.you; q.you.stand(feet + Vector3(0, 1.55, 0), q.turn, 0.02); d.mind.feet = feet; d.mind.target = feet + Vector3(0, 1.17 if d.fighter.weapon == "gun" else 1.39, 0); d.mind.others = [d]; d.mind.covers = q.get("covers", []); d.mind.sees = true
	if d.fighter.lost_kind != "" and is_instance_valid(d.fighter.lost) and d.fighter.lost.global_position.y > 0.05: var l_: RigidBody3D = d.fighter.lost; l_.freeze = true; var yaw_ := l_.global_rotation.y; l_.global_transform = Transform3D(Basis(Vector3.UP, yaw_) * Basis(Vector3.RIGHT, 0.0), Vector3(l_.global_position.x, 0.03, l_.global_position.z))
	if c > 0.3 and not q.hurt: q.hurt = true; if not t[6].ends_with("+"): _cripple(d, t[6], "right"); _cripple(d, t[7], "left")
	if c > 1.5 and t[6].ends_with("+") and q.hurt and not q.pushed: q.pushed = true; _cripple(d, t[6], "right"); q.from = c
	if q.kind == "up" and c > 0.6 and not q.pushed: q.pushed = true; q.from = c; var a: float = randf() * TAU; d.body.reel(Vector3(0, 1.25, 0), Vector3(cos(a), 0, sin(a)), 60.0); d.body.limp(true)
	if q.kind == "shove" and c > 1.5 and not q.pushed: q.pushed = true; q.from = c; push(d, TAU * q.n / 8.0, SHOVE)
	if c > 0.5 and not q.kind in ["stand", "shove"] and not (q.kind == "up" and not q.pushed):
		d.face.step(0.02); d.mind.think(); if q.kind in ["hurry", "run"]: d.manner.fast = true; d.manner.dash = 1.0 if q.kind == "run" else 0.0
	var w := d.body.walking(); d.gait_mix = move_toward(d.gait_mix, 1.0 if w.going or w.phase != "stand" or d.body.arm_state().aiming or d.pulling_up() or q.kind in ["hit", "haul"] else 0.0, 0.03); var pose := Menace.pose(c, d.beat, true, smoothstep(0.0, 1.0, d.gait_mix))
	if d.gait_mix > 0.0: var walk := d.manner.add(pose, c, 0.02, d, d.fighter.distance(feet), smoothstep(0.0, 1.0, d.gait_mix)); if walk.size(): d.body.set_walk(walk)
	var low: float = pose.lower; pose.erase("lower"); d.body.set_pose(pose, low); d.due = 0

## For a tenth of a second, on the chest (0), hips (1) or head (2). way: 0 to its left, a quarter turn is forwards; hard: N s
static func push(d: DemonView, way: float, hard: float, part := 0) -> void: d.body.press(part, Vector3(cos(way), 0, sin(way)) * hard / 0.1, 0.1)

func _gun(d: DemonView) -> String:
	if d.fighter.lost_kind == "" or not is_instance_valid(d.fighter.lost): return "holds %s, feet %.2f m from its head, turned %.2f, falls %d" % [d.fighter.weapon, d.mind.floor_distance(), d.body.crawl_state().off, d.mind.falls]
	var g: Vector3 = d.fighter.lost.global_position; var h: Vector3 = d.to_global(d.body.crawl_state().head); var a: float = d.body.crawl_state().off; return "gun %.2f m from its head at %.2f,%.2f height %.2f, turned %.2f" % [d.mind.to_floor(g), g.x - h.x, g.z - h.z, g.y, a]

func _judge(q: Dictionary, t: Array, c: float) -> void:
	var d: DemonView = q.d; var down: bool = d.body.is_limp(); var far: float = d.fighter.distance(d.mind.feet) if not down else d.mind.floor_distance(); var up: bool = d.body.status().head_height > 1.25 and not down
	if d.dead: q.end = "died of the wounds"; return
	match q.kind:
		"stand": if down: q.end = "fell"
		"shove": if down: q.end = "fell"
		"walk", "hurry", "run":
			if down: q.end = "went down to crawl" if d.mind.trail.has("drop to the floor") or d.mind.now == "drop to the floor" else "fell"
			elif far < 1.25: q.end = "ok"
		"up":
			if q.pushed and c > q.from + 1.0: q.up = q.up + 0.02 if up else 0.0
			if q.up > 4.0: q.from += 4.0; q.end = "ok"
		"pickup":
			if down and d.fighter.weapon == "gun" and not q.pushed: q.pushed = true; d.fighter.let_go(); q.from = c
			elif q.pushed and d.fighter.weapon == "gun": q.end = "ok"
		"haul":
			if q.held > 0.0 and not d.fighter.holding: q.end = "let go after %d s" % roundi(c - q.held)
			elif q.held > 0.0 and c > q.held + 3.5: q.end = "ok"
		"crawl": if down and far < 0.75: q.end = "ok"
	if q.end == "" and c > t[4] + 1.0: q.end = "ok" if q.kind in ["stand", "shove"] else {up = "still down", walk = "too slow", hurry = "too slow", crawl = "didn't get there", grab = "never reached", pickup = "never got it back", hit = "never struck", haul = "never took hold", shoot = "never fired", switch = "never fired with the other hand"}.get(q.kind, "ran out of time")
