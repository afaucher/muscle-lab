class_name Do
extends ActionLeaf
## One thing to do. Each reports what really happened: a blow that misses or a walk that ends in a fall has FAILED, and the tree chooses again.

@export_enum("stay down", "brace", "get up", "crawl", "grab at ankle", "lie and glare", "switch hands", "let go of weapon", "attack", "aim and fire", "walk up", "scream", "drop to the floor", "shoot from there", "pick it up", "get behind cover") var what := "walk up"
var began := 0.0; var landed := 0; var last_far := 99.0; var last_gain := 0.0; var lashed := false; var turning := false; var lately := -1; var with_hand := 0; var dragged := false; var grabbing_at := 0.0; var reach_with := 0; var on_at := 0.0; var squared := 0

func before_run(actor: Node, board: Blackboard) -> void:
	var d: DemonView = actor; began = d.body.status().time; on_at = began; squared = 0; landed = 0; lashed = false; turning = false; grabbing_at = 0.0; last_far = board.get_value("far", 99.0); last_gain = began; d.mind.now = what
	if what == "attack" and not d.fighter.struck.is_connected(_hit): d.fighter.struck.connect(_hit)
func after_run(actor: Node, _b: Blackboard) -> void:
	if what == "walk up" and not actor.body.is_limp() and not actor.pulling_up(): actor.fighter.halt()
	if what == "aim and fire" and not actor.body.is_limp(): actor.fighter.lower()
func interrupt(actor: Node, board: Blackboard) -> void: after_run(actor, board); super(actor, board)
func _hit(_a: String, _v: float, _at: Vector3) -> void: landed += 1

