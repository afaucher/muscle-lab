extends TestCase
## The barricade by the lift (world/barricade.gd, scripts/barricade_stage.gd): whoever comes can walk from there to where you stand, nobody gets through the barricade,
## the gunman at the gap is in sight from everywhere you can stand, the mattress beside it gives out, and the way round is open to you.

const STAGE := preload("res://scripts/barricade_stage.gd")


func setup() -> void:
	var room := Barricade.new()
	add_child(room)
	for step: Dictionary in STAGE.COMING:
		check(Barricade.PLACES.has(step.from), "'%s' is a place" % step.from)
		if step.has("nature"):
			check(Mind.NATURES.has(step.nature), "'%s' is a temperament" % step.nature)
	for place: String in Barricade.DOORS:
		check(room.doors.has(Barricade.DOORS[place]), "'%s' has a door" % place)
	_ways(room)
	_gap(room)
	_mattress(room)
	finish()


func _ways(room: Barricade) -> void:
	var was := Crowd.room
	var low := room.solids.filter(func(s: Dictionary) -> bool: return s.x.origin.y - s.hs.y < 1.9 and s.x.origin.y + s.hs.y > 0.05 and not s.has("leaf"))
	Crowd.map(low + room.cloth, Barricade.AREA, 0.5)
	var stand := Vector3(STAGE.AT.x, 0, STAGE.AT.z)
	for n: String in Barricade.PLACES:
		var there: bool = _reaches(Barricade.PLACES[n], stand)
		if n in ["post", "hall"]:
			check(not there, "no way through the barricade from '%s'" % n)
		else:
			check(there, "a way from '%s' to you" % n)
	check(_reaches(stand, Vector3(-4.6, 0, Barricade.KITCHEN)), "a way for you into the kitchens")
	check(_reaches(Barricade.PLACES.hall, Barricade.PLACES.post), "a way for the second gunman to the gap")
	Crowd.room = was


## Crowd.path gives the way to the nearest spot it can reach, so look whether that is the place itself.
func _reaches(from: Vector3, to: Vector3) -> bool:
	if Crowd.open(from, to):
		return true
	var path: Array = Crowd.path(from, to)
	return path.size() > 0 and Crowd.open(path[-1], to)


func _gap(room: Barricade) -> void:
	for x: float in [-1.35, -0.7, 0.0, 0.7, 1.35]:
		var eye := STAGE.AT + Vector3(x, 0, 0)
		var chest: Vector3 = Barricade.PLACES.post + Vector3.UP * 1.4
		check(room.ray(eye, (chest - eye).normalized(), eye.distance_to(chest)).is_empty(), "you see the one at the gap from %.2f m aside" % x)
	var low := STAGE.LOW
	var gun: Vector3 = Barricade.PLACES.post + Vector3.UP * 1.45
	check(not room.ray(gun, (low - gun).normalized(), gun.distance_to(low)).is_empty(), "and it does not hit you behind the trolley")


func _mattress(room: Barricade) -> void:
	var from := Vector3(-1.2, 1.5, -6.0)
	var far := 7.0
	var hit := room.ray(from, Vector3.FORWARD, far)
	check(not hit.is_empty(), "the mattress stops a round")
	var n := 1
	while room.wear(hit.position) == "" and n < 50:
		n += 1
	eq(n, 8, "eight of them")
	check(room.ray(from, Vector3.FORWARD, far).is_empty(), "and then the gap is wider")
	room.mend()
	check(not room.ray(from, Vector3.FORWARD, far).is_empty(), "until the next game")
