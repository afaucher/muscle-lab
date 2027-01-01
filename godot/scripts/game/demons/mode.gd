class_name DemonsMode
extends GameMode
## The game itself (scripts/stage.gd) behind the template's menus. Alone for now: the first seat is the player and the
## other three stay empty. The stage does everything; this hands it its options, waits until the bodies and shaders are
## made, says when you are dead and reports how you did.

const STAGE := "res://scenes/stage.tscn"
const WAIT := 1.2            ## seconds between dying and the outcome, to see what got you

var seed_ := 0
var opts := {}
var start_at := 0.0
var stage: Node3D = null
var died := 0.0


func net_fields() -> Dictionary:
	return {"seed_": Net.SPAWN, "opts": Net.SPAWN, "start_at": Net.SPAWN, "stage": Net.LOCAL, "died": Net.LOCAL}


func id() -> String:
	return "demons"


func display_name() -> String:
	return "Four halls"


func own_hud() -> bool:
	return true


func empty_seats() -> bool:
	return true


func solo_lobby() -> bool:
	return false


func stats_schema() -> Array[Dictionary]:
	return [
		{"id": "score", "label": "Score", "better": "high", "format": "%d"},
		{"id": "killed", "label": "Demons put down", "better": "high", "format": "%d"},
		{"id": "halls", "label": "Halls cleared", "better": "high", "format": "%d"},
		{"id": "shots", "label": "Shots", "better": "low", "format": "%d"},
		{"id": "hit", "label": "Shots that hit (%)", "better": "high", "format": "%d"}]


func build(seed_value: int, o: Dictionary, _seats: Array) -> Node:
	seed_ = seed_value
	opts = merged_opts(o)
	var root := Node3D.new()
	root.ready.connect(func() -> void:      # only once it is shown: making the hall is heavy, and the contract test builds matches it never plays
		stage = (load(STAGE) as PackedScene).instantiate() as Node3D
		stage.set("hosted", true)
		root.add_child(stage))
	return root


func built() -> bool:
	return is_instance_valid(stage) and bool(stage.get("warmed"))


func checksum() -> String:
	return "demons:%d:%s" % [seed_, JSON.stringify(opts)]


func start(at: float) -> void:
	start_at = at
	if is_instance_valid(stage) and stage.is_inside_tree():
		stage.call("begin")


func tick(dt: float) -> void:
	if is_instance_valid(stage) and bool(stage.get("over")):
		died += dt


func is_over() -> bool:
	return died > WAIT


func late_join_state() -> Dictionary:
	return {"start_at": start_at, "tally": _tally()}


func apply_late_join(state: Dictionary) -> void:
	start_at = float(state["start_at"])
	if is_instance_valid(stage):
		stage.set("tally", (state["tally"] as Dictionary).duplicate())


func _tally() -> Dictionary:
	return (stage.get("tally") as Dictionary).duplicate() if is_instance_valid(stage) else {}


func public_state() -> Dictionary:
	return _tally()


func hud_scoreline(state: Dictionary) -> Array:
	var out := []
	for seat in Session.MAX_SEATS:
		out.append({"label": "", "value": str(int(state.get("score", 0))) if seat == 0 else ""})
	return out


func results() -> Dictionary:
	var t := _tally()
	t["hit"] = roundi(100.0 * float(t.get("hits", 0)) / maxf(1.0, float(t.get("shots", 0))))
	var stats := {}
	for s: Dictionary in stats_schema():
		var per := {}
		for seat in Session.MAX_SEATS:
			per[seat] = int(t.get(s["id"], 0)) if seat == 0 else 0
		stats[s["id"]] = per
	var halls := int(t.get("halls", 0))
	return {"outcome": "dead", "title": "They got you" if halls == 0 else "They got you after %d hall%s" % [halls, "" if halls == 1 else "s"],
		"winner_seats": [], "placements": [0, 1, 2, 3], "stats": stats, "length_s": maxf(0.0, Session.host_time() - start_at)}
