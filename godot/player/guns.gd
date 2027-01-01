class_name Guns
## Your guns, one entry each: what a round does, how the gun is loaded and found, how it feels to fire, and how it looks in your hands.
## A new gun is an entry here, a `weapon_<n>` key in scripts/app/input_setup.gd, and its place in a hall (Stage.GIVES). The test tools
## (scripts/gunner.gd, scripts/damage.gd) also want to know how fast a person fires it. tests/test_guns.gd says what is missing.
##
## What a round does (scripts/range.gd):
##   joules, soak, rip, bone, skull, blast, hole, kick, stun, rate, pellets, spread    d = one line about it, for the range
## Loading and finding:
##   rounds = how many it holds   reload = seconds, from empty (loaded shell by shell, fewer take less: reload_time)   ammo = what its rounds are called   short = its name in the row of guns
##   take = what it is called lying in a hall ("" = you start with it, and it never runs out)   long = how long it lies there (m)
##   found = spare rounds that come with it   box = rounds from a case of ammunition   lots = spare rounds from the key 0
## Firing:
##   light = the flash on the room   shake, climb = of the view   wide = how far the cross opens   sound = range.gd's own, wav = the game's
##   cartridge = the drawing in the row of rounds left (0 pistol, 1 red-tipped, 2 rifle, 3 shell; Hud.LONG and hud_round.gdshader)
## In your hands (player/first_person.gd; places in millimetres, in the gun's own space: x right, y up, -z forward, the bore along z):
##   works = what moves when it fires and how it is loaded: "slide" (pistol), "bolt" (magazine in front), "pump" (shells one by one)
##   model = the gun whose parts it uses (its own number, or an earlier gun's)   parts = [mesh, ink]   hot = red stripe and red-tipped rounds
##   muzzle, port, throw, at, still, push, tip, fire = the barrel's end, where cases leave and how fast, where it is held, the still hand, recoil back and up, muzzle flash
const SHELLS := 0.72      # the share of a whole shell-by-shell reload in which shells go in; the rest is reaching for them and working the pump
const ALL := [
	{n = "Pistol", d = "One clean hole",
		joules = 500.0, soak = 0.03, rip = 0.22, bone = 0.6, skull = 1.0, blast = 0.0, hole = 0.021, kick = 8.0, stun = Vector2(0.7, 0.12), rate = 0.0, pellets = 1, spread = 0.0,
		rounds = 6, reload = 1.5, ammo = "pistol rounds", short = "PISTOL", take = "", long = 0.3, found = 0, box = 0, lots = 0,
		light = 3.0, shake = 1.0, climb = 0.9, wide = 7, sound = "shot", wav = "pistol", cartridge = 0,
		works = "slide", model = 0, hot = false, muzzle = Vector3(0, 28, -172), port = Vector3(8, 36, -60), throw = Vector3(1.0, 1.5, 0.35), at = Vector3(0.118, -0.098, -0.36), still = Vector3(0, 0, 0), push = 1.0, tip = 1.0, fire = 1.0,
		parts = [["pistol_slide", "steel"], ["pistol_sights", "dark"], ["pistol_dots", "dot"], ["pistol_barrel", "bright"], ["pistol_hammer", "dark"], ["pistol_frame", "polymer"], ["pistol_levers", "dark"], ["pistol_trigger", "dark"], ["pistol_lamp", "lamp"], ["pistol_lens", "glass"]]},
	{n = "Exploding rounds", d = "Bursts inside the flesh and takes the deep muscles too",
		joules = 0.0, soak = 0.01, rip = 0.85, bone = 1.3, skull = 1.6, blast = 0.062, hole = 0.024, kick = 30.0, stun = Vector2(0.95, 0.45), rate = 0.0, pellets = 1, spread = 0.0,
		rounds = 6, reload = 1.5, ammo = "exploding rounds", short = "EXPL", take = "explosive", long = 0.3, found = 12, box = 6, lots = 60,
		light = 4.5, shake = 1.4, climb = 1.3, wide = 9, sound = "boom", wav = "explosive", cartridge = 1,
		works = "slide", model = 0, hot = true, muzzle = Vector3(0, 28, -172), port = Vector3(8, 36, -60), throw = Vector3(1.0, 1.5, 0.35), at = Vector3(0.118, -0.098, -0.36), still = Vector3(0, 0, 0), push = 1.35, tip = 1.35, fire = 1.35,
		parts = []},
	{n = "Machine gun", d = "Hold to fire. The aim climbs",
		joules = 1700.0, soak = 0.115, rip = 0.12, bone = 0.35, skull = 0.8, blast = 0.0, hole = 0.014, kick = 4.5, stun = Vector2(0.5, 0.08), rate = 11.0, pellets = 1, spread = 0.007,
		rounds = 30, reload = 2.0, ammo = "machine gun rounds", short = "MG", take = "mg", long = 0.7, found = 90, box = 45, lots = 300,
		light = 2.2, shake = 0.45, climb = 0.45, wide = 3, sound = "tick", wav = "rifle", cartridge = 2,
		works = "bolt", model = 2, hot = false, muzzle = Vector3(0, 26, -322), port = Vector3(15, 33, -98), throw = Vector3(1.5, 0.8, 0.5), at = Vector3(0.125, -0.112, -0.33), still = Vector3(0, 20, -218), push = 0.5, tip = 0.32, fire = 1.15,
		parts = [["mg_lower", "polymer"], ["mg_upper", "steel"], ["mg_sights", "dark"], ["mg_dots", "dot"], ["mg_bolt", "bright"], ["mg_port", "bright"], ["mg_fore", "polymer"], ["mg_barrel", "dark"], ["pistol_trigger", "dark"]]},
	{n = "Shotgun", d = "Nine pellets that spread with distance",
		joules = 220.0, soak = 0.055, rip = 0.09, bone = 0.3, skull = 0.75, blast = 0.0, hole = 0.013, kick = 4.5, stun = Vector2(0.8, 0.3), rate = 0.0, pellets = 9, spread = 0.03,
		rounds = 8, reload = 3.2, ammo = "shotgun shells", short = "SHOT", take = "shotgun", long = 0.8, found = 16, box = 8, lots = 60,
		light = 6.0, shake = 2.0, climb = 2.2, wide = 14, sound = "blast", wav = "shotgun", cartridge = 3,
		works = "pump", model = 3, hot = false, muzzle = Vector3(0, 38, -352), port = Vector3(15, 36, -98), throw = Vector3(1.3, 0.9, 0.5), at = Vector3(0.125, -0.112, -0.33), still = Vector3(0, 14, -205), push = 1.9, tip = 1.7, fire = 1.7,
		parts = [["sg_body", "steel"], ["sg_steel", "dark"], ["sg_shield", "dark"], ["sg_dot", "dot"], ["sg_pump", "polymer"], ["sg_bolt", "bright"], ["sg_saddle", "polymer"], ["sg_shells", "red"], ["sg_heads", "brass"], ["pistol_trigger", "dark"]]}]


## The number of the gun that lies in the halls under this name, or -1 if it isn't one.
static func lying(what: String) -> int:
	return ALL.find_custom(func(g: Dictionary) -> bool: return g.take != "" and g.take == what)


## The number of the gun with this name (`n`), or -1.
static func named(what: String) -> int:
	return ALL.find_custom(func(g: Dictionary) -> bool: return g.n == what)


## How long this gun takes to load so many rounds. A magazine takes the same however many are missing; shells go in one by one.
static func reload_time(which: int, many: int) -> float:
	var g: Dictionary = ALL[which]
	if g.works != "pump":
		return g.reload
	return g.reload * (1.0 - SHELLS + SHELLS * many / g.rounds)


## One thing about every gun, in order.
static func each(field: String) -> Array:
	return ALL.map(func(g: Dictionary) -> Variant: return g[field])
