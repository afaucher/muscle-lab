extends "res://scripts/range.gd"
## The game: demons come at you through the dockyard in waves. Same bodies, minds and shooting as the test range, with a level, a gun in your hands and something to lose.

const TALL := [Vector3(-3.0, 0, -0.3), Vector3(3.5, 0, -0.3), Vector3(3.5, 0, -5.5), Vector3(-1.55, 0, -4.7)]   # cover high enough to stand behind
const THICK := [0.41, 0.41, 0.41, 0.68]
## Who comes, wave by wave. After the last one it goes on with mixed waves that grow.
const WAVES := [["bare", "bare"], ["bare", "club", "bare"], ["gun", "bare", "bare"], ["club", "gun", "club", "bare"], ["bare", "bare", "gun", "club", "bare"]]
const ROUNDS := [6, 6, 30, 8]
const RELOAD := [1.5, 1.5, 2.0, 3.2]

var dock: Dockyard; var gun: FirstPerson; var hud: Hud; var warn: Warning
var pool: Array[DemonView] = []      # every body made so far; `demons` are the ones in play
var most := 4                        # how many at once
var coming_up := []; var wave := -1; var next_at := 1.5; var clock := 0.0
var left := [6, 6, 30, 8]; var reloading := 0.0; var life := 1.0; var over := false; var watching := false; var was_down := {}; var combo_until := 0.0; var gone_at := {}; var out_since := {}

func _hall() -> void:
	dock = Dockyard.new(); add_child(dock); pass
	var floor_ := StaticBody3D.new(); add_child(floor_); var plane := CollisionShape3D.new(); plane.shape = WorldBoundaryShape3D.new(); floor_.add_child(plane)     # for dropped weapons
	for s in dock.solids: var q := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = s.hs * 2.0; q.shape = b; q.transform = s.x; floor_.add_child(q)
	Crowd.map(_solids(), Rect2(-7.0, -13.0, 14.0, 18.5), 0.5)

func _solids() -> Array: return dock.solids.filter(func(s): return s.x.origin.y - s.hs.y < 1.9 and s.x.origin.y + s.hs.y > 0.05)

func _hud() -> void:
	super(); ui.root.visible = false
	hud = Hud.new(); add_child(hud); hud.stage = "Stage 1: Dockyard"; hud.health = 1.0; hud.ammo(6, 6, 0); warn = Warning.new(); warn.set_anchors_preset(Control.PRESET_FULL_RECT); warn.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(warn)
	var x := Control.new(); x.set_script(load("res://scripts/crosshair.gd")); x.set_anchors_preset(Control.PRESET_FULL_RECT); x.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(x)

func _ready() -> void:
	super(); cam.fov = 55; walk_cam = true; coming = true; cam.look_at_from_position(_eye(), Vector3(0, 1.15, 0)); flash.visible = false
	gun = FirstPerson.new(); cam.add_child(gun); gun.hold(0, true); demon.queue_free(); demons.clear(); demon = null
	var a := OS.get_cmdline_user_args(); if a.size() > 0 and a[0] == "stage": watching = true; set_process(false); _watch(a)
	if a.size() > 0 and a[0] == "shots": set_process(false); _shots()
	if a.size() > 0 and a[0] == "routes": set_process(false); _routes(float(a[1]))

func _aim_cam() -> void:
	cam.look_at_from_position(_eye(), Vector3(0, 1.15, 0)); if shake > 0.0: cam.rotate_object_local(Vector3.RIGHT, shake * 0.008)

func _covers() -> Array:   # behind each block, seen from the player
	var r := []
	for c in dock.covers:
		if absf(c.position.x) > 5.0 or c.position.z < -7.0 or c.size.y < 0.8: continue
		var off := Vector3(c.position.x, 0, c.position.z - _eye().z).normalized(); r.append(c.position + off * (0.5 * maxf(c.size.x, c.size.z) + 0.45))
	return r

# ---- who is there

func _wave() -> void:
	wave += 1
	if wave < WAVES.size(): coming_up = WAVES[wave].duplicate()
	else:
		coming_up = []
		for i in mini(4 + wave - WAVES.size(), 12): coming_up.append(["bare", "bare", "club", "gun"].pick_random())
	hud.stage = "Stage 1: Dockyard   Wave %d" % (wave + 1); next_at = clock + 1.5

