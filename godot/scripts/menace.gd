class_name Menace
## What the demon does while it stands there: sways in a crouch with its claws up, and swipes now and then.
## Everything is a target the muscles have to reach, so damage shows up as a target it can no longer hit.

static var trial := {}
static var ARMS_UP := 42.0
static func ease5(x: float) -> float: x = clampf(x, 0.0, 1.0); return x * x * x * (10.0 - 15.0 * x + 6.0 * x * x)

static func pose(t: float, beat := 0.0, busy := false, walking := 0.0) -> Dictionary:
	var up := ease5((t - 0.4) / 1.4); t += beat; var k := lerpf(10.0, 31.0 + 9.0 * sin(t * 1.15), up); var q := {}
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
	for n in trial: q[n + "_r"] = trial[n]; q[n + "_l"] = trial[n]
	q["lower"] = 0.16 * (k - 10.0) / 45.0
	if walking > 0.0:   # shambling: legs left to the walk itself, arms half up and swinging loose
		for z in ["r", "l"]:
			for k2 in [["knee_angle_", 10.0], ["hip_flexion_", 6.0], ["ankle_angle_", 5.0], ["shoulder_elv_", ARMS_UP], ["elbow_flexion_", 25.0 + ARMS_UP], ["elv_angle_", 62.0]]: q[k2[0] + z] = lerpf(q[k2[0] + z], k2[1], walking)
		for k3 in ["axial_rotation", "lat_bending", "flex_extension", "lower"]: q[k3] *= 1.0 - walking
	return q
