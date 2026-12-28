class_name PlayerBody extends Node3D
## Your own body: what you see when you look down, what throws your shadow, what they shoot at and what they get hold of.
##   stand(eye, yaw, dt, down)   call every frame. eye: where you look from; down 0..1: how far you have ducked
##   elbows([right, left])       where the arms you see in front of you come from; the upper arms go there
##   arms([right, left])         or where the hands are, when you are seen from outside
##   seen(outside)               false: through your own eyes, without a head
##   pull(at)                    something drags at you from there, INF for nothing
##   spot(name)                  a place to get hold of: shoulder_r/l, arm_r/l, collar, belt, ankle_r/l
##   hit(from, dir)              how far along the line it hits you, or -1;   shapes(): what that is measured against
const LOOK := Vector3(0, 1.572, -0.095)                 # where the eyes sit in the standing body
const PARENT := {pelvis = "", chest = "pelvis", neck = "chest", upper_r = "chest", upper_l = "chest", fore_r = "upper_r", fore_l = "upper_l", thigh_r = "pelvis", thigh_l = "pelvis", shin_r = "thigh_r", shin_l = "thigh_l", foot_r = "shin_r", foot_l = "shin_l"}
const SPOTS := {shoulder_r = ["upper_r", Vector3(0.205, 1.375, -0.035)], shoulder_l = ["upper_l", Vector3(-0.205, 1.375, -0.035)], arm_r = ["upper_r", Vector3(0.27, 1.24, -0.02)], arm_l = ["upper_l", Vector3(-0.27, 1.24, -0.02)], collar = ["chest", Vector3(0.0, 1.35, -0.10)], chest_r = ["chest", Vector3(0.10, 1.26, -0.12)], chest_l = ["chest", Vector3(-0.10, 1.26, -0.12)], belt = ["pelvis", Vector3(0.0, 0.96, -0.12)], ankle_r = ["shin_r", Vector3(0.105, 0.17, -0.05)], ankle_l = ["shin_l", Vector3(-0.105, 0.17, -0.05)]}
# what a bullet can hit: bone, from, to, how thick
const SHAPES := [["neck", Vector3(0, 1.60, -0.005), Vector3(0, 1.53, -0.03), 0.095], ["chest", Vector3(0, 1.34, 0.015), Vector3(0, 1.14, 0.01), 0.15], ["chest", Vector3(0.14, 1.35, 0.02), Vector3(-0.14, 1.35, 0.02), 0.075], ["pelvis", Vector3(0.05, 0.96, 0.01), Vector3(-0.05, 0.96, 0.01), 0.125],
	["thigh_r", Vector3(0.095, 0.86, 0.01), Vector3(0.10, 0.52, 0.0), 0.085], ["thigh_l", Vector3(-0.095, 0.86, 0.01), Vector3(-0.10, 0.52, 0.0), 0.085], ["shin_r", Vector3(0.10, 0.45, 0.01), Vector3(0.106, 0.10, 0.02), 0.068], ["shin_l", Vector3(-0.10, 0.45, 0.01), Vector3(-0.106, 0.10, 0.02), 0.068],
	["upper_r", Vector3(0.19, 1.33, 0.02), Vector3(0.28, 1.13, 0.03), 0.062], ["upper_l", Vector3(-0.19, 1.33, 0.02), Vector3(-0.28, 1.13, 0.03), 0.062]]
var skel := Skeleton3D.new(); var _at := {}; var _pose := {}; var _id := {}; var _skins: Array[MeshInstance3D] = []; var _heads: Array[MeshInstance3D] = []
var yaw := 0.0; var _begun := false; var _feet := [Vector3.ZERO, Vector3.ZERO]; var _from := [Vector3.ZERO, Vector3.ZERO]; var _to := [Vector3.ZERO, Vector3.ZERO]; var _go := [1.0, 1.0]; var _fyaw := [0.0, 0.0]; var _was := Vector3.ZERO; var vel := Vector3.ZERO
var _elbow := [Vector3.INF, Vector3.INF]; var _hand := [Vector3.INF, Vector3.INF]; var _outside := false; var _pull := Vector3.INF; var _give := Vector3.ZERO; var stepped := 0
static var _inks := {}

