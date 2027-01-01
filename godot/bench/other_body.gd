extends Node3D
## Tries a body from godot/bodies in the game's engine, without a window: does it stand, walk, bear a shove, and what does it cost?
## godot --path . --headless --fixed-fps 100 res://bench/other_body.tscn -- four_arms [human]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); if a.size() and a[0] != "human": DemonView.home = "res://bodies/" + a[0]
	var b := Demon.new(); if not b.setup(DemonView.home): print("would not load"); get_tree().quit(1); return
	print(DemonView.home, ": ", b.parts().size(), " parts, abilities ", b.abilities())
	add_child(sk); for q in b.bones(): sk.add_bone(q.n)
	for t in [["stand 6 s", 0.0, Vector3.ZERO], ["walk 4 m", 4.0, Vector3.ZERO], ["walk 6 m, longer", 6.0, Vector3.ZERO], ["shove 30 Ns forwards", 0.0, Vector3(0, 0, 30)], ["shove 60 Ns forwards", 0.0, Vector3(0, 0, 60)], ["shove 30 Ns sideways", 0.0, Vector3(30, 0, 0)], ["shove 45 Ns sideways", 0.0, Vector3(45, 0, 0)]]:
		b.reset(); b.show_on(sk, 1.0); var low := {}; _pose(b, 0.0); _go(b, 100, low); var to := Vector3(0, 0, t[1]); var from: Vector3 = b.bone_middle(0)
		if t[1] > 0.0: b.walk_to(from + to, 0.0, 0.3)
		var chest := 0; for i in b.bones().size(): if b.bones()[i].n == "torso": chest = i
		if t[2] != Vector3.ZERO: b.shove(chest, b.bone_middle(chest), t[2] / 0.1, 0.1)
		var fell := -1.0; var arrived := -1.0
		for k in 160:
			_pose(b, k * 0.1); _go(b, 10, low); 
			if fell < 0.0 and b.is_limp(): fell = k * 0.1; break
			if t[1] > 0.0 and arrived < 0.0 and Vector2(b.bone_middle(0).x - from.x, b.bone_middle(0).z - from.z - t[1]).length() < 0.45: arrived = k * 0.1
			if t[1] == 0.0 and k > 60: break
		var at: Vector3 = b.bone_middle(0) - from; print("  %-22s %s%s  moved %.2f m  tick %.2f ms (real time is under 10)" % [t[0], "fell after %.1f s" % fell if fell >= 0.0 else "stayed up", ", arrived in %.1f s" % arrived if arrived >= 0.0 else "", at.length(), b.status().ms_per_tick])
	print(b.status()); get_tree().quit()
func _pose(b: Demon, t: float) -> void: b.set_pose(Menace.pose(t, 0.0, true, 0.0, BodyPlan.of(DemonView.home).more_arms()), 0.05)
var sk := Skeleton3D.new()
func _go(b: Demon, n: int, _l: Dictionary) -> void: b.advance(n); b.sync(); b.show_on(sk, 1.0)
