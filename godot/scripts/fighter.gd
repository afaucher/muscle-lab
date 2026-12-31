class_name Fighter
extends Node
## What one demon can do to you, as plain commands. It decides nothing: a player test, a script or a behaviour tree calls it.
## What a hit MEANS is left to whoever listens to the signals, so the game can change its mind: damage, a grab, knocking your aim off.

signal struck(attack: String, speed: float, at: Vector3)     ## the hand or weapon reached the target, at this speed (m/s)
signal missed(attack: String, by: float)                     ## closest it came, in metres
signal held(side: int)                                   ## a hand has hold of you
signal fired(from: Vector3, dir: Vector3, error_deg: float)  ## a shot, along where the barrel really points

const WEAPONS := ["bare", "club", "gun"]
## The guns. mouth: where the barrel ends, seen from the hand (x up, z ahead). fore: how far ahead the other hand holds it. first: seconds of aiming before the first shot, again: before the next
const GUNS := {
	gun = {kg = 1.15, fore = 0.0, mouth = Vector3(0.05, 0, 0.17), kick = 3.2, burst = 1, gap = 0.0, pellets = 1, spread = 0.0, hurt = 0.16, first = 1.4, again = 0.5, stand = 14.0, sound = "pistol", care = 9.0},
	rifle = {look = "mg", kg = 3.1, fore = 0.22, mouth = Vector3(0.09, 0, 0.45), kick = 1.5, burst = 4, gap = 0.1, pellets = 1, spread = 1.1, hurt = 0.075, first = 1.5, again = 0.3, stand = 8.0, sound = "rifle", care = 1.8},
	shotgun = {look = "shotgun", kg = 3.3, fore = 0.22, mouth = Vector3(0.105, 0, 0.5), kick = 7.0, burst = 1, gap = 0.0, pellets = 8, spread = 2.4, hurt = 0.06, first = 1.7, again = -0.2, stand = 4.6, sound = "shotgun", care = 2.4}}
const EAGER := 0.45      # share of a gun's first that it really waits before the first shot
const FARTHER := 4.0     # and it opens fire from this much further off than where it likes to stand (m)
var kind := "gun"; var _left := 0; var _next_shot := 0.0
static var attacks := {}

var demon: DemonView
var weapon := "bare"
var side := 0           # the arm it is using
var doing := ""          # the attack in progress
var lost: RigidBody3D; var lost_kind := ""   # what it dropped, and where
var grip_side := -1; var grip_at := Vector3.ZERO; var holding := false; var _grip_until := 0.0   # the hand that holds on to you while the other one hits
var _told := false; var _prop: Node3D; var _from: Transform3D; var _pass := 0.0

func _init(d: DemonView) -> void:
	demon = d; if attacks.is_empty(): attacks = JSON.parse_string(FileAccess.get_file_as_string("res://data/attacks.json")); _learned()
	_new = Mind.as_new(self, ["demon", "weapon", "kind", "_prop", "_from", "_pass", "lost", "lost_kind"])
var _new := {}
func forget() -> void: release(); Mind.renew(self, _new)

## Blows the coach has taught (tune/blows.cpp): used once three in four of them land hard. Of the file on this PC and the one that came with the game, the better one.
static func _learned() -> void:
	for q in [["swipe", "rake"], ["overhead", "overhead"], ["backhand", "backhand"], ["jab", "jab"]]:
		var best := taught(["res://data/gaits/" + q[1] + ".txt", ProjectSettings.globalize_path("res://") + "../gaits/" + q[1] + ".txt"])
		if best.size(): attacks[q[0]].merge(best, true); print("learned blow: ", q[0])
static func taught(files: Array) -> Dictionary:
	var best := {}; var most := 0.75
	for f: String in files:
		if not FileAccess.file_exists(f): continue
		var good := 0.0
		for l in FileAccess.get_file_as_string(f).split("\n"):
			if l.begins_with("arrived "): var w := l.split(" "); good = float(w[1]) / maxf(1.0, float(w[3]))
			if l.begins_with("json ") and good > most:
				var m = JSON.parse_string(l.substr(5)); if m: most = good; best = {keys = m.keys, strong = m.strong, fast = m.fast, strike = 2, learned = true}
	return best
func can_do() -> Dictionary: return demon.mind.can if demon.mind and demon.mind.can.size() else demon.can()

## Is this attack possible now, with what the body has left? side 0 = right, 1 = left.
func able(attack: String, side: int) -> bool:
	var a: Dictionary = attacks[attack]; var c := can_do(); var z := "_r" if side == 0 else "_l"
	if a.get("weapon", "bare") != "bare" and (weapon != a.weapon or demon.body.arm_state().weapon_side != side): return false
	for k in a.needs: if c[k + z] < a.needs[k]: return false
	return true

