extends TestCase
## A blast skips the parts that are out of reach without looking at their flesh. It must find the same ones as a blast so
## big that nothing is out of reach, in the same order and at the same distance.

const FAR := 10.0


func setup() -> void:
	var d := DemonView.new()
	add_child(d)
	d.setup()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tried := 0
	var found := 0
	var wrong := 0
	for pose in 4:      # standing, then on its way to the floor
		if pose == 1:
			d.body.limp(true)
		for i in 12:
			d.body.advance(2)
			d.body.sync()
		d.refresh(1.0)
		for i in 60:
			var bone := rng.randi_range(0, d.skel.get_bone_count() - 1)
			var at: Vector3 = d.body.bone_pose(bone).origin + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.08
			var r := rng.randf_range(0.02, 0.3)
			var want := []
			for q in d.body.blast(at, FAR):
				var away: float = (1.0 - q.share) * FAR
				if absf(away - r) < 1e-4:      # on the very edge: rounding decides
					r = -1.0
					break
				if away < r:
					want.append([q.part, q.rest])
			if r < 0.0:
				continue
			var got: Array = d.body.blast(at, r).map(func(q: Dictionary) -> Array: return [q.part, q.rest])
			tried += 1
			found += got.size()
			if got != want:
				wrong += 1
	check(tried > 200 and found > 1000, "enough blasts met enough flesh: %d and %d" % [tried, found])
	eq(wrong, 0, "blasts that missed a part within reach")
	d.queue_free()
	finish()
