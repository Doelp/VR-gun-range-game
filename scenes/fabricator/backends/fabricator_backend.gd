## One way of turning a player's description into a gun spec dictionary.
## Subclasses implement generate(); the Fabricator tries them in order.
class_name FabricatorBackend
extends RefCounted

## Stable id ("api", "claude_code", "preset"), stored in GunSpec.source.
var id: String = ""
var display_name: String = ""


## Whether this backend can run right now (key present, CLI found...).
func is_available() -> bool:
	return true


## Why is_available() is false, for the status screen.
func unavailable_reason() -> String:
	return ""


## Async. Returns ok(spec_dict) or fail(message). `host` is a node in the
## scene tree to hang helper nodes off and to await frames on.
func generate(_host: Node, _description: String) -> Dictionary:
	return fail("not implemented")


static func ok(spec: Dictionary) -> Dictionary:
	return {"ok": true, "spec": spec, "error": ""}


static func fail(message: String) -> Dictionary:
	return {"ok": false, "spec": {}, "error": message}


## JSON.parse_string without the engine error log on bad input (replies are
## untrusted text). Returns null if it isn't valid JSON.
static func parse_json(text: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data