func reach(attack: String) -> float: return attacks[attack].range

func start(attack: String, which: int, at: Vector3, pace := 1.0) -> bool:
	if demon.body.is_limp() or doing != "": return false
	side = which; doing = attack; _told = false; demon.eyes.attack(); demon.face.strain(1.0, 1.1); demon.body.strike(attacks[attack], which, demon.to_local(at), pace); return true

## Reach for a place with a free hand and hang on to it. The arm is posed by the walk (Menace.Gait); once the hand is there, it pulls.
## With a body to hold (Mind.you.body) it takes the nearest part of it and goes where that goes.
var _pull_v := Vector3.ZERO; var _hand_was := Vector3.ZERO; var _hand_t := 0.0; var grip_on := ""; var low := false; var chew := 0.0; var passed := 0.0; var _watched := 0.0      # body time since the last watch (s): how long a push has to last
func seize(which: int, at: Vector3) -> void:
	var c := can_do(); var z := "_r" if which == 0 else "_l"; if c["reach" + z] < 0.35 or c["grip" + z] < 0.3: release(); return
	if holding and grip_side == which: return
	grip_side = which; grip_at = at; low = false; holding = false; _grip_until = demon.body.status().time + 3.0; var y := _body_of_you(); grip_on = y.nearest(at, ["shoulder_r", "shoulder_l", "arm_r", "arm_l", "collar"]) if y else ""

## From the floor: the hand that has just closed on your ankle stays there.
func hang_low(which: int) -> void:
	var y := _body_of_you(); if y == null: return
	grip_side = which; low = true; holding = true; _grip_until = demon.body.status().time + 9.0; var hand := demon.to_global(demon.body.hand_pose(which).origin); grip_on = y.nearest(hand, ["ankle_r", "ankle_l"]); grip_at = y.spot(grip_on); demon.body.cling(true); chew = demon.body.status().time + 1.2; held.emit(which)

func release() -> void:
	if low: demon.body.cling(false)
	grip_side = -1; holding = false; low = false

var _slid := -9.0      # when it went down and its hand slid down your leg
func _body_of_you() -> PlayerBody: return demon.mind.yours if demon.mind and demon.mind.yours else Mind.you.get("body")
## You are solid: its chest, hips and head stop at yours.
func _bump() -> void:
	var y := _body_of_you()
	if y == null or demon.body.is_limp(): return
	if demon.mind and demon.body.status().time - demon.mind._rammed < 0.5:      # it has run into you: your weight takes the way off it
		for n in 2: demon.body.press(n, demon.global_basis.inverse() * (demon.mind._going * -SOAK).limit_length(500.0), passed)
	for q in [[0, 0.34], [1, 0.32], [2, 0.26]]:
		var at := demon.to_global(demon.body.lumps()[q[0]]); var off := at - y.axis(at.y); off.y = 0.0; var l := off.length()
		if l < q[1] and l > 0.01: demon.body.press(q[0], demon.global_basis.inverse() * (off / l * minf(260.0, (q[1] - l) * 2200.0)), passed)
const SOAK := 100.0; const SOAK_HAND := 240.0      # what your weight takes off one that has hold of you (N per m/s)
const ROOM := 0.5; const STIFF := 900.0      # and it keeps this far off you (m), pushed back this hard (N/m)
## Got you by running into you: the hand is already there.
func clinch() -> void:
	if grip_side < 0 or holding: return
	holding = true; _grip_until = demon.body.status().time + 3.5; held.emit(grip_side)

