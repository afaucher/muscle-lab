extends TestCase
## Two kinds of body in one game: a man and a Four-armed man, each on his own muscles and with his own shape, both walking, and the lower arms land a blow.

const TEST_TIMEOUT := 90
const FOUR := "res://bodies/four_arms"


func setup() -> void:
	var both: Array[DemonView] = []
	for kind: String in ["res://data", FOUR]:
		var d := DemonView.new()
		d.kind = kind
		add_child(d)
		check(d.setup(), "%s loads" % kind)
		both.append(d)
	var man := both[0]
	var four := both[1]
	check(not man.four_arms() and four.four_arms(), "only one of them has four arms")
	check(man.outer.mesh != four.outer.mesh, "each has his own shape")
	check(man.parts.size() < four.parts.size(), "the second pair of arms has muscles of its own")
	for d in both:
		d.body.walk_to(Vector3(0, 0, 2), 0.0, 0.4)
	for i in 400:
		for d in both:
			_step(d, i)
	for d in both:
		check(not d.body.is_limp(), "%s is on his feet after eight seconds" % d.kind.get_file())
		check(d.body.position().z > 1.0, "%s walked: %.2f m" % [d.kind.get_file(), d.body.position().z])
	check(man.fighter.low_attacks.is_empty() and four.fighter.low_attacks.has("swipe"), "only his lower arms have blows of their own")
	check(not is_same(man.fighter.attacks["swipe"], four.fighter.attacks["swipe"]), "what one kind of body learns does not change the other's blows")
	for side: int in [2, 3]:
		four.restore()
		for i in 40:
			_step(four, i)
		four.body.strike(four.fighter.attacks["swipe"], side, Vector3(0, 1.45, 0.5), 1.0)
		var s := {}
		for i in 130:
			_step(four, 40 + i)
			s = four.body.arm_state()
			if s.hit or not s.busy:
				break
		eq(s.side, side, "the blow is the lower arm's")
		check(s.hit and s.hit_speed >= 4.0, "lower arm %d lands its blow: %s, %.1f m/s" % [side, s.hit, s.hit_speed])
	for d in both:
		d.body.sync()
		d.queue_free()
	finish()


func _step(d: DemonView, i: int) -> void:
	d.body.sync()
	d.body.set_pose(Menace.pose(i * 0.02, 0.0, true, 1.0, d.four_arms()), 0.05)
	d.body.advance(2)
	d.body.sync()