func _enter(weapon: String, at = null) -> void:
	var d: DemonView = null
	for p in pool:
		if not demons.has(p): d = p
	if d == null:
		d = DemonView.new(); add_child(d); if not d.setup(): d.queue_free(); return
		pool.append(d); _hooks(d); if watching: _tell(d)
	else: d.restore()
	if at == null:   # behind something, out of your sight
		var spots := range(TALL.size()).map(func(i): var c: Vector3 = TALL[i]; var out := Vector3(c.x, 0, c.z - _eye().z).normalized(); return c + out * (THICK[i] + 0.55) * (1.0 / maxf(absf(out.x), absf(out.z))))
		var free := spots.filter(func(e): return demons.all(func(o): return o.to_global(o.body.position()).distance_to(e) > 1.2)); at = (free if free.size() else spots).pick_random()
	d.position = at + Vector3(randf_range(-0.05, 0.05), 0, 0); var out: Array = Crowd.path(d.position, _eye()); var first: Vector3 = (out[0] if out.size() else _eye()) - d.position; d.rotation.y = atan2(first.x, first.z); d.visible = true; _bump(d); d.due = 0; d.beat = randf() * 20.0; d.manner = Menace.Gait.new(); d.manner.fast = weapon == "bare" and randf() < 0.35; d.gait_mix = 0.0
	d.mind.nature_name = ["reckless", "steady", "cautious"].pick_random(); d.mind.nature = Mind.NATURES[d.mind.nature_name]; d.mind.walk_to_shoot = randf_range(5.5, 8.5); d.set_eyes("smoky" if randf() < 0.2 else "frantic"); d.eyes.fear = 0.2; d.fighter.hold(weapon)
	gone_at.erase(d); out_since.erase(d); demons.append(d); if demon == null: demon = d

func _leave(d: DemonView) -> void:
	demons.erase(d); d.visible = false; d.position = Vector3(0, 0, -60); warn.drop(d.get_instance_id()); if demon == d: demon = demons[0] if demons.size() else null

func _kill(d: DemonView, how: String) -> void:
	if d.dead: return
	d.dead = true; gone_at[d] = clock; hud.score += {brain = 5000, flesh = 2000, helpless = 1500}[how] * maxi(1, hud.combo); warn.drop(d.get_instance_id())

func _rules() -> void:
	for d in demons.duplicate():
		if d.dead:
			if not gone_at.has(d): d.dead = false; _kill(d, "flesh")
			if clock - gone_at[d] > 5.0: _leave(d)
			continue
		var c: Dictionary = d.fighter.can_do(); var arms: float = maxf(c.reach_r, c.reach_l)
		if d.body.is_limp() and arms < 0.2: if not out_since.has(d): out_since[d] = clock
		if d.body.is_limp() and arms < 0.2 and clock - out_since[d] > 4.0: _kill(d, "helpless")      # nothing left it could do to you
	if demons.is_empty() and coming_up.is_empty() and clock > next_at: _wave()
	if coming_up.size() and demons.filter(func(d): return not d.dead).size() < most and clock > next_at: _enter(coming_up.pop_front()); next_at = clock + randf_range(0.8, 2.5)

# ---- shooting

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			trigger = e.pressed
			if e.pressed: if over: _again()
			if e.pressed and not over: _pull(e.position); cool = 1.0 / maxf(TOOLS[tool].rate, 1.0)
		elif e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: _reload()
		elif e.pressed and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN): _take((tool + (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else 3)) % 4)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4: _take(e.keycode - KEY_1)
			KEY_R: _reload()
			KEY_SPACE: scale_t = 1.0 if scale_t < 1.0 else 0.15
			KEY_F: frozen = not frozen
			KEY_B: queue.append(_enter.bind("bare"))
			KEY_P: queue.append(_enter.bind("club"))
			KEY_G: queue.append(_enter.bind("gun"))
			KEY_EQUAL, KEY_KP_ADD: most = mini(most + 1, 10); hud.stage = "Up to %d at once" % most
			KEY_MINUS, KEY_KP_SUBTRACT: most = maxi(most - 1, 1); hud.stage = "Up to %d at once" % most
			KEY_L: dock.quality = "low" if dock.quality == "high" else "high"
			KEY_F1: get_tree().change_scene_to_file("res://range.tscn")