func _hang_on() -> void:
	if grip_side < 0: return
	var c := can_do(); var z := "_r" if grip_side == 0 else "_l"; var t: float = demon.body.status().time
	if demon.dead or demon.body.is_limp() and not holding or not demon.body.is_limp() and low or t > _grip_until or c["grip" + z] < 0.25: release(); return
	if demon.body.is_limp() and not low: low = true; _grip_until = t + 5.0; chew = t + 9.0; _slid = t; grip_on = _body_of_you().nearest(demon.to_global(demon.body.position()), ["ankle_r", "ankle_l"]) if _body_of_you() else grip_on       # off its feet and still hanging on: you haul it along
	var y := _body_of_you(); if y and grip_on != "": grip_at = y.spot(grip_on)
	var hand := demon.to_global(demon.body.hand_pose(grip_side).origin)
	if not holding and y and not low: grip_on = y.nearest(hand, ["shoulder_r", "shoulder_l", "arm_r", "arm_l", "collar", "chest_r", "chest_l"]); grip_at = y.spot(grip_on)      # whatever its hand finds first
	var gap := grip_at - hand; var far := gap.length(); _pull_v = _pull_v.lerp((hand - _hand_was) / maxf(t - _hand_t, 0.005), 0.3) if t > _hand_t else _pull_v; _hand_was = hand; _hand_t = t
	if not holding:
		if far < 0.5: var own_ := (gap * 260.0 - _pull_v * 25.0).limit_length(55.0); var J := demon.global_basis.inverse(); demon.body.press(5 if grip_side == 0 else 6, J * own_, passed); demon.body.press(0, J * -own_, passed)      # reaches with all its arm has
		if far < 0.17: holding = true; _grip_until = t + 6.0; held.emit(grip_side)
	elif far < 1.1 and not low and demon.body.status().falling: pass            # going down: it does not let go of you for that
	elif far > (0.75 + 1.2 * maxf(0.0, 1.0 - (t - _slid)) if low else 0.68): release(); return
	if holding:
		var I := demon.global_basis.inverse(); var arm := 5 if grip_side == 0 else 6; var tug := gap * 900.0 - _pull_v * 60.0
		if low: demon.body.press(arm, I * (gap * 2200.0 - _pull_v * 90.0).limit_length(560.0), passed)                      # hauled along the floor
		else:   # its own arm does the holding, so what the hand is pulled with pushes back on its chest; only past arm's length does it get dragged
			var own := tug.limit_length(70.0); demon.body.press(arm, I * own, passed); demon.body.press(0, I * -own, passed)
			if far > 0.2: demon.body.press(0, I * (gap.normalized() * minf(90.0, (far - 0.2) * 320.0)), passed)
	if holding and not low and y and demon.mind and demon.pulling_up():      # came at you at a run and has hold of you: your weight takes the way off it
		var v := demon.mind._going - y.vel; v.y = 0.0; var away := demon.to_global(demon.body.position()) - demon.mind.target; away.y = 0.0; var l := maxf(away.length(), 0.05)
		demon.body.press(0, demon.global_basis.inverse() * (v * -SOAK_HAND + away / l * maxf(0.0, ROOM - l) * STIFF).limit_length(420.0), passed)
	if low and t > chew: chew = t + 1.4; struck.emit("grab", 1.0, grip_at); demon.face.bite(); demon.say("bite")

## Lunge with the head and snap the teeth shut. Needs no arms at all.
var _bite_at := 0.0
func bite() -> bool:
	if demon.body.is_limp() or doing != "" or not demon.face.alive: return false
	doing = "bite"; _told = false; _bite_at = demon.body.status().time; demon.eyes.attack(); demon.face.bite(); demon.say("growl"); return true

## 0..1: how far the lunge has got.
func lunge() -> float:
	if doing != "bite": return 0.0
	var t: float = demon.body.status().time - _bite_at; return smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.45, 0.95, t))

func teeth() -> void:   # they have come together
	if doing != "bite" or _told: return
	var by := demon.to_global(demon.body.bone_middle(demon.head_bone)).distance_to(demon.mind.target); _told = true; if by < 0.52: struck.emit("bite", 3.0, demon.mind.target)
	else: missed.emit("bite", by)

## Knocked out of an attack.
func keep_hold() -> void: doing = ""; demon.body.rest_arms()      # drops the blow, not the grip
func spoil() -> void: if doing != "": var d := doing; doing = ""; demon.body.rest_arms(); if not _told: missed.emit(d, 9.0)

func go(at: Vector3, stop_within := 0.6, speed := 0.0) -> void: var p := demon.to_local(at); p.y = 0.0; demon.body.walk_to(p, speed, stop_within)
func halt() -> void: demon.body.halt()
func distance(at: Vector3) -> float: var p := demon.to_local(at) - demon.body.position(); p.y = 0.0; return p.length()

func pick_up(side: int) -> void:
	var k := lost_kind
	if is_instance_valid(lost): lost.queue_free()
	lost = null; hold(k, side)

func hold(what: String, side := 0) -> void:
	release(); _from = Transform3D(); _pass = 0.0; if _prop: _from = _prop.transform; _pass = 1.0 if what in [weapon, kind] else 0.0; _prop.queue_free(); _prop = null
	demon.body.drop_weapon(); _left = 0; kind = what if GUNS.has(what) else "gun"; weapon = "gun" if GUNS.has(what) else what
	if weapon == "gun": demon.body.gun_shape(GUNS[kind].kg, GUNS[kind].fore, GUNS[kind].mouth)
	if what != "bare": demon.body.hold_weapon(WEAPONS.find(weapon), side); _prop = _make(what); demon.add_child(_prop)

