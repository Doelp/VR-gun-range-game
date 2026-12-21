## One way of turning a WAV file of speech into text. Subclasses implement
## transcribe(); VoiceInput tries them in order, like the fabricator backends.
class_name Transcriber
extends RefCounted

var id: String = ""
var display_name: String = ""


func is_available() -> bool:
	return true


func unavailable_reason() -> String:
	return ""


## Async. `wav_path` is an absolute OS path to a 16 kHz mono 16-bit WAV.
## Returns ok(text) or fail(message).
func transcribe(_host: Node, _wav_path: String) -> Dictionary:
	return fail("not implemented")


static func ok(text: String) -> Dictionary:
	return {"ok": true, "text": text, "error": ""}


static func fail(message: String) -> Dictionary:
	return {"ok": false, "text": "", "error": message}


## Recogniser output to one clean line: drops non-speech tags such as
## [BLANK_AUDIO] or (wind blowing) and collapses whitespace.
static func clean_text(raw: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]|\\([^)]*\\)|\\*[^*]*\\*")
	var text := re.sub(raw, " ", true)
	var words := text.split(" ", false)
	var parts: Array[String] = []
	for w in words:
		for piece in w.split("\n", false):
			var p := piece.strip_edges()
			if not p.is_empty():
				parts.append(p)
	return " ".join(parts)
