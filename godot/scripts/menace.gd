class_name Menace
## What the demon does while it stands there: sways in a crouch with its claws up, and swipes now and then.
## Everything is a target the muscles have to reach, so damage shows up as a target it can no longer hit.

static var trial := {}
static func ease5(x: float) -> float: x = clampf(x, 0.0, 1.0); return x * x * x * (10.0 - 15.0 * x + 6.0 * x * x)

static func pose(t: float, beat := 0.0, busy := false, walking := 0.0, four := false) -> Dictionary:
	var up := ease5((t - 0.4) / 1.4); t += beat; var k := lerpf(10.0, 31.0 + 9.0 * sin(t * 1.15), up); var q := SecondArms.pose(t) if four else {}
	for z in ["r", "l"]:
		var ph: float = 0.0 if z == "r" else 2.1
		q["knee_angle_" + z] = k; q["hip_flexion_" + z] = k * 0.95; q["ankle_angle_" + z] = k * 0.42
		q["shoulder_elv_" + z] = lerpf(8.0, 52.0 + 7.0 * sin(t * 1.7 + ph), up); q["elv_angle_" + z] = lerpf(60.0, 64.0 + 8.0 * sin(t * 1.3 + ph), up); q["shoulder_rot_" + z] = lerpf(0.0, 16.0, up)
		q["elbow_flexion_" + z] = lerpf(12.0, 76.0 + 9.0 * sin(t * 2.1 + ph), up); q["pro_sup_" + z] = lerpf(0.0, 45.0, up); q["flexion_" + z] = lerpf(0.0, -8.0, up)
		for f in ["2", "3", "4", "5"]: q["mcp%s_flexion_%s" % [f, z]] = lerpf(20.0, 14.0 + 10.0 * sin(t * 3.1 + ph + float(f)), up); q["pm%s_flexion%s" % [f, "" if (f == "4" and z == "r") else "_" + z]] = lerpf(25.0, 48.0, up)
	q["axial_rotation"] = up * 5.0 * sin(t * 0.8); q["lat_bending"] = up * 3.0 * sin(t * 0.63 + 1.0); q["flex_extension"] = -10.0 * up
	var c := fmod(t, 5.2); var z2 := "r" if int(t / 5.2) % 2 == 0 else "l"; var s := 1.0 if z2 == "r" else -1.0
	if not busy and t > 3.0 and c > 2.4 and c < 4.4:
		var w := ease5((c - 2.4) / 0.6) * (1.0 - ease5((c - 3.0) / 0.32)); var h := ease5((c - 3.0) / 0.32) * (1.0 - ease5((c - 3.55) / 0.8))
		q["shoulder_elv_" + z2] += 38.0 * w + 24.0 * h; q["shoulder_rot_" + z2] += -45.0 * w + 25.0 * h
		q["elv_angle_" + z2] = q["elv_angle_" + z2] - 45.0 * w + 55.0 * h; q["elbow_flexion_" + z2] = q["elbow_flexion_" + z2] + 15.0 * w - 50.0 * h; q["axial_rotation"] += s * (-9.0 * w + 11.0 * h)
	if four: SecondArms.lift(q, up)
	for n in trial: q[n + "_r"] = trial[n]; q[n + "_l"] = trial[n]
	q["lower"] = 0.16 * (k - 10.0) / 45.0
	if walking > 0.0:   # legs are left to the walk itself
		for z in ["r", "l"]:
			for k2 in [["knee_angle_", 10.0], ["hip_flexion_", 6.0], ["ankle_angle_", 5.0]]: q[k2[0] + z] = lerpf(q[k2[0] + z], k2[1], walking)
		for k3 in ["axial_rotation", "lat_bending", "flex_extension", "lower"]: q[k3] *= 1.0 - walking
	return q

