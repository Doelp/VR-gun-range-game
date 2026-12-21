## Calls the Claude API (Messages endpoint) over HTTPS with structured
## outputs, so the reply is guaranteed to be JSON matching GunSpec's schema.
## Billed to the Claude Console account that owns the API key.
class_name AnthropicApiBackend
extends FabricatorBackend

const URL := "https://api.anthropic.com/v1/messages"
const API_VERSION := "2026-10-21"
## Server-side refusal fallback: if a safety classifier declines, the API
## retries on a suitable model inside the same call.
const FALLBACK_BETA := "server-side-fallback-2026-07-01"

var api_key: String = ""
var model: String = "claude-opus-5-5"
var effort: String = "medium"
var timeout_seconds: float = 120.0


func _init(p_api_key: String = "", p_model: String = "") -> void:
	id = "api"
	display_name = "Claude API"
	api_key = p_api_key
	if not p_model.is_empty():
		model = p_model


func is_available() -> bool:
	return not api_key.is_empty()


func unavailable_reason() -> String:
	return "no API key (set ANTHROPIC_API_KEY or [anthropic] api_key in fabricator.cfg)"


func request_headers() -> PackedStringArray:
	return PackedStringArray([
		"content-type: application/json",
		"x-api-key: " + api_key,
		"anthropic-version: " + API_VERSION,
		"anthropic-beta: " + FALLBACK_BETA,
	])


func request_body(description: String) -> Dictionary:
	return {
		"model": model,
		"max_tokens": 16000,
		"system": GunSpec.system_prompt(),
		"output_config": {
			"effort": effort,
			"format": {"type": "json_schema", "schema": GunSpec.json_schema()},
		},
		"fallbacks": "default",
		"messages": [{"role": "user", "content": "Gun description: " + description}],
	}


func generate(host: Node, description: String) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout_seconds
	host.add_child(http)
	var err := http.request(URL, request_headers(), HTTPClient.METHOD_POST, JSON.stringify(request_body(description)))
	if err != OK:
		http.queue_free()
		return fail("could not start HTTP request (error %d)" % err)
	var res: Array = await http.request_completed # [result, code, headers, body]
	http.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		return fail("network error (HTTPRequest result %d)" % res[0])
	return parse_response(res[1], (res[3] as PackedByteArray).get_string_from_utf8())


## Turns an HTTP status + body into ok(spec)/fail(message). Static so tests
## can feed it canned responses.
static func parse_response(status: int, body: String) -> Dictionary:
	var json = parse_json(body)
	if status != 200:
		var msg := "HTTP %d" % status
		if json is Dictionary and json.get("error") is Dictionary:
			msg += ": " + str(json.error.get("message", ""))
		return fail(msg)
	if not json is Dictionary:
		return fail("response was not JSON")
	match str(json.get("stop_reason", "")):
		"refusal":
			return fail("Claude declined this request")
		"max_tokens":
			return fail("reply was cut off (max_tokens)")
	for block in json.get("content", []):
		if block is Dictionary and block.get("type") == "text":
			var spec = parse_json(str(block.get("text", "")))
			if spec is Dictionary:
				return ok(spec)
			return fail("reply text was not a JSON object")
	return fail("reply had no text block")
