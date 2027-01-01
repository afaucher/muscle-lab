extends TestCase
## A demon's hands close on what it holds: the fingers bend round it, the other hand lies under a long gun, and both open again
## when it lets go. Only the drawn skeleton does this; the physics keeps its own hand, so aiming is not touched.

const TEST_TIMEOUT := 60


func setup() -> void:
	for what: String in Fighter.GUNS.keys() + ["club"]:
		check(HandGrip.HOLDS.has(what), "there is a way to hold a %s" % what)
	var d := DemonView.new()
	add_child(d)
	d.setup()
	for side in 2:
		for what: String in HandGrip.HOLDS:
			var name_: String = "%s, %s hand" % [what, ["right", "left"][side]]
			d.restore()
			d.fighter.hold(what, side)
			_go(d, 120, what != "club")
			check(_bent(d, side) > 70.0, "%s: the fingers are shut (%d degrees)" % [name_, _bent(d, side)])
			var long: bool = HandGrip.HOLDS[what].has("front")
			if long:
				var hand := d.hands._hand(d.skel, 1 - side)
				var gun := d.body.hand_pose(side)
				gun.basis *= Basis(Vector3.UP, -PI / 6.0)
				var palm := hand.basis.y * (1.0 if side == 0 else -1.0)
				check(palm.dot(gun.basis.x) > 0.8, "%s: the other palm faces up against the gun (%.2f)" % [name_, palm.dot(gun.basis.x)])
				var off := hand.origin.distance_to(d.hands._place(1 - side, gun))
				check(off < 0.03, "%s: and is at it (%.3f m off)" % [name_, off])
			else:
				check(_left_alone(d, 1 - side), "%s: the empty hand is left as the physics has it" % name_)
			d.fighter.let_go()
			_go(d, 30, false)
			check(_left_alone(d, 0) and _left_alone(d, 1), "%s: both hands are let go of when the thing is gone" % name_)
	d.body.sync()
	finish()


func _go(d: DemonView, ticks: int, aiming: bool) -> void:
	for i in ticks:
		d.body.sync()
		if aiming:
			d.fighter.aim(Vector3(0, 1.5, 5))
		d.fighter.watch()
		d.refresh(1.0)
		d.body.advance(2)
	d.body.sync()
	d.fighter.watch()
	d.refresh(1.0)


## How far the middle bone of the middle finger has turned from the back of the hand, in degrees.
func _bent(d: DemonView, side: int) -> float:
	var z: String = ["_r", "_l"][side]
	var at := func(n: String) -> Vector3: return d.skel.get_bone_global_pose(d._bone(n + z)).origin
	var back: Vector3 = at.call("3proxph") - at.call("thirdmc")
	return rad_to_deg(back.angle_to(at.call("distph3") - at.call("midph3")))


## Every finger and forearm bone is drawn where the physics has it.
func _left_alone(d: DemonView, side: int) -> bool:
	return ([d.hands._sides[side].radius] + d.hands._sides[side].all).all(func(i: int) -> bool:
		return d.skel.get_bone_global_pose(i).is_equal_approx(d.body.bone_pose(i)))
