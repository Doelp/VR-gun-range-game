## Turns what was said to the TV into a command. Pure, so it can be tested.
class_name TvCommand
extends RefCounted

const NUMBERS := {"1": 1, "one": 1, "won": 1, "first": 1, "2": 2, "two": 2, "to": 2, "second": 2,
	"3": 3, "three": 3, "third": 3, "4": 4, "four": 4, "for": 4, "fourth": 4,
	"5": 5, "five": 5, "fifth": 5}
## Whole phrases, matched exactly.
const PHRASES := {
	"tv_on": ["on", "tv on", "turn on", "turn on tv", "turn tv on", "screen on", "show desktop", "show my desktop"],
	"tv_off": ["off", "tv off", "turn off", "turn off tv", "turn tv off", "screen off", "hide desktop"],
	"next_monitor": ["next monitor", "switch monitor", "other monitor", "next screen", "switch screen"],
	"play_pause": ["play", "pause", "resume", "stop", "pause video", "play video", "stop video"],
	"volume_up": ["volume up", "louder", "turn it up", "turn up volume"],
	"volume_down": ["volume down", "quieter", "turn it down", "turn down volume"],
	"mute": ["mute", "unmute"],
	"next": ["next", "next video", "skip", "skip video"],
	"previous": ["previous", "previous video", "last video"],
	"fullscreen": ["full screen", "fullscreen", "exit full screen"],
}


## {action, query, number}; action is "" if it wasn't understood.
static func parse(text: String) -> Dictionary:
	var words: Array[String] = []
	var spoken: Array[String] = []
	for word in text.split(" ", false):
		var bare := word.strip_edges().trim_suffix(".").trim_suffix(",").trim_suffix("?").trim_suffix("!")
		if bare.is_empty() or bare.to_lower() in ["the", "please"]:
			continue
		words.append(bare.to_lower())
		spoken.append(bare)
	var phrase := " ".join(words)
	for action in PHRASES:
		if phrase in PHRASES[action]:
			return _result(action)

	var number := _picked(words)
	if number > 0:
		return _result("choose", "", number)

	# "search youtube for X", "search for X", "youtube X", "play X"
	var start := 0
	if words.size() > 1 and words[0] in ["search", "find", "play", "youtube", "watch"]:
		start = 1
		if words.size() > start + 1 and words[start] in ["youtube", "you-tube"]:
			start += 1
		elif words.size() > start + 2 and words[start] == "you" and words[start + 1] == "tube":
			start += 2
		if words.size() > start + 1 and words[start] == "for":
			start += 1
		var query := spoken.slice(start)
		if query.size() > 2 and query[-2].to_lower() == "on" and query[-1].to_lower() == "youtube":
			query = query.slice(0, -2)
		return _result("search", " ".join(query))
	return _result("")


## "number two", "play number 2", "the second one" -> 2; 0 otherwise.
static func _picked(words: Array[String]) -> int:
	var rest := words.duplicate()
	if not rest.is_empty() and rest[0] in ["play", "watch", "open", "choose", "pick"]:
		rest.remove_at(0)
	if rest.size() == 2 and rest[0] == "number":
		return NUMBERS.get(rest[1], 0)
	if rest.size() == 2 and rest[1] in ["one", "video", "result"]:
		return NUMBERS.get(rest[0], 0)
	return 0


static func _result(action: String, query := "", number := 0) -> Dictionary:
	return {"action": action, "query": query, "number": number}
