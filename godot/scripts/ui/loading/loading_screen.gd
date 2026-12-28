class_name LoadingScreen
extends Screen
## The loading barrier's screen (docs/SPEC.md 2.5; babamech LoadingScreen): opaque from the first frame, a progress bar,
## a phase line, the crew with a tick for each member whose arena matched the host's, and a rotating tip. A drop-in sees
## "Joining match..." until the host seats it. The router moves on when the match starts.

const TIPS := [
	"Shoot the muscle out and he loses what it did. No thigh, no kick; no shoulder, no aim.",
	"Hold Space to get down behind cover. You reload there.",
	"Shoot a gun or a case on a crate to pick it up.",
	"A demon with no legs still has arms. One with no arms still has teeth.",
	"F1 shows the controls. Esc opens the menu.",
	"Settings > About > Pack logs makes a zip for a bug report.",
]
const TIP_EVERY := 4.0

var phase_label: Label
var bar: ProgressBar
var crew_box: VBoxContainer
var tip_label: Label
var leave_button: Button
var ready_peers: Array = []
var _tip := 0
var _tip_t := 0.0


func build() -> void:
	UiKit.backdrop(self)
	MainMenu.hall(self, 0.6)
	var col := UiKit.centre_column(self, 620, "Loading")
	var t := UiKit.title("Loading")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	phase_label = UiKit.label("", UiKit.FONT_HEAD, Palette.ACCENT)
	phase_label.name = "Phase"
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(phase_label)
	bar = ProgressBar.new()
	bar.name = "Progress"
	bar.custom_minimum_size = Vector2(0, 18)
	bar.show_percentage = false
	bar.max_value = 1.0
	col.add_child(bar)
	crew_box = UiKit.vbox(6)
	crew_box.name = "Crew"
	col.add_child(crew_box)
	tip_label = UiKit.dim(TIPS[0])
	tip_label.name = "Tip"
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(tip_label)
	leave_button = UiKit.button("Leave", func() -> void: Session.leave(), "Leave")
	col.add_child(leave_button)
	Session.match_net.barrier_changed.connect(func(r: Array) -> void:
		ready_peers = r
		refresh())
	refresh()


func default_focus() -> Control:
	return leave_button


func back() -> bool:
	screens.ask("Leave the game?", "Leave", "Stay", func() -> void: Session.leave())
	return true


func _process(delta: float) -> void:
	_tip_t += delta
	if _tip_t >= TIP_EVERY:
		_tip_t = 0.0
		_tip = (_tip + 1) % TIPS.size()
		tip_label.text = TIPS[_tip]
	refresh_phase()


func refresh_phase() -> void:
	var m := Session.match_net
	var p := 0.1
	var text := "Waiting for the host..."
	if Flow.awaiting_join or (m.state == NetMatch.PLAYING and not Flow.started):
		text = "Joining match..."
		p = 0.8 if Flow.in_match() else 0.4
	elif Flow.in_match() and not Flow.mode.built():
		text = "Waking them up..."
		p = 0.4
	elif Flow.in_match():
		var humans := maxi(Session.members.size(), 1)
		p = 0.5 + 0.5 * float(ready_peers.size()) / humans
		text = "Waiting for the others (%d / %d)" % [ready_peers.size(), humans] if ready_peers.size() < humans else "Starting..."
	elif m.state == NetMatch.LOADING:
		text = "Waking them up..."
		p = 0.3
	phase_label.text = text
	bar.value = p


func refresh() -> void:
	if crew_box == null:
		return
	for c in crew_box.get_children():
		crew_box.remove_child(c)
		c.queue_free()
	var roster := Session.roster() if Session.online() else []
	var colors := Palette.seat_colors(roster)
	for e: Dictionary in roster:
		if bool(e["bot"]) and Flow.mode != null and Flow.mode.empty_seats():
			continue
		var row := UiKit.hbox(10)
		row.add_child(UiKit.swatch(colors[int(e["seat"])], 16))
		var l := UiKit.label(str(e["name"]))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var ok := bool(e["bot"]) or ready_peers.has(int(e["peer"]))
		row.add_child(UiKit.label("Ready" if ok else "...", UiKit.FONT_SMALL, Palette.GOOD if ok else Palette.TEXT_DIM))
		crew_box.add_child(row)
	refresh_phase()
