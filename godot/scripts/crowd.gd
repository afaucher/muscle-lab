class_name Crowd
extends RefCounted
## Keeps demons from walking through each other. Each has its own physics, so where two bodies overlap they are simply pushed apart, and the push is real:
## it can knock the other one off balance. Before it comes to that, they walk round each other and wait their turn in front of you.

const SIZE := [0.17, 0.16, 0.12, 0.07, 0.07, 0.06, 0.06, 0.09, 0.09, 0.07, 0.07]   # radius of each lump: chest, hips, head, upper arms, forearms, thighs, shins
const STIFF := 6000.0
const MOST := 450.0
const ROOM := 0.95      # how much space one likes to have, middle to middle

## The way round walls and crates: a coarse map of where there is room, made once per level, and straight stretches between corners.
static var room: AStarGrid2D = null
const CELL := 0.2
static func map(solids: Array, area: Rect2, clear := 0.4) -> void:
	room = AStarGrid2D.new(); room.region = Rect2i(Vector2i((area.position / CELL).floor()), Vector2i((area.size / CELL).ceil())); room.cell_size = Vector2(CELL, CELL); room.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; room.update(); var r := room.region
	for s in solids:
		var inv: Transform3D = s.x.affine_inverse(); var b: Basis = s.x.basis; var o: Vector3 = s.x.origin; var wide := Vector2(absf(b.x.x) * s.hs.x + absf(b.y.x) * s.hs.y + absf(b.z.x) * s.hs.z, absf(b.x.z) * s.hs.x + absf(b.y.z) * s.hs.y + absf(b.z.z) * s.hs.z) + Vector2.ONE * clear
		var from := Vector2i(((Vector2(o.x, o.z) - wide) / CELL).floor()).max(r.position); var to := Vector2i(((Vector2(o.x, o.z) + wide) / CELL).ceil() + Vector2.ONE).min(r.end)      # only the squares it can reach
		for x in range(from.x, to.x):
			for y in range(from.y, to.y):
				var q: Vector3 = inv * Vector3(x * CELL, o.y, y * CELL); var out: Vector3 = (q.abs() - s.hs).max(Vector3.ZERO)      # all three ways: a barrel on its side is not a wall
				if out.length() < clear: room.set_point_solid(Vector2i(x, y))

static func open(a: Vector3, b: Vector3) -> bool: return _open(Vector2(a.x, a.z), Vector2(b.x, b.z))
static func _open(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / (CELL * 0.5)); for i in n + 1: var c := Vector2i((a.lerp(b, float(i) / maxi(n, 1)) / CELL).round()); if not room.is_in_boundsv(c) or room.is_point_solid(c): return false
	return true

static func _near(p: Vector2) -> Vector2i:   # the nearest place there is room to stand
	var c := Vector2i((p / CELL).round()); if room.is_in_boundsv(c) and not room.is_point_solid(c): return c
	var best := c; var far := 1e9
	for x in range(-7, 8): for y in range(-7, 8): var q := c + Vector2i(x, y); if room.is_in_boundsv(q) and not room.is_point_solid(q) and Vector2(q).distance_to(p / CELL) < far: far = Vector2(q).distance_to(p / CELL); best = q
	return best

## Corners to walk through, the last one being the goal. Empty if the way is clear.
static func path(from: Vector3, to: Vector3) -> Array:
	if room == null: return []
	var a := Vector2(from.x, from.z); var b := Vector2(to.x, to.z); if _open(a, b): return []
	var pts := room.get_point_path(_near(a), _near(b), true); var out := []; var i := 0
	if pts.size() < 2: return []
	var at := pts[0]
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _open(at, pts[j]): j -= 1
		i = j; at = pts[j]; if i < pts.size() - 1: out.append(Vector3(at.x, 0, at.y))
	return out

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
	return at + (dir + side * clampf(lean, -1.3, 1.3)).normalized() * far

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
