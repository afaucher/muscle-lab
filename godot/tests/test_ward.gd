extends TestCase
## The hospital ward (world/ward.gd, scripts/ward_stage.gd): the list of who comes names places that exist, everybody can walk from there
## to where you stand, curtains stop nothing and keep the holes, there is room under the beds, and the linen cart gives out.

const STAGE := preload("res://scripts/ward_stage.gd")


func setup() -> void:
	var ward := Ward.new()
	add_child(ward)
	for step: Dictionary in STAGE.CART + STAGE.DESK:
		check(["bay", "doors", "under"].filter(func(k: String) -> bool: return step.has(k)).size() == 1, "%s comes from one place" % step)
		if step.has("bay"):
			check(ward.bays.has(step.bay) and not ward.bays[step.bay].coat, "'%s' is a bay, and not one with only a coat in it" % step.bay)
		if step.has("nature"):
			check(Mind.NATURES.has(step.nature), "'%s' is a temperament" % step.nature)
	_ways(ward)
	_curtains(ward)
	_beds(ward)
	_cart(ward)
	finish()


## Nobody comes through a wall of the map: there is a way from every place to both stands, and for you from one stand to the next.
func _ways(ward: Ward) -> void:
	var was := Crowd.room
	var low := ward.solids.filter(func(s: Dictionary) -> bool: return s.x.origin.y - s.hs.y < 1.9 and s.x.origin.y + s.hs.y > 0.05 and not s.has("leaf"))
	Crowd.map(low + ward.cloth, Ward.AREA, 0.5)
	var from := {doors = Vector3(0.45, 0, Ward.ROOM.position.z - 2.4)}
	for n: String in ward.bays:
		if not ward.bays[n].coat:
			from[n] = ward.inside(n)
	for n: String in from:
		for to: Vector3 in [STAGE.AT_CART, STAGE.AT_DESK]:
			var path: Array = Crowd.path(from[n], Vector3(to.x, 0, to.z))
			check(path.size() > 0 or Crowd.open(from[n], Vector3(to.x, 0, to.z)), "a way from %s to %s" % [n, to])
	Crowd.room = was


func _curtains(ward: Ward) -> void:
	var b: Dictionary = ward.bays.left_9
	var eye := Vector3(0, 1.4, b.z)
	var behind: Vector3 = ward.inside("left_9") + Vector3.UP * 1.4
	var way := (behind - eye).normalized()
	check(ward.ray(eye, way, eye.distance_to(behind)).is_empty(), "a drawn curtain does not stop a bullet")
	check(b.front.blocks(eye, way, 9.0), "but it is in the way")
	var at: Variant = b.front.pierce(eye, way, 9.0)
	check(at != null and absf(at.x + Ward.AISLE) < 0.01, "and the hole is in the cloth")
	ward.pull_back("left_9")
	for i in 60:
		b.front._process(0.05)
	check(b.front.is_open() and not b.front.blocks(eye, way, 9.0), "pulled back, it hides nobody")
	ward.close_bays()
	check(b.front.blocks(eye, way, 9.0) and b.front._holes[0] == Vector4.ZERO, "and a new game starts with it whole")


func _beds(ward: Ward) -> void:
	var beds := ward.solids.filter(func(s: Dictionary) -> bool: return s.has("bed"))
	eq(beds.size(), 66, "22 beds, each a mattress and two ends")
	for s: Dictionary in beds:
		check(s.x.origin.y - s.hs.y >= WardProps.UNDER - 0.01, "there is room to crawl under it")


func _cart(ward: Ward) -> void:
	var from := Ward.CART + Vector3(0, 0.6, -3)
	var hit := ward.ray(from, Vector3.BACK, 6.0)
	check(not hit.is_empty() and absf(hit.position.z - (Ward.CART.z - 0.31)) < 0.02, "the cart stops a round")
	var n := 1
	while ward.wear(hit.position) == "" and n < 50:
		n += 1
	eq(n, 9, "nine of them")
	hit = ward.ray(from, Vector3.BACK, 4.0)
	check(hit.is_empty() or hit.position.z > Ward.CART.z + 0.5, "and then no more")
	ward.mend()
	check(absf(ward.ray(from, Vector3.BACK, 6.0).position.z - (Ward.CART.z - 0.31)) < 0.02, "until the next game")
