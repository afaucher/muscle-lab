extends TestCase
## Every body's description (body.json in its folder) fits the body it describes, and the human's gives the same answers as before there was a file.
## A wrong limb or blow in one would otherwise only show in the middle of a fight.


func setup() -> void:
	var blows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/attacks.json"))
	var all := BodyPlan.all()
	eq(all[0], BodyPlan.human, "the human comes first")
	check(all.any(func(p: BodyPlan) -> bool: return p.name == "four-armed"), "the Four-armed man is found by his folder")
	var names := all.map(func(p: BodyPlan) -> String: return p.name)
	for p in all:
		eq(names.count(p.name), 1, "only one body is called '%s'" % p.name)
		_file(p, blows)
		_limbs(p)
	_human()
	_four()
	finish()


func _file(p: BodyPlan, blows: Dictionary) -> void:
	var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p.folder + "/body.json"))
	for k: String in q:
		check(k in BodyPlan.FIELDS, "%s: '%s' is a field the game knows" % [p.name, k])
	check(p.heads >= 1, "%s has a head" % p.name)
	check(not BodyPlan.of(p.folder, true).moves.is_empty(), "%s: what it can do cut in two is written down" % p.name)
	if p.waves.size():
		for w: String in p.waves.get("with", ["bare"]):
			check(w in ["bare", "club"] or Fighter.GUNS.has(w) or p.loads.has(w), "%s can come with '%s'" % [p.name, w])
		check(p.waves.share > 0.0 and p.waves.share <= 1.0 and p.waves.from >= 0, "%s comes in waves now and then" % p.name)
	for l: String in p.loads:
		eq(p.loads[l].size(), p.arms.size(), "%s: '%s' says what is in each hand" % [p.name, l])
		check(p.loads[l].all(func(w: String) -> bool: return w in ["bare", "club"] or Fighter.GUNS.has(w)), "%s: '%s' is made of weapons" % [p.name, l])
	if p.folder != BodyPlan.HOME:
		check(FileAccess.get_file_as_string("res://export_presets.cfg").count(p.folder.trim_prefix("res://") + "/*") == 2, "%s goes into both packages (export_presets.cfg)" % p.name)
	var coach := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://") + "../coach.ps1")
	check(q.get("lessons", []).size() > 0, "%s has lessons to practise" % p.name)
	for l: String in q.get("lessons", []):
		check(coach.contains("\n    %s = @{ by = " % l), "%s: '%s' is a lesson the coach gives" % [p.name, l])
	var cuts := p.arms.map(func(a: Dictionary) -> int: return int(a.cut))
	for a: Dictionary in p.arms:
		eq(p.hands.count(a.end), 1, "%s: one hand ends in %s" % [p.name, a.end])
		eq(cuts.count(int(a.cut)), 1, "%s: cut %d is one arm's" % [p.name, a.cut])
		for b: String in a.blows:
			check(blows.has(b), "%s: '%s' is a blow" % [p.name, b])


## The physics has the arms the file speaks of, and knows how strong the legs are.
func _limbs(p: BodyPlan) -> void:
	var d := Demon.new()
	if not check(d.setup(p.folder), "%s loads" % p.name):
		return
	var has: Dictionary = d.abilities()
	for z: String in p.legs:
		check(has.has("leg" + z), "%s: leg%s is measured" % [p.name, z])
	var joints := FileAccess.get_file_as_string(p.folder + "/demon.json")
	for a: Dictionary in p.arms:
		var j := '"%selbow_flexion%s"' % [a.joints, a.side]
		check(joints.contains(j), "%s has the joint %s" % [p.name, j])
	check(p.can_rise(has) and p.can_strike(has) and p.can_drag(has), "%s unhurt can get up, strike and drag itself" % p.name)


func _human() -> void:
	var well := {leg_r = 1.0, leg_l = 1.0, step_r = 1.0, step_l = 1.0, reach_r = 1.0, reach_l = 1.0, swing_r = 1.0, swing_l = 1.0}
	eq(BodyPlan.human.name, "human")
	eq(BodyPlan.half.name, "half")
	eq(BodyPlan.two.name, "two-headed")
	eq(BodyPlan.half_two.name, "half, two-headed")
	eq(BodyPlan.two.heads, 2)
	check(BodyPlan.half.legs.is_empty() and not BodyPlan.half.can_rise(well), "cut in two, he doesn't get up")
	check(BodyPlan.human.knows("walk up") and not BodyPlan.half.knows("walk up") and BodyPlan.half.knows("crawl"), "and only crawls")
	check(BodyPlan.human.can_strike({}), "before anything is measured his arms count as good")
	var hurt := well.duplicate()
	hurt.reach_l = 0.2
	check(BodyPlan.human.can_strike(hurt) and not BodyPlan.human.can_rise(hurt), "one bad arm: he strikes, and stays down")
	hurt.swing_r = 0.1
	check(not BodyPlan.human.can_strike(hurt), "both bad: he doesn't strike")


func _four() -> void:
	var p := BodyPlan.of("res://bodies/four_arms")
	eq(str(p.arms_for("swipe")), "[0, 1, 2, 3]", "all four arms claw")
	eq(str(p.arms_for("overhead")), "[0, 1]", "the upper pair strikes from above")
	eq(str(p.arms_for("club")), "[0, 1, 2, 3]", "all four swing a pipe")
	eq(str([p.arm_of(1), p.arm_of(8), p.arm_of(3)]), "[0, 3, -1]", "a cut takes off its own arm")
	check(BodyPlan.of(p.folder, true).more_arms(), "cut in two he still has them all")
	var no_top := {reach_r = 0.0, swing_r = 0.0, reach_l = 0.0, swing_l = 0.0}
	check(not p.can_strike(no_top), "lower arms nobody measured don't count")
	no_top.merge({reach_low_r = 1.0, swing_low_r = 1.0})
	check(p.can_strike(no_top), "a good lower arm is enough to strike with")
	no_top.merge({leg_r = 1.0, leg_l = 1.0, step_r = 1.0, step_l = 1.0})
	check(not p.can_rise(no_top), "but not to get up with")
