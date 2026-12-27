class_name Fighter
extends Node
## What one demon can do to you, as plain commands. It decides nothing: a player test, a script or a behaviour tree calls it.
## What a hit MEANS is left to whoever listens to the signals, so the game can change its mind: damage, a grab, knocking your aim off.

signal struck(attack: String, speed: float, at: Vector3)     ## the hand or weapon reached the target, at this speed (m/s)
signal missed(attack: String, by: float)                     ## closest it came, in metres
signal fired(from: Vector3, dir: Vector3, error_deg: float)  ## a shot, along where the barrel really points

const WEAPONS := ["bare", "club", "gun"]
static var attacks := {}

var demon: DemonView
var weapon := "bare"
var side := 0           # the arm it is using
var doing := ""          # the attack in progress
var lost: RigidBody3D; var lost_kind := ""   # what it dropped, and where
var _told := false; var _prop: Node3D; var _from: Transform3D; var _pass := 0.0; var _aim_time := 0.0; var _steady := 0.0

func _init(d: DemonView) -> void:
	demon = d; if attacks.is_empty(): attacks = JSON.parse_string(FileAccess.get_file_as_string("res://data/attacks.json"))

func can_do() -> Dictionary: return demon.mind.can if demon.mind and demon.mind.can.size() else demon.body.abilities()

## Is this attack possible now, with what the body has left? side 0 = right, 1 = left.
func able(attack: String, side: int) -> bool:
	var a: Dictionary = attacks[attack]; var c := can_do(); var z := "_r" if side == 0 else "_l"
	if a.get("weapon", "bare") != "bare" and (weapon != a.weapon or demon.body.arm_state().weapon_side != side): return false
	for k in a.needs: if c[k + z] < a.needs[k]: return false
	return true

func reach(attack: String) -> float: return attacks[attack].range

func start(attack: String, which: int, at: Vector3, pace := 1.0) -> bool:
	if demon.body.is_limp() or doing != "": return false
	side = which; doing = attack; _told = false; demon.eyes.attack(); demon.body.strike(attacks[attack], which, demon.to_local(at), pace); return true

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
	_from = Transform3D(); _pass = 0.0; if _prop: _from = _prop.transform; _pass = 1.0 if weapon == what else 0.0; _prop.queue_free(); _prop = null
	demon.body.drop_weapon(); weapon = what
	if what != "bare": demon.body.hold_weapon(WEAPONS.find(what), side); _prop = _make(what); demon.add_child(_prop)

## Let go: the weapon falls as an ordinary object.
func let_go() -> void:
	if weapon == "bare" or _prop == null: return
	var b := RigidBody3D.new(); b.mass = 1.5; var s := CollisionShape3D.new(); var q := BoxShape3D.new(); q.size = Vector3(0.5, 0.06, 0.3) if weapon == "club" else Vector3(0.14, 0.04, 0.2); s.shape = q; b.add_child(s); demon.get_parent().add_child(b); b.global_transform = _prop.global_transform; _prop.reparent(b); _prop.transform = Transform3D.IDENTITY; _prop = null
	if is_instance_valid(lost): lost.queue_free()
	lost = b; lost_kind = weapon; demon.body.drop_weapon(); weapon = "bare"; doing = ""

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
	if doing == "": return
	var s := demon.body.arm_state()
	if s.hit and not _told: _told = true; struck.emit(doing, s.hit_speed, demon.to_global(s.hit_at))
	if not s.busy or demon.body.is_limp(): var d := doing; doing = ""; if not _told: missed.emit(d, s.nearest)

static func _make(what: String) -> Node3D:   # simple shapes; the hand frame has +X to the thumb, +Z along the fingers
	var n := Node3D.new(); var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.16, 0.15, 0.15); iron.metallic = 0.9; iron.roughness = 0.42; var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.09, 0.05, 0.03); wood.roughness = 0.8
	var add := func(m: Mesh, mat: Material, t: Transform3D): var o := MeshInstance3D.new(); o.mesh = m; o.material_override = mat; o.transform = t; n.add_child(o)
	if what == "club":
		var ax := Vector3(0.85, 0, 0.5).normalized(); var b := Basis(Quaternion(Vector3.UP, ax)); var h := CylinderMesh.new(); h.top_radius = 0.019; h.bottom_radius = 0.014; h.height = 0.52; add.call(h, wood, Transform3D(b, ax * 0.17)); var c := CylinderMesh.new(); c.top_radius = 0.045; c.bottom_radius = 0.032; c.height = 0.2; c.radial_segments = 8; add.call(c, iron, Transform3D(b, ax * 0.47))
		for i in 12: var a := TAU * i / 6.0 + (0.5 if i > 5 else 0.0); var r := b * Vector3(cos(a), 0, sin(a)); var k := CylinderMesh.new(); k.top_radius = 0.0; k.bottom_radius = 0.008; k.height = 0.045; add.call(k, iron, Transform3D(Basis(Quaternion(Vector3.UP, r)), ax * (0.43 if i < 6 else 0.51) + r * 0.055))
	else:
		var box := func(s: Vector3, at: Vector3, m: Material): var q := BoxMesh.new(); q.size = s; add.call(q, m, Transform3D(Basis.IDENTITY, at))
		box.call(Vector3(0.036, 0.028, 0.2), Vector3(0.055, 0, 0.075), iron); box.call(Vector3(0.012, 0.012, 0.03), Vector3(0.05, 0, 0.19), iron); box.call(Vector3(0.1, 0.026, 0.045), Vector3(-0.005, 0, 0.0), wood); box.call(Vector3(0.01, 0.006, 0.012), Vector3(0.078, 0, 0.165), iron)
	return n
