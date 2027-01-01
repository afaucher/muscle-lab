extends TestCase
## Your guns are one table (player/guns.gd). A gun with a field, a key, a sound or a place in the halls missing would only show once
## somebody finds it and fires it, so that is looked for here.


func setup() -> void:
	var fields := _sorted(Guns.ALL[0].keys())
	var stand_in: Array = Gunner.USUAL.gap
	var damage: GDScript = load("res://scripts/damage.gd")
	var stage: GDScript = load("res://scripts/stage.gd")
	eq(stand_in.size(), Guns.ALL.size(), "the stand-in player knows how fast every gun is fired")
	eq(damage.MOST.size(), Guns.ALL.size(), "the damage test knows how many shots to give every gun")
	eq(damage.EVERY.size(), Guns.ALL.size(), "the damage test knows how fast every gun is fired")
	var view := FirstPerson.new()
	var given := []
	for hall: Array in stage.GIVES:
		given.append_array(hall)
	for what: String in given:
		check(Guns.lying(what) >= 0 or what in ["rounds", "medkit"], "'%s', which lies in a hall, is something you can take" % what)
	for i in Guns.ALL.size():
		var g: Dictionary = Guns.ALL[i]
		eq(str(_sorted(g.keys())), str(fields), "'%s' has the same fields as the others" % g.n)
		var action: Dictionary = InputSetup.ACTIONS.get("weapon_%d" % (i + 1), {})
		eq(action.get("label", ""), g.n, "'%s' has its own key, under its name" % g.n)
		check(g.take == "" or Guns.lying(g.take) == i, "'%s' is found under a name of its own" % g.n)
		check(g.take == "" or given.has(g.take), "'%s' lies in one of the halls" % g.n)
		check(ResourceLoader.exists("res://sound/%s.wav" % g.wav), "'%s' has a sound" % g.n)
		check(g.cartridge >= 0 and g.cartridge < Hud.LONG.size(), "'%s' has a drawing of its rounds" % g.n)
		check(view._mags.has(g.works), "'%s' works in a way the first-person view knows" % g.n)
		check(g.model == i or g.model < i and Guns.ALL[g.model].model == g.model, "'%s' has parts, its own or an earlier gun's" % g.n)
		check(g.model != i or g.parts.size() > 0, "'%s' has parts of its own" % g.n)
		check(Guns.ALL[g.model].works == g.works, "'%s' moves the way its parts do" % g.n)
	var shotgun := Guns.named("Shotgun")
	var all: int = Guns.ALL[shotgun].rounds
	view.hold(shotgun, true)
	for n in [1, 3, all]:
		var secs := Guns.reload_time(shotgun, n)
		view.reload(secs, n)
		var went_in := 0
		for i in ceili(secs / 0.01) + 1:
			view.sway(0.01)
			went_in = maxi(went_in, view._bumped)
		eq(went_in, n, "the hand puts in as many shells as are missing (%d)" % n)
		check(view._re < 0.0, "and is done when the reload is (%d)" % n)
	near(Guns.reload_time(shotgun, all), Guns.ALL[shotgun].reload, 0.001, "a whole shotgun takes as long as the table says")
	check(Guns.reload_time(shotgun, 1) < Guns.reload_time(shotgun, all) * 0.5, "one shell takes much less")
	eq(Guns.reload_time(0, 1), Guns.ALL[0].reload, "a magazine takes the same however many are missing")
	view.free()
	for what: String in Fighter.GUNS:
		check(Guns.named(Fighter.GUNS[what].get("look", "")) >= 0, "a demon's %s looks like one of your guns" % what)
	var shader: String = load("res://player/hud_round.gdshader").code
	check(shader.contains("LONG[%d] = float[](%s)" % [Hud.LONG.size(), ", ".join(Hud.LONG.map(func(x: float) -> String: return str(x)))]), "the shader draws cartridges as long as the HUD thinks")
	finish()


func _sorted(a: Array) -> Array:
	var b := a.duplicate()
	b.sort()
	return b
