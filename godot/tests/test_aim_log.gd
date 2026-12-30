extends TestCase
## The recorder of your shots (scripts/aim_log.gd): given shots whose targets we know, it finds which part was meant and how unsteady the hand is.


func setup() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	# somebody 5 m away with a gun: head above, gun arm beside the chest (degrees from the aim)
	var at := {"head": Vector2(0, 7), "chest": Vector2(0, 2), "belly": Vector2(0, -2), "arm_r": Vector2(4, 1), "arm_l": Vector2(-4, 1), "leg_r": Vector2(1.5, -8), "leg_l": Vector2(-1.5, -8)}
	var meant := {"head": 0.2, "chest": 0.2, "arm_r": 0.6}
	var shots := []
	for i in 400:
		var r := dice.randf()
		var part := ""
		for p: String in meant:
			r -= meant[p]
			if r <= 0.0 and part == "":
				part = p
		if part == "":
			part = "arm_r"
		var miss := Vector2(dice.randfn(0.0, 0.7), dice.randfn(0.0, 0.7))
		var off := {}
		for p: String in at:
			var q: Vector2 = at[p] - at[part] + miss
			off[p] = [[q.x, q.y]]
		shots.append({"far": 5.0, "armed": true, "low": false, "off": off})
	var me: Dictionary = Gunner.USUAL.duplicate(true)
	AimLog._parts(shots, me)
	check(absf(me.parts.armed.arm - 0.6) < 0.08, "it goes for the gun arm: %.2f" % me.parts.armed.arm)
	check(absf(me.parts.armed.head - 0.2) < 0.08, "and sometimes the head: %.2f" % me.parts.armed.head)
	check(absf(me.aim - 0.7) < 0.1, "how unsteady the hand is: %.2f degrees" % me.aim)
	eq(AimLog.learn("res://nothing_here.jsonl"), {}, "no recording, nobody to copy")
	finish()
