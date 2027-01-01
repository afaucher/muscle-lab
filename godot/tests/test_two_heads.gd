extends TestCase
## Two heads on one body: each can be hit, one dead head is not a dead demon, two are, and between them there is only air.

const TEST_TIMEOUT := 90

var d: DemonView
var died := [0]


func setup() -> void:
	d = DemonView.new()
	add_child(d)
	if not check(d.setup(), "the body loads"):
		finish()
		return
	d.position = Vector3(0.4, 0, 1.0)
	d.rotation.y = 0.7
	d.face.brain_gone.connect(func() -> void: died[0] += 1)
	for first in 2:
		_kill_both(first)
	d.restore()
	check(d.twin == null and d.outer.mesh == d.shared.outer and d.plan == BodyPlan.human, "one head again after a new start")
	d.grow_head()
	d.halve()
	check(d.heads_left() == 2 and d.plan.legs.is_empty(), "cut in two, it keeps both heads")
	d.body.sync()
	d.queue_free()
	finish()


func _kill_both(first: int) -> void:
	d.restore()
	d.fighter.hold("gun")
	d.body.advance(30)
	d.body.sync()
	d.refresh(1.0)
	d.grow_head()
	_run(20)
	died[0] = 0
	var out := d.global_basis * Vector3(0, 0, 1)
	var necks: Array = d.twin.necks
	var gap: Vector3 = (_head(necks[0], Vector3(0, 1.62, 0)) + _head(necks[1], Vector3(0, 1.62, 0))) * 0.5
	check(d.shoot(gap + out * 2.0, -out).is_empty(), "between the heads there is nothing to hit")
	var h := d.shoot(d.to_global(Vector3(0, 1.25, 0)) + out * 2.0, -out)
	check(h.size() > 0 and not h.has("neck") and h.distance < 2.1, "the chest is still the chest")
	for k: int in [first, 1 - first]:
		_kill(k, out, k == first)
		_run(60)
	check(died[0] == 1 and d.heads_left() == 0, "both out: dead")
	var l := d.limb_on(d.to_global(Vector3(0, 1.5, 0)) + out * 2.0, -out, 5.0)
	check(l.is_empty() or l.name != "neck", "no neck in the middle")


func _kill(k: int, out: Vector3, is_first: bool) -> void:
	var necks: Array = d.twin.necks
	var n = necks[k]
	var h := d.shoot(_head(n, Vector3(0, 1.635, 0)) + out * 2.0, -out)
	check(h.get("neck", -1) == k and h.get("bone", -1) == d.head_bone and absf(h.distance - 1.93) < 0.06, "head %d is hit: %s" % [k, h])
	var shots := 0
	while n.alive and shots < 12:
		shots += 1
		h = d.shoot(_head(n, Vector3(0.01 * (shots % 3 - 1), 1.63, 0)) + out * 2.0, -out)
		if h.size():
			d.face_at(h).shot(h, -out, 0.021)
			if h.part >= 0:
				d.tear(h, 0.021)
	check(not n.alive, "head %d is killed in %d shots" % [k, shots])
	if is_first:
		check(died[0] == 0 and necks[1 - k].alive and d.heads_left() == 1, "one out: still alive")
		check(d.mind.nature_name == "furious" and d.fighter.weapon == "bare", "furious, its gun thrown away")
		d.mind.think()
		check(d.mind.now == "" or d.mind.shaken > d.body.status().time, "it reels first")


func _head(n: Variant, at: Vector3) -> Vector3:
	return d.to_global(n.H * n.S * at)


func _run(frames_: int) -> void:
	for i in frames_:
		d.body.advance(2)
		d.body.sync()
		d.refresh(1.0)
		d.twin.show_now(0.02)