func tick(actor: Node, board: Blackboard) -> int:
	var d: DemonView = actor; var f := d.fighter; var m := d.mind; var t: float = d.body.status().time
	if not d.plan.knows(what): return FAILURE
	match what:
		"stay down":
			d.body.stop_crawl()
			if not d.body.is_limp(): d.body.limp(true)
			return RUNNING
		"brace": m.brace(); return RUNNING if d.body.status().falling else SUCCESS
		"get up":
			if not d.body.is_limp(): return RUNNING                      # on its feet: stand still a moment
			if not m.legs_good() or m.falls >= 8: return FAILURE         # not with this body, or it has tried enough
			if m.falls > 0 and board.get_value("far", 99.0) < 2.2: return FAILURE     # this close it is quicker to come at you along the floor
			if t < m.up_after: return FAILURE                            # that didn't work: crawl for a bit first
			var s: Dictionary = d.body.crawl_state()
			if s.doing == "off" or s.doing == "crawling": d.body.crawl_to(d.to_local(m.feet))     # onto its front first, and a pull or two to straighten out
			if s.doing != "crawling" or s.chest_down < 0.8: began = t
			if s.doing == "shooting": return FAILURE
			if s.doing == "crawling" and s.chest_down > 0.8 and t - began > 1.5: m.falls += 1; began = t; d.body.get_up(); if m.falls % 2 == 0: m.up_after = t + 14.0
			return RUNNING
		"crawl":
			var near := board.get_value("far", 99.0) as float
			if near < last_far - 0.05: last_far = near; last_gain = t
			if t - last_gain > 25.0 or not m.can_drag(): d.body.stop_crawl(); return FAILURE   # it can't get anywhere like this
			if f.weapon == "club": f.let_go()
			d.body.crawl_to(d.to_local(m.feet)); return RUNNING
		"grab at ankle":
			var s: Dictionary = d.body.crawl_state(); var side := m.near_hand(m.feet)
			if not lashed:
				if s.doing != "crawling" or not m.can_drag() or side < 0: return FAILURE
				d.body.crawl_to(d.to_local(m.feet)); lashed = d.body.lash(side); with_hand = side; d.eyes.attack(); return RUNNING
			if s.doing == "grabbing" and s.grabbed and not f.holding and f._body_of_you(): f.hang_low(with_hand)
			if t - began < 0.05 or s.doing == "grabbing": return RUNNING
			lashed = false; if not s.grabbed: m.grab_after = t + (0.5 if s.nearest < 0.45 else 2.5)
			lashed = false; if s.grabbed: f.struck.emit("grab", 1.0, m.feet); d.face.bite(); d.say("bite"); return SUCCESS
			return FAILURE
		"lie and glare":
			return RUNNING if t - began < 1.5 else SUCCESS           # then see whether anything has changed
		"shoot from there":
			if not d.body.prone_aim(d.to_local(m.target)): return FAILURE
			if not m.sees: return FAILURE
			var held := t - began; var off: float = d.body.arm_state().aim_error
			m.threat = clampf(held / 1.6, 0.05, 1.0) if off < 12.0 else 0.0
			if held > 1.6 and off < (3.0 if held < 4.0 else m.nature.care + 2.0): f.shoot(); began = t - 1.0; last_gain = t; return RUNNING
			if t - last_gain > 5.0: m.no_shot_until = t + 5.0; return FAILURE   # can't bring it to bear from here: get closer, or round
			return RUNNING
		"pick it up":
			var it := f.lost.global_position; var hand := m.spare_hand(); var s0: Dictionary = d.body.crawl_state()
			if lashed:
				if d.body.crawl_state().doing == "grabbing" and not d.body.crawl_state().grabbed: return RUNNING
				lashed = false; if d.body.crawl_state().grabbed: f.pick_up(with_hand); return SUCCESS
				return FAILURE
			if t - last_gain > 12.0: f.lost_kind = ""; return FAILURE   # give it up
			hand = m.near_hand(it); d.body.crawl_to(d.to_local(it)); if s0.doing == "crawling" and m.to_floor(it) < 0.62 and hand >= 0: with_hand = hand; lashed = d.body.lash_at(hand, d.to_local(it))
			return RUNNING
		"switch hands":
			var other: int = 1 - d.body.arm_state().weapon_side; var z := "_r" if other == 0 else "_l"; var can: Dictionary = board.get_value("can")
			if can["reach" + z] < 0.35 or can["grip" + z] < 0.3: return FAILURE
			if f.doing != "": return RUNNING
			if d.body.is_limp(): return FAILURE
			var a: Dictionary = d.body.arm_state()
			if a.apart < 0.2: f.hold(f.kind if f.weapon == "gun" else f.weapon, other); return SUCCESS       # that hand is on it already, or has got to it
			if not a.fetching: d.body.fetch()
			if t - began < 1.8: return RUNNING                      # it reaches over for it, tipping its shoulders to bring it closer
			d.body.rest_arms()
			f.let_go(); return FAILURE                              # it can't get to it: the weapon falls
		"let go of weapon": f.let_go(); return SUCCESS
		"attack":
			if d.body.is_limp(): return FAILURE
			if f.doing == "bite": m.threat = 0.9; return RUNNING
			if f.holding and f.distance(m.target) > m.stand_off() + 0.14 and f._body_of_you() and f._body_of_you().vel.length() > 0.15:      # you are pulling away with it: it stumbles after you, still holding
				if f.doing != "": f.keep_hold()
				f.go(m.target, m.stand_off() - 0.05); began = t; turning = false; m.threat = 0.3; dragged = true; return RUNNING
			if dragged and d.body.walking().going and f.holding and f.distance(m.target) > m.stand_off() + 0.04: began = t; return RUNNING
			if dragged: dragged = false; f.halt(); began = t; return RUNNING
			if f.doing != "":
				var blow: Dictionary = Fighter.attacks[f.doing]; var when: float = blow.keys[maxi(0, int(blow.strike))][0]; m.threat = clampf(0.35 + 0.65 * d.body.arm_state().time * m.nature.pace / when, 0.0, 1.0) if d.body.arm_state().time * m.nature.pace < when + 0.05 else 0.0
				return RUNNING
			m.threat = 0.2
			if landed > 0: return SUCCESS
			if t - began > 0.4: return FAILURE                      # swung and missed
			if turning:                                             # squaring up to you first
				began = t
				if d.body.walking().going: return RUNNING
				turning = false
			if d.settled < 0.2 and not d.body.walking().limp in ["quads", "thigh", "leg"]: f.halt(); began = t; return RUNNING     # stop walking first
			if absf(d.body.off_heading(d.to_local(m.target))) > 0.35:                    # square up to you first
				d.body.turn_to(d.to_local(m.target)); turning = true; began = t; return RUNNING
			var a := m.choose_attack(board.get_value("far")); if a.is_empty(): return FAILURE
			if a.name == "bite": f.bite(); began = t; return RUNNING
			if f.weapon == "bare" and not f.holding and grabbing_at >= 0.0:      # one hand takes hold of you first, then the other one hits
				if grabbing_at == 0.0: grabbing_at = t; reach_with = 1 - a.side; f.seize(reach_with, m.hold_point(reach_with))
				if f.grip_side >= 0 and t - grabbing_at < 1.0: began = t; m.threat = 0.25; return RUNNING
				grabbing_at = -1.0; f.release()                      # didn't get you: hit anyway
			f.start(a.name, a.side if f.grip_side < 0 else 1 - f.grip_side, m.aim_point(), m.nature.pace)
			began = t; return RUNNING
		"aim and fire":
			if d.body.is_limp(): return FAILURE
			var long_: bool = Fighter.GUNS[f.kind].fore > 0.0; var sg := -1.0 if d.body.arm_state().weapon_side == 1 else 1.0; var you := d.to_local(m.target); var side_on: float = d.body.off_heading(you) * sg
			var faces: bool = side_on < 0.6 and side_on > (0.12 if long_ else -0.6)      # a long gun is held part side-on, as anyone does: its own arm is in the way otherwise
			if turning:                                             # squaring up to you first, the gun coming up meanwhile
				if d.body.walking().going:
					if not long_: f.aim(m.target, true)
					m.threat = 0.2; return RUNNING
				turning = false; began = t
			elif not faces and squared < 3:
				if d.body.walking().phase != "stand": began = t; m.threat = 0.2; return RUNNING      # finish the step first
				if long_: f.lower()
				if long_: var o: Vector3 = d.body.position(); you = o + (you - o).rotated(Vector3.UP, -0.32 * sg)
				d.body.turn_to(you); turning = true; squared += 1; began = t; return RUNNING
			var can: Dictionary = board.get_value("can"); var off := f.aim(m.target, can.reach_r > 0.3 and can.reach_l > 0.3); var held := t - began
			var gun: Dictionary = Fighter.GUNS[f.kind]; if off > minf(m.nature.care * (1.0 + 1.3 * held), gun.care): on_at = t      # steady enough? It gets less particular as it waits
			var ok: bool = t - on_at > (0.1 if gun.fore > 0.0 else 0.2); m.threat = clampf(held / (gun.first * Fighter.EAGER if ok else 3.0), 0.05, 1.0)
			if not m.sees: return FAILURE                           # something is in the way: go and find a clear line
			if held > gun.first * Fighter.EAGER and ok: f.shoot(); began = t - gun.again; return RUNNING
			if held > 2.6 and off > 20.0: f.lower(); return FAILURE          # jammed against its own body: put it down and start again
			if held > 4.0: f.shoot(); began = t - gun.again              # tired of waiting for a steady aim
			return RUNNING
		"walk up":
			if d.body.is_limp(): return FAILURE
			var spot := Crowd.turn(d, m.others, m.target, m.stand_off()); var near: float = spot.near; var far: float = f.distance(spot.at)
			if far < near + 0.05: return RUNNING if d.pulling_up() else SUCCESS
			if d.pulling_up() and not d.body.walking().running: last_gain = t; return RUNNING      # just come to a stand: no steps yet
			var next := m.via(spot.at); var by := Crowd.way(d, m.others, next); f.go(by, near if next == spot.at else 0.15, 0.0 if d.manner.hurry or d.manner.stride == 1.0 else -d.manner.stride)
			if d.body.walking().steps != lately: lately = d.body.walking().steps; last_gain = t
			return RUNNING if t - last_gain < 5.0 else FAILURE     # getting nowhere
		"drop to the floor":                                        # it can stand but not walk: go down and crawl
			d.body.limp(true); return SUCCESS
		"get behind cover":
			if d.body.is_limp(): return FAILURE
			var c: Vector3 = m.nearest_cover(); var far := f.distance(c)
			if far > 0.4 and not lashed: f.go(c, 0.35); if t - began > 14.0: m.hide_after = t + 20.0; return FAILURE
			if far > 0.4 and not lashed: return RUNNING
			if not lashed: lashed = true; last_gain = t; f.halt()
			if t - last_gain > 4.0: m.hide_after = t + 25.0; return SUCCESS   # breath back: out again
			return RUNNING
		"scream":
			if t - began > 2.5: return SUCCESS
			d.eyes.fear = 1.0; if t - began < 0.05: m.screamed.emit(); m._call()
			return RUNNING
	return FAILURE
