## Player preferences, saved to user://settings.cfg and changed from the
## in-game console. One shared instance via GameSettings.current().
class_name GameSettings
extends RefCounted

signal changed

const PATH := "user://settings.cfg"

## name -> [default, min, max] (min/max only for numbers)
const SPEC := {
	"snap_turn": [true],
	"snap_angle": [30.0, 10.0, 90.0],
	"turn_speed": [2.0, 0.5, 4.0],
	"teleport": [false],
	"move_speed": [3.0, 1.0, 6.0],
	"left_handed": [false], # move with the right stick, turn with the left
	"seated_boost": [0.0, 0.0, 0.8], # metres added to the view height
	"haptics": [1.0, 0.0, 1.0],
	"button_reload": [true], # B racks; off = work the slide/pump by hand only
	"tv_monitor": [0.0, 0.0, 3.0], # which screen the lounge TV mirrors
	"tv_mouse": [true], # pointing at the TV moves and clicks the desktop mouse
}

static var _current: GameSettings

var path := PATH
var _values := {}


static func current() -> GameSettings:
	if _current == null:
		_current = GameSettings.new()
		_current.load_file()
	return _current


func get_value(key: String) -> Variant:
	return _values.get(key, SPEC[key][0])


## Stores a setting (clamped, type checked), saves and notifies.
func set_value(key: String, value: Variant) -> void:
	_values[key] = _sanitize(key, value)
	save_file()
	changed.emit()


func load_file() -> void:
	var cfg := ConfigFile.new()
	_values.clear()
	if cfg.load(path) != OK:
		return
	for key in SPEC:
		if cfg.has_section_key("game", key):
			_values[key] = _sanitize(key, cfg.get_value("game", key))


func save_file() -> void:
	var cfg := ConfigFile.new()
	for key in _values:
		cfg.set_value("game", key, _values[key])
	cfg.save(path)


static func _sanitize(key: String, value: Variant) -> Variant:
	var spec: Array = SPEC[key]
	if spec[0] is bool:
		return value if value is bool else spec[0]
	if not (value is float or value is int):
		return spec[0]
	return clampf(float(value), spec[1], spec[2])
