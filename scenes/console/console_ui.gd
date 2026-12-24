## The range console on the right divider: tabs for the range and drills,
## settings, and a debug view for headset sessions. Built in code; talks to
## the game through node groups since it lives in a SubViewport.
extends Control

const POS_STEP := 0.005
const PITCH_STEP := 2.0

var tabs: TabContainer
var _scores: Label
var _debug: Label
var _grip: Label
var _distance: HSlider
var _distance_label: Label
var _since_refresh := 0.0


func _ready() -> void:
	tabs = TabContainer.new()
	tabs.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(tabs)
	_build_range()
	_build_settings()
	_build_debug()
	_connect.call_deferred()


func director() -> RangeDirector:
	return get_tree().get_first_node_in_group("range_director") as RangeDirector


func television() -> Television:
	return get_tree().get_first_node_in_group("tv") as Television


func _connect() -> void:
	var d := director()
	if d:
		d.updated.connect(func(): _scores.text = d.board_text())
		_scores.text = d.board_text()
		_distance.set_value_no_signal(d.lane_distance())
		_distance_label.text = "%d m" % roundi(d.lane_distance())


func _page(title: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = title
	page.add_theme_constant_override("separation", 6)
	tabs.add_child(page)
	return page


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _button(parent: Node, text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(pressed)
	parent.add_child(b)
	return b


func _label(parent: Node, text := "") -> Label:
	var l := Label.new()
	l.text = text
	parent.add_child(l)
	return l


func _build_range() -> void:
	var page := _page("Range")
	var drills := _row(page)
	_button(drills, "Plate rack", func(): director().start_drill(Drill.Kind.PLATES))
	_button(drills, "Pop-ups", func(): director().start_drill(Drill.Kind.POPUP))
	_button(drills, "Shoot house", func(): director().start_drill(Drill.Kind.HOUSE))
	_button(drills, "Stop", func(): director().stop_drill())
	var more := _row(page)
	_button(more, "Reaction", func(): director().start_drill(Drill.Kind.REACTION))
	_button(more, "Moving targets", func(): director().start_drill(Drill.Kind.MOVERS))
	_button(more, "Score attack", func(): director().start_drill(Drill.Kind.SCORE))
	var places := _row(page)
	_label(places, "Go")
	for place in RangeDirector.PLACES:
		_button(places, place, func(): director().go_to(place))
	var distance := _row(page)
	_label(distance, "Lane target")
	_distance = HSlider.new()
	_distance.min_value = RangeDirector.MIN_DISTANCE
	_distance.max_value = RangeDirector.MAX_DISTANCE
	_distance.step = 1.0
	_distance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_distance.custom_minimum_size = Vector2(0, 40)
	_distance.value_changed.connect(func(v):
		_distance_label.text = "%d m" % int(v)
		director().set_lane_distance(v))
	distance.add_child(_distance)
	_distance_label = _label(distance, "5 m")
	var options := _row(page)
	var moving := CheckButton.new()
	moving.text = "Moving target"
	moving.toggled.connect(func(on): director().set_moving(on))
	options.add_child(moving)
	_button(options, "Reset cans", func(): director().reset_cans())
	_button(options, "Reset everything", func(): director().reset_all())
	var tv := _row(page)
	_button(tv, "TV: desktop on/off", func(): television().toggle())
	_button(tv, "TV: next monitor", func(): television().next_monitor())
	_scores = _label(page)


func _build_settings() -> void:
	var page := _page("Settings")
	_check(page, "snap_turn", "Snap turning (off = smooth)")
	_slider(page, "snap_angle", "Snap angle (deg)", 5.0)
	_slider(page, "turn_speed", "Smooth turn speed", 0.25)
	_check(page, "teleport", "Teleport (click the move stick) instead of walking")
	_slider(page, "move_speed", "Walking speed (m/s)", 0.5)
	_check(page, "left_handed", "Left-handed (move with right stick)")
	_slider(page, "seated_boost", "Seated height boost (m)", 0.05)
	_slider(page, "haptics", "Vibration strength", 0.1)
	_check(page, "button_reload", "B button racks the slide (off = by hand only)")
	_check(page, "tv_mouse", "TV: trigger clicks your desktop (A + trigger = right click)")
	var voice := _row(page)
	_label(voice, "Fabricator: auto-print after voice")
	var auto := CheckButton.new()
	auto.toggled.connect(func(on):
		var fab: Fabricator = get_tree().get_first_node_in_group("fabricator")
		if fab:
			fab.voice.auto_fabricate = on)
	auto.button_pressed = true
	voice.add_child(auto)


func _check(page: Node, key: String, text: String) -> void:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = GameSettings.current().get_value(key)
	c.toggled.connect(func(on): GameSettings.current().set_value(key, on))
	page.add_child(c)


func _slider(page: Node, key: String, text: String, step: float) -> void:
	var row := _row(page)
	_label(row, text).custom_minimum_size = Vector2(320, 0)
	var spec: Array = GameSettings.SPEC[key]
	var s := HSlider.new()
	s.min_value = spec[1]
	s.max_value = spec[2]
	s.step = step
	s.value = GameSettings.current().get_value(key)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 36)
	row.add_child(s)
	var value := _label(row, str(snappedf(s.value, 0.01)))
	value.custom_minimum_size = Vector2(70, 0)
	s.value_changed.connect(func(v):
		value.text = str(snappedf(v, 0.01))
		GameSettings.current().set_value(key, v))


func _build_debug() -> void:
	var page := _page("Debug")
	_debug = _label(page)
	_debug.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grip = _label(page, "Grip: hold a gun to adjust")
	var move := _row(page)
	for b in [["Left", Vector3(-1, 0, 0)], ["Right", Vector3(1, 0, 0)], ["Down", Vector3(0, -1, 0)],
			["Up", Vector3(0, 1, 0)], ["Fwd", Vector3(0, 0, -1)], ["Back", Vector3(0, 0, 1)]]:
		_button(move, b[0], nudge_grip.bind(b[1] * POS_STEP, 0.0))
	var tilt := _row(page)
	_button(tilt, "Tip down", nudge_grip.bind(Vector3.ZERO, -PITCH_STEP))
	_button(tilt, "Tip up", nudge_grip.bind(Vector3.ZERO, PITCH_STEP))
	_button(tilt, "Reset grip", reset_grip)
	_button(tilt, "Clear errors", Diagnostics.clear)


func held_weapon() -> Weapon:
	for node in get_tree().get_nodes_in_group("weapons"):
		if node.is_picked_up():
			return node
	return null


## Move the held gun in the hand and remember it for this kind of gun.
func nudge_grip(offset: Vector3, pitch: float) -> void:
	var gun := held_weapon()
	if gun == null:
		return
	var current := GripOffsets.load_offset(gun.grip_key())
	GripOffsets.save_offset(gun.grip_key(), current.position + offset, current.pitch + pitch)
	_apply_grip(gun.grip_key())


func reset_grip() -> void:
	var gun := held_weapon()
	if gun:
		GripOffsets.save_offset(gun.grip_key(), Vector3.ZERO, 0.0)
		_apply_grip(gun.grip_key())


func _apply_grip(key: String) -> void:
	for node in get_tree().get_nodes_in_group("weapons"):
		if node.grip_key() == key:
			node.apply_grip_offset()


func debug_text() -> String:
	var lines: Array[String] = []
	lines.append("FPS %d   physics %d Hz" % [Engine.get_frames_per_second(), Engine.physics_ticks_per_second])
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		lines.append("OpenXR running, display %.0f Hz" % xr.get("display_refresh_rate"))
	else:
		lines.append("OpenXR not running")
	var fab: Fabricator = get_tree().get_first_node_in_group("fabricator")
	if fab:
		lines.append("AI: " + fab.availability_summary())
		lines.append("Voice: " + fab.voice.availability_summary())
		lines.append("Mic: " + AudioServer.input_device)
	lines.append("Recent problems:" if not Diagnostics.entries.is_empty() else "No problems logged.")
	for i in range(maxi(0, Diagnostics.entries.size() - 5), Diagnostics.entries.size()):
		lines.append(Diagnostics.entries[i])
	return "\n".join(lines)


func _process(delta: float) -> void:
	_since_refresh += delta
	if _since_refresh < 0.25 or not _debug.is_visible_in_tree():
		return
	_since_refresh = 0.0
	_debug.text = debug_text()
	var gun := held_weapon()
	if gun:
		var o := GripOffsets.load_offset(gun.grip_key())
		_grip.text = "Grip for %s: x %.1f  y %.1f  z %.1f cm, pitch %.0f deg" % [
			gun.grip_key(), o.position.x * 100, o.position.y * 100, o.position.z * 100, o.pitch]
	else:
		_grip.text = "Grip: hold a gun to adjust"
