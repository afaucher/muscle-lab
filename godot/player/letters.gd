class_name Letters
## The game's own lettering, drawn as strokes so it is sharp at any size. No font file.
## A glyph is a set of pen strokes on a grid 10 high (y down). A point is "x,y" or "x,y,r" where r rounds that corner; "z" closes the stroke.
const STROKES := {
	"0": [5.2, "0,0,2.2 5.2,0,2.2 5.2,10,2.2 0,10,2.2 z"], "1": [3.0, "0.2,1.9 2.4,0 2.4,10"],
	"2": [5.2, "0,2.3 0,0,2.2 5.2,0,2.2 5.2,4,1.4 0,7.6,1.2 0,10 5.2,10"], "3": [5.2, "0,2 0,0,2.2 5.2,0,2.2 5.2,4.8,1.9 1.8,4.8|3,4.8 5.2,4.8,1.9 5.2,10,2.2 0,10,2.2 0,8"],
	"4": [5.6, "2.6,0 0,5.4,0.6 0,7.4 5.8,7.4|4.2,4 4.2,10"], "5": [5.2, "5,0 0,0 0,4.4 5.2,4.4,2.1 5.2,10,2.2 0,10,2.2 0,8"],
	"6": [5.2, "5,1.9 5,0,2.0 0,0,2.2 0,10,2.2 5.2,10,2.2 5.2,4.4,2.1 0.2,4.4"], "7": [5.0, "0,0 5,0 5,2.2,1 2,7,1 2,10"],
	"8": [5.2, "0.2,0,2 5,0,2 5,4.7,1.8 0.2,4.7,1.8 z|0,4.7,1.8 5.2,4.7,1.8 5.2,10,2.2 0,10,2.2 z"], "9": [5.2, "0.2,8.1 0.2,10,2 5.2,10,2.2 5.2,0,2.2 0,0,2.2 0,5.6,2.1 5,5.6"],
	"A": [5.4, "0,10 0,0,2.6 5.4,0,2.6 5.4,10|0,6.2 5.4,6.2"], "B": [5.2, "0,0 4.9,0,1.9 4.9,4.7,1.8 0,4.7|3,4.7 5.2,4.7,1.8 5.2,10,2.1 0,10 0,0"],
	"C": [5.0, "5,2.4 5,0,2.2 0,0,2.2 0,10,2.2 5,10,2.2 5,7.6"], "D": [5.2, "0,0 5.2,0,2.6 5.2,10,2.6 0,10 z"], "E": [4.6, "4.6,0 0,0 0,10 4.6,10|0,4.9 3.9,4.9"],
	"F": [4.6, "4.6,0 0,0 0,10|0,5 3.9,5"], "G": [5.2, "5.1,2.4 5.1,0,2.2 0,0,2.2 0,10,2.2 5.2,10,2.2 5.2,5.3 3,5.3"], "H": [5.4, "0,0 0,10|5.4,0 5.4,10|0,4.9 5.4,4.9"],
	"I": [0.0, "0,0 0,10"], "J": [4.6, "4.6,0 4.6,10,2.2 0,10,2.2 0,7.6"], "K": [5.2, "0,0 0,10|5,0 5,1.6,1 2.2,4.9,0.8 5.2,8.3,1 5.2,10|0,4.9 2.4,4.9"], "L": [4.5, "0,0 0,10 4.5,10"],
	"M": [7.6, "0,10 0,0,1.6 7.6,0,1.6 7.6,10|3.8,0 3.8,7"], "N": [5.4, "0,10 0,0,1 1.4,0,1 4,10,1 5.4,10,1 5.4,0"], "O": [5.4, "0,0,2.3 5.4,0,2.3 5.4,10,2.3 0,10,2.3 z"],
	"P": [5.0, "0,10 0,0 5,0,2.2 5,5.7,2.2 0,5.7"], "Q": [5.4, "0,0,2.3 5.4,0,2.3 5.4,10,2.3 0,10,2.3 z|3.4,7.4 5.8,10.8"], "R": [5.2, "0,10 0,0 5,0,2.1 5,5.3,2.1 0,5.3|2.6,5.3 5.2,8,1 5.2,10"],
	"S": [5.1, "5.1,2.2 5.1,0,2.2 0,0,2.2 0,4.8,2.1 5.1,4.8,2.1 5.1,10,2.2 0,10,2.2 0,7.8"], "T": [5.2, "0,0 5.2,0|2.6,0 2.6,10"], "U": [5.4, "0,0 0,10,2.4 5.4,10,2.4 5.4,0"],
	"V": [5.4, "0,0 0,5.4,1.5 2.3,10 3.1,10 5.4,5.4,1.5 5.4,0"], "W": [7.6, "0,0 0,10,1.7 7.6,10,1.7 7.6,0|3.8,3 3.8,10"], "X": [5.4, "0,0 0,2.4,1 5.4,7.6,1 5.4,10|5.4,0 5.4,2.4,1 0,7.6,1 0,10"],
	"Y": [5.4, "0,0 0,5.4,2.2 5.4,5.4,2.2 5.4,0|2.7,5.4 2.7,10"], "Z": [5.0, "0,0 5,0 5,2,0.8 0,8,0.8 0,10 5,10"],
	"/": [3.8, "3.8,0 0,10"], ",": [0.6, "0.6,9.6 0.0,11.6"], ".": [0.0, "0,9.8 0,10"], ":": [0.0, "0,3.2 0,3.5|0,8.4 0,8.7"], "-": [3.0, "0,5 3,5"], "+": [4.0, "0,5 4,5|2,3 2,7"],
	"x": [4.0, "0,3.6 4,10|4,3.6 0,10"], "!": [0.0, "0,0 0,6.4|0,9.7 0,10"], "'": [0.0, "0,0 0,2"], "%": [6.0, "6,0 0,10|0.2,0.4 0.2,2.2|5.8,7.8 5.8,9.6"], "&": [5.4, "5.4,10 1,3.4,1 1,0,1.6 4,0,1.6 4,3.2,1.4 0,5.8,1.4 0,10,2 4.6,10,2 5.2,6.6"],
}
static var _made := {}

