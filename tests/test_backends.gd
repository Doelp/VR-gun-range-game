extends GutTest

const SPEC := {"name": "Test", "archetype": "smg"}


# --- Claude API ---

func _api_body(content: Array, stop := "end_turn") -> String:
	return JSON.stringify({"type": "message", "stop_reason": stop, "content": content})


func test_api_parses_text_after_thinking() -> void:
	var body := _api_body([{"type": "thinking", "thinking": ""}, {"type": "text", "text": JSON.stringify(SPEC)}])
	var r := AnthropicApiBackend.parse_response(200, body)
	assert_true(r.ok)
	assert_eq(r.spec.name, "Test")


func test_api_reports_http_errors() -> void:
	var r := AnthropicApiBackend.parse_response(401, JSON.stringify({"type": "error", "error": {"type": "authentication_error", "message": "invalid x-api-key"}}))
	assert_false(r.ok)
	assert_string_contains(r.error, "401")
	assert_string_contains(r.error, "invalid x-api-key")


func test_api_reports_refusal_and_truncation() -> void:
	assert_false(AnthropicApiBackend.parse_response(200, _api_body([], "refusal")).ok)
	assert_string_contains(AnthropicApiBackend.parse_response(200, _api_body([], "max_tokens")).error, "max_tokens")


func test_api_rejects_non_json_text() -> void:
	assert_false(AnthropicApiBackend.parse_response(200, _api_body([{"type": "text", "text": "sorry"}])).ok)


func test_api_request_shape() -> void:
	var b := AnthropicApiBackend.new("sk-test")
	var body := b.request_body("a gun")
	assert_eq(body.model, "claude-opus-5-5")
	assert_eq(body.output_config.format.type, "json_schema")
	assert_eq_deep(body.output_config.format.schema, GunSpec.json_schema())
	assert_eq(body.fallbacks, "default")
	var headers := "\n".join(b.request_headers())
	assert_string_contains(headers, "x-api-key: sk-test")
	assert_string_contains(headers, "anthropic-version: 2026-10-21")
	assert_string_contains(headers, "anthropic-beta: server-side-fallback-2026-07-01")
	assert_false(AnthropicApiBackend.new("").is_available())


# --- Claude Code CLI ---

func test_cli_parses_structured_output() -> void:
	var out := "some warning on stderr\n" + JSON.stringify({"type": "result", "is_error": false, "result": "{}", "structured_output": SPEC})
	var r := ClaudeCodeBackend.parse_output(out)
	assert_true(r.ok)
	assert_eq(r.spec.archetype, "smg")


func test_cli_falls_back_to_result_text() -> void:
	var r := ClaudeCodeBackend.parse_output(JSON.stringify({"type": "result", "is_error": false, "result": JSON.stringify(SPEC)}))
	assert_true(r.ok)


func test_cli_reports_errors() -> void:
	assert_false(ClaudeCodeBackend.parse_output(JSON.stringify({"type": "result", "is_error": true, "result": "Not logged in"})).ok)
	assert_false(ClaudeCodeBackend.parse_output("command not found").ok)


func test_cli_args() -> void:
	var args := ClaudeCodeBackend.new("/usr/bin/claude").build_args("a \"quoted\" & piped | gun")
	assert_true(args.has("-p"))
	assert_true(args.has("--json-schema"))
	assert_true(args.has("--tools="))
	var schema_arg: String = args[args.find("--json-schema") + 1]
	assert_eq_deep(FabricatorBackend.parse_json(schema_arg.replace("\\\"", "\"")), GunSpec.json_schema())
	var prompt: String = args[args.find("-p") + 1]
	assert_false(prompt.contains("\""), "quotes stripped")
	assert_false(prompt.contains("&"))


# --- presets ---

func test_presets_read_keywords() -> void:
	var d := PresetBackend.spec_dict_for("Compact suppressed SMG, tan with black accents, 40 round drum, red dot")
	assert_eq(d.archetype, "smg")
	assert_true(d.suppressor)
	assert_eq(d.magazine_capacity, 40)
	assert_eq(d.magazine_style, "drum")
	assert_eq(d.sight, "red_dot")
	assert_eq(d.body_color, PresetBackend.COLORS.tan)
	assert_eq(d.accent_color, PresetBackend.COLORS.black)


func test_presets_shotgun_pump() -> void:
	var d := PresetBackend.spec_dict_for("pump shotgun with a wooden stock, full auto")
	assert_eq(d.archetype, "shotgun")
	assert_eq(d.action, "manual")
	assert_eq(d.fire_mode, "semi", "pump overrides auto")


func test_presets_whole_word_colours() -> void:
	var d := PresetBackend.spec_dict_for("standard pistol with a red dot")
	assert_false(d.has("body_color"), "no colour in 'standard' or 'red dot'")


func test_presets_always_build() -> void:
	var spec := GunSpec.from_dict(PresetBackend.spec_dict_for("???"))
	assert_eq(spec.archetype, "pistol")
