class_name SecondArms
## What the lower pair of arms of the Four-armed man does: held low and forward, never quite still, opening and closing on you. Nothing on a body without them.
static func pose(t: float) -> Dictionary:
	if not DemonView.home.ends_with("four_arms"): return {}
	var q := {}
	for z in ["r", "l"]:
		var p: float = 0.7 if z == "r" else 3.3; var grab := smoothstep(0.55, 1.0, sin(t * 0.83 + p * 1.9))      # now and then one reaches out
		q["low_shoulder_elv_" + z] = 34.0 + 6.0 * sin(t * 1.25 + p) + 20.0 * grab; q["low_elv_angle_" + z] = 58.0 + 9.0 * sin(t * 0.9 + p) + 12.0 * grab; q["low_shoulder_rot_" + z] = 6.0
		q["low_elbow_flexion_" + z] = 84.0 + 10.0 * sin(t * 1.6 + p) - 38.0 * grab; q["low_pro_sup_" + z] = 30.0 + 15.0 * sin(t * 0.7 + p); q["low_flexion_" + z] = -12.0 + 8.0 * sin(t * 1.9 + p)
	return q

## The top pair is carried higher, elbows out to the sides, so the two pairs do not lie over each other. Goes over a finished pose; `up` 0 to 1.
static func lift(q: Dictionary, up := 1.0, sides := "rl") -> void:
	if not DemonView.home.ends_with("four_arms"): return
	for z in sides:
		if q.has("shoulder_elv_" + z): q["shoulder_elv_" + z] = minf(q["shoulder_elv_" + z] + 26.0 * up, 120.0)
		if q.has("elv_angle_" + z): q["elv_angle_" + z] -= 26.0 * up
		if q.has("elbow_flexion_" + z): q["elbow_flexion_" + z] = minf(q["elbow_flexion_" + z] + 12.0 * up, 125.0)

## How much of the usual lurch he can take: the longer chest carries more weight high up. In full it tipped him over in 2 walks of 4, at half in none.
static func lurch() -> float: return 0.5 if DemonView.home.ends_with("four_arms") else 1.0
