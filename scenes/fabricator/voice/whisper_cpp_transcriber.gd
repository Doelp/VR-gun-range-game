## Local, offline speech-to-text with whisper.cpp's command-line tool
## (whisper-cli). Needs the program and a ggml model file, e.g.
## ggml-base.en.bin; see docs/fabricator.example.cfg.
class_name WhisperCppTranscriber
extends Transcriber

## Words whisper should expect: an initial prompt biases its spelling and
## vocabulary towards these.
const VOCABULARY := "Gun fabricator. Pistol, SMG, rifle, shotgun, sniper, " \
	+ "suppressor, red dot, scope, iron sights, foregrip, drum mag, stick mag, " \
	+ "full-auto, burst-fire, semi-auto, bolt-action, pump-action, stock."

var whisper_path: String = ""
var model_path: String = ""
var language: String = "en"
var vocabulary: String = VOCABULARY
var threads: int = 4


func _init(p_whisper_path := "", p_model_path := "", p_language := "en") -> void:
	id = "whisper"
	display_name = "whisper.cpp"
	whisper_path = p_whisper_path
	model_path = p_model_path
	language = p_language if not p_language.is_empty() else "en"


func is_available() -> bool:
	return not whisper_path.is_empty() and not model_path.is_empty() \
		and FileAccess.file_exists(model_path)


func unavailable_reason() -> String:
	if whisper_path.is_empty():
		return "whisper-cli not found (set [voice] whisper_path)"
	return "no whisper model (set [voice] whisper_model or put a ggml-*.bin in user://whisper/)"


func build_args(wav_path: String) -> PackedStringArray:
	return PackedStringArray([
		"-m", model_path,
		"-f", wav_path,
		"-l", language,
		"-t", str(threads),
		"-nt", # no timestamps
		"-np", # no progress or log prints, just the text
		"--prompt", vocabulary,
	])


func transcribe(host: Node, wav_path: String) -> Dictionary:
	var run: Dictionary = await ProcessRunner.run(host, whisper_path, build_args(wav_path), false)
	return parse_output(run.exit_code, run.output)


static func parse_output(exit_code: int, output: String) -> Dictionary:
	if exit_code != 0:
		return fail("whisper-cli exited with %d: %s" % [exit_code, output.strip_edges().left(200)])
	var text := clean_text(output)
	if text.is_empty():
		return fail("heard nothing")
	return ok(text)


## First ggml-*.bin in `dir` (user:// paths are fine), preferring English-only
## models, as an absolute path; "" if none.
static func find_model(dir: String) -> String:
	var d := DirAccess.open(dir)
	if d == null:
		return ""
	var models: Array[String] = []
	for f in d.get_files():
		if f.begins_with("ggml-") and f.ends_with(".bin"):
			models.append(f)
	if models.is_empty():
		return ""
	models.sort_custom(func(a, b): return (".en." in a) and not (".en." in b))
	return ProjectSettings.globalize_path(dir.path_join(models[0]))