func _init() -> void:
	name = "PlayerBody"; add_child(skel); var m: ArrayMesh = load("res://player/mesh/body.res")
	for b in m.get_meta("bones"): _at[b.n] = Vector3(b.at[0], b.at[1], b.at[2]); _id[b.n] = skel.add_bone(b.n)
	for n in _at: var p: String = PARENT[n]; if p != "": skel.set_bone_parent(_id[n], _id[p])
	for n in _at: var p: String = PARENT[n]; skel.set_bone_rest(_id[n], Transform3D(Basis.IDENTITY, _at[n] - (_at[p] if p != "" else Vector3.ZERO)))
	skel.reset_bone_poses(); var skin := skel.create_skin_from_rest_transforms(); var inks: Dictionary = m.get_meta("inks"); _make_inks()
	for i in m.get_surface_count():   # one node each, so the head can be left out
		var one := ArrayMesh.new(); var n := m.surface_get_name(i); one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i), [], {}, m.surface_get_format(i) & ~((1 << Mesh.ARRAY_FORMAT_CUSTOM_BASE) - 1))
		var o := MeshInstance3D.new(); o.mesh = one; o.name = n; o.material_override = _inks[inks[n]]; o.skin = skin; skel.add_child(o); o.skeleton = o.get_path_to(skel); o.extra_cull_margin = 1.0; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; _skins.append(o)
		if n in ["mask", "face", "eyes"]: _heads.append(o)
	seen(false)

static func _make_inks() -> void:
	if not _inks.is_empty(): return
	var sh := Shader.new(); sh.code = (load("res://player/surface.gdshader") as Shader).code.replace("pos = VERTEX; nrm = NORMAL;", "pos = CUSTOM0.xyz; nrm = CUSTOM1.xyz;").replace("Z_CLIP_SCALE = 0.5;", "").replace("vec3 n = normalize(nrm);", "vec3 n = nrm / max(length(nrm), 0.001); if (dot(n, n) < 0.5) { n = vec3(0.0, 1.0, 0.0); }").replace("NORMAL = normalize(NORMAL + mat3", "NORMAL = dot(NORMAL, NORMAL) < 0.1 ? VIEW : normalize(NORMAL * 1.0001 + mat3")
	var ink := func(n: String, grain: String, size: float, v: Dictionary) -> void:
		var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("grain", load("res://player/mesh/grain_%s.res" % grain)); m.set_shader_parameter("grain_size", size); for k: String in v: m.set_shader_parameter(k, v[k])
		_inks[n] = m
	ink.call("cloth", "cloth", 0.030, {base = Color(0.032, 0.043, 0.078), worn = Color(0.075, 0.095, 0.14), wear = 0.2, rough = 0.88, shine = 0.25, grain_deep = 0.8, grain_tint = 0.5})
	ink.call("web", "cloth", 0.022, {base = Color(0.070, 0.072, 0.052), worn = Color(0.19, 0.19, 0.15), wear = 0.4, rough = 0.85, shine = 0.3, grain_deep = 1.0, grain_tint = 0.5})
	ink.call("trousers", "cloth", 0.028, {base = Color(0.135, 0.128, 0.112), worn = Color(0.27, 0.255, 0.225), wear = 0.3, rough = 0.9, shine = 0.2, grain_deep = 0.8, grain_tint = 0.5})
	ink.call("knit", "cloth", 0.045, {base = Color(0.018, 0.018, 0.020), worn = Color(0.06, 0.06, 0.062), wear = 0.2, rough = 0.95, shine = 0.15, grain_deep = 1.0, grain_tint = 0.6})
	ink.call("leather", "leather", 0.020, {base = Color(0.034, 0.027, 0.022), worn = Color(0.10, 0.085, 0.072), wear = 0.55, rough = 0.48, shine = 0.42, grain_deep = 0.75, grain_tint = 0.5})
	ink.call("thread", "cloth", 0.030, {base = Color(0.07, 0.065, 0.06), rough = 0.8, shine = 0.3})
	ink.call("polymer", "polymer", 0.012, {base = Color(0.026, 0.027, 0.029), worn = Color(0.10, 0.10, 0.105), wear = 0.6, rough = 0.6, grain_deep = 0.55})
	ink.call("steel", "metal", 0.03, {base = Color(0.20, 0.20, 0.21), worn = Color(0.62, 0.64, 0.67), wear = 0.5, metal = 0.9, rough = 0.42, grain_deep = 0.5})
	ink.call("skin", "skin", 0.016, {base = Color(0.60, 0.42, 0.33), rough = 0.52, shine = 0.42, grain_deep = 0.35, grain_tint = 0.2, blood = Color(0.78, 0.42, 0.34)})
	ink.call("eye", "polymer", 0.03, {base = Color(0.05, 0.035, 0.03), rough = 0.12, shine = 0.6, grain_deep = 0.0})

