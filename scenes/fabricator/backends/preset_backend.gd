## Offline fallback: reads keywords from the description ("pump shotgun",
## "suppressed", "drum", "tan", "40 round"...) and fills in a spec. No AI,
## always available, instant.
class_name PresetBackend
extends FabricatorBackend

const ARCHETYPE_WORDS := [
	["shotgun", ["shotgun", "pump", "buckshot", "gauge", "scattergun", "boomstick"]],
	["sniper", ["sniper", "marksman", "long range", "long-range", "bolt"]],
	["smg", ["smg", "submachine", "sub-machine", "machine pistol", "pdw"]],
	["rifle", ["rifle", "carbine", "assault", "battle rifle"]],
	["pistol", ["pistol", "handgun", "sidearm", "revolver"]],
]
const COLORS := {
	"black": "#1a1a1a", "tan": "#b49a6e", "desert": "#c2a878", "fde": "#b8a17a",
	"olive": "#55603a", "green": "#3f5a35", "red": "#8c1c1c", "blue": "#24406e",
	"white": "#d8d8d8", "pink": "#d97aa6", "gold": "#c9a227", "silver": "#a8a8ad",
	"chrome": "#c8c8cc", "purple": "#5b2d7a", "orange": "#c8621b", "grey": "#5a5a5e",
	"gray": "#5a5a5e", "wood": "#6b4423", "walnut": "#5a3a1e", "bronze": "#8c6239",
}


func _init() -> void:
	id = "preset"
	display_name = "Presets (offline)"


func generate(_host: Node, description: String) -> Dictionary:
	return ok(spec_dict_for(description))


static func spec_dict_for(description: String) -> Dictionary:
	var t := " " + description.to_lower() + " "
	var d := {}

	var archetype := "pistol"
	for entry in ARCHETYPE_WORDS:
		if _has_any(t, entry[1]):
			archetype = entry[0]
			break
	d.archetype = archetype
	var base: Dictionary = GunSpec.ARCHETYPE_DEFAULTS[archetype]

	if _has_any(t, ["full auto", "full-auto", "fully automatic", "automatic", " auto "]):
		d.fire_mode = "auto"
	elif _has_any(t, ["burst"]):
		d.fire_mode = "burst"
	elif _has_any(t, ["semi"]):
		d.fire_mode = "semi"
	if _has_any(t, ["pump", "bolt", "lever"]):
		d.action = "manual"
		d.fire_mode = "semi"
	elif _has_any(t, ["semi-auto shotgun", "semi auto shotgun", "auto shotgun", "automatic shotgun"]):
		d.action = "self_loading"

	var rx := RegEx.create_from_string("(\\d+)\\s*-?\\s*(round|rd|shot|bullet|cap)")
	var m := rx.search(t)
	if m:
		d.magazine_capacity = m.get_string(1).to_int()
	rx = RegEx.create_from_string("(\\d+)\\s*(rpm|rounds per minute)")
	m = rx.search(t)
	if m:
		d.fire_rate_rpm = m.get_string(1).to_float()

	if _has_any(t, ["drum"]):
		d.magazine_style = "drum"
		if not d.has("magazine_capacity"):
			d.magazine_capacity = 50 if archetype != "shotgun" else 20
	elif _has_any(t, ["stick", "extended"]):
		d.magazine_style = "stick"
		if not d.has("magazine_capacity"):
			d.magazine_capacity = int(base.magazine_capacity * 1.7)

	d.suppressor = _has_any(t, ["suppress", "silenc", "quiet"])
	d.foregrip = _has_any(t, ["foregrip", "vertical grip", "fore grip"])
	if _has_any(t, ["scope", "magnif", "optic"]):
		d.sight = "scope"
	elif _has_any(t, ["red dot", "red-dot", "reflex", "holo", "dot sight"]):
		d.sight = "red_dot"
	elif _has_any(t, ["iron"]):
		d.sight = "iron"
	if _has_any(t, ["stockless", "no stock", "without a stock"]):
		d.stock = "none"
	elif _has_any(t, ["skeleton", "folding", "collapsible"]):
		d.stock = "skeleton"
	elif _has_any(t, [" stock"]):
		d.stock = "fixed"

	var barrel: float = base.barrel_length_cm
	var receiver: float = base.receiver_length_cm
	if _has_any(t, ["short", "compact", "snub", "stubby", "sawed", "sawn", "tiny", "small"]):
		barrel *= 0.6
		receiver *= 0.85
	elif _has_any(t, ["long", "huge", "big", "giant", "heavy barrel"]):
		barrel *= 1.4
		receiver *= 1.15
	d.barrel_length_cm = barrel
	d.receiver_length_cm = receiver
	if _has_any(t, ["heavy", "powerful", "hand cannon", "magnum", ".50", "50 cal"]):
		d.damage = base.damage * 1.6
		d.recoil = "heavy"
	elif _has_any(t, ["light", "small caliber", ".22", "plinker"]):
		d.damage = base.damage * 0.6
		d.recoil = "light"

	# whole words only ("tan" is not in "standard"), and "red dot" is a sight
	var colour_text := t.replace("red dot", "").replace("red-dot", "")
	var found: Array[String] = []
	var at := {}
	for word in COLORS:
		var hit := RegEx.create_from_string("\\b" + word + "\\b").search(colour_text)
		if hit:
			found.append(word)
			at[word] = hit.get_start()
	found.sort_custom(func(a, b): return at[a] < at[b])
	if found.size() > 0:
		d.body_color = COLORS[found[0]]
	if found.size() > 1:
		d.accent_color = COLORS[found[1]]

	d.name = _name_for(d, found)
	d.description = "Printed from presets: " + description.strip_edges().left(120)
	return d


static func _name_for(d: Dictionary, colors: Array[String]) -> String:
	var words: Array[String] = []
	if colors.size() > 0:
		words.append(colors[0].capitalize())
	if d.get("suppressor", false):
		words.append("Silent")
	elif d.get("magazine_style", "") == "drum":
		words.append("Drum")
	elif d.get("fire_mode", "") == "burst":
		words.append("Burst")
	var noun: String = {"pistol": "Pistol", "smg": "SMG", "rifle": "Rifle", "shotgun": "Shotgun", "sniper": "Longshot"}[d.archetype]
	words.append(noun)
	return " ".join(words)


static func _has_any(text: String, needles: Array) -> bool:
	for n in needles:
		if text.contains(n):
			return true
	return false
