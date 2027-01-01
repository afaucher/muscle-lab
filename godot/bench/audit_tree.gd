extends "res://bench/grade.gd"
## Every branch of the tree, top to bottom: put the demon in that situation and see what it chooses. godot --headless --path . res://bench/audit_tree.tscn -- tree
var yes := 0; var no := 0
func _ok(what: String, good: bool, seen := "") -> void:
	if good: yes += 1
	else: no += 1
	print("%s %-58s %s" % ["yes" if good else "NO ", what, seen])

## Runs one demon for a while. setup(d) once at 1 s, each(d, seconds) every tick. Returns everything it chose, in order.
func _play(weapon: String, far: float, secs: float, right := "", left := "", setup = null, stop_at := "", nature := "steady", covers := []) -> Array:
	var t := ["x", "", "", "", secs, weapon, right, left, "walk", far]; var q: Dictionary = ds[0]; var d: DemonView = q.d; q.n = 5; q.end = ""; seed(7); d.body.sync(); d.restore(); d.position = q.at; d.beat = 1.0; d.gait_mix = 0.0; d.manner = Menace.Gait.new(); d.mind.forget(); d.mind.falls = 0; d.dead = false; d.mind.nature_name = nature; d.mind.walk_to_shoot = 9.0; d.fighter.hold(weapon, 0); q.kind = "walk"; q.hurt = false; q.pushed = false; q.turn = 0.0; q.held = -1.0; q.back = 0.0; var seen := []; var done := false; var c := 0.0
	while c < secs:
		d.body.sync(); d.refresh(1.0); d.fighter.watch(); c = d.body.status().time; q.covers = covers; _live(q, t, c)
		if setup != null and not done and c > 1.0: done = true; setup.call(d)
		if d.mind.now != "" and (seen.is_empty() or seen[-1] != d.mind.now): seen.append(d.mind.now)
		if stop_at != "" and seen.has(stop_at) and seen.find(stop_at) >= 0: break
		d.body.advance(2)
	d.body.sync()
	if OS.has_environment("WHY"): print("     lost %.2f far %.2f dead %s nature %s eyed %.2f covers %s can %s" % [d.lost_flesh(), d.fighter.distance(d.mind.feet), d.dead, d.mind.nature_name, d.mind.eyed, d.mind.covers, d.mind.can])
	return seen

