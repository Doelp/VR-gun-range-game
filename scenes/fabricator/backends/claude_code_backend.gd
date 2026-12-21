## Runs the Claude Code CLI in print mode (`claude -p`), which uses whatever
## Claude Code is logged in with, e.g. a Pro/Max subscription. Each gun counts
## against that plan's usage limits. Requires `claude` on PATH or a path in
## fabricator.cfg ([claude_code] path).
class_name ClaudeCodeBackend
extends FabricatorBackend

var claude_path: String = ""
## Optional --model (alias like "opus" or a full model id); empty = CLI default.
var model: String = ""


func _init(p_claude_path: String = "", p_model: String = "") -> void:
	id = "claude_code"
	display_name = "Claude Code (subscription)"
	claude_path = p_claude_path
	model = p_model


func is_available() -> bool:
	return not claude_path.is_empty()


func unavailable_reason() -> String:
	return "claude CLI not found (install Claude Code or set [claude_code] path in fabricator.cfg)"


## Locate the CLI on PATH. On Windows prefer claude.exe (native installer):
## an npm-installed claude.cmd can't be launched directly by OS.execute.
static func find_claude() -> String:
	var out: Array = []
	var windows := OS.get_name() == "Windows"
	var code := OS.execute("where" if windows else "which", ["claude"], out)
	if code != 0 or out.is_empty():
		return ""
	var lines := str(out[0]).strip_edges().split("\n")
	if windows:
		for line in lines:
			if line.strip_edges().to_lower().ends_with(".exe"):
				return line.strip_edges()
	return lines[0].strip_edges() if lines.size() > 0 else ""


func build_args(description: String) -> PackedStringArray:
	var prompt := GunSpec.system_prompt() + " Gun description: " + _sanitize(description)
	var schema := JSON.stringify(GunSpec.json_schema())
	var args := PackedStringArray([
		"-p", prompt,
		"--output-format", "json",
		"--json-schema", escape_quotes(schema),
		"--tools=", # no built-in tools: just answer
		"--no-session-persistence",
	])
	if not model.is_empty():
		args.append_array(["--model", model])
	return args


func generate(host: Node, description: String) -> Dictionary:
	var args := build_args(description)
	var output: Array = []
	var thread := Thread.new()
	thread.start(func(): return OS.execute(claude_path, args, output, true))
	while thread.is_alive():
		await host.get_tree().process_frame
	var exit_code: int = thread.wait_to_finish()
	var text := str(output[0]) if not output.is_empty() else ""
	var parsed := parse_output(text)
	if not parsed.ok and exit_code != 0:
		parsed.error = "claude exited with %d: %s" % [exit_code, parsed.error]
	return parsed


## Pulls the spec out of `claude -p --output-format json` output. Static so
## tests can feed it canned output.
static func parse_output(text: String) -> Dictionary:
	# stderr is merged in, so look for the result object line by line, last first.
	var lines := text.strip_edges().split("\n")
	lines.reverse()
	for line in lines:
		var json = parse_json(line.strip_edges())
		if not (json is Dictionary and json.get("type") == "result"):
			continue
		if json.get("is_error", false):
			return fail(str(json.get("result", "Claude Code reported an error")).left(200))
		if json.get("structured_output") is Dictionary:
			return ok(json.structured_output)
		var spec = parse_json(str(json.get("result", "")))
		if spec is Dictionary:
			return ok(spec)
		return fail("Claude Code's reply was not a JSON object")
	return fail("no result from claude: " + text.strip_edges().left(200))


# Keep the prompt to plain text: quotes and shell/cmd metacharacters add
# nothing to a gun description and are the usual cause of mangled arguments.
static func _sanitize(text: String) -> String:
	var out := ""
	for c in text.left(400):
		out += c if not c in "\"\\`$%^&|<>" else " "
	return out.strip_edges()


## OS.execute wraps each argument in double quotes without escaping the
## quotes inside it (seen on Linux with Godot 4.8: `{"x":1}` arrives as
## `{x:1}`; Windows builds its command line the same way), so escape them.
static func escape_quotes(arg: String) -> String:
	return arg.replace("\\", "\\\\").replace("\"", "\\\"")