## Let go: the weapon falls as an ordinary object.
func let_go() -> void:
	if weapon == "bare" or _prop == null: return
	var b := RigidBody3D.new(); b.mass = 1.5; var s := CollisionShape3D.new(); var q := BoxShape3D.new(); q.size = Vector3(0.5, 0.06, 0.3) if weapon == "club" else Vector3(0.14, 0.05, 0.6) if kind != "gun" else Vector3(0.14, 0.04, 0.2); s.shape = q; b.add_child(s); demon.get_parent().add_child(b); b.global_transform = _prop.global_transform.orthonormalized(); _prop.reparent(b); _prop.transform = Transform3D.IDENTITY; _prop = null
	if is_instance_valid(lost): lost.queue_free()
	lost = b; lost_kind = kind if weapon == "gun" else weapon; demon.body.drop_weapon(); weapon = "bare"; doing = ""

## Shot out of its hand. Which bones count as the hand, and how the weapon flies off.
const HAND := ["lunate", "scaphoid", "pisiform", "triquetrum", "capitate", "trapezium", "trapezoid", "hamate", "firstmc", "secondmc", "thirdmc", "fourthmc", "fifthmc", "proximal", "distal", "2proxph", "3proxph", "4proxph", "5proxph", "midph2", "midph3", "midph4", "midph5", "distph2", "distph3", "distph4", "distph5"]
func disarmed_by(bone: int, dir: Vector3, much: float) -> bool:
	if weapon == "bare": return false
	var n: String = demon.body.bones()[bone].n; if not n.ends_with("_r" if demon.body.arm_state().weapon_side == 0 else "_l") or not HAND.has(n.split("_")[0]): return false
	knocked(dir, much); return true
func knocked(dir: Vector3, much: float) -> void:
	let_go(); if is_instance_valid(lost): lost.linear_velocity = dir * clampf(much * 0.35, 1.5, 5.0) + Vector3(randf_range(-0.8, 0.8), 2.2, 0); lost.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))

## How far along this line the weapon itself is, or -1: you can shoot that out of its hand too.
func weapon_on(from: Vector3, dir: Vector3) -> float:
	if weapon == "bare" or _prop == null: return -1.0
	var x := _prop.global_transform; var ax := Vector3(0.85, 0, 0.5).normalized(); var long: bool = GUNS[kind].fore > 0.0; var a := x * (ax * -0.08 if weapon == "club" else Vector3(0.09, 0, -0.05) if long else Vector3(0.02, 0, 0.0)); var b := x * (ax * 0.55 if weapon == "club" else Vector3(-0.14, 0, 0.42) if long else Vector3(0.055, 0, 0.19))
	var p := Geometry3D.get_closest_points_between_segments(from, from + dir * 30.0, a, b); return from.distance_to(p[0]) if p[0].distance_to(p[1]) < (0.028 if weapon == "club" else 0.035) else -1.0

## Point the gun. Returns how far off it is, in degrees. Call every frame while aiming.
func aim(at: Vector3, both := true) -> float: demon.body.aim_at(demon.to_local(at), both); return demon.body.arm_state().aim_error
func shoot() -> void:
	_left = GUNS[kind].burst; _next_shot = 0.0; _fire()
func _fire() -> void:   # one shot of a burst
	var g: Dictionary = GUNS[kind]; var s := demon.body.arm_state(); _left -= 1; _next_shot = demon.body.status().time + g.gap; demon.body.fire(g.kick); fired.emit(demon.to_global(s.muzzle), (demon.global_basis * s.aim).normalized(), s.aim_error)
func lower() -> void: demon.body.rest_arms()

## Once a frame, after the physics has been collected.
func watch() -> void:
	if _prop:
		var w: int = demon.body.arm_state().weapon_side; _pass = maxf(0.0, _pass - 0.1); _prop.transform = demon.body.hand_pose(w).interpolate_with(_from, smoothstep(0.0, 1.0, _pass))
		if can_do()["grip" + ("_r" if w == 0 else "_l")] < 0.18: let_go()   # the hand simply can't hold it
	if _left > 0 and demon.body.status().time >= _next_shot: if weapon == "gun" and not demon.dead: _fire()
	passed = Mind.since(_watched, demon.body.status().time); _watched = demon.body.status().time
	if passed > 0.0: _hang_on(); _bump()
	if doing == "": return
	if doing == "bite": if demon.body.is_limp() or demon.body.status().time - _bite_at > 1.0: doing = ""
	if doing in ["", "bite"]: return
	var s := demon.body.arm_state()
	if s.hit and not _told: _told = true; struck.emit(doing, s.hit_speed, demon.to_global(s.hit_at))
	if not s.busy or demon.body.is_limp(): var d := doing; doing = ""; if not _told: missed.emit(d, s.nearest)