func _take(kind: int) -> void:
	if kind == tool: return
	tool = kind; trigger = false; reloading = 0.0; gun.hold(kind); hud.ammo(left[kind], ROUNDS[kind], kind)

func _reload() -> void:
	if reloading > 0.0 or left[tool] >= ROUNDS[tool] or over: return
	reloading = RELOAD[tool]; gun.reload(reloading); hud.reload(false); _play("tick")

func _pull(at: Vector2) -> void:
	if reloading > 0.0: return
	if left[tool] <= 0: hud.reload(true); _play("tick"); return
	left[tool] -= 1; gun.fire(left[tool] == 0); hud.ammo(left[tool], ROUNDS[tool], tool); aim(at)

func _aimed(o: Vector3, d: Vector3, kind: int, hard: bool) -> void:
	var best := {}; var who: DemonView = null
	for v in demons: var h := v.shoot(o, d); if not h.is_empty() and (best.is_empty() or h.distance < best.distance): best = h; who = v
	if _off_hand(o, d, best.distance if who else 40.0, kind): hud.score += 300; return
	var wall := dock.ray(o, d, best.distance if who else 40.0)
	if not wall.is_empty(): _splinter(wall, d, 1.0 if TOOLS[kind].pellets == 1 else 0.5); if TOOLS[kind].pellets == 1: hud.combo = 0
	if who == null or not wall.is_empty(): return
	demon = who; combo_until = clock + 2.2; hud.combo += 1 if TOOLS[kind].pellets == 1 else 0; hud.score += 100 * maxi(1, hud.combo); _apply(best, d, kind, hard)

func _brained(d: DemonView) -> void: d.face.dead(); d.body.sync(); d.body.limp(true); _kill(d, "brain")

func _splinter(w: Dictionary, d: Vector3, size: float) -> void:
	var col: Color = {stone = Color(0.45, 0.44, 0.42), wood = Color(0.42, 0.3, 0.18), metal = Color(1.0, 0.75, 0.35)}[w.material]; _spray(w.position, w.normal, d, col, size, 40, 4.0 if w.material == "metal" else 0.0)

# ---- being hurt

func _hooks(d: DemonView) -> void:
	d.face.brain_gone.connect(_brained.bind(d))
	d.fighter.struck.connect(func(a: String, v: float, _at: Vector3): _ouch(0.08 if a == "grab" else 0.2 if a == "bite" else clampf(0.06 + 0.03 * v, 0.08, 0.26), d); _play("thump"))
	d.fighter.fired.connect(func(from: Vector3, dir: Vector3, _e: float): var to: Vector3 = _eye() - from; var by: float = (to - dir * to.dot(dir)).length(); _tracer(from, dir); _play("shot"); if by < 0.24 and dock.ray(from, dir, to.length() - 0.3).is_empty(): _ouch(0.2, d))

## Tests: what went wrong, as it happens
func _tell(d: DemonView) -> void:
	d.fighter.struck.connect(func(a, v, _x): print("   %.1f hit %s %.1f m/s%s" % [clock, a, v, " while holding" if d.fighter.holding else ""])); d.fighter.missed.connect(func(a, by): print("   %.1f missed %s by %.2f, far %.2f" % [clock, a, by, d.fighter.distance(d.mind.target)])); d.fighter.held.connect(func(z): print("   %.1f took hold with %s" % [clock, ["right", "left"][z]]))

func _ouch(much: float, by: DemonView) -> void:
	if over: return
	life = maxf(0.0, life - much); hud.health = life; hud.combo = 0; shake = 2.0; hud.hurt(clampf((by.to_global(by.body.position()).x) * 0.8, -1.0, 1.0))
	if life <= 0.0: over = true; hud.stage = "You are dead.   Click to try again"

func _again() -> void:
	queue.append(func(): for d in demons.duplicate(): _leave(d))
	over = false; life = 1.0; hud.health = 1.0; hud.score = 0; hud.combo = 0; wave = -1; coming_up = []; next_at = clock + 1.5; left = ROUNDS.duplicate(); hud.ammo(left[tool], ROUNDS[tool], tool)

# ---- each frame

