class_name Fighter
extends Node
## What one demon can do to you, as plain commands. It decides nothing: a player test, a script or a behaviour tree calls it.
## What a hit MEANS is left to whoever listens to the signals, so the game can change its mind: damage, a grab, knocking your aim off.

signal struck(attack: String, speed: float, at: Vector3)     ## the hand or weapon reached the target, at this speed (m/s)
signal missed(attack: String, by: float)                     ## closest it came, in metres
signal held(side: int)                                   ## a hand has hold of you
signal fired(from: Vector3, dir: Vector3, error_deg: float)  ## a shot, along where the barrel really points

const WEAPONS := ["bare", "club", "gun"]
static var attacks := {}

var demon: DemonView
var weapon := "bare"
var side := 0           # the arm it is using
var doing := ""          # the attack in progress
var lost: RigidBody3D; var lost_kind := ""   # what it dropped, and where
var grip_side := -1; var grip_at := Vector3.ZERO; var holding := false; var _grip_until := 0.0   # the hand that holds on to you while the other one hits
var _told := false; var _prop: Node3D; var _from: Transform3D; var _pass := 0.0; var _aim_time := 0.0; var _steady := 0.0

func _init(d: DemonView) -> void:
	demon = d; if attacks.is_empty(): attacks = JSON.parse_string(FileAccess.get_file_as_string("res://data/attacks.json"))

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
func seize(which: int, at: Vector3) -> void:
	var c := can_do(); var z := "_r" if which == 0 else "_l"; if c["reach" + z] < 0.35 or c["grip" + z] < 0.3: grip_side = -1; holding = false; return
	grip_side = which; grip_at = at; _grip_until = demon.body.status().time + 3.0

func release() -> void: grip_side = -1; holding = false

func _hang_on() -> void:
	if grip_side < 0: return
	var c := can_do(); var z := "_r" if grip_side == 0 else "_l"
	if demon.dead or demon.body.is_limp() or demon.body.status().time > _grip_until or c["grip" + z] < 0.25: release(); return
	var hand := demon.to_global(demon.body.hand_pose(grip_side).origin); var gap := grip_at - hand; var far := gap.length()
	if not holding: if far < 0.16: holding = true; held.emit(grip_side)
	elif far > 0.34: release(); return
	if holding: demon.body.press(5 if grip_side == 0 else 6, demon.global_basis.inverse() * (gap * 700.0).limit_length(110.0), 0.02)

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
func spoil() -> void: if doing != "": var d := doing; doing = ""; demon.body.rest_arms(); if not _told: missed.emit(d, 9.0)

func go(at: Vector3, stop_within := 0.6, speed := 0.0) -> void: var p := demon.to_local(at); p.y = 0.0; demon.body.walk_to(p, speed, stop_within)
func halt() -> void: demon.body.halt()
func distance(at: Vector3) -> float: var p := demon.to_local(at) - demon.body.position(); p.y = 0.0; return p.length()

func pick_up(side: int) -> void:
	var k := lost_kind
	if is_instance_valid(lost): lost.queue_free()
	lost = null; hold(k, side)

func hold(what: String, side := 0) -> void:
	release(); _from = Transform3D(); _pass = 0.0; if _prop: _from = _prop.transform; _pass = 1.0 if weapon == what else 0.0; _prop.queue_free(); _prop = null
	demon.body.drop_weapon(); weapon = what
	if what != "bare": demon.body.hold_weapon(WEAPONS.find(what), side); _prop = _make(what); demon.add_child(_prop)

## Let go: the weapon falls as an ordinary object.
func let_go() -> void:
	if weapon == "bare" or _prop == null: return
	var b := RigidBody3D.new(); b.mass = 1.5; var s := CollisionShape3D.new(); var q := BoxShape3D.new(); q.size = Vector3(0.5, 0.06, 0.3) if weapon == "club" else Vector3(0.14, 0.04, 0.2); s.shape = q; b.add_child(s); demon.get_parent().add_child(b); b.global_transform = _prop.global_transform.orthonormalized(); _prop.reparent(b); _prop.transform = Transform3D.IDENTITY; _prop = null
	if is_instance_valid(lost): lost.queue_free()
	lost = b; lost_kind = weapon; demon.body.drop_weapon(); weapon = "bare"; doing = ""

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
	var x := _prop.global_transform; var ax := Vector3(0.85, 0, 0.5).normalized(); var a := x * (ax * -0.08 if weapon == "club" else Vector3(0.02, 0, 0.0)); var b := x * (ax * 0.55 if weapon == "club" else Vector3(0.055, 0, 0.19))
	var p := Geometry3D.get_closest_points_between_segments(from, from + dir * 30.0, a, b); return from.distance_to(p[0]) if p[0].distance_to(p[1]) < (0.028 if weapon == "club" else 0.035) else -1.0

