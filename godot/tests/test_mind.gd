extends TestCase
## The mind is put together from tables and small scripts. A temperament with a field missing, a move nobody put in the tree, or a body
## plan that names a move there isn't would only show in the middle of a fight, so they are looked for here.


func setup() -> void:
	var fields := _sorted(Mind.NATURES.steady.keys())
	for n in Mind.NATURES:
		eq(str(_sorted(Mind.NATURES[n].keys())), str(fields), "'%s' has the same fields as the others" % n)
	check(not Mind.arrivals().has("furious"), "nobody walks in furious")
	var tree: Node = load("res://mind/mind.tscn").instantiate()
	var names := []
	var used := []
	for n in tree.find_children("*", "", true, false):
		if n is Do:
			check(n.what != "" and not names.has(n.what), "'%s' has a name of its own" % n.name)
			names.append(n.what)
			used.append(n.get_script().resource_path.get_file())
		elif n is Check and n.question == "":
			check(n.move() != null, "'%s' has a move to ask" % n.name)
	var there := Array(ResourceLoader.list_directory("res://mind/moves")).filter(func(f: String) -> bool: return f.ends_with(".gd"))
	eq(str(_sorted(used)), str(_sorted(there)), "every move in mind/moves is in the tree, once")
	var plans := BodyPlan.all()
	plans.append_array(plans.map(func(p: BodyPlan) -> BodyPlan: return BodyPlan.of(p.folder, true)))
	for p: BodyPlan in plans:
		for m: String in p.moves:
			check(names.has(m), "the %s body's '%s' is a move" % [p.name, m])
	tree.free()
	finish()


func _sorted(a: Array) -> Array:
	var r := a.duplicate()
	r.sort()
	return r