func seen(outside: bool) -> void:
	_outside = outside; for o in _heads: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if outside else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
func elbows(at: Array) -> void: _elbow = at
func arms(at: Array) -> void: _hand = at
func pull(at: Vector3) -> void: _pull = at

static func _bend(a: Vector3, c: Vector3, l1: float, l2: float, way: Vector3) -> Vector3:   # where the elbow or knee goes
	var d := c - a; var l := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002); var u := d.normalized(); var x := (l1 * l1 - l2 * l2 + l * l) / (2.0 * l); var h := sqrt(maxf(0.0, l1 * l1 - x * x)); var w := way - u * way.dot(u); w = w.normalized() if w.length() > 0.001 else Vector3.UP; return a + u * x + w * h
func _limb(n: String, from: Vector3, to: Vector3, rest_to: Vector3, b: Basis, size := 1.0) -> void:   # a bone from here to there, turned as little as possible from how the body stands
	var r: Vector3 = (b * (rest_to - _at[n])).normalized(); var d := (to - from).normalized(); var q := Quaternion(r, d) if r.dot(d) > -0.9999 else Quaternion(b.x, PI); _pose[n] = Transform3D((Basis(q) * b).scaled(Vector3.ONE * size), from)

func stand(eye: Vector3, look: float, dt: float, down := 0.0) -> void:
	if not _begun: yaw = look; _was = eye
	vel = vel.lerp((eye - _was) / maxf(dt, 0.001) * Vector3(1, 0, 1), 1.0 - exp(-dt * 12.0)) if dt > 0.0 else vel; _was = eye; var speed := vel.length()
	var off := wrapf(look - yaw, -PI, PI); var slack := 0.45 if speed < 0.2 else 0.05; if absf(off) > slack: yaw += (off - signf(off) * slack) * (1.0 - exp(-dt * 7.0))
	# dragged at: the shoulders go that way, the feet stay
	var want := Vector3.ZERO; if _pull != Vector3.INF: want = (_pull - (eye + Vector3(0, -0.2, 0))) * Vector3(1, 0.3, 1); want = want.limit_length(1.0) * 0.07
	_give = _give.lerp(want, 1.0 - exp(-dt * 9.0))
	var Y := Basis(Vector3.UP, yaw); var lean := lerpf(0.05, 0.62, down) + clampf((Y.inverse() * vel).z * -0.05, -0.12, 0.16); var side := (Y.inverse() * _give).x; var ahead := (Y.inverse() * _give).z
	var T := Y * Basis.from_euler(Vector3(-lean * 0.55 + ahead * 0.6, -side * 1.2, -side * 1.5)); var C := Y * Basis.from_euler(Vector3(-lean + ahead * 1.6, -side * 3.0 + wrapf(look - yaw, -PI, PI) * 0.45, -side * 3.0)); var H := Basis(Vector3.UP, look)
	var neck: Vector3 = eye - H * (LOOK - _at.neck + (Vector3.ZERO if _outside else Vector3(0, 0, -0.06))); var chest: Vector3 = neck - C * (_at.neck - _at.chest); var hips: Vector3 = chest - T * (_at.chest - _at.pelvis); hips.y = maxf(hips.y, 0.24)
	_pose.neck = Transform3D(H, neck); _pose.chest = Transform3D(C, chest); _pose.pelvis = Transform3D(T, hips)
	# feet: they stay where they are until you have moved off them, then one after the other they catch up
	var under := Vector3(hips.x, 0, hips.z).lerp(Vector3(eye.x, 0, eye.z), 0.35); var pace := clampf(0.30 - 0.035 * speed, 0.17, 0.30)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0; var home := under + Y * Vector3(s * lerpf(0.13, 0.17, down), 0, lerpf(0.07, 0.24, down) * s) + vel * pace * 0.62
		if not _begun: _feet[i] = home; _fyaw[i] = yaw - s * 0.12; _go[i] = 1.0
		if _go[i] >= 1.0 and _go[1 - i] >= 0.92 and ((home - _feet[i]).length() > (0.11 if speed > 0.3 else 0.09) or absf(wrapf(_fyaw[i] + s * 0.12 - yaw, -PI, PI)) > 0.5) and (home - _feet[i]).length() >= (Vector3(under + Y * Vector3(-s * 0.13, 0, -0.07 * s) + vel * pace * 0.62) - _feet[1 - i]).length() - 0.02: _go[i] = 0.0; _from[i] = _feet[i]; stepped += 1
		if _go[i] < 1.0:
			_go[i] = minf(1.0, _go[i] + dt / pace); _to[i] = home; var k := smoothstep(0.0, 1.0, _go[i]); _feet[i] = _from[i].lerp(_to[i], k) + Vector3(0, sin(_go[i] * PI) * (0.05 + 0.03 * speed), 0); _fyaw[i] = lerp_angle(_fyaw[i], yaw - s * 0.12, k); if _go[i] >= 1.0: _feet[i].y = 0.0
		var z := "_r" if i == 0 else "_l"; var F := Basis(Vector3.UP, _fyaw[i]); var top: Vector3 = hips + T * (_at["thigh" + z] - _at.pelvis); var lift := 0.0; var back := i == 0 and down > 0.0
		var ankle: Vector3 = _feet[i] + Vector3(0, _at["foot" + z].y, 0); var tip := 0.0
		var gap := (ankle - top).length(); var l1: float = (_at["shin" + z] - _at["thigh" + z]).length(); var l2: float = (_at["foot" + z] - _at["shin" + z]).length()
		if back: tip = down * 0.95; ankle += Vector3(0, 0.10 * down, 0)            # the back foot comes up on its toes
		elif gap > l1 + l2 - 0.004: lift = gap - (l1 + l2 - 0.004); ankle += (top - ankle).normalized() * lift; tip = lift * 4.0
		var knee := _bend(top, ankle, l1, l2, F * Vector3(s * lerpf(0.10, 0.35, down), 0.0 if not back else -0.8 * down, -1.0)); _limb("thigh" + z, top, knee, _at["shin" + z], T); _limb("shin" + z, knee, ankle, _at["foot" + z], F); _pose["foot" + z] = Transform3D(F * Basis(Vector3.RIGHT, -tip), ankle)
		var sh: Vector3 = chest + C * (_at["upper" + z] - _at.chest); var hand_rest: Vector3 = Vector3(s * 0.372, 0.870, -0.018); var u1: float = (_at["fore" + z] - _at["upper" + z]).length(); var u2: float = (hand_rest - _at["fore" + z]).length()
		if _outside:
			var hand: Vector3 = _hand[i] if _hand[i] != Vector3.INF else sh + C * Vector3(s * 0.12, -0.42, -0.16); var el := _bend(sh, hand, u1, u2, C * Vector3(s * 0.55, -1.0, 0.25)); _limb("upper" + z, sh, el, _at["fore" + z], C); _limb("fore" + z, el, hand, hand_rest, C)
		else:   # the forearms you see belong to the gun: the upper arm runs to meet them and ends there
			var el2: Vector3 = _elbow[i] if _elbow[i] != Vector3.INF else sh + C * Vector3(s * 0.12, -0.26, -0.02); _limb("upper" + z, sh, el2, _at["fore" + z], C); _limb("fore" + z, sh + (el2 - sh).normalized() * u1, el2, hand_rest, C, 0.02)
	_begun = true
	for n in _id: skel.set_bone_global_pose(_id[n], _pose[n])

