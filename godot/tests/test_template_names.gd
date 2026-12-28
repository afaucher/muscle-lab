extends TestCase
## The game's names agree everywhere they are written (docs/SPEC.md 10): project.godot config/name (it also names the
## user-data folder), godot_env.ps1's $GameName / $GameEnvPrefix, pack_logs.ps1, LOBBY_GAME_KEY. Once
## tools/new_project.ps1 has renamed the copy, none of the template's names survives outside docs/.
## The template's names are written in pieces here so new_project.ps1 doesn't rewrite this test.

const OLD_TITLE := "Godot Multi" + "player Template"
const OLD_TOKENS := [OLD_TITLE, "MP" + "Template", "mp" + "template_", "MP" + "T_"]
const SKIP_DIRS := [".git", ".godot", "build", "tmp", "test_logs", "docs", "addons"]
const TEXT_EXT := ["gd", "ps1", "md", "cfg", "godot", "manifest", "bat", "txt", "tscn", "tres", "json", "gitignore", "tmpl"]


func setup() -> void:
	var title := str(ProjectSettings.get_setting("application/config/name", ""))
	check(title != "", "project.godot names the game")
	var env := FileAccess.get_file_as_string("res://godot_env.ps1")
	var game := _ps_var(env, "GameName")
	var prefix := _ps_var(env, "GameEnvPrefix")
	check(game.is_valid_identifier(), "godot_env.ps1 has a $GameName ('%s')" % game)
	check(prefix != "" and prefix == prefix.to_upper(), "godot_env.ps1 has a $GameEnvPrefix ('%s')" % prefix)
	var pack := FileAccess.get_file_as_string("res://tools/release/pack_logs.ps1")
	eq(_ps_var(pack, "GameTitle"), title, "pack_logs.ps1 looks in the user-data folder of config/name")
	eq(_ps_var(pack, "ExeName"), game, "pack_logs.ps1 names its zip like the build")
	var key := SteamLobby.LOBBY_GAME_KEY
	check(key.begins_with(game.to_lower() + "_") and key.length() == game.length() + 7, "LOBBY_GAME_KEY is <game>_<6 random> ('%s')" % key)
	check(FileAccess.get_file_as_string("res://README.md").begins_with("# " + title), "README's title is the game's")
	_check_markers(title == OLD_TITLE)
	if title == OLD_TITLE:
		print("[Names] this is the template itself: the leftover scan runs after new_project.ps1")
	else:
		var hits: Array[String] = []
		_scan("res://", hits)
		eq(hits, [] as Array[String], "none of the template's names survives outside docs/")
	finish()


## README, AGENTS.md and docs/*.md: in the template, every "template-only" block closes and none nests (new_project.ps1
## deletes them with a non-greedy match) and every "game-only" comment closes; after the rename, none is left.
func _check_markers(template: bool) -> void:
	var files: Array[String] = ["res://README.md", "res://AGENTS.md"]
	for f in DirAccess.get_files_at("res://docs"):
		if f.get_extension() == "md":
			files.append("res://docs/" + f)
	var open_t := "<!-- " + "template-only -->"
	var close_t := "<!-- /" + "template-only -->"
	var open_g := "<!-- " + "game-only"
	for f in files:
		var text := FileAccess.get_file_as_string(f)
		if not template:
			check(not text.contains(open_t) and not text.contains(close_t) and not text.contains(open_g), "%s: no template / game markers left" % f)
			continue
		var depth := 0
		var ok := true
		for line in text.split("\n"):
			if line.strip_edges() == open_t:
				depth += 1
				ok = ok and depth == 1
			elif line.strip_edges() == close_t:
				depth -= 1
				ok = ok and depth == 0
			elif line.contains(open_t) or line.contains(close_t):
				ok = false   # a marker must be a line of its own, or the removal eats the wrong text
		check(ok and depth == 0, "%s: template-only blocks are balanced, one marker per line, not nested" % f)
		var at := text.find(open_g)
		while at >= 0:
			var end := text.find("-->", at)
			check(end > 0 and not text.substr(at + 4, end - at - 4).contains("<!--"), "%s: a game-only comment closes before the next comment" % f)
			at = text.find(open_g, at + 1)


## The value of `$Name = "value"` in a PowerShell script.
func _ps_var(text: String, var_name: String) -> String:
	var re := RegEx.create_from_string("(?m)^\\$" + var_name + "\\s*=\\s*\"([^\"]*)\"")
	var m := re.search(text)
	return m.get_string(1) if m != null else ""


func _scan(dir: String, hits: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.include_hidden = true
	for sub in d.get_directories():
		if not SKIP_DIRS.has(sub):
			_scan(dir.path_join(sub), hits)
	for f in d.get_files():
		var path := dir.path_join(f)
		if not TEXT_EXT.has(f.get_extension()) and f != ".gitignore":
			continue
		var text := FileAccess.get_file_as_string(path)
		for t: String in OLD_TOKENS:
			if text.contains(t):
				hits.append("%s: %s" % [path, t])
