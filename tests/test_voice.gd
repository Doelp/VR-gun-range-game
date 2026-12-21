## Voice input: WAV conversion, transcriber command lines and output parsing,
## and the record -> transcribe -> fabricate flow with fake transcribers.
extends GutTest


class FakeTranscriber:
	extends Transcriber
	var result: Dictionary
	var available := true
	var calls := 0
	var last_path := ""

	func _init(p_id: String, p_result: Dictionary, p_available := true) -> void:
		id = p_id
		display_name = p_id
		result = p_result
		available = p_available

	func is_available() -> bool:
		return available

	func unavailable_reason() -> String:
		return "off"

	func transcribe(host: Node, wav_path: String) -> Dictionary:
		calls += 1
		last_path = wav_path
		await host.get_tree().process_frame
		return result


func _tone(seconds: float, rate := WavUtil.SPEECH_RATE, amp := 0.5) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * rate))
	for i in out.size():
		out[i] = amp * sin(TAU * 220.0 * i / rate)
	return out


# --- WavUtil ---------------------------------------------------------------

func test_stereo_pcm_is_averaged_to_mono() -> void:
	var data := PackedByteArray()
	data.resize(8)
	data.encode_s16(0, 16384)  # L
	data.encode_s16(2, 0)      # R
	data.encode_s16(4, -32768)
	data.encode_s16(6, -32768)
	var mono := WavUtil.pcm16_to_mono(data, true)
	assert_eq(mono.size(), 2)
	assert_almost_eq(mono[0], 0.25, 0.001)
	assert_almost_eq(mono[1], -1.0, 0.001)


func test_downsample_keeps_length_and_level() -> void:
	var dc := PackedFloat32Array()
	dc.resize(48000)
	dc.fill(0.3)
	var out := WavUtil.resample(dc, 48000, 16000)
	assert_eq(out.size(), 16000)
	assert_almost_eq(out[0], 0.3, 0.0001)
	assert_almost_eq(out[15999], 0.3, 0.0001)


func test_downsample_filters_out_aliasing_tone() -> void:
	# 12 kHz at 48 kHz is above the 8 kHz limit of 16 kHz audio: it must not
	# fold back as a loud tone.
	var hi := PackedFloat32Array()
	hi.resize(4800)
	for i in hi.size():
		hi[i] = sin(TAU * 12000.0 * i / 48000.0)
	var out := WavUtil.resample(hi, 48000, 16000)
	var peak := 0.0
	for s in out:
		peak = maxf(peak, absf(s))
	assert_lt(peak, 0.5)


func test_normalize_boosts_quiet_audio_but_not_silence() -> void:
	var quiet := _tone(0.1, 16000, 0.1)
	var loud := WavUtil.normalize(quiet)
	var peak := 0.0
	for s in loud:
		peak = maxf(peak, absf(s))
	assert_almost_eq(peak, 0.9, 0.01)
	var silence := PackedFloat32Array([0.001, -0.002])
	assert_eq(WavUtil.normalize(silence), silence)


func test_encoded_wav_header_and_samples() -> void:
	var samples := PackedFloat32Array([0.0, 0.5, -1.0])
	var wav := WavUtil.encode_wav(samples, 16000)
	assert_eq(wav.size(), 44 + 6)
	assert_eq(wav.slice(0, 4).get_string_from_ascii(), "RIFF")
	assert_eq(wav.slice(8, 12).get_string_from_ascii(), "WAVE")
	assert_eq(wav.decode_u16(22), 1, "mono")
	assert_eq(wav.decode_u32(24), 16000)
	assert_eq(wav.decode_u16(34), 16)
	assert_eq(wav.decode_u32(40), 6)
	assert_eq(wav.decode_s16(46), 16383)
	assert_eq(wav.decode_s16(48), -32767)


func test_speech_samples_from_a_recording() -> void:
	var rec := AudioStreamWAV.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	rec.stereo = true
	rec.mix_rate = 48000
	var data := PackedByteArray()
	data.resize(48000 * 4) # one second of stereo silence-ish
	for i in 48000:
		data.encode_s16(i * 4, 3000)
		data.encode_s16(i * 4 + 2, 3000)
	rec.data = data
	var out := WavUtil.speech_samples(rec)
	assert_eq(out.size(), 16000)
	assert_almost_eq(out[100], 0.9, 0.01, "normalized")
	assert_eq(WavUtil.speech_samples(null).size(), 0)


# --- transcribers ----------------------------------------------------------

func test_clean_text_drops_non_speech_tags() -> void:
	assert_eq(Transcriber.clean_text("  [BLANK_AUDIO]\n Pump shotgun,\n (wind blowing) wooden stock. \n"),
		"Pump shotgun, wooden stock.")
	assert_eq(Transcriber.clean_text("[MUSIC] *coughs*"), "")