func spot(n: String) -> Vector3: var q: Array = SPOTS[n]; return to_global(_pose[q[0]] * (q[1] - _at[q[0]])) if _begun else global_position
## The middle of you at a height, for bumping into.
func axis(y: float) -> Vector3: var a := to_global(_pose.pelvis.origin) if _begun else global_position; var b := to_global(_pose.neck.origin) if _begun else a; return a.lerp(b, clampf((y - a.y) / maxf(0.05, b.y - a.y), 0.0, 1.0))
## Every place there is to hold on to, the nearest first.
func nearest(at: Vector3, names: Array) -> String:
	var best := ""; var l := 1e9
	for n in names:
		var d := spot(n).distance_to(at)
		if d < l: l = d; best = n
	return best
func shapes() -> Array:
	var r := []
	for q in SHAPES: var t: Transform3D = global_transform * _pose[q[0]]; r.append([t * (q[1] - _at[q[0]]), t * (q[2] - _at[q[0]]), q[3]])
	return r
func hit(from: Vector3, dir: Vector3) -> float:
	if not _begun: return -1.0
	var best := -1.0
	for q in shapes():
		var c := Geometry3D.get_closest_points_between_segments(from, from + dir * 40.0, q[0], q[1]); var gap := c[0].distance_to(c[1])
		if gap < q[2]:
			var l := from.distance_to(c[0]) - sqrt(q[2] * q[2] - gap * gap)
			if l > 0.0 and (best < 0.0 or l < best): best = l
	return best
