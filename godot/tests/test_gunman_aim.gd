extends TestCase
## Where a gunman aims: at the middle of your body, or the middle of what it can see of you over (or under, or beside) your cover.

const STAGE := preload("res://scripts/stage.gd")
const SPOTS := [Vector3(0, 0.96, 0), Vector3(0.1, 1.26, 0), Vector3(-0.1, 1.26, 0), Vector3(0.2, 1.38, 0), Vector3(-0.2, 1.38, 0), Vector3(0, 1.35, 0), Vector3(0, 1.5, 0)]
const USUAL := Vector3(0, 1.17, 0)


func setup() -> void:
	eq(_aim(func(_p: Vector3) -> bool: return true), USUAL, "nothing in the way: the middle of your body")
	eq(_aim(func(_p: Vector3) -> bool: return false), USUAL, "nothing shows: it keeps to where you are")
	var over := _aim(func(p: Vector3) -> bool: return p.y > 1.1)
	check(over.y > 1.25 and over.y < 1.45, "over low cover it aims well clear of the edge (%.2f)" % over.y)
	var head := _aim(func(p: Vector3) -> bool: return p.y > 1.45)
	near(head.y, 1.5, 0.001, "only your head shows: at your head")
	var side := _aim(func(p: Vector3) -> bool: return p.x > 0.05)
	check(side.x > 0.05, "past the edge of a pillar it aims at the side that shows (%.2f)" % side.x)
	var split := _aim(func(p: Vector3) -> bool: return absf(p.x) > 0.05)
	check(absf(split.x) > 0.05, "never at what stands between two parts that show (%.2f)" % split.x)
	_sag()


func _aim(clear: Callable) -> Vector3:
	return STAGE.middle_of(SPOTS, USUAL, clear)


## Once it has turned on its feet to face you, its arms settle several degrees low. It has to see that, and hold higher.
func _sag() -> void:
	var d := DemonView.new()
	add_child(d)
	check(d.setup(), "a demon")
	d.fighter.hold("gun")
	var at := Vector3(-1.25, 1.34, 13.8)
	var late := []
	var turned := false
	while d.body.status().time < 12.0:
		d.body.sync()
		if d.body.status().time > 0.5 and not turned:
			turned = true
			d.body.turn_to(at)
		if d.body.status().time > 3.0:
			d.fighter.aim(at)
		var s: Dictionary = d.body.arm_state()
		if d.body.status().time > 8.0:
			var to := (at - d.to_global(s.muzzle)).normalized()
			late.append(rad_to_deg(asin((d.global_basis * s.aim).normalized().y) - asin(to.y)))
		d.body.advance(2)
	d.body.sync()
	var mean: float = late.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / late.size()
	check(absf(mean) < 0.8, "the gun points at you, not below you (%.2f degrees)" % mean)
	finish()
