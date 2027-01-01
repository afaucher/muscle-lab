extends TestCase
## The Four-armed man with a weapon in every hand, and with his lower arms shot off.
const TEST_TIMEOUT := 90
const FOUR := "res://bodies/four_arms"

func setup() -> void:
	if not FileAccess.file_exists(FOUR + "/demon.mjb"): return
	var d := DemonView.new(); d.kind = FOUR; add_child(d); d.setup(); var f := d.fighter; var shots := {n = 0}; f.fired.connect(func(_a, _b, _c): shots.n += 1)
	# four pistols: the pairs take turns
	f.equip("pistols"); eq(f.more.size(), 3, "a pistol in every hand"); var led := {}; var at := Vector3(0, 1.4, 6)
	for i in 500:
		_step(d, i); led[f.armed / 2] = true
		if f.loaded(): f.aim(at)
		if i % 25 == 24 and i > 60 and f.loaded(): f.shoot()
	check(led.size() == 2, "the lower pair goes on when the upper one is empty"); check(shots.n > 10, "two fire at a time: %d shots" % shots.n); check(not d.body.is_limp(), "he stays on his feet")
	# shot out of a hand, one after another
	f.knocked(Vector3.BACK, 2.0); eq(f.more.size(), 2, "one shot away"); eq(f.weapon, "gun", "and he goes on with the next")
	f.lose_hand(f.more.keys()[0]); f.lose_hand(f.armed); f.lose_hand(f.armed); eq(f.weapon, "bare", "until he has none")
	# four pipes: a different hand each time
	d.restore(); f.equip("pipes"); var swung := {}
	for i in 900:
		_step(d, i)
		if i > 40 and f.doing == "" and not d.body.is_limp(): var h := f.armed; if f.start("club", h, Vector3(0, 1.45, 0.8)): swung[h] = true
	eq(swung.size(), 4, "every pipe gets its turn")
	# a lower arm comes off, and what it held falls
	d.restore(); f.equip("pipes"); _step(d, 0); var b := d._bone("low_humerus_r"); var a := d.body.bone_pose(b).origin; var e := d.body.bone_pose(d._bone("low_ulna_r")).origin; var mid := a.lerp(e, 0.5); var from := d.to_global(mid + (mid - d.body.position()) * Vector3(4, 0, 0) + Vector3(0, 0, 3))
	var h := d.limb_on(from, (d.to_global(mid) - from).normalized(), 30.0); eq(h.get("name", ""), "low_humerus_r", "a bullet finds the lower arm")
	d.limb_shot(h, Vector3.BACK, 2.0, 2.0); var piece := d.come_apart(Vector3.BACK, 3.0); check(piece != null, "it comes off"); eq(d.cuts.map(func(c): return c.limb), [7], "that one")
	check(not f.holds(2) and f.holds(0) and f.holds(3), "its pipe falls, the others stay"); eq(d.can()["reach_low_r"], 0.0, "nothing left of it"); check(d.can()["reach_r"] > 0.5, "the arm above is as it was")
	d.free(); finish()

func _step(d: DemonView, i: int) -> void:
	d.body.set_pose(Menace.pose(i * 0.02, 0.0, true, 1.0, true), 0.05); d.body.advance(2); d.body.sync(); d.refresh(1.0); d.fighter.watch()
