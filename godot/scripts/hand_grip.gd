class_name HandGrip
extends RefCounted
## Closes a demon's hands on what it holds. Only what you see: the physics keeps its own, open hand, so aim and blows are unchanged.
## Hand frame (Demon.hand_pose): +X to the thumb, +Z along the fingers, palm to -Y on the right hand and +Y on the left.

## How each thing is held. fingers: [index, the other three], each the slope of its three bones from straight ahead (0) towards the palm
## (90) and back again (180), in degrees. aside: how far the index leans to the thumb. thumb: the way its three bones point (x thumb, y palm, z ahead).
## front: for the other hand on a long gun: how far along the barrel and how far up its palm lies, seen from the gun (m).
const PISTOL := {fingers = [[10, 35, 65], [8, 82, 120]], aside = 0.3, thumb = [Vector3(0.15, 0.75, 0.62), Vector3(0.05, 0.35, 0.93), Vector3(0.0, 0.0, 1.0)]}
const HOLDS := {
	gun = PISTOL,
	rifle = {fingers = [[8, 30, 60], [8, 80, 105]], aside = 0.45, thumb = PISTOL.thumb, front = Vector2(0.25, 0.073)},
	shotgun = {fingers = [[8, 30, 60], [8, 80, 105]], aside = 0.45, thumb = PISTOL.thumb, front = Vector2(0.25, 0.068)},
	club = {fingers = [[50, 125, 190], [50, 125, 190]], aside = 0.0, thumb = [Vector3(0.2, 0.7, 0.68), Vector3(0.0, 0.7, 0.7), Vector3(-0.3, 0.4, 0.85)]}}
const FRONT := {fingers = [[10, 70, 95], [10, 70, 95]], aside = 0.0, thumb = [Vector3(0.75, 0.3, 0.5), Vector3(0.7, 0.7, 0.0), Vector3(0.6, 0.75, -0.2)]}
const FINGERS := [["2proxph", "midph2", "distph2"], ["3proxph", "midph3", "distph3"], ["4proxph", "midph4", "distph4"], ["5proxph", "midph5", "distph5"]]
const THUMB := ["firstmc", "proximal_thumb", "distal_thumb"]
const WRIST := ["lunate", "scaphoid", "pisiform", "triquetrum", "capitate", "trapezium", "trapezoid", "hamate", "secondmc", "thirdmc", "fourthmc", "fifthmc"]
const QUICK := 8.0       # how fast a hand shuts and opens (1/s)
const NEAR := 0.10       # the front hand takes hold once it is this close to its place on the gun (m),
const FAR := 0.20        # and begins to turn towards it from here

var _view: DemonView; var _sides: Array[Dictionary] = []; var _shut := [0.0, 0.0, 0.0, 0.0]; var _last := {}; var _what := "gun"; var _armed := 0; var _at := -1.0      # _what, _armed: what it holds or has just let go of, and in which hand. _last: the same for each hand

func _init(v: DemonView) -> void:
	_view = v
	for s in (4 if v.four_arms() else 2):
		var z: String = ["_r", "_l"][s % 2]; var w := "low_" if s > 1 else ""; var find := func(n: String) -> int: return v._bone(w + n + z)
		var chains := [THUMB.map(find)]; for f: Array in FINGERS: chains.append(f.map(find))
		var all := WRIST.map(find); for c: Array in chains: all.append_array(c)
		# the way each bone points, in its own space: to the next joint, and the last one to its own middle
		var along := {}
		for c: Array in chains:
			for i in 3:
				var to: Vector3 = v.body.bone_pose(c[i + 1]).origin if i < 2 else v.body.bone_middle(c[i])
				along[c[i]] = (v.body.bone_pose(c[i]).affine_inverse() * to).normalized()
		_sides.append({chains = chains, all = all, along = along, palm = find.call("thirdmc"), radius = find.call("radius"), ulna = find.call("ulna"), lunate = find.call("lunate")})

## Once a picture, after the bones are where the physics has them.
func close(sk: Skeleton3D) -> void:
	var f := _view.fighter; var t := f._watched; var dt := clampf(t - _at, 0.0, 0.1) if _at >= 0.0 and t >= _at else 1.0; _at = t
	var now := {}; if f.weapon != "bare" and f._prop: _armed = f.armed; _what = f.kind if f.weapon == "gun" else f.weapon; now[_armed] = _what
	for h: int in f.more: now[h] = f.more[h].kind if f.more[h].weapon == "gun" else f.more[h].weapon
	_last.merge(now, true)
	if now.is_empty() and _shut.max() <= 0.0: return
	var long: bool = HOLDS[_what].has("front"); var gun := _hand(sk, _armed)
	if long: gun.basis *= Basis(Vector3.UP, -PI / 6.0)      # its grip leans 30 degrees from the barrel (Arms::tilt)
	for s in _sides.size():
		var front := long and s == _armed ^ 1 and not now.has(s)
		_shut[s] = move_toward(_shut[s], 1.0 if now.has(s) else _near(sk, s, gun) if front and now.size() else 0.0, dt * QUICK); var k := smoothstep(0.0, 1.0, _shut[s])
		if k <= 0.0: continue
		if long and s == _armed: _meet(sk, s, gun, k)
		elif front: _reach(sk, s, gun, k)
		_curl(sk, s, FRONT if front else HOLDS[_last.get(s, _what)], k)