static var styles := {}
## How this demon carries itself on the way to you: arms, sway and way of walking, from data/styles.json. It shifts to another style now and then,
## swings its arms with its steps, and reaches for you once it gets close.
class Gait extends RefCounted:
	var now := ""; var was := ""; var mix := 1.0; var change_at := 0.0; var cur := {}; var from := {}; var seed_ := randf() * 100.0; var step_was := 0; var beat := 0.0; var beat_to := 0.0; var jerk := {}; var jerk_at := 0.0; var since := 0.0; var grab := 0.0; var hurry := false; var dash := -1.0; var fast := false   # fast: comes at you in a hurry
	var low := 0.0      # running: the arms are carried low and only come up for you once it stands. Up in front of it they pull it over when it stops
	static var SHAMBLE := float(OS.get_environment("SHAMBLE")) if OS.has_environment("SHAMBLE") else 1.0      # for tests: 0 walks straight at you as it used to. Much above 1 and it falls over (sway_test.tscn)
	const LOW := {elv = 60.0, raise = 10.0, turn = 0.0, elbow = 45.0, palm = 15.0, swing = 8.0}
	# The shamble: every step throws its weight about differently, so nobody can tell where the head will be next. Sideways, forwards and round, in degrees,
	# each hanging on a loose spring: it is thrown over with the step, swings past and hangs there. `stride`: how eager this step is, 1 = as usual (Mind.hurry_on)
	var sway := Vector3.ZERO; var sway_v := Vector3.ZERO; var sway_to := Vector3.ZERO; var limb := Vector2(5.5, 0.42); var stride := 1.0; var loll := Vector3.ZERO; var slack := 0.0
	# The neck wanders by itself as well, out of time with the steps: turned, nodding and tilted (radians). The head's turn is worked out after the balance, so this cannot trip it
	const NECK := [Vector3(-0.35, -0.4, -0.35), Vector3(0.35, 0.55, 0.35)]
	var neck := Vector3.ZERO; var neck_to := Vector3.ZERO; var neck_at := 0.0
	func _neck(t: float, dt: float, busy: bool) -> void:
		if t > neck_at or neck_at > t + 2.0: neck_at = t + randf_range(0.5, 1.6); neck_to = Vector3(randf_range(NECK[0].x, NECK[1].x), randf_range(NECK[0].y, NECK[1].y), randf_range(NECK[0].z, NECK[1].z))
		neck = neck.lerp(Vector3.ZERO if busy else neck_to, minf(1.0, dt * 6.0))
	func _lurch(foot: int, wild: float) -> void:
		var over := 1.0 if foot == 1 else -1.0; var r := randf()      # its weight goes over the foot it stands on; now and then it doesn't
		if r < 0.16: over = -over
		var big := randf(); var lat := randf_range(4.5, 15.0) if big < 0.55 else randf_range(15.0, 25.0) if big < 0.88 else 0.0
		var dip := randf_range(-4.0, 5.0) if randf() < 0.72 else -randf_range(8.0, 17.0)      # and sometimes its legs all but give
		sway_to = Vector3(over * lat, dip, 0.0) * wild;      # not round: twisting hardly moves the head, and is what makes it fall
		limb = Vector2(randf_range(4.0, 7.5), randf_range(0.3, 0.6))
		loll = Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.8), -signf(sway_to.x) * randf_range(0.1, 0.9) if randf() < 0.75 else randf_range(-0.9, 0.9)) * wild; slack = clampf(wild * randf_range(0.5, 1.0), 0.0, 1.0)
		var s := randf(); stride = 1.0 if s < 0.5 else randf_range(0.55, 0.75) if s < 0.75 else randf_range(1.15, 1.4)
	const KEYS := ["elv", "raise", "turn", "elbow", "palm", "swing"]

	func _pick(weapon: String) -> String:
		var fit := []
		for n in Menace.styles: if Menace.styles[n].get("weapon", "bare") == weapon and n != now and Menace.styles[n].get("fast", false) == hurry: fit.append(n)
		return fit.pick_random() if fit.size() else now

	## Adds arms and trunk to a pose. Returns the walk settings when the style has just changed, else {}.
	func add(q: Dictionary, t: float, dt: float, d: DemonView, far: float, share: float) -> Dictionary:
		if Menace.styles.is_empty(): Menace.styles = JSON.parse_string(FileAccess.get_file_as_string("res://data/styles.json"))
		var weapon := d.fighter.weapon; var changed := {}; var fits: bool = now != "" and Menace.styles[now].get("weapon", "bare") == weapon
		var clear: bool = fast and weapon != "gun" and d.mind.clear_run(); if clear != hurry and (t - since > 1.5 or not clear): hurry = clear; fits = false
		if not fits or t > change_at:
			from = cur.duplicate(true); was = now; now = _pick(weapon); mix = 0.0; since = t; change_at = t + randf_range(9.0, 18.0); changed = Menace.styles[now].walk.duplicate(); changed["_"] = 0
			if changed.has("run") and randf() > (dash if dash >= 0.0 else float(d.mind.nature.runs)): changed.erase("run")     # it still falls about one time in three, so not every rush is a run; dash: how often, for tests
		var s: Dictionary = Menace.styles[now]; mix = minf(1.0, mix + dt / 2.2); var m := smoothstep(0.0, 1.0, mix)
		var w := d.body.walking(); if d.fighter.grip_side < 0: grab = 0.0
		var wild: float = d.mind.nature.wild * SHAMBLE * d.plan.lurch * (0.3 if weapon == "gun" else 1.0) * (0.45 if hurry else 1.0) * (1.0 if w.limp == "" else 0.6)
		if w.steps != step_was: _lurch(w.foot, wild)
		if w.steps != step_was: step_was = w.steps; beat_to = 1.0 if w.foot == 0 else -1.0
		beat = move_toward(beat, beat_to, dt * 3.4)                         # -1..1 with the steps: the arm swings against its leg
		if t > jerk_at: jerk_at = t + randf_range(1.2, 4.5); jerk = {z = ["r", "l"].pick_random(), at = t, size = randf_range(8.0, 24.0)}
		var near := clampf((1.9 - far) / 0.9, 0.0, 1.0) if weapon == "bare" else 0.0; var tw := t + seed_; var wander: float = s.wander
		if weapon == "bare": low = move_toward(low, 1.0 if hurry and s.walk.has("run") or w.running or d.pulling_up() else 0.0, dt * (2.0 if w.running else 1.2))
		var down := smoothstep(0.0, 1.0, low) if weapon == "bare" else 0.0; wander *= 1.0 - 0.7 * down
		for z in ["r", "l"]:
			var a: Dictionary = s.arms[z]; if not cur.has(z): cur[z] = {}
			for k in KEYS: var v: float = a[k]; cur[z][k] = lerpf(from[z][k], v, m) if from.has(z) and from[z].has(k) else v
			var c: Dictionary = cur[z].duplicate(); for k in KEYS: c[k] = lerpf(c[k], LOW[k], down)
			var side := 1.0 if z == "r" else -1.0; var ph := 0.0 if z == "r" else 2.3
			var up: float = c.raise + wander * sin(tw * 1.1 + ph) + wander * 0.6 * sin(tw * 2.7 + ph * 2.0); var pl: float = c.elv + wander * sin(tw * 0.9 + ph * 1.7); var el: float = c.elbow + wander * 1.2 * sin(tw * 1.6 + ph)
			up += c.swing * side * beat; el += 0.5 * c.swing * (1.0 + side * beat)
			if jerk.get("z", "") == z: var j := t - float(jerk.at); if j < 0.5: el += float(jerk.size) * sin(j / 0.5 * PI); up += 0.4 * float(jerk.size) * sin(j / 0.5 * PI)
			var reach := near * (1.0 - down) * (1.0 if (z == "r") == (int(seed_) % 2 == 0) else 0.55)   # one hand comes for you first
			if d.fighter.grip_side == (0 if z == "r" else 1): grab = move_toward(grab, 1.0, dt * 4.0); reach = maxf(reach, grab)
			up = lerpf(up, 80.0, reach); el = lerpf(el, 32.0, reach); pl = lerpf(pl, 78.0, reach)
			for k2 in [["shoulder_elv_", up], ["elv_angle_", pl], ["elbow_flexion_", el], ["shoulder_rot_", c.turn], ["pro_sup_", c.palm]]: q[k2[0] + z] = lerpf(q[k2[0] + z], k2[1], share)
			if d.four_arms(): SecondArms.lift(q, share * (1.0 - reach), z)      # not the hand that is coming for you
		if d.fighter.grip_side >= 0:      # fingers spread as it reaches, shut once it has you
			var z3 := "r" if d.fighter.grip_side == 0 else "l"; var shut := 78.0 if d.fighter.holding else 4.0
			for f in ["2", "3", "4", "5"]: q["mcp%s_flexion_%s" % [f, z3]] = shut * 0.8; q["pm%s_flexion%s" % [f, "" if (f == "4" and z3 == "r") else "_" + z3]] = shut
		q["axial_rotation"] += share * float(s.twist) * beat * 0.8; q["lat_bending"] += share * (float(s.get("side", 0.0)) * m + 2.0 * sin(tw * 0.7))
		if not w.going and w.phase == "stand" or w.running or d.pulling_up() or d.fighter.doing != "" or d.fighter.holding: sway_to = Vector3.ZERO; stride = 1.0; loll = Vector3.ZERO; slack = move_toward(slack, 0.0, dt * 2.0)      # to hit you it has to hold still
		_neck(t, dt, d.fighter.doing != "" or d.fighter.holding or d.pulling_up()); d.body.loll((loll + neck) * share, slack * share); var h := minf(dt, 0.03); sway_v += h * (limb.x * limb.x * (sway_to - sway) - 2.0 * limb.y * limb.x * sway_v); sway += h * sway_v
		q["lat_bending"] += share * sway.x * 0.6; q["flex_extension"] += share * sway.y * 0.6; q["axial_rotation"] += share * sway.z * 0.6
		d.body.throw_over(Vector3(sway.x, -sway.y, sway.z) * share)
		var m2: Mind = d.mind; var lively := share * (1.0 - near) * (0.0 if hurry else 0.35 if weapon == "gun" else 1.0)      # the head never stays where you aimed
		q["lat_bending"] += lively * 11.0 * m2.bob + share * 20.0 * m2.duck; q["axial_rotation"] += lively * 5.0 * m2.bob; q["flex_extension"] -= share * 16.0 * absf(m2.duck)
		var bite := d.fighter.lunge(); if bite > 0.0: q["flex_extension"] = lerpf(q["flex_extension"], -34.0, bite)
		return changed