static func _make(what: String) -> Node3D:   # simple shapes; the hand frame has +X to the thumb, +Z along the fingers
	if what == "club": return DockPipe.make()
	if GUNS.has(what) and GUNS[what].has("look"): return _long(what)
	var n := Node3D.new(); var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.16, 0.15, 0.15); iron.metallic = 0.9; iron.roughness = 0.42; var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.09, 0.05, 0.03); wood.roughness = 0.8
	var add := func(m: Mesh, mat: Material, t: Transform3D): var o := MeshInstance3D.new(); o.mesh = m; o.material_override = mat; o.transform = t; n.add_child(o)
	if what == "club":
		var ax := Vector3(0.85, 0, 0.5).normalized(); var b := Basis(Quaternion(Vector3.UP, ax)); var h := CylinderMesh.new(); h.top_radius = 0.019; h.bottom_radius = 0.014; h.height = 0.52; add.call(h, wood, Transform3D(b, ax * 0.17)); var c := CylinderMesh.new(); c.top_radius = 0.045; c.bottom_radius = 0.032; c.height = 0.2; c.radial_segments = 8; add.call(c, iron, Transform3D(b, ax * 0.47))
		for i in 12: var a := TAU * i / 6.0 + (0.5 if i > 5 else 0.0); var r := b * Vector3(cos(a), 0, sin(a)); var k := CylinderMesh.new(); k.top_radius = 0.0; k.bottom_radius = 0.008; k.height = 0.045; add.call(k, iron, Transform3D(Basis(Quaternion(Vector3.UP, r)), ax * (0.43 if i < 6 else 0.51) + r * 0.055))
	else:
		var box := func(s: Vector3, at: Vector3, m: Material): var q := BoxMesh.new(); q.size = s; add.call(q, m, Transform3D(Basis.IDENTITY, at))
		box.call(Vector3(0.036, 0.028, 0.2), Vector3(0.055, 0, 0.075), iron); box.call(Vector3(0.012, 0.012, 0.03), Vector3(0.05, 0, 0.19), iron); box.call(Vector3(0.1, 0.026, 0.045), Vector3(-0.005, 0, 0.0), wood); box.call(Vector3(0.01, 0.006, 0.012), Vector3(0.078, 0, 0.165), iron)
	return n

## The player's own long guns, turned to lie in this hand, with a stock. Built once, while loading: it takes 0.15 s and makes shaders. After that each is a copy.
static var kept := {}
static func _long(what: String) -> Node3D:
	if not kept.has(what):
		var first := _build_long(what); for q in first.find_children("*", "", true, false): q.owner = first
		var p := PackedScene.new(); p.pack(first); kept[what] = p; first.free()
	return kept[what].instantiate()
static func _build_long(what: String) -> Node3D:
	var f := FirstPerson.new(); var g: Node3D = f._guns[Guns.lying(GUNS[what].look)].duplicate(); f.free(); var root := Node3D.new(); var n := Node3D.new(); root.add_child(n); n.rotation.y = -PI / 6.0; n.add_child(g); g.visible = true; var k := 1.3      # the grip leans 30 degrees from the barrel (Arms::tilt)
	g.transform = Transform3D(Basis(Vector3(0, k, 0), Vector3(k, 0, 0), Vector3(0, 0, -k)), Vector3(0.045 * k, 0, 0.018 * k)); var plain := Shader.new(); plain.code = (load("res://player/surface.gdshader") as Shader).code.replace("Z_CLIP_SCALE = 0.5;", "")
	for m in g.find_children("*", "MeshInstance3D", true, false): m.layers = 1; m.visible = true; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; var q: ShaderMaterial = m.material_override.duplicate(); q.shader = plain; m.material_override = q
	var black := StandardMaterial3D.new(); black.albedo_color = Color(0.03, 0.03, 0.032); black.roughness = 0.6
	for b in [[Vector3(0.022, 0.02, 0.2), Vector3(0.075, 0, -0.13)], [Vector3(0.12, 0.03, 0.05), Vector3(0.04, 0, -0.245)]]: var o := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = b[0]; x.material = black; o.mesh = x; o.position = b[1]; n.add_child(o)
	return root
