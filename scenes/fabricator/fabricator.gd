## The gun fabricator station: takes a description, asks a backend for a
## GunSpec, builds the gun and its magazines on the print pad, and saves the
## spec to user://guns/ so it can be reprinted later.
##
## Backends, in AUTO order: Claude API (needs an API key), Claude Code CLI
## (uses the Claude Code login, e.g. a subscription), offline presets. If one
## fails the next is tried, and the status line says what happened.
class_name Fabricator
extends Node3D

signal status_changed(text: String)
signal busy_changed(busy: bool)
signal gun_fabricated(gun: Weapon, spec: GunSpec)
signal saved_guns_changed

enum Mode { AUTO, API, CLAUDE_CODE, PRESET }
const MODE_NAMES := ["Auto", "Claude API", "Claude Code", "Presets"]

const CONFIG_PATH := "user://fabricator.cfg"
const SAVE_DIR := "user://guns"

## Where printed guns appear; magazines are laid out beside it.
@export var spawn_point: Node3D
@export var magazines_per_print: int = 2
@export var mode: Mode = Mode.AUTO
## Folder for saved specs (tests point this somewhere disposable).
@export var save_dir: String = SAVE_DIR
## Skip reading fabricator.cfg / env / PATH (tests inject backends instead).
@export var auto_configure: bool = true

var api_backend: FabricatorBackend
var claude_code_backend: FabricatorBackend
var preset_backend: FabricatorBackend
## Speech-to-text front end (child node); its transcribers come from config.
var voice: VoiceInput
var busy: bool = false
var status: String = ""
var last_spec: GunSpec

var _printed: Array[Node3D] = []


func _ready() -> void:
	add_to_group("fabricator")
	voice = VoiceInput.new()
	voice.name = "VoiceInput"
	voice.fabricator = self
	add_child(voice)
	if auto_configure:
		configure_from_environment()
	else:
		api_backend = AnthropicApiBackend.new()
		claude_code_backend = ClaudeCodeBackend.new()
		preset_backend = PresetBackend.new()
	_set_status("Ready. " + availability_summary() + ". Voice: " + voice.availability_summary())


## Read the API key, model and CLI path from env / user://fabricator.cfg / PATH.
func configure_from_environment() -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH) # missing file is fine
	var key := OS.get_environment("ANTHROPIC_API_KEY")
	if key.is_empty():
		key = str(cfg.get_value("anthropic", "api_key", ""))
	api_backend = AnthropicApiBackend.new(key, str(cfg.get_value("anthropic", "model", "")))
	var path := str(cfg.get_value("claude_code", "path", ""))
	if path.is_empty():
		path = ClaudeCodeBackend.find_claude()
	claude_code_backend = ClaudeCodeBackend.new(path, str(cfg.get_value("claude_code", "model", "")))
	preset_backend = PresetBackend.new()
	configure_voice(cfg)
	var mode_name := str(cfg.get_value("fabricator", "mode", "auto")).to_lower()
	match mode_name:
		"api": mode = Mode.API
		"claude_code": mode = Mode.CLAUDE_CODE
		"preset": mode = Mode.PRESET


## [voice] section: whisper.cpp program + model, language, mic, auto-print.
func configure_voice(cfg: ConfigFile) -> void:
	var whisper := str(cfg.get_value("voice", "whisper_path", ""))
	if whisper.is_empty():
		whisper = ProcessRunner.find_program("whisper-cli")
	var model := str(cfg.get_value("voice", "whisper_model", ""))
	if model.is_empty():
		model = WhisperCppTranscriber.find_model("user://whisper")
	var language := str(cfg.get_value("voice", "language", "en"))
	voice.transcribers = [WhisperCppTranscriber.new(whisper, model, language), WindowsSpeechTranscriber.new()]
	voice.auto_fabricate = bool(cfg.get_value("voice", "auto_fabricate", true))
	var device := str(cfg.get_value("voice", "input_device", ""))
	if not device.is_empty() and not VoiceRecorder.use_input_device(device):
		push_warning("Fabricator: no microphone named \"%s\"; using the default. Devices: %s"
			% [device, AudioServer.get_input_device_list()])


func backend_order() -> Array[FabricatorBackend]:
	match mode:
		Mode.API: return [api_backend]
		Mode.CLAUDE_CODE: return [claude_code_backend]
		Mode.PRESET: return [preset_backend]
	return [api_backend, claude_code_backend, preset_backend]


func availability_summary() -> String:
	var parts: Array[String] = []
	for b in [api_backend, claude_code_backend, preset_backend]:
		parts.append("%s: %s" % [b.display_name, "ready" if b.is_available() else "off"])
	return ", ".join(parts)


