## Records the default microphone (on the Index: the headset mic, when SteamVR
## or Windows makes it the default recording device) through a muted audio bus
## with an AudioEffectRecord. The mic is only open between start() and stop().
## Needs audio/driver/enable_input in project.godot.
class_name VoiceRecorder
extends Node

const BUS_NAME := "VoiceRecord"

var recording: bool = false
var _player: AudioStreamPlayer
var _effect: AudioEffectRecord


func _ready() -> void:
	var bus := AudioServer.get_bus_index(BUS_NAME)
	if bus == -1:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS_NAME)
		AudioServer.set_bus_mute(bus, true) # still records; you don't hear yourself
		AudioServer.add_bus_effect(bus, AudioEffectRecord.new())
	_effect = AudioServer.get_bus_effect(bus, 0) as AudioEffectRecord
	_effect.format = AudioStreamWAV.FORMAT_16_BITS
	_player = AudioStreamPlayer.new()
	_player.stream = AudioStreamMicrophone.new()
	_player.bus = BUS_NAME
	add_child(_player)


## Choose a capture device by name (see AudioServer.get_input_device_list()).
## Returns false if there is no such device; the default stays in use.
static func use_input_device(device: String) -> bool:
	if device.is_empty() or not device in AudioServer.get_input_device_list():
		return false
	AudioServer.input_device = device
	return true


func start() -> void:
	if recording:
		return
	recording = true
	_player.play()
	_effect.set_recording_active(true)


## Stops and returns the recording (null if nothing was captured).
func stop() -> AudioStreamWAV:
	if not recording:
		return null
	recording = false
	_effect.set_recording_active(false)
	_player.stop()
	return _effect.get_recording()
