extends TestCase
## The game from the menu's Play button to the results and round again: the loading screen waits until the bodies are made,
## the stage starts, a demon can be shot, pausing stops it, dying brings up the results, "Play again" starts a clean game,
## and leaving goes back to the menu.

const REALTIME := true
const TEST_TIMEOUT := 200


func setup() -> void:
	use_wall_clock(190.0)
	var fx := UiFixture.new(self)
	await fx.mount("menu")
	var r := fx.router()
	GameSettings.set_value("demons", 2)
	(r.screen as MainMenu).buttons["solo"].pressed.emit()
	if not await wait_wall(func() -> bool: return r.current == "loading", 5.0, "straight to loading, no lobby"):
		finish()
		return
	check(Flow.in_match() and not Flow.mode.built(), "the loading screen shows while the bodies are made")
	if not await wait_wall(func() -> bool: return r.current == "match", 90.0, "the match starts"):
		finish()
		return
	var stage: Node3D = (Flow.mode as DemonsMode).stage
	check(bool(stage.get("warmed")), "the bodies are ready")
	await wait_wall(func() -> bool: return stage.is_processing(), 2.0, "and the stage runs")
	check(not r.hud.visible, "the game's own HUD is the only one")
	await wait_wall(func() -> bool: return (stage.get("demons") as Array).size() > 0, 30.0, "a demon comes")
	stage.call("_pull")
	eq(int((stage.get("tally") as Dictionary)["shots"]), 1, "a shot is counted")
	r.open_pause()
	var c0 := float(stage.get("clock"))
	await get_tree().create_timer(0.4, true, false, true).timeout
	near(float(stage.get("clock")), c0, 0.0001, "pausing stops the game")
	r.close_pause()
	stage.call("_hurt", 5.0, Vector3(0, 1, -3))
	check(bool(stage.get("over")), "dead")
	if await wait_wall(func() -> bool: return r.current == "results", 12.0, "the results come up"):
		var b := r.screen as ResultsBoard
		eq(b.banner.text, "They got you", "in the game's own words")
		eq(b.grid.columns, 2, "one column: nobody else was playing")
		check(not Flow.in_match(), "the stage is gone")
		b.rematch_button.pressed.emit()
		await wait_wall(func() -> bool: return r.current == "match", 90.0, "play again")
		stage = (Flow.mode as DemonsMode).stage
		check(not bool(stage.get("over")) and float(stage.get("life")) == 1.0, "a fresh start")
		Session.leave()
		await wait_wall(func() -> bool: return r.current == "menu", 5.0, "leaving goes back to the menu")
	fx.cleanup()
	await get_tree().create_timer(1.0, true, false, true).timeout   # the last sounds let go
	finish()
