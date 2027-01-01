class_name Sense
extends ActionLeaf
## First in the tree, every tick. Asks the body what it can still do and writes that down for the others, then steps aside.
## Bad news is believed at once; good news has to be clearly better, so the demon doesn't dither between limping and crawling.

const DITHER := 0.12

func tick(actor: Node, board: Blackboard) -> int:
	var d: DemonView = actor; var now := d.can(); var known: Dictionary = board.get_value("can", {})
	for k in now: known[k] = now[k] if not known.has(k) or now[k] < known[k] or now[k] > known[k] + DITHER else known[k]
	board.set_value("can", known); d.mind.can = known; board.set_value("far", d.fighter.distance(d.mind.target) if not d.body.is_limp() else d.mind.floor_distance())
	board.set_value("weak_leg", d.plan.weakest(known, "leg", d.plan.legs)); board.set_value("strong_leg", d.plan.strongest(known, "leg", d.plan.legs))
	if d.lost_flesh() - d.born > 0.4 or d.heads_left() <= 0: d.dead = true
	if d.body.is_limp() and not d.fallen and d.fighter.weapon == "gun" and not d.clings and (randf() < 0.5 or OS.has_environment("DROP")): d.fighter.let_go()   # half the time the fall knocks it out of the hand
	if d.body.is_limp() and not d.fallen: d.fighter.fell()
	d.fallen = d.body.is_limp()
	return FAILURE