## Async: describe -> spec -> printed gun. Returns the spec, or null on failure.
func fabricate(description: String) -> GunSpec:
	description = description.strip_edges()
	if busy:
		return null
	if description.is_empty():
		_set_status("Describe a gun first.")
		return null
	_set_busy(true)
	var problems: Array[String] = []
	var spec: GunSpec = null
	for backend in backend_order():
		if not backend.is_available():
			problems.append("%s: %s" % [backend.display_name, backend.unavailable_reason()])
			continue
		_set_status("Fabricating with %s..." % backend.display_name)
		var result: Dictionary = await backend.generate(self, description)
		if result.ok:
			var d: Dictionary = result.spec
			d.erase("id") # never trust ids from outside
			spec = GunSpec.from_dict(d)
			spec.source = backend.id
			break
		problems.append("%s: %s" % [backend.display_name, result.error])
		Diagnostics.report("Fabricator: %s failed: %s" % [backend.display_name, result.error])
	_set_busy(false)
	if spec == null:
		_set_status("Failed. " + " | ".join(problems))
		return null
	save_spec(spec)
	print_gun(spec)
	var note := "" if problems.is_empty() else "  (skipped: " + " | ".join(problems) + ")"
	_set_status("Printed \"%s\" via %s.%s" % [spec.name, _backend_name(spec.source), note])
	return spec


## Build a spec's gun + magazines on the pad, clearing earlier prints that
## nobody picked up.
func print_gun(spec: GunSpec) -> Weapon:
	_clear_unclaimed_prints()
	var pad := spawn_point if spawn_point else self
	# lie everything on its left side, barrels pointing across the pad
	var flat := pad.global_transform * Transform3D(Basis.from_euler(Vector3(0, PI / 2, PI / 2)), Vector3.ZERO)
	var gun := GunBuilder.build(spec)
	add_child(gun)
	gun.global_transform = flat
	gun.global_position += Vector3.UP * 0.04 - pad.global_basis.z * 0.05
	_printed.append(gun)
	for i in magazines_per_print:
		var mag := GunBuilder.build_magazine(spec)
		add_child(mag)
		mag.global_transform = flat
		# beside the gun on the slide side (the grip sticks out the other way),
		# far enough that the body hanging along the magazine's -Y clears it
		mag.global_position = gun.global_position \
			+ gun.global_basis.y * (0.08 + GunBuilder.magazine_length(spec)) \
			- gun.global_basis.z * (0.09 * i - 0.05)
		_printed.append(mag)
	last_spec = spec
	gun_fabricated.emit(gun, spec)
	return gun


func reprint(spec_id: String) -> Weapon:
	for spec in saved_specs():
		if spec.id == spec_id:
			_set_status("Reprinted \"%s\"." % spec.name)
			return print_gun(spec)
	_set_status("Saved gun not found.")
	return null


func save_spec(spec: GunSpec) -> void:
	DirAccess.make_dir_recursive_absolute(save_dir)
	var f := FileAccess.open(save_dir.path_join(spec.id + ".json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(spec.to_dict(), "  "))
		f.close()
		saved_guns_changed.emit()


## Saved specs, newest first.
func saved_specs() -> Array[GunSpec]:
	var specs: Array[GunSpec] = []
	var files: Array[String] = []
	var dir := DirAccess.open(save_dir)
	if dir == null:
		return specs
	for f in dir.get_files():
		if f.ends_with(".json"):
			files.append(f)
	var times := {}
	for f in files:
		times[f] = FileAccess.get_modified_time(save_dir.path_join(f))
	files.sort_custom(func(a, b): return times[a] > times[b])
	for f in files:
		var d = FabricatorBackend.parse_json(FileAccess.get_file_as_string(save_dir.path_join(f)))
		if d is Dictionary:
			specs.append(GunSpec.from_dict(d))
	return specs


func _clear_unclaimed_prints() -> void:
	for node in _printed:
		if not is_instance_valid(node):
			continue
		var pickable := node as XRToolsPickable
		if pickable and pickable.is_picked_up():
			continue # in a hand or a mag well: leave it
		node.queue_free()
	_printed.clear()


func _backend_name(backend_id: String) -> String:
	for b in [api_backend, claude_code_backend, preset_backend]:
		if b.id == backend_id:
			return b.display_name
	return backend_id


func _set_status(text: String) -> void:
	status = text
	status_changed.emit(text)


func _set_busy(value: bool) -> void:
	busy = value
	busy_changed.emit(value)
