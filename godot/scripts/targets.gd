class_name Targets
## The places on a demon that anyone aims at: for each part a line of points along it, in the world. Used by the recorder of your own shots (AimLog)
## and by the stand-in player (Gunner), so that both mean the same thing by "the left arm".
const PARTS := ["head", "chest", "belly", "arm_r", "arm_l", "leg_r", "leg_l"]
const WIDE := {head = 0.085, chest = 0.15, belly = 0.13, arm_r = 0.05, arm_l = 0.05, leg_r = 0.075, leg_l = 0.075}      # half as wide as it is (m)
const LIMB := {arm_r = 1, arm_l = 2, leg_r = 3, leg_l = 4, head = 5}
const LINES := {chest = ["torso", "lumbar2"], belly = ["lumbar3", "pelvis"], arm_r = ["humerus_r", "ulna_r", "thirdmc_r"], arm_l = ["humerus_l", "ulna_l", "thirdmc_l"], leg_r = ["femur_r", "tibia_r", "calcn_r"], leg_l = ["femur_l", "tibia_l", "calcn_l"]}

static func of(d: DemonView) -> Dictionary:
	var r := {}; var lost := d.cuts.map(func(c): return c.limb); if d.twin:
		for k in d.twin.necks.size(): var n = d.twin.necks[k]; if n.alive: r["head" if k == 0 else "head2"] = PackedVector3Array([d.to_global(n.H * (n.S * Vector3(0, 1.64, -0.01)))])
	elif not lost.has(5): r.head = PackedVector3Array([d.to_global(d.body.bone_middle(d.head_bone))])
	for p in LINES:
		if LIMB.has(p) and lost.has(LIMB[p]) or lost.has(6) and p in ["belly", "leg_r", "leg_l"]: continue
		var at: Array = LINES[p].map(func(n: String): return d.to_global(d.body.bone_middle(d._bone(n)))); var line := PackedVector3Array()
		for i in 5: var u := i / 4.0 * (at.size() - 1); var k := mini(int(u), at.size() - 2); line.append((at[k] as Vector3).lerp(at[k + 1], u - k))
		r[p] = line
	return r
static func wide(p: String) -> float: return WIDE.get(p, 0.085)
## yaw and pitch of a place, seen from the eye
static func bearing(eye: Vector3, at: Vector3) -> Vector2: var q := at - eye; return Vector2(atan2(-q.x, -q.z), atan2(q.y, Vector2(q.x, q.z).length()))
static func from(a: Vector2, b: Vector2) -> Vector2: return Vector2(angle_difference(a.x, b.x), b.y - a.y)
## What kind of enemy it is, in one word: the rows of the threat table
static func kind(d: DemonView) -> String: var w: String = d.fighter.kind if d.fighter.weapon == "gun" else d.fighter.weapon; return ("" if d.plan.name == "human" else d.plan.name + ", ") + {bare = "claws", club = "pipe", gun = "pistol"}.get(w, w)
## The things that change where anyone aims: is it down, does it carry a gun, how far off is it
static func case_(far: float, armed: bool, low: bool) -> String: return "down" if low else "armed" if armed else "near" if far < 2.5 else "far"