func _process(dt: float) -> void:
	var s := 0.0 if frozen else scale_t; var mouse := get_viewport().get_mouse_position(); clock += dt * s; shake = maxf(0.0, shake - dt * 7.0); climb = maxf(0.0, climb - dt * (0.0 if trigger else 6.0)); cool -= dt
	if trigger and TOOLS[tool].rate > 0.0 and cool <= 0.0 and not over: cool = 1.0 / TOOLS[tool].rate; _pull(mouse)
	if reloading > 0.0:
		reloading -= dt
		if reloading <= 0.0: left[tool] = ROUNDS[tool]; hud.ammo(left[tool], ROUNDS[tool], tool)
	if clock > combo_until and hud.combo > 0: hud.combo = 0
	_aim_cam(); gun.aim(cam.project_ray_origin(mouse) + cam.project_ray_normal(mouse) * 6.0)
	for p in spurts.duplicate():
		p[0].speed_scale = maxf(0.0001, s); p[1] -= dt * s
		if p[1] <= 0.0: p[0].queue_free(); spurts.erase(p)
	_crowd(dt * s); _warnings()

func _crowd(dt: float) -> void:
	for d in demons: d.gather(dt); d.eyes.look = cam.global_position; d.eyes.alive = not d.dead; d.eyes.step(dt); d.fighter.watch(); _drive(d, dt)
	_between(); _rules()
	if demons.size() > 1 and dt > 0.0: Crowd.part(demons, maxf(0.01, dt))
	for d in demons: d.launch(_pose)

func _warnings() -> void:
	for d in demons:
		var u: float = d.mind.threat if not d.dead and not over else 0.0; var at := d.to_global(d.body.bone_middle(d.head_bone)) - Vector3(0, 0.12, 0)
		if u <= 0.0 or cam.is_position_behind(at): warn.drop(d.get_instance_id()); continue
		var p := cam.unproject_position(at); warn.track(d.get_instance_id(), p, clampf(absf(cam.unproject_position(at + Vector3(0, 0.3, 0)).y - p.y), 34.0, 170.0), u)

# ---- tests: -- stage <out folder or -> <seconds> [shoot]

func _watch(a: PackedStringArray) -> void:
	var out: String = a[1]; var secs := float(a[2]) if a.size() > 2 else 20.0; var shoot := a.size() > 3; var pics := [3.0, 7.0, 10.0, 14.0, 20.0, 28.0, 36.0]; var n := 0; var next := 1.0; var seen := 0
	while clock < secs:
		clock += 0.02; for d in demons: d.body.sync(); d.due = 0
		for d in demons: d.refresh(1.0); d.eyes.step(0.02); d.fighter.watch(); _drive(d, 0.02)
		_between(); _rules(); if demons.size() > 1: Crowd.part(demons, 0.02)
		for d in demons:
			var low: bool = d.body.is_limp(); if low and not was_down.get(d, false): var p: Vector3 = d.to_global(d.body.position()); print("   %.1f DOWN at %.1f,%.1f doing %s, style %s for %.1f s, phase %s" % [clock, p.x, p.z, d.mind.now, d.manner.now, d.body.status().time - d.manner.since, d.body.walking().phase])
			elif not low and was_down.get(d, false): print("   %.1f UP" % clock)
			was_down[d] = low
		for d in demons: _pose(d, d.body.status().time); d.body.advance(2)
		if clock > next:
			next += 1.0; seen += 1
			if shoot and demons.size():
				var d: DemonView = demons.pick_random(); d.body.sync(); if left[tool] <= 0: left[tool] = ROUNDS[tool]; tool = (tool + 1) % 4; gun.hold(tool, true)
				_pull(cam.unproject_position(d.to_global(d.body.bone_middle(randi() % d.body.bones().size()))))
			if seen % 4 == 0: print("%.0f s wave %d life %.2f score %d  " % [clock, wave + 1, life, hud.score], demons.map(func(d): d.body.sync(); var p: Vector3 = d.to_global(d.body.position()); return "%s %.1f,%.1f %s%s" % [d.fighter.weapon, p.x, p.z, d.mind.now, " DEAD" if d.dead else ""]))
		if out != "-" and n < pics.size() and clock > pics[n]:
			for d in demons: d.body.sync(); d.refresh(1.0)
			_warnings(); await _snap(out + "/stage%d.png" % n); n += 1
	for d in demons: d.body.sync()
	get_tree().quit()

