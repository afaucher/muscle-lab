class_name Hud extends CanvasLayer
## Score, health, ammo, RELOAD and the red flash. Everything is drawn here: no pictures, no font file.
## Layout is in units of a 900-high window and scales with the window's height.
const GOLD := Color(1.0, 0.76, 0.30)
const WHITE := Color(0.97, 0.96, 0.93)
const RED := Color(1.0, 0.27, 0.14)
const SHIELDS := 5
## the four drawings of a cartridge (Guns `cartridge`) -> length / height, height for a short column
const LONG := [3.2, 3.2, 4.6, 2.75]
const HIGH := [21.0, 21.0, 17.0, 30.0]
const COLUMN := 15            # rounds in one column before a second starts

var score := 0: set = _set_score
var combo := 0: set = _set_combo
var stage := "": set = _set_stage
var health := 1.0: set = _set_health
var player := "PLAYER 1"

var _score := 0.0; var _pop := 0.0; var _combo_pop := 0.0
var _health := 1.0; var _ghost := 1.0; var _shield_flash := PackedFloat32Array([0, 0, 0, 0, 0])
var _left := 6; var _of := 6; var _kind := 0; var _lit := PackedFloat32Array(); var _flash := PackedFloat32Array(); var _low := 0.0
var _have := -1; var _all := [0, -1, -1, -1]; var _nudge := 0.0   # in reserve for this gun (-1: never runs out); loaded + reserve for each gun (-1: you don't have it)
var _want := 0.0; var _show := 0.0; var _heat := 0.0; var _beat := 0.0
var _hurt := 0.0; var _blink := 0.0
var _white: ImageTexture
var _top := Control.new(); var _bars := Control.new(); var _shields := Control.new(); var _count := Control.new(); var _rounds := Control.new(); var _word := Control.new()
var _store := Control.new(); var _frame := ColorRect.new(); var _edge := ColorRect.new()

func _init() -> void:
	layer = 5
	var i := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	i.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(i)
	_paint(_edge, "hud_edge")
	_paint(_frame, "hud_prompt")
	_paint(_shields, "hud_shield")
	_paint(_rounds, "hud_round")
	for c: Control in [_edge, _top, _bars, _shields, _count, _rounds, _store, _frame, _word]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	_frame.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_edge.visible = false
	_frame.visible = false
	_top.draw.connect(_draw_top)
	_bars.draw.connect(_draw_bars)
	_shields.draw.connect(_draw_shields)
	_count.draw.connect(_draw_count)
	_rounds.draw.connect(_draw_rounds)
	_word.draw.connect(_draw_word)
	_store.draw.connect(_draw_store)
	ammo(6, 6, 0)

func _paint(c: Control, shader: String) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://player/%s.gdshader" % shader)
	c.material = m

func _set_score(v: int) -> void:
	if v > score:
		_pop = 1.0
	if v < score:
		_score = v
	score = v
	_top.queue_redraw()

func _set_combo(v: int) -> void:
	if v > combo:
		_combo_pop = 1.0
	combo = v
	_top.queue_redraw()

func _set_stage(v: String) -> void:
	stage = v
	_top.queue_redraw()

