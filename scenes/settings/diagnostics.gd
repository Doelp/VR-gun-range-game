## A short log of things that went wrong, shown on the debug tab so problems
## can be read from inside the headset.
class_name Diagnostics
extends RefCounted

const KEEP := 12

static var entries: PackedStringArray = []


static func report(message: String) -> void:
	entries.append("%s  %s" % [Time.get_time_string_from_system(), message.left(200)])
	while entries.size() > KEEP:
		entries.remove_at(0)
	push_warning(message)


static func clear() -> void:
	entries.clear()
