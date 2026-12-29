extends Node3D
## Test: two heads. Each can be hit, one dead head is not a dead demon, two are, and between them there is only air. godot --headless --path . res://two_test.tscn -- test
var bad := 0
func _ok(what: String, good: bool, seen := "") -> void: bad += 0 if good else 1; print("%s %-62s %s" % ["yes" if good else "NO ", what, seen])
func _ready() -> void:
	var d := DemonView.new(); add_child(d); d.setup(); d.position = Vector3(0.4, 0, 1.0); d.rotation.y = 0.7; var done := [0]; d.face.brain_gone.connect(func(): done[0] += 1); d.fighter.hold("gun")
	for first in 2:
		d.restore(); d.fighter.hold("gun"); d.body.advance(30); d.body.sync(); d.refresh(1.0); var t0 := Time.get_ticks_msec(); d.grow_head(); var th := d.twin; if first == 0: print("made in %d ms" % (Time.get_ticks_msec() - t0))
		for i in 20: d.body.advance(2); d.body.sync(); d.refresh(1.0); th.show_now(0.02)
		done[0] = 0; var out := d.global_basis * Vector3(0, 0, 1)
		var gap: Vector3 = d.to_global((th.necks[0].H * th.necks[0].S * Vector3(0, 1.62, 0.0) + th.necks[1].H * th.necks[1].S * Vector3(0, 1.62, 0.0)) * 0.5); _ok("Between the heads: nothing to hit", d.shoot(gap + out * 2.0, -out).is_empty())
		var h := d.shoot(d.to_global(Vector3(0, 1.25, 0)) + out * 2.0, -out); _ok("The chest is still the chest", h.size() > 0 and not h.has("neck") and h.distance < 2.1, str(h.get("distance", 0)))
		for k in [first, 1 - first]:
			var n = th.necks[k]; var at: Vector3 = d.to_global(n.H * n.S * Vector3(0, 1.635, 0.0)); h = d.shoot(at + out * 2.0, -out); _ok("Head %d: hit" % k, h.get("neck", -1) == k and h.get("bone", -1) == d.head_bone and absf(h.distance - 1.93) < 0.06, "%.3f m" % h.get("distance", 0.0))
			var shots := 0
			while n.alive and shots < 12: shots += 1; at = d.to_global(n.H * n.S * Vector3(0.01 * (shots % 3 - 1), 1.63, 0.0)); h = d.shoot(at + out * 2.0, -out); if h.size(): d.face_at(h).shot(h, -out, 0.021); d.tear(h, 0.021) if h.part >= 0 else 0.0
			_ok("Head %d: killed" % k, not n.alive, "%d shots, brain gone %.2f" % [shots, n.face.gone_share])
			if k == first: _ok("One out: still alive, furious, gun thrown away", done[0] == 0 and th.necks[1 - k].alive and d.mind.nature_name == "furious" and d.fighter.weapon == "bare" and d.heads_left() == 1); d.mind.think(); _ok("It reels first", d.mind.now == "" or d.mind.shaken > d.body.status().time)
			for i in 60: d.body.advance(2); d.body.sync(); d.refresh(1.0); th.show_now(0.02)
		_ok("Both out: dead", done[0] == 1 and d.heads_left() == 0)
		var L := d.limb_on(d.to_global(Vector3(0, 1.5, 0)) + out * 2.0, -out, 5.0); _ok("No neck in the middle", L.is_empty() or L.name != "neck")
	d.restore(); _ok("One head again after a new start", d.twin == null and d.outer.mesh == DemonView.shared.outer and d.plan == BodyPlan.human)
	d.grow_head(); d.halve(); _ok("Cut in two, it keeps both heads", d.heads_left() == 2 and d.plan.legs.is_empty()); d.body.sync()
	var n2 = d.twin.necks[1]; var t := Time.get_ticks_usec(); for i in 200: d.twin.show_now(0.01)
	print("showing both costs %.2f ms a frame" % ((Time.get_ticks_usec() - t) / 200000.0)); print("%d wrong" % bad); get_tree().quit(1 if bad else 0)