func _set_health(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	for i in range(_whole(v), _whole(health)):
		_shield_flash[i] = 1.0
	health = v
	_bars.queue_redraw(); _shields.queue_redraw()

## How many shields are up. The bar under them is what is left of the last one.
func _whole(v: float) -> int:
	return ceili(v * SHIELDS - 0.0001)

## Rounds left, of how many, and for which gun (its number in Guns.ALL). Bright cartridges always equal `left`.
func ammo(left: int, of: int, kind: int) -> void:
	left = clampi(left, 0, of)
	if of != _of or kind != _kind or _lit.size() != of:
		_lit.resize(of); _flash.resize(of)
		for i in of:
			_lit[i] = 1.0 if i < left else 0.0
			_flash[i] = 0.0
	else:
		for i in range(left, mini(_left, of)):
			_flash[i] = 1.0
	_left = left; _of = of; _kind = clampi(kind, 0, Guns.ALL.size() - 1)
	for i in of:                   # lit is set at once, only the flash fades: the count is never wrong
		_lit[i] = 1.0 if i < left else 0.0
	_want = 0.0
	if left == 0:
		_want = 1.0
	elif left <= mini(ceili(of / 3.0), 5):
		_want = 0.45
	_rounds.queue_redraw(); _count.queue_redraw()

## What is left besides the rounds in the gun. have: in reserve for the gun in your hand, -1 if it never runs out. all: for each gun, everything you have for it, -1 if you don't own it.
func stock(have: int, all: Array) -> void:
	if have != _have: _nudge = 1.0
	_have = have; _all = all; _store.queue_redraw()

## Force the prompt on, or hide it (while reloading) until the next ammo().
func reload(on: bool) -> void:
	_want = 1.0 if on else 0.0

## A blow landed. -1 from the left, 1 from the right, 0 from in front.
func hurt(from_side: float) -> void:
	_hurt = 1.0
	(_edge.material as ShaderMaterial).set_shader_parameter("side", from_side)

## Jump all animation to its end, for stills.
func settle() -> void:
	_score = score; _pop = 0.0; _combo_pop = 0.0; _health = health; _ghost = health; _show = _want; _heat = 1.0 if _want >= 1.0 else 0.0; _hurt = 0.0; _beat = 0.25
	_shield_flash.fill(0.0); _flash.fill(0.0)
	_process(0.0)
	_nudge = 0.0; _blink = 0.25
	for c: Control in [_top, _bars, _shields, _count, _rounds, _store, _word]:
		c.queue_redraw()

func _unit() -> float:
	var s := _top.size
	return minf(s.y / 900.0, s.x / 1200.0)

func _process(dt: float) -> void:
	if _pop > 0.0 or _combo_pop > 0.0 or absf(_score - score) > 0.5:
		_pop = maxf(0.0, _pop - dt * 5.0); _combo_pop = maxf(0.0, _combo_pop - dt * 4.0)
		_score = move_toward(lerpf(_score, score, 1.0 - exp(-dt * 12.0)), score, dt * 60.0)
		_top.queue_redraw()
	var flashing := false
	for i in SHIELDS:
		if _shield_flash[i] > 0.0:
			_shield_flash[i] = maxf(0.0, _shield_flash[i] - dt * 2.5); flashing = true
	if flashing or absf(_health - health) > 0.0005 or absf(_ghost - health) > 0.0005:
		_health = move_toward(_health, health, dt * 1.2)
		_ghost = maxf(health, move_toward(_ghost, _health, dt * 0.22))
		_bars.queue_redraw(); _shields.queue_redraw()
	if _nudge > 0.0 or _have == 0:
		_nudge = maxf(0.0, _nudge - dt * 2.5); _blink = fmod(_blink + dt, 1.0); _store.queue_redraw()
	for i in _flash.size():
		if _flash[i] > 0.0:
			_flash[i] = maxf(0.0, _flash[i] - dt * 6.0)
			_rounds.queue_redraw(); _count.queue_redraw()
	# RELOAD: calm and steady when nearly out, hot and pulsing when out
	var showing := _show > 0.001
	_show = move_toward(_show, 1.0 if _want > 0.0 else 0.0, dt * 6.0) if dt > 0.0 else (1.0 if _want > 0.0 else 0.0)
	_beat = fmod(_beat + dt * lerpf(0.8, 2.1, _heat), 1.0)
	_heat = move_toward(_heat, 1.0 if _want >= 1.0 else 0.0, dt * 5.0)
	_frame.visible = _show > 0.001; _word.visible = _frame.visible
	if _frame.visible or showing:
		var u := _unit()
		var pulse := 0.5 + 0.5 * sin(_beat * TAU)
		var glow := lerpf(0.10 + 0.22 * pulse, 0.55 + 0.45 * pulse, _heat)
		var k := lerpf(0.86, 1.0 + 0.045 * pulse, _heat) * lerpf(0.9, 1.0, _show)
		var pad := 46.0 * u * k
		var half := Vector2(150.0 if _have == 0 and _left > 0 else 96.0, 30.0) * u * k + Vector2(pad, pad)
		_frame.size = half * 2.0
		_frame.position = _place() - half
		var m := _frame.material as ShaderMaterial
		m.set_shader_parameter("size", half * 2.0); m.set_shader_parameter("pad", pad); m.set_shader_parameter("heat", glow); m.set_shader_parameter("show", _show * lerpf(0.82, 1.0, _heat))
		_word.set_meta("k", k); _word.set_meta("glow", glow)
		_word.queue_redraw()
	if _hurt > 0.0 or _edge.visible:
		_hurt = maxf(0.0, _hurt - dt * 1.9)
		_edge.visible = _hurt > 0.0
		var m := _edge.material as ShaderMaterial
		m.set_shader_parameter("show", _hurt * _hurt * (3.0 - 2.0 * _hurt)); m.set_shader_parameter("size", _edge.size)

func _place() -> Vector2:
	return Vector2(_top.size.x * 0.5, _top.size.y - 82.0 * _unit())

static func _commas(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ","); i -= 3
	return s

func _draw_top() -> void:
	var u := _unit(); var x := _top.size.x * 0.5
	var high := (34.0 + 3.0 * _pop) * u
	Letters.put(_top, "SCORE: " + _commas(roundi(_score)), Vector2(x, 50.0 * u - (high - 34.0 * u) * 0.5), high, WHITE.lerp(GOLD, _pop * 0.6), 0.5, 1.75)
	if stage != "":
		Letters.put(_top, stage.to_upper(), Vector2(x, 97.0 * u), 17.0 * u, Color(0.86, 0.86, 0.84), 0.5, 1.15, 1.6)
	if combo > 1:
		var h := (24.0 + 9.0 * _combo_pop) * u
		Letters.put(_top, "COMBO x%d" % combo, Vector2(x, 130.0 * u - (h - 24.0 * u) * 0.5), h, GOLD.lerp(WHITE, _combo_pop * 0.7), 0.5, 1.7)

func _draw_shields() -> void:
	var u := _unit(); var at := Vector2(58.0 * u, _shields.size.y - 128.0 * u)
	for i in SHIELDS:
		var f := _shield_flash[i]
		var s := Vector2(44.0, 50.6) * u * (1.0 + 0.35 * f)
		var mid := at + Vector2(21.0 + 48.0 * i, 24.0) * u
		_shields.draw_texture_rect(_white, Rect2(mid - s * 0.5, s), false, Color(1.0 if i < _whole(health) else 0.0, 0.0, f))

func _draw_bars() -> void:
	var u := _unit(); var at := Vector2(58.0 * u, _bars.size.y - 157.0 * u)
	Letters.put(_bars, player, at, 20.0 * u, WHITE, 0.0, 1.5)
	# the bar: what is left of the last shield, in ten parts
	var whole := _whole(health); var box := Rect2(58.0 * u, _bars.size.y - 66.0 * u, 234.0 * u, 15.0 * u)
	var fill := clampf(_health * SHIELDS - (whole - 1), 0.0, 1.0) if whole > 0 else 0.0
	var ghost := clampf(_ghost * SHIELDS - (whole - 1), 0.0, 1.0) if whole > 0 else 0.0
	var line := maxf(1.0, 1.5 * u)
	_bars.draw_rect(box.grow(2.0 * u), Color(0, 0, 0, 0.6))
	var n := 10; var gap := 2.0 * u; var w := (box.size.x - 6.0 * u - gap * (n - 1)) / n
	var warm := GOLD if whole > 1 else RED
	for i in n:
		var cell := Rect2(box.position + Vector2(3.0 * u + i * (w + gap), 3.0 * u), Vector2(w, box.size.y - 6.0 * u))
		_bars.draw_rect(cell, Color(1, 1, 1, 0.07))
		var g := clampf(ghost * n - i, 0.0, 1.0); var f := clampf(fill * n - i, 0.0, 1.0)
		if g > f:
			_bars.draw_rect(Rect2(cell.position, Vector2(w * g, cell.size.y)), Color(1, 0.95, 0.85, 0.8))
		if f > 0.0:
			var top := warm.lerp(WHITE, 0.35); var a := cell.position; var e := a + Vector2(w * f, cell.size.y)
			_bars.draw_polygon([a, Vector2(e.x, a.y), e, Vector2(a.x, e.y)], [top, top, warm * Color(0.75, 0.62, 0.5), warm * Color(0.75, 0.62, 0.5)])
	_bars.draw_rect(box, GOLD * Color(1, 1, 1, 0.85), false, line)

func _draw_rounds() -> void:
	var u := _unit(); var columns := ceili(_of / float(COLUMN)); var rows := mini(_of, COLUMN)
	var h: float = HIGH[Guns.ALL[_kind].cartridge]; var pitch := h * 1.22
	pitch = minf(pitch, 300.0 / rows); h = minf(h, pitch / 1.1)
	var w: float = h * LONG[Guns.ALL[_kind].cartridge]
	var right := _rounds.size.x - 58.0 * u; var bottom := _rounds.size.y - 108.0 * u
	for i in _of:
		# filled from the bottom of the right-hand column, so the last rounds sit by the number
		var c := i / COLUMN; var r := i % COLUMN; var f := _flash[i]
		var at := Vector2(right - (w + (w + 9.0) * c) * u - 16.0 * u * f * (1.0 - _lit[i]), bottom - (r + 1) * pitch * u)
		_rounds.draw_texture_rect(_white, Rect2(at, Vector2(w, h) * u), false, Color(_lit[i], Guns.ALL[_kind].cartridge / 4.0, f * f))

func _draw_count() -> void:
	var u := _unit(); var right := _count.size.x - 58.0 * u; var y := _count.size.y - 92.0 * u
	var of := "/" + str(_of)
	var high := 34.0 * u
	Letters.put(_count, of, Vector2(right, y), high, WHITE, 1.0, 1.7)
	var col := RED if _left == 0 else GOLD
	Letters.put(_count, str(_left), Vector2(right - Letters.width(of, high * 10.0 / 11.7) - high * 0.42, y), high, col, 1.0, 1.7)

## Under the count: what is in reserve, one mark for each full reload. Under that, every gun you own with all its rounds.
func _draw_store() -> void:
	var u := _unit(); var right := _store.size.x - 58.0 * u; var y := _store.size.y - 54.0 * u; var high := 17.0 * u
	var full := _have / float(maxi(_of, 1)); var col := WHITE
	if _have >= 0: col = RED if _have == 0 else GOLD if _have <= _of else WHITE
	col = col.lerp(Color.WHITE, 0.6 * _nudge)
	if _have < 0: Letters.put(_store, "NO LIMIT", Vector2(right, y), high, WHITE * Color(1, 1, 1, 0.55), 1.0, 1.3)
	elif _have == 0: Letters.put(_store, "NONE SPARE", Vector2(right, y), high, col * Color(1, 1, 1, 0.65 + 0.35 * sin(_blink * TAU)), 1.0, 1.5)
	else:
		var say := "+%d SPARE" % _have; Letters.put(_store, say, Vector2(right, y), high, col, 1.0, 1.5)
		var many := mini(ceili(full), 8); var w := 7.0 * u; var h := 15.0 * u; var x := right - Letters.width(say, high) - 14.0 * u
		for i in many:   # the last mark is only as full as that reload would be
			var at := Vector2(x - (i + 1) * (w + 4.0 * u), y); var f := clampf(full - (many - 1 - i), 0.0, 1.0) if many - 1 - i < ceili(full) else 1.0
			_store.draw_rect(Rect2(at, Vector2(w, h)).grow(1.5 * u), Color(0, 0, 0, 0.6)); _store.draw_rect(Rect2(at, Vector2(w, h)), Color(1, 1, 1, 0.12)); _store.draw_rect(Rect2(at + Vector2(0, h * (1.0 - f)), Vector2(w, h * f)), col * Color(1, 1, 1, 0.9))
	var own := _all.filter(func(n): return n >= 0).size()
	if own < 2: return
	var small := 14.0 * u; var ex := right; y = _store.size.y - 27.0 * u
	for k in range(_all.size() - 1, -1, -1):
		if _all[k] < 0: continue
		var n: String = str(_all[k]) if Guns.ALL[k].take != "" else ""; var on: bool = k == _kind; var c := GOLD if on else WHITE * Color(1, 1, 1, 0.6)
		if Guns.ALL[k].take != "" and _all[k] == 0: c = RED * Color(1, 1, 1, 0.9)
		var word := "%d %s%s" % [k + 1, Guns.ALL[k].short, " " + n if n != "" else ""]; Letters.put(_store, word, Vector2(ex, y), small, c, 1.0, 1.3 if on else 1.05); ex -= Letters.width(word, small) + 20.0 * u

func _draw_word() -> void:
	var u := _unit(); var k: float = _word.get_meta("k", 1.0); var glow: float = _word.get_meta("glow", 0.5); var high := 31.0 * u * k
	Letters.put(_word, "LAST ROUNDS" if _have == 0 and _left > 0 else "EMPTY" if _have == 0 else "RELOAD", _place() - Vector2(0, high * 0.5), high, Color(1.0, 0.72, 0.32, _show).lerp(Color(1.0, 0.93, 0.72, _show), glow), 0.5, 1.9, 1.4, Color(0.25, 0.01, 0.0, 0.8 * _show), 3.3)