func _run_all() -> void:
	_set_up(); var d: DemonView = ds[0].d; var on := func(a: Array) -> String: return " > ".join(a.slice(-6))
	print("-- Dead or limp, falling")
	var s := _play("bare", 6.0, 3.0, "", "", func(x): x.dead = true); _ok("Dead: stays down", s[-1] == "stay down" and d.body.is_limp(), on.call(s))
	s = _play("bare", 6.0, 6.0, "", "", func(x): var b: int = x._bone("torso"); x.body.sync(); x.body.shove(b, x.body.bone_middle(b), Vector3(900, 0, 0), 0.25), "brace"); _ok("Knocked over: throws out an arm", s.has("brace"), on.call(s))
	s = _play("gun", 6.0, 8.0, "", "", func(x): _cripple(x, "thigh glutes", "right"); _cripple(x, "thigh glutes", "left"), "brace"); _ok("Legs shot out from under it: throws out an arm", s.has("brace"), on.call(s))
	print("-- On the ground")
	s = _play("bare", 6.0, 12.0, "", "", func(x): x.body.limp(true), "get up"); _ok("Legs good: gets up", s.has("get up"), on.call(s))
	s = _play("bare", 4.0, 20.0, "thigh glutes", "thigh glutes", null, "crawl"); _ok("Legs gone: crawls at you", s.has("crawl"), on.call(s))
	s = _play("gun", 5.0, 40.0, "thigh glutes", "thigh glutes", null, "shoot from there"); _ok("Legs gone, still has its gun: shoots from there", s.has("shoot from there"), on.call(s))
	s = _play("bare", 1.6, 45.0, "thigh glutes", "thigh glutes", null, "grab at ankle"); _ok("At your feet: grabs your ankle", s.has("grab at ankle"), on.call(s))
	print("-- Cut at the waist: the same tree, with fewer moves")
	var never := func(a: Array) -> bool: return not (a.has("walk up") or a.has("get up") or a.has("attack") or a.has("aim and fire"))
	s = _play("bare", 4.0, 20.0, "", "", func(x): x.halve()); _ok("Cut in two: crawls at you, never tries to stand", s.has("crawl") and never.call(s.slice(maxi(s.find("crawl"), 0))) and not d.dead, on.call(s))
	s = _play("gun", 5.0, 40.0, "", "", func(x): x.halve(), "shoot from there"); _ok("Cut in two with its gun: shoots from the floor", s.has("shoot from there"), on.call(s))
	s = _play("gun", 5.0, 40.0, "", "", func(x): x.halve(); x.fighter.let_go(), "pick it up"); _ok("Cut in two, gun beside it: picks it up", s.has("pick it up"), on.call(s))
	s = _play("bare", 1.2, 30.0, "", "", func(x): x.halve(), "grab at ankle"); _ok("Cut in two at your feet: grabs your ankle", s.has("grab at ankle"), on.call(s))
	s = _play("bare", 5.0, 12.0, "", "", null, "walk up"); _ok("Made whole again: walks", s.has("walk up"), on.call(s))
	print("-- Two heads: the same tree again")
	s = _play("bare", 6.0, 14.0, "", "", func(x): x.grow_head(), "attack"); _ok("Two heads: walks up and attacks", s.has("walk up") and s.has("attack") and d.heads_left() == 2, on.call(s))
	s = _play("gun", 6.0, 16.0, "", "", func(x): x.grow_head(); x.twin.lose(1), "walk up"); _ok("One head out: throws its gun away and comes at you", s.has("walk up") and d.fighter.weapon == "bare" and not d.dead and d.mind.nature_name == "furious", on.call(s))
	s = _play("bare", 6.0, 4.0, "", "", func(x): x.grow_head(); x.twin.lose(0); x.twin.lose(1)); _ok("Both out: stays down", s[-1] == "stay down" and d.dead, on.call(s))
	s = _play("bare", 6.0, 5.0, "", "", null, "walk up"); _ok("One head again: walks", d.twin == null and s.has("walk up"), on.call(s))
	print("-- Weapon arm useless")
	s = _play("gun", 6.0, 15.0, "arm", "", null, "switch hands"); _ok("Gun arm gone: switches hands", s.has("switch hands"), on.call(s))
	s = _play("gun", 5.0, 40.0, "thigh glutes", "thigh glutes", func(x): x.fighter.let_go(), "pick it up"); _ok("Gun knocked away: picks it up", s.has("pick it up"), on.call(s))
	s = _play("club", 1.6, 25.0, "arm", "arm", null, "attack"); _ok("Both arms gone: drops the weapon, goes at you bare", d.fighter.weapon == "bare" and s.has("attack"), on.call(s))
	print("-- Can attack here")
	s = _play("bare", 1.4, 15.0, "", "", null, "attack"); _ok("Bare hands: attacks", s.has("attack"), on.call(s))
	s = _play("club", 1.8, 15.0, "", "", null, "attack"); _ok("Iron bar: swings", s.has("attack"), on.call(s))
	s = _play("gun", 6.0, 10.0, "", "", null, "aim and fire"); _ok("Gun: aims and fires", s.has("aim and fire"), on.call(s))
	print("-- Can move")
	s = _play("bare", 6.0, 6.0, "", "", null, "walk up"); _ok("Whole: walks", s.has("walk up"), on.call(s))
	s = _play("bare", 5.0, 5.0, "shin", ""); _ok("One shin gone: limps", d.body.walking().limp != "" and s.has("walk up"), "limp chosen: %s" % d.body.walking().limp)
	s = _play("bare", 5.0, 14.0, "", "", func(x): _bleed(x), "get behind cover", "cautious", [Vector3(1.6, 0, 1.2)]); _ok("Badly hurt and cautious: goes for cover", s.has("get behind cover"), on.call(s))
	s = _play("bare", 5.0, 14.0, "", "", func(x): _bleed(x), "get behind cover", "reckless", [Vector3(1.6, 0, 1.2)]); _ok("Just as hurt and reckless: keeps coming", not s.has("get behind cover") and s.has("walk up"), on.call(s))
	s = _play("bare", 5.0, 30.0, "thigh glutes", "thigh glutes"); _ok("Can't walk: ends up crawling", s.has("crawl"), on.call(s))
	print("-- Nothing left")
	var other: DemonView = ds[1].d; other.position = Vector3(2, 0, 0); var heard0: float = other.mind.heard
	s = _play("bare", 3.0, 30.0, "thigh* glutes* arm*", "thigh* glutes* arm*"); _ok("Arms and legs all useless: screams, then lies and glares", s.has("scream") and s.has("lie and glare") and not d.dead, on.call(s))
	s = _play("bare", 3.0, 10.0, "thigh glutes arm", "thigh glutes arm"); _ok("Too much flesh gone: bleeds out and stays down", d.dead and s[-1] == "stay down", on.call(s))
	d.mind.others = [d, other]; d.mind._call(); _ok("A scream alerts the others", other.mind.heard > heard0, "heard at %.1f" % other.mind.heard); other.position = Vector3(0, 0, 40)
	print("-- How it decides")
	var sense: Sense = Sense.new(); var known := {}; var board := Blackboard.new(); add_child(board); d.restore(); d.mind.forget(); sense.tick(d, board); known = (board.get_value("can") as Dictionary).duplicate(); board.get_value("can").leg_r = known.leg_r - 0.08; sense.tick(d, board); var kept: float = board.get_value("can").leg_r; board.get_value("can").leg_r = known.leg_r - 0.3; sense.tick(d, board)
	_ok("Small changes don't change its mind, big ones do", is_equal_approx(kept, known.leg_r - 0.08) and is_equal_approx(board.get_value("can").leg_r, known.leg_r), "0.08 ignored, 0.30 believed")
	var leaf: Do = load("res://mind/moves/walk_up.gd").new(); d.body.sync(); d.body.limp(true); _ok("A walk that ends in a fall reports failure", leaf.tick(d, board) == BeehaveNode.FAILURE); leaf = load("res://mind/moves/attack.gd").new(); _ok("So does a blow", leaf.tick(d, board) == BeehaveNode.FAILURE)
	print("%d of %d" % [yes, yes + no]); d.body.sync(); get_tree().quit()

func _bleed(d: DemonView) -> void:   # a lot of flesh gone, legs left alone
	var r := RegEx.create_from_string("(?i)pectoralis|trapezius|Latissimus|abdominis|oblique")
	for i in d.parts.size(): if d.parts[i].k == "muscle" and r.search(d.parts[i].n): d.body.wound(i, Vector3.ZERO, 0.5, 1.0)