static func _glyph(c: String) -> Array:
	if not STROKES.has(c):
		c = c.to_upper() if STROKES.has(c.to_upper()) else "-"
	if not _made.has(c):
		var lines: Array[PackedVector2Array] = []
		var g: Array = STROKES[c]
		for s: String in g[1].split("|"):
			lines.append(_round(s))
		_made[c] = [g[0], lines]
	return _made[c]

static func _round(s: String) -> PackedVector2Array:
	var p: Array[Vector3] = []
	var closed := false
	for w in s.split(" "):
		if w == "z":
			closed = true
			continue
		var n := w.split_floats(",")
		p.append(Vector3(n[0], n[1], n[2] if n.size() > 2 else 0.0))
	var out := PackedVector2Array()
	var n := p.size()
	for i in n:
		var here := Vector2(p[i].x, p[i].y)
		var r := p[i].z
		if r <= 0.0 or (not closed and (i == 0 or i == n - 1)):
			out.append(here)
			continue
		var a := Vector2(p[(i + n - 1) % n].x, p[(i + n - 1) % n].y)
		var b := Vector2(p[(i + 1) % n].x, p[(i + 1) % n].y)
		var from := here + (a - here).limit_length(minf(r, a.distance_to(here) * 0.5))
		var to := here + (b - here).limit_length(minf(r, b.distance_to(here) * 0.5))
		for k in 9:
			var t := k / 8.0
			out.append(from * (1.0 - t) * (1.0 - t) + here * 2.0 * t * (1.0 - t) + to * t * t)
	if closed:
		out.append(out[0])
	return out

## Width of the text, for capitals `high` tall.
static func width(text: String, high: float, gap := 3.0) -> float:
	var w := 0.0
	for c in text:
		w += 2.6 + gap if c == " " else float(_glyph(c)[0]) + gap
	return (w - gap) * high / 10.0

## Draw text with its capitals `high` tall. `at` is the top of the line; align 0 left, 0.5 centre, 1 right. Weight is the pen's width.
static func put(on: CanvasItem, text: String, at: Vector2, high: float, color: Color, align := 0.0, weight := 1.75, edge := 1.5, edge_color := Color(0, 0, 0, 0.7), gap := 3.0) -> void:
	# work in real screen pixels, so the soft edge of a line is one pixel wide at 720 and at 4K
	var fine := maxf(0.1, on.get_viewport_transform().get_scale().x)
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / fine)
	at *= fine
	var u := high * fine / (10.0 + weight)
	var start := at + Vector2(-width(text, u * 10.0, gap) * align + weight * 0.5 * u * (1.0 - 2.0 * align), weight * 0.5 * u)
	for pass_ in 2:
		if pass_ == 0 and edge <= 0.0:
			continue
		var x := start.x
		for c in text:
			if c == " ":
				x += (2.6 + gap) * u
				continue
			var g := _glyph(c)
			var pen := weight * u
			var col := color
			var drop := Vector2.ZERO
			if pass_ == 0:
				pen += edge * u
				col = edge_color
				drop = Vector2(0, 0.35 * u)
			for l: PackedVector2Array in g[1]:
				var q := PackedVector2Array()
				q.resize(l.size())
				for i in l.size():
					q[i] = Vector2(x, start.y) + drop + l[i] * u
				if l[0] != l[-1]:
					q[0] += (q[0] - q[1]).normalized() * pen * 0.5
					q[-1] += (q[-1] - q[-2]).normalized() * pen * 0.5
				on.draw_polyline(q, col, pen, true)
			x += (float(g[0]) + gap) * u
	on.draw_set_transform(Vector2.ZERO)