func _hand(sk: Skeleton3D, s: int) -> Transform3D: return sk.get_bone_global_pose(_sides[s].palm) * Transform3D(Basis.IDENTITY, Vector3(0, 0.03 if s % 2 else -0.03, 0.03))

func _turn(sk: Skeleton3D, bones: Array, about: Vector3, q: Quaternion) -> void:
	var x := Transform3D(Basis.IDENTITY, about) * Transform3D(Basis(q), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -about)
	for i: int in bones: sk.set_bone_global_pose(i, x * sk.get_bone_global_pose(i))

func _bend(sk: Skeleton3D, bones: Array, about: Vector3, from: Vector3, to: Vector3, most: float) -> void:
	var axis := from.cross(to); if axis.length_squared() < 1e-10: return
	_turn(sk, bones, about, Quaternion(axis.normalized(), minf(from.angle_to(to), most)))

## The hand on the grip of a long gun: the wrist bends until the fingers lie across the grip, and the forearm swings to bring the hand back to it.
func _meet(sk: Skeleton3D, s: int, gun: Transform3D, k: float) -> void:
	var d := _sides[s]; _bend(sk, d.all, sk.get_bone_global_pose(d.lunate).origin, _hand(sk, s).basis.z, gun.basis.z, 0.5 * k)
	var elbow := sk.get_bone_global_pose(d.ulna).origin; _bend(sk, [d.radius, d.ulna] + d.all, elbow, _hand(sk, s).origin - elbow, gun.origin - elbow, 0.3 * k)

## Where the front hand belongs, and how near it is to it, 0 to 1.
func _place(s: int, gun: Transform3D) -> Vector3:
	var at: Vector2 = HOLDS[_what].front; return gun * Vector3(at.y, -0.005 if s % 2 else 0.005, at.x)
func _near(sk: Skeleton3D, s: int, gun: Transform3D) -> float: return 1.0 - smoothstep(NEAR, FAR, _hand(sk, s).origin.distance_to(_place(s, gun)))

## The front hand: the forearm rolls until the palm is up against the gun, and swings the last bit to it.
func _reach(sk: Skeleton3D, s: int, gun: Transform3D, k: float) -> void:
	var d := _sides[s]; var up := gun.basis.x; var facing := 1.0 if s % 2 else -1.0; var to := _place(s, gun)
	var elbow := sk.get_bone_global_pose(d.ulna).origin; var wrist := sk.get_bone_global_pose(d.lunate).origin; var line := (wrist - elbow).normalized()
	var palm := _hand(sk, s).basis.y * facing; _turn(sk, [d.radius] + d.all, wrist, Quaternion(line, palm.slide(line).signed_angle_to(up.slide(line), line) * k))
	_bend(sk, d.all, wrist, _hand(sk, s).basis.y * facing, up, 0.6 * k)
	_bend(sk, d.all, wrist, _hand(sk, s).basis.z, gun.basis.y * facing, 0.45 * k)      # and the fingers go across it, not along it
	_bend(sk, [d.radius, d.ulna] + d.all, elbow, _hand(sk, s).origin - elbow, to - elbow, 0.35 * k)

func _curl(sk: Skeleton3D, s: int, how: Dictionary, k: float) -> void:
	var d := _sides[s]; var h := _hand(sk, s).basis; var palm := h.y * (1.0 if s % 2 else -1.0)
	for c in 5:
		var bones: Array = d.chains[c]; var at := sk.get_bone_global_pose(bones[0]).origin
		for i in 3:
			var x := sk.get_bone_global_pose(bones[i]); var next := sk.get_bone_global_pose(bones[i + 1]).origin - x.origin if i < 2 else Vector3.ZERO; var way: Vector3
			if c == 0: var w: Vector3 = how.thumb[i]; way = h.x * w.x + palm * w.y + h.z * w.z
			else: var a := deg_to_rad(how.fingers[mini(c - 1, 1)][i]); way = h.z * cos(a) + palm * sin(a) + h.x * (how.aside if c == 1 else 0.0)
			var q := Quaternion.IDENTITY.slerp(Quaternion((x.basis * (d.along[bones[i]] as Vector3)).normalized(), way.normalized()), k)
			sk.set_bone_global_pose(bones[i], Transform3D(Basis(q) * x.basis, at)); at += q * next
