extends TestCase
## A demon keeps the time of its own body, however many pictures a second the game draws, and starts every life with nothing left over from the last
## and with the walls where they are. Of two trained blows it uses the better.

const TEST_TIMEOUT := 60
const LIFE := 1.5                 # seconds each one lives
const OLD := 1000.0               # a moment no body here ever reaches


## The game without its hall, noting where each demon stood when its walls were last set.
class Hall extends "res://scripts/stage.gd":
	var walled := Transform3D()
	func _ready() -> void: set_process(false); set_process_input(false); set_physics_process(false)
	func _exit_tree() -> void: pass
	func _bump(d: DemonView) -> void: walled = d.global_transform


func setup() -> void:
	var game: Node3D = (load("res://scripts/range.gd") as GDScript).new()      # not in the tree: only its _pose is wanted
	game.set("coming", true)
	Crowd.map([], Rect2(-40, -40, 80, 80))
	var d := DemonView.new()
	add_child(d)
	if not d.setup():
		check(false, "the body loads")
		finish()
		return
	d.fighter.hold("bare")
	for fps: int in [30, 60, 144]:
		_live(d, game, fps)
	_reborn(d)
	_walls(d)
	_better()
	d.body.sync()
	d.queue_free()
	(game.get("cam") as Node).free()
	(game.get("flash") as Node).free()
	game.free()
	Mind.you = {}
	finish()


func _live(d: DemonView, game: Node3D, fps: int) -> void:
	d.restore()
	d.manner = Menace.Gait.new()
	d.mind.others = [d]
	d.mind.target = Vector3(0, 1.4, 30)
	d.mind.feet = Vector3(0, 0, 30)
	Mind.you = {"body": null, "eye": Vector3(0, 1.4, 30), "look": Vector3(0, 0, -1), "busy": false, "held": null, "moving": false, "clock": 0.0}
	var pushed := 0.0
	for i in int(LIFE * fps):
		d.gather(1.0 / fps)
		d.fighter.watch()
		pushed += d.fighter.passed
		d.mind.think()
		d.launch(Callable(game, "_pose"))
	d.body.sync()
	var lived: float = d.body.status().time
	near(d.manner.mix * 2.2, lived, 0.12, "%d pictures a second: its arms and sway keep time" % fps)
	near(d.mind.eyed, lived, 0.12, "%d pictures a second: so does what it notices" % fps)
	near(pushed, lived, 0.12, "%d pictures a second: and how long it pushes" % fps)


## Every moment it remembers is on its body's clock, which starts again at nought.
func _reborn(d: DemonView) -> void:
	for who: Node in [d.mind, d.fighter]:
		for p in who.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type == TYPE_FLOAT and p.name != "_pass":
				who.set(p.name, OLD)
	d.restore()
	for who: Node in [d.mind, d.fighter]:
		for p in who.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type == TYPE_FLOAT and p.name != "_pass":
				check(float(who.get(p.name)) != OLD, "%s is forgotten with its last life" % p.name)


## Torn ones are turned and two-headed ones grown after they are put down.
func _walls(d: DemonView) -> void:
	var hall := Hall.new()
	add_child(hall)
	hall.pool.append(d)
	hall.eye = Vector3(3, 1.6, 0)
	Crowd.map([{x = Transform3D(Basis.IDENTITY, Vector3(1.5, 0.5, -2.5)), hs = Vector3(1.5, 0.5, 0.2)}], Rect2(-10, -10, 20, 20))      # in the way, so it sets off sideways
	hall._enter_torn("bare", Vector3(0, 0, -5))
	if hall.demons.size() == 1:
		check(hall.walled.is_equal_approx(d.global_transform), "a torn one's walls are where they are")
	else:
		check(false, "a torn one comes")
	d.body.sync()
	hall.demons.clear()
	d.visible = false
	hall._enter_two("bare", Vector3(0, 0, -5))
	if hall.demons.size() == 1:
		check(hall.walled.is_equal_approx(d.global_transform), "a two-headed one's walls are where they are")
	else:
		check(false, "a two-headed one comes")
	d.body.sync()
	hall.cam.free()
	hall.flash.free()
	hall.queue_free()


func _better() -> void:
	var files := []
	for q in [["came", 19], ["trained", 16]]:
		var f := FileAccess.open("user://blow_%s.txt" % q[0], FileAccess.WRITE)
		f.store_string("arrived %d of 20\njson {\"keys\": [\"%s\"], \"strong\": 1, \"fast\": 1}\n" % [q[1], q[0]])
		f.close()
		files.append("user://blow_%s.txt" % q[0])
	eq(Fighter.taught(files).get("keys"), ["came"], "the better of two blows")
	files.reverse()
	eq(Fighter.taught(files).get("keys"), ["came"], "whichever is read first")
	for f: String in files:
		DirAccess.remove_absolute(f)