## Point the gun. Returns how far off it is, in degrees. Call every frame while aiming.
func aim(at: Vector3, both := true) -> float: demon.body.aim_at(demon.to_local(at), both); return demon.body.arm_state().aim_error
func shoot() -> void:
	var s := demon.body.arm_state(); demon.body.fire(3.2); fired.emit(demon.to_global(s.muzzle), (demon.global_basis * s.aim).normalized(), s.aim_error)
func lower() -> void: demon.body.rest_arms()

## Once a frame, after the physics has been collected.
func watch() -> void:
	if _prop:
		var w: int = demon.body.arm_state().weapon_side; _pass = maxf(0.0, _pass - 0.05); _prop.transform = demon.body.hand_pose(w).interpolate_with(_from, smoothstep(0.0, 1.0, _pass))
		if can_do()["grip" + ("_r" if w == 0 else "_l")] < 0.12: let_go()   # the hand simply can't hold it
	_hang_on()
	if doing == "": return
	if doing == "bite": if demon.body.is_limp() or demon.body.status().time - _bite_at > 1.0: doing = ""
	if doing in ["", "bite"]: return
	var s := demon.body.arm_state()
	if s.hit and not _told: _told = true; struck.emit(doing, s.hit_speed, demon.to_global(s.hit_at))
	if not s.busy or demon.body.is_limp(): var d := doing; doing = ""; if not _told: missed.emit(d, s.nearest)

static func _make(what: String) -> Node3D:   # simple shapes; the hand frame has +X to the thumb, +Z along the fingers
	if what == "club": return DockPipe.make()
	var n := Node3D.new(); var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.16, 0.15, 0.15); iron.metallic = 0.9; iron.roughness = 0.42; var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.09, 0.05, 0.03); wood.roughness = 0.8
	var add := func(m: Mesh, mat: Material, t: Transform3D): var o := MeshInstance3D.new(); o.mesh = m; o.material_override = mat; o.transform = t; n.add_child(o)
	if what == "club":
		var ax := Vector3(0.85, 0, 0.5).normalized(); var b := Basis(Quaternion(Vector3.UP, ax)); var h := CylinderMesh.new(); h.top_radius = 0.019; h.bottom_radius = 0.014; h.height = 0.52; add.call(h, wood, Transform3D(b, ax * 0.17)); var c := CylinderMesh.new(); c.top_radius = 0.045; c.bottom_radius = 0.032; c.height = 0.2; c.radial_segments = 8; add.call(c, iron, Transform3D(b, ax * 0.47))
		for i in 12: var a := TAU * i / 6.0 + (0.5 if i > 5 else 0.0); var r := b * Vector3(cos(a), 0, sin(a)); var k := CylinderMesh.new(); k.top_radius = 0.0; k.bottom_radius = 0.008; k.height = 0.045; add.call(k, iron, Transform3D(Basis(Quaternion(Vector3.UP, r)), ax * (0.43 if i < 6 else 0.51) + r * 0.055))
	else:
		var box := func(s: Vector3, at: Vector3, m: Material): var q := BoxMesh.new(); q.size = s; add.call(q, m, Transform3D(Basis.IDENTITY, at))
		box.call(Vector3(0.036, 0.028, 0.2), Vector3(0.055, 0, 0.075), iron); box.call(Vector3(0.012, 0.012, 0.03), Vector3(0.05, 0, 0.19), iron); box.call(Vector3(0.1, 0.026, 0.045), Vector3(-0.005, 0, 0.0), wood); box.call(Vector3(0.01, 0.006, 0.012), Vector3(0.078, 0, 0.165), iron)
	return n
