extends TestCase
## One with a pipe that walks up to you draws back during its last steps: the blow comes soon after it is within reach, and it keeps its feet.
## And close to you it is quiet, unless it has just hit you.

const YOU := Vector3(0, 1.39, 3.0)
const TRIES := 4
const SOON := 2.3      # it took 2.9 s when it stopped first and only then drew back


func setup() -> void:
	Crowd.map([], Rect2(-12, -12, 24, 24))
	var took := []
	var fell := 0
	for i in TRIES:
		var d := DemonView.new()
		add_child(d)
		check(d.setup(), "a demon")
		d.fighter.hold("club")
		d.manner = Menace.Gait.new()
		var got := [-1.0]
		d.fighter.struck.connect(func(_a: String, _v: float, _at: Vector3) -> void: if got[0] < 0.0: got[0] = d.body.status().time)
		var near := -1.0
		var t := 0.0
		while t < 25.0 and got[0] < 0.0 and not d.body.is_limp():
			d.body.sync()
			d.refresh(1.0)
			d.fighter.watch()
			t = d.body.status().time
			d.mind.target = YOU
			d.mind.feet = Vector3(YOU.x, 0, YOU.z)
			d.mind.sees = true
			d.mind.others = [d]
			d.mind.think()
			if near < 0.0 and d.fighter.distance(YOU) < 1.2:
				near = t
				if i == 0:
					check(d.mind.hushed(), "quiet within reach")
			d.gait_mix = move_toward(d.gait_mix, 1.0 if d.body.walking().going or d.body.walking().phase != "stand" else 0.0, 0.03)
			var pose := Menace.pose(t, d.beat, true, smoothstep(0.0, 1.0, d.gait_mix))
			if d.gait_mix > 0.0:
				var walk := d.manner.add(pose, t, 0.02, d, d.fighter.distance(d.mind.feet), smoothstep(0.0, 1.0, d.gait_mix))
				if walk.size():
					d.body.set_walk(walk)
			var low: float = pose.lower
			pose.erase("lower")
			d.body.set_pose(pose, low)
			d.body.advance(2)
		d.body.sync()
		if d.body.is_limp():
			fell += 1
		took.append(got[0] - near if got[0] >= 0.0 and near >= 0.0 else 99.0)
		if got[0] >= 0.0 and i == 0:
			check(not d.mind.hushed(), "but not when it has just hit you")
		d.queue_free()
	took.sort()
	print("seconds from 1.2 m to the blow: ", took)
	check(took[TRIES / 2 - 1] < SOON, "the blow comes soon after it is within reach (%.1f s)" % took[TRIES / 2 - 1])
	check(fell <= 1, "it keeps its feet (%d of %d fell)" % [fell, TRIES])
	finish()