func test_whisper_args_and_parsing() -> void:
	var t := WhisperCppTranscriber.new("/bin/whisper-cli", "/m/ggml-base.en.bin")
	var args := t.build_args("/tmp/a b.wav")
	assert_eq(args[args.find("-m") + 1], "/m/ggml-base.en.bin")
	assert_eq(args[args.find("-f") + 1], "/tmp/a b.wav")
	assert_has(args, "-nt")
	assert_has(args, "-np")
	assert_false(WhisperCppTranscriber.VOCABULARY.contains("\""), "no quotes for OS.execute to mangle")
	var good := WhisperCppTranscriber.parse_output(0, " Suppressed SMG with a drum mag.\n")
	assert_true(good.ok)
	assert_eq(good.text, "Suppressed SMG with a drum mag.")
	assert_false(WhisperCppTranscriber.parse_output(0, "[BLANK_AUDIO]\n").ok)
	assert_false(WhisperCppTranscriber.parse_output(3, "error: failed to open model").ok)


func test_whisper_needs_program_and_model() -> void:
	assert_false(WhisperCppTranscriber.new("", "").is_available())
	assert_false(WhisperCppTranscriber.new("/bin/whisper-cli", "/nope/ggml.bin").is_available())


func test_find_model_prefers_english_models() -> void:
	var dir := "user://test_whisper_%d" % randi()
	DirAccess.make_dir_recursive_absolute(dir)
	for f in ["ggml-small.bin", "ggml-base.en.bin", "notes.txt"]:
		FileAccess.open(dir.path_join(f), FileAccess.WRITE).close()
	var found := WhisperCppTranscriber.find_model(dir)
	assert_true(found.ends_with("ggml-base.en.bin"), found)
	assert_false(found.begins_with("user://"), "absolute path for the CLI")
	assert_eq(WhisperCppTranscriber.find_model("user://does_not_exist"), "")
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func test_windows_script_round_trips_through_encoding() -> void:
	var path := "C:\\Users\\O'Neil\\AppData\\Roaming\\voice.wav"
	var script := WindowsSpeechTranscriber.script_for(path)
	assert_string_contains(script, "SetInputToWaveFile('C:\\Users\\O''Neil\\AppData\\Roaming\\voice.wav')")
	var t := WindowsSpeechTranscriber.new()
	var args := t.build_args(path)
	var encoded := args[args.find("-EncodedCommand") + 1]
	assert_false(encoded.contains("\""))
	assert_eq(Marshalls.base64_to_raw(encoded).get_string_from_utf16(), script)
	assert_eq(t.is_available(), OS.get_name() == "Windows")


# --- VoiceInput flow -------------------------------------------------------

var fab: Fabricator
var save_dir: String


func before_each() -> void:
	save_dir = "user://test_voice_guns_%d" % randi()
	fab = Fabricator.new()
	fab.auto_configure = false
	fab.save_dir = save_dir
	add_child_autofree(fab)


func after_each() -> void:
	for f in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func test_fabricator_owns_a_voice_input() -> void:
	assert_not_null(fab.voice)
	assert_eq(fab.voice.fabricator, fab)


func test_transcript_falls_back_and_prints_the_gun() -> void:
	var broken := FakeTranscriber.new("whisper", Transcriber.fail("model missing"))
	var off := FakeTranscriber.new("other", Transcriber.ok("never"), false)
	var works := FakeTranscriber.new("windows", Transcriber.ok("pump action shotgun, olive"))
	fab.voice.transcribers = [off, broken, works]
	fab.preset_backend = PresetBackend.new()
	fab.mode = Fabricator.Mode.PRESET
	watch_signals(fab.voice)
	watch_signals(fab)
	var text: String = await fab.voice.process_samples(_tone(1.0))
	assert_eq(text, "pump action shotgun, olive")
	assert_eq(off.calls, 0)
	assert_eq(broken.calls, 1)
	assert_true(FileAccess.file_exists(works.last_path), "wav written for the transcriber")
	assert_eq(FileAccess.get_file_as_bytes(works.last_path).size(), 44 + 16000 * 2)
	assert_signal_emitted_with_parameters(fab.voice, "transcribed", [text])
	await wait_for_signal(fab.gun_fabricated, 2.0)
	assert_signal_emitted(fab, "gun_fabricated")
	assert_eq(fab.last_spec.archetype, "shotgun")


func test_no_auto_fabricate_only_fills_text() -> void:
	fab.voice.transcribers = [FakeTranscriber.new("w", Transcriber.ok("bolt action sniper"))]
	fab.voice.auto_fabricate = false
	watch_signals(fab)
	var text: String = await fab.voice.process_samples(_tone(1.0))
	assert_eq(text, "bolt action sniper")
	await wait_frames(3)
	assert_signal_not_emitted(fab, "gun_fabricated")


func test_too_short_or_unheard_speech_is_reported() -> void:
	var t := FakeTranscriber.new("w", Transcriber.fail("heard nothing"))
	fab.voice.transcribers = [t]
	assert_eq(await fab.voice.process_samples(_tone(0.1)), "")
	assert_eq(t.calls, 0, "too short: not sent")
	assert_eq(await fab.voice.process_samples(_tone(1.0)), "")
	assert_eq(t.calls, 1)
	assert_eq(fab.voice.state, VoiceInput.State.IDLE)


func test_start_without_transcribers_explains_why() -> void:
	fab.voice.transcribers = [FakeTranscriber.new("w", Transcriber.ok("x"), false)]
	watch_signals(fab.voice)
	fab.voice.start_listening()
	assert_eq(fab.voice.state, VoiceInput.State.IDLE)
	var params = get_signal_parameters(fab.voice, "state_changed")
	assert_string_contains(params[1], "Voice is off")
