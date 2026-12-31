extends TestCase
## The Lab's body file (scripts/lab/body_file.gd), edited from two sides at once: an outside change is picked up, what was set by hand survives
## it, a half-written file is waited for, and undo goes back one drag at a time.

const BodyFile := preload("res://scripts/lab/body_file.gd")
const FILE := "user://test_lab/body.json"


func _write(text: String) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _read() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE))


func setup() -> void:
	DirAccess.make_dir_recursive_absolute(FILE.get_base_dir())
	_write('{"name": "T", "pose": {"knee": 10}}')
	var b := BodyFile.new()
	check(b.open(FILE), "opens")
	eq(b.data.motion.keys.size(), 0, "missing parts are filled in")
	# By hand, then saved.
	b.put("pose/knee", 40.0)
	b.put("pose/knee", 45.0)
	b.save()
	near(_read().pose.knee, 45.0, 0.001, "a change is saved")
	check(_read().mine.has("pose/knee"), "and remembered as set by hand")
	# Changed outside while a change of ours is still waiting.
	b.put("pose/hip", 5.0)
	_write('{"name": "T", "pose": {"knee": 45, "elbow": 90}, "size": {"arm": 1.5}, "mine": ["pose/knee"]}')
	b.save()
	var d := _read()
	near(d.pose.hip, 5.0, 0.001, "ours is kept")
	near(d.pose.elbow, 90.0, 0.001, "theirs too")
	near(d.size.arm, 1.5, 0.001, "in every part of the file")
	# Half written: nothing is lost, and nothing is overwritten.
	_write('{"name": "T", "pose": {')
	b.put("pose/hip", 6.0)
	b.save()
	check(b.broken, "a broken file is noticed")
	eq(FileAccess.get_file_as_string(FILE), '{"name": "T", "pose": {', "and left alone")
	_write('{"name": "T", "pose": {"knee": 1}}')
	b.save()
	near(_read().pose.hip, 6.0, 0.001, "our change goes in once it is whole again")
	# Undo.
	b.last = ""
	b.put("pose/knee", 20.0)
	b.put("pose/knee", 30.0)
	b.undo()
	near(b.data.pose.knee, 1.0, 0.001, "one drag is one step back")
	b.redo()
	near(b.data.pose.knee, 30.0, 0.001, "and forward")
	finish()