## -- routes <seconds>: how many reach you on their feet, and where and how the others go down
func _routes(secs: float) -> void:
	var said := {}; var from := {}; coming_up = []; wave = 0; next_at = 1e9
	while clock < secs:
		clock += 0.02; for d in demons: d.body.sync(); d.due = 0
		while demons.size() < 4: var had := demons.duplicate(); _enter(["bare", "bare", "club", "gun"].pick_random()); for d in demons: if not had.has(d): from[d] = [clock, d.position, d.fighter.weapon]
		for d in demons.duplicate():
			d.refresh(1.0); d.fighter.watch(); _drive(d, 0.02); var p: Vector3 = d.to_global(d.body.position()); var far: float = d.fighter.distance(d.mind.target); var end := ""
			if d.body.is_limp(): end = "FELL %s" % ("early" if clock - from[d][0] < 2.0 else "")
			elif d.fighter.doing != "" or d.body.arm_state().aiming: end = "arrived"
			elif clock - from[d][0] > 45.0: end = "STUCK"
			if end != "": print("%s  %s from %.1f,%.1f at %.1f,%.1f after %.0f s, style %s %.1f s, far %.1f, wall %.0f self %.0f, doing %s" % [end, from[d][2], from[d][1].x, from[d][1].z, p.x, p.z, clock - from[d][0], d.manner.now, d.body.status().time - d.manner.since, far, d.body.touching().wall, d.body.touching().itself, d.mind.trail.slice(0, 3)]); said[end.strip_edges()] = said.get(end.strip_edges(), 0) + 1; _leave(d)
		_between(); if demons.size() > 1: Crowd.part(demons, 0.02)
		for d in demons: _pose(d, d.body.status().time); d.body.advance(2)
	print(said); for d in demons: d.body.sync()
	get_tree().quit()

## -- shots : each kind of shot at a chosen bone, and what came of it
func _shots() -> void:
	coming_up = []; next_at = 1e9; wave = 0
	for c in [["bare", "head", 0], ["bare", "head", 1], ["bare", "head", 2], ["bare", "head", 3], ["bare", "tibia_r", 0], ["bare", "femur_l", 1], ["bare", "humerus_r", 3], ["club", "hand", 0], ["gun", "hand", 2], ["gun", "weapon", 0]]:
		_enter(c[0], Vector3(0, 0, 0)); var d := demons[0]; tool = c[2]; for i in 60: d.body.sync(); d.fighter.watch(); d.refresh(1.0); _pose(d, d.body.status().time); d.body.advance(2)
		var n := 0; var end := ""
		while n < 12 and end == "":
			n += 1; for i in 15: d.body.sync(); d.fighter.watch(); d.refresh(1.0); d.face.step(0.02); _between(); _pose(d, d.body.status().time); d.body.advance(2)
			d.body.sync(); var at: Vector3
			if c[1] == "hand": at = d.to_global(d.body.hand_pose(0).origin)
			elif c[1] == "weapon": at = d.fighter._prop.global_transform * Vector3(0.05, 0, 0.12) if d.fighter._prop else Vector3.ZERO
			else: for b in d.body.bones().size(): if d.body.bones()[b].n == c[1]: at = d.to_global(d.body.bone_middle(b)) + (Vector3(0, 0.05, 0) if c[1] == "head" else Vector3.ZERO)
			left[tool] = 9; reloading = 0.0; _pull(cam.unproject_position(at)); _between()
			if d.dead: end = "dead, brain %.2f gone" % d.face.gone_share
			elif d.broken.size(): end = "broke %s" % [d.broken.keys()]
			elif c[0] != "bare" and d.fighter.weapon == "bare": end = "disarmed, dropped %s" % d.fighter.lost_kind
		print("%s at %s: %s after %d   legs %.2f %.2f arms %.2f %.2f brain %.2f" % [TOOLS[c[2]].n, c[1], end if end != "" else "nothing", n, d.fighter.can_do().leg_r, d.fighter.can_do().leg_l, d.body.abilities().reach_r, d.body.abilities().reach_l, d.face.gone_share]); d.body.sync(); _leave(d)
	get_tree().quit()
