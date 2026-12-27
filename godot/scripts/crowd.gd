class_name Crowd
extends RefCounted
## Keeps demons from walking through each other. Each has its own physics, so where two bodies overlap they are simply pushed apart, and the push is real:
## it can knock the other one off balance. Before it comes to that, they walk round each other and wait their turn in front of you.

const SIZE := [0.17, 0.16, 0.12, 0.07, 0.07, 0.06, 0.06, 0.09, 0.09, 0.07, 0.07]   # radius of each lump: chest, hips, head, upper arms, forearms, thighs, shins
const STIFF := 6000.0
const MOST := 450.0
const ROOM := 0.95      # how much space one likes to have, middle to middle

## Call while no physics is running. secs: how much simulated time the next step will cover.
static func part(demons: Array, secs: float) -> void:
	for i in demons.size():
		for j in range(i + 1, demons.size()):
			var a: DemonView = demons[i]; var b: DemonView = demons[j]
			if a.to_global(a.body.position()).distance_to(b.to_global(b.body.position())) > 2.4: continue
			var la := a.body.lumps(); var lb := b.body.lumps()
			for p in la.size():
				var x := a.to_global(la[p])
				for q in lb.size():
					var y := b.to_global(lb[q]); var gap := x - y; var room: float = SIZE[p] + SIZE[q]; var l := gap.length()
					if l >= room or l < 0.001: continue
					var f := gap / l * minf(MOST, STIFF * (room - l)); f.y *= 0.3
					a.body.press(p, a.global_basis.inverse() * f, secs); b.body.press(q, b.global_basis.inverse() * -f, secs)

## Where to head for so as to get to `goal` without barging through the others.
static func way(me: DemonView, demons: Array, goal: Vector3) -> Vector3:
	var at := me.to_global(me.body.position()); at.y = 0.0; var to := goal - at; to.y = 0.0; var far := to.length()
	if far < 0.05: return goal
	var dir := to / far; var side := Vector3(-dir.z, 0, dir.x); var lean := 0.0
	for o in demons:
		if o == me: continue
		var gap: Vector3 = o.to_global(o.body.position()) - at; gap.y = 0.0; var ahead := gap.dot(dir); var off := gap.dot(side)
		if ahead < -0.2 or ahead > 2.2 or ahead > far + 0.3 or absf(off) > ROOM: continue
		lean += (-1.0 if off > 0.0 or (off == 0.0 and me.get_index() > o.get_index()) else 1.0) * (ROOM - absf(off)) * (1.0 - ahead / 2.4)
	return at + (dir + side * clampf(lean, -0.8, 0.8)).normalized() * far

## Two at a time get to hit you, one from each side; the rest wait a little way back. Returns {at: where to stand off from, near: how close to come}
static func turn(me: DemonView, demons: Array, target: Vector3, near: float) -> Dictionary:
	var closer := 0; var mine := me.fighter.distance(target); var right := Vector3(1, 0, 0)
	for o in demons:
		if o != me and not o.dead and not o.body.is_limp() and o.fighter.distance(target) < mine - 0.02: closer += 1
	if demons.size() < 2: return {at = target, near = near}
	if closer < 2:
		var x: float = me.to_global(me.body.position()).x - target.x; var s := signf(x) if absf(x) > 0.05 else (1.0 if me.get_index() % 2 else -1.0)
		return {at = target + right * s * 0.3, near = near}
	return {at = target + right * (0.8 * (closer - 1) * (1.0 if me.get_index() % 2 else -1.0)), near = near + 1.0 + 0.35 * (closer - 2)}
