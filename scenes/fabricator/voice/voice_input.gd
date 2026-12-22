## Voice input for the fabricator (the lounge TV has one too): record, transcribe, then put the text in
## the description (and, with auto_fabricate, print the gun straight away).
##
## Start/stop with the screen's TALK button, or push-to-talk: hold B on a hand
## that is empty while standing at the station. Transcribers are tried in
## order (whisper.cpp, then Windows speech), skipping unavailable ones.
class_name VoiceInput
extends Node

signal state_changed(state: State, message: String)
signal transcribed(text: String)

enum State { IDLE, RECORDING, TRANSCRIBING }

const MAX_SECONDS := 15.0
const MIN_SECONDS := 0.4
const WAV_PATH := "user://voice/last_utterance.wav"

## Print the gun as soon as the speech is transcribed.
@export var auto_fabricate: bool = true
@export var push_to_talk_action: String = "by_button"
## A hand must be this close (metres) to the station for push-to-talk.
@export var push_to_talk_range: float = 2.0

## Shown while recording.
var hint := "Listening... describe the gun, then let go / press TALK again."
## If set, decides which hands may push-to-talk, instead of the range check.
var can_listen: Callable
var state: State = State.IDLE
var transcribers: Array[Transcriber] = []
var fabricator: Fabricator
var recorder: VoiceRecorder
var last_text: String = ""

var _elapsed := 0.0
var _ptt_controller: XRController3D
var _controllers: Array[XRController3D] = []


func _ready() -> void:
	if fabricator == null:
		fabricator = get_parent() as Fabricator


func has_transcriber() -> bool:
	for t in transcribers:
		if t.is_available():
			return true
	return false


func availability_summary() -> String:
	var parts: Array[String] = []
	for t in transcribers:
		parts.append("%s: %s" % [t.display_name, "ready" if t.is_available() else "off"])
	return ", ".join(parts) if not parts.is_empty() else "no transcribers"


func toggle() -> void:
	if state == State.IDLE:
		start_listening()
	elif state == State.RECORDING:
		stop_listening()


func start_listening() -> void:
	if state != State.IDLE:
		return
	if not has_transcriber():
		_set_state(State.IDLE, "Voice is off: " + _unavailable_reasons())
		return
	if recorder == null:
		recorder = VoiceRecorder.new()
		add_child(recorder)
	_elapsed = 0.0
	recorder.start()
	_set_state(State.RECORDING, hint)


## Async: stop recording and transcribe. Returns the text ("" on failure).
func stop_listening() -> String:
	if state != State.RECORDING:
		return ""
	var wav := recorder.stop()
	_set_state(State.TRANSCRIBING, "Transcribing...")
	var samples: PackedFloat32Array = await ProcessRunner.run_threaded(self, WavUtil.speech_samples.bind(wav))
	return await process_samples(samples)


## Async: transcribe 16 kHz mono samples and act on the text. Split out of
## stop_listening() so tests can feed it audio without a microphone.
func process_samples(samples: PackedFloat32Array) -> String:
	_set_state(State.TRANSCRIBING, "Transcribing...")
	if WavUtil.duration(samples, WavUtil.SPEECH_RATE) < MIN_SECONDS:
		_set_state(State.IDLE, "Didn't catch that (too short). Hold to talk while you speak.")
		return ""
	var path := ProjectSettings.globalize_path(WAV_PATH)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_set_state(State.IDLE, "Couldn't write the recording.")
		return ""
	f.store_buffer(WavUtil.encode_wav(samples, WavUtil.SPEECH_RATE))
	f.close()

	var problems: Array[String] = []
	var text := ""
	for t in transcribers:
		if not t.is_available():
			continue
		var result: Dictionary = await t.transcribe(self, path)
		if result.ok:
			text = result.text
			break
		problems.append("%s: %s" % [t.display_name, result.error])
		Diagnostics.report("VoiceInput: %s failed: %s" % [t.display_name, result.error])
	if text.is_empty():
		_set_state(State.IDLE, "Didn't catch that. " + " | ".join(problems))
		return ""
	last_text = text
	_set_state(State.IDLE, "Heard: \"%s\"" % text)
	transcribed.emit(text)
	if auto_fabricate and fabricator and not fabricator.busy:
		fabricator.fabricate(text)
	return text


func _process(delta: float) -> void:
	if state == State.RECORDING:
		_elapsed += delta
		if _elapsed >= MAX_SECONDS:
			stop_listening()
	_poll_push_to_talk()


func _poll_push_to_talk() -> void:
	if push_to_talk_action.is_empty() or not is_inside_tree():
		return
	if _controllers.is_empty():
		for n in get_tree().root.find_children("*", "XRController3D", true, false):
			_controllers.append(n)
	if _ptt_controller:
		if not is_instance_valid(_ptt_controller) or not _ptt_controller.is_button_pressed(push_to_talk_action):
			_ptt_controller = null
			if state == State.RECORDING:
				stop_listening()
		return
	if state != State.IDLE:
		return
	for c in _controllers:
		if is_instance_valid(c) and c.get_is_active() and c.is_button_pressed(push_to_talk_action) \
				and _hand_is_free(c) and _near_station(c):
			_ptt_controller = c
			start_listening()
			return


func _hand_is_free(controller: XRController3D) -> bool:
	var pickup := XRToolsFunctionPickup.find_instance(controller)
	return pickup == null or not is_instance_valid(pickup.picked_up_object)


func _near_station(controller: XRController3D) -> bool:
	if can_listen.is_valid():
		return can_listen.call(controller)
	var station := fabricator as Node3D
	return station == null or controller.global_position.distance_to(station.global_position) <= push_to_talk_range


func _unavailable_reasons() -> String:
	var reasons: Array[String] = []
	for t in transcribers:
		reasons.append("%s: %s" % [t.display_name, t.unavailable_reason()])
	return " | ".join(reasons) if not reasons.is_empty() else "no transcribers configured"


func _set_state(new_state: State, message: String) -> void:
	state = new_state
	state_changed.emit(new_state, message)
