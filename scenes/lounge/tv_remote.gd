## Voice control for the TV: hold B on an empty hand in the lounge and speak.
## YouTube opens in the desktop browser, which the TV mirrors. With yt-dlp
## installed the results are listed on the TV to pick by number; without it
## the browser opens YouTube's search page.
class_name TvRemote
extends Node

const RESULTS := 5
const VOCABULARY := "TV remote. Search YouTube for, play number one, two, three, four, five, " \
	+ "pause, resume, volume up, volume down, mute, next video, full screen, TV on, TV off."
## Windows virtual-key codes.
const KEYS := {"play_pause": 0xB3, "volume_up": 0xAF, "volume_down": 0xAE, "mute": 0xAD,
	"next": 0xB0, "previous": 0xB1, "fullscreen": 0x46}

var tv: Television
var voice: VoiceInput
## Video ids and titles of the last search.
var results: Array[Dictionary] = []
var ytdlp_path := ""
# tests replace these, so that nothing is opened, typed or fetched
var open_url := func(url: String): OS.shell_open(url)
var press_key := func(code: int): _press_windows_key(code)
var search := func(query: String) -> Array[Dictionary]: return await _search_youtube(query)


func _ready() -> void:
	voice = VoiceInput.new()
	voice.hint = "Listening..."
	voice.auto_fabricate = false
	voice.can_listen = _in_lounge
	voice.state_changed.connect(func(_state, message): tv.say(message))
	voice.transcribed.connect(run)
	add_child(voice)
	ytdlp_path = ProcessRunner.find_program("yt-dlp")


## Do what was said. Async because searching takes a few seconds.
func run(text: String) -> void:
	var command := TvCommand.parse(text)
	match command.action:
		"tv_on":
			_turn_on()
		"tv_off":
			if tv.is_on():
				tv.toggle()
			tv.say("")
		"next_monitor":
			tv.next_monitor()
		"search":
			await _search(command.query)
		"choose":
			_choose(command.number)
		"":
			tv.say("Heard \"%s\". Try: search YouTube for..." % text)
		_:
			if OS.get_name() == "Windows":
				press_key.call(KEYS[command.action])
			else:
				tv.say("Media controls only work on Windows.")


static func search_url(query: String) -> String:
	return "https://www.youtube.com/results?search_query=" + query.uri_encode()


## Speech goes onto a command line, and OS.execute doesn't escape quotes.
static func clean_query(query: String) -> String:
	for bad in ["\"", "\\", "`", "$", "&", "|", "<", ">", "^", ";", "\n"]:
		query = query.replace(bad, " ")
	return query.strip_edges().left(120)


static func parse_results(output: String) -> Array[Dictionary]:
	var id_form := RegEx.create_from_string("^[A-Za-z0-9_-]{11}$")
	var found: Array[Dictionary] = []
	for line in output.split("\n", false):
		var parts := line.strip_edges().split(" ", false, 1)
		if parts.size() == 2 and id_form.search(parts[0]):
			found.append({"id": parts[0], "title": parts[1]})
	return found


func _turn_on() -> void:
	if not tv.is_on():
		tv.toggle()


func _search(query: String) -> void:
	query = clean_query(query)
	if query.is_empty():
		return
	_turn_on()
	tv.say("Searching for \"%s\"..." % query)
	results = await search.call(query)
	if results.is_empty():
		open_url.call(search_url(query))
		tv.say("Opened YouTube results for \"%s\".\n(Install yt-dlp to pick by voice.)" % query)
		return
	var lines := PackedStringArray()
	for i in results.size():
		lines.append("%d.  %s" % [i + 1, str(results[i].title).left(60)])
	lines.append("Say \"play number...\"")
	tv.say("\n".join(lines), false)


func _choose(number: int) -> void:
	if number > results.size():
		tv.say("No result %d. Search first." % number)
		return
	_turn_on()
	open_url.call("https://www.youtube.com/watch?v=" + results[number - 1].id)
	tv.say("Playing: " + str(results[number - 1].title).left(60))


func _search_youtube(query: String) -> Array[Dictionary]:
	if ytdlp_path.is_empty():
		return [] as Array[Dictionary]
	var run_result: Dictionary = await ProcessRunner.run(self, ytdlp_path, PackedStringArray([
		"--flat-playlist", "--no-warnings", "--encoding", "utf-8", "--print", "%(id)s %(title)s",
		"ytsearch%d:%s" % [RESULTS, query]]), false)
	return parse_results(run_result.output)


## Taps a key as if on the keyboard: media keys reach whatever is playing,
## "F" goes to the focused window.
func _press_windows_key(code: int) -> void:
	var script := "\n".join([
		"Add-Type -Name K -Namespace W -MemberDefinition '[DllImport(\"user32.dll\")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);'",
		"[W.K]::keybd_event(%d, 0, 0, [UIntPtr]::Zero)" % code,
		"[W.K]::keybd_event(%d, 0, 2, [UIntPtr]::Zero)" % code,
	])
	ProcessRunner.run(self, "powershell.exe", PackedStringArray([
		"-NoProfile", "-NonInteractive", "-EncodedCommand", WindowsSpeechTranscriber.encode_command(script)]))


## The fabricator owns the speech-to-text configuration: borrow it, with words
## suited to a TV.
func _process(_delta: float) -> void:
	if not voice.transcribers.is_empty():
		return
	var fab: Fabricator = get_tree().get_first_node_in_group("fabricator")
	if fab == null or fab.voice == null:
		return
	for t in fab.voice.transcribers:
		if t is WhisperCppTranscriber:
			var mine := WhisperCppTranscriber.new(t.whisper_path, t.model_path, t.language)
			mine.vocabulary = VOCABULARY
			voice.transcribers.append(mine)
		else:
			voice.transcribers.append(t)


func _in_lounge(controller: XRController3D) -> bool:
	var at := controller.global_position
	return at.z > 4.0 and absf(at.x) < 6.0
