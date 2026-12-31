extends RefCounted
## The Lab's physics runs in a Python helper (lab/brain.py). This starts it, sends it one question at a time and hands back the answers.
## Of questions of the same kind that are waiting only the newest is asked, so dragging never falls behind.
var pipe: FileAccess; var pid := -1; var thread := Thread.new(); var lock := Mutex.new(); var got := []; var waiting := []; var asked := {}; var alive := false; var count := 0; var why := ""

static func python() -> String:
	var root := ProjectSettings.globalize_path("res://").path_join(".."); var win := OS.get_name() == "Windows"
	for p: String in [OS.get_environment("MUSCLELAB_PYTHON"), root.path_join(".venv/Scripts/python.exe" if win else ".venv/bin/python")]:
		if p != "" and FileAccess.file_exists(p): return p
	return ""
func start() -> bool:
	var exe := python(); if exe == "": why = "No Python found. Start the Lab with lab.cmd."; return false
	var r := OS.execute_with_pipe(exe, ["-u", ProjectSettings.globalize_path("res://").path_join("../lab/brain.py"), "--log"])
	if r.is_empty(): why = "The helper did not start."; return false
	pipe = r.stdio; pid = r.pid; alive = true; thread.start(_listen); return true
func stop() -> void:
	alive = false
	if pid > 0 and OS.is_process_running(pid): OS.kill(pid)      # the one started above
	if thread.is_started(): thread.wait_to_finish()
	if pipe: pipe.close()
func _read(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	while alive and b.size() < n:
		var c := pipe.get_buffer(n - b.size())
		if c.is_empty():
			if not OS.is_process_running(pid): alive = false; break
			OS.delay_msec(1)
		b.append_array(c)
	return b
func _listen() -> void:
	while alive:
		var head := _read(10); if head.size() < 10: break
		var body := _read(int(head.get_string_from_ascii())); var a: Variant = JSON.parse_string(body.get_string_from_utf8())
		lock.lock(); got.append(a if a is Dictionary else {ok = false, why = "The helper's answer could not be read."}); lock.unlock()
func ask(what: Dictionary, then: Callable) -> void:
	for w in waiting: if w[0].do == what.do: w[0] = what; w[1] = then; return
	waiting.append([what, then])
func busy() -> bool: return not asked.is_empty() or waiting.size() > 0
## Once a frame.
func step() -> void:
	lock.lock(); var a := got; got = []; lock.unlock()
	for r in a: var f: Callable = asked.then; asked = {}; f.call(r)
	if asked.is_empty() and waiting.size() and alive:
		var w: Array = waiting.pop_front(); count += 1; w[0].id = count; asked = {then = w[1]}; pipe.store_line(JSON.stringify(w[0])); pipe.flush()
