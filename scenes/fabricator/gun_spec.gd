## A gun described as data: what the fabricator's AI backends return, what
## gets saved to disk, and what GunBuilder turns into a Weapon.
##
## from_dict() never trusts its input: unknown enum values fall back to
## defaults and every number is clamped, so a bad AI reply still builds a
## sane gun.
class_name GunSpec
extends RefCounted

const ARCHETYPES := ["pistol", "smg", "rifle", "shotgun", "sniper"]
const FIRE_MODES := ["semi", "burst", "auto"]
const ACTIONS := ["self_loading", "manual"]
const STOCKS := ["none", "fixed", "skeleton"]
const SIGHTS := ["iron", "red_dot", "scope"]
const MAGAZINE_STYLES := ["box", "stick", "drum"]
const RECOILS := ["light", "medium", "heavy"]

## [min, max] for every number field.
const RANGES := {
	"magazine_capacity": [1, 100],
	"fire_rate_rpm": [30.0, 1200.0],
	"burst_count": [2, 5],
	"pellets": [1, 12],
	"spread_degrees": [0.0, 10.0],
	"damage": [1.0, 100.0],
	"barrel_length_cm": [5.0, 80.0],
	"receiver_length_cm": [12.0, 60.0],
}

## Defaults per archetype; anything the reply leaves out comes from here.
const ARCHETYPE_DEFAULTS := {
	"pistol": {"fire_mode": "semi", "action": "self_loading", "magazine_capacity": 15, "fire_rate_rpm": 450.0, "damage": 10.0, "barrel_length_cm": 10.0, "receiver_length_cm": 19.0, "stock": "none", "sight": "iron", "magazine_style": "box", "recoil": "medium"},
	"smg": {"fire_mode": "auto", "action": "self_loading", "magazine_capacity": 30, "fire_rate_rpm": 800.0, "damage": 8.0, "barrel_length_cm": 20.0, "receiver_length_cm": 28.0, "stock": "skeleton", "sight": "red_dot", "magazine_style": "stick", "recoil": "light"},
	"rifle": {"fire_mode": "auto", "action": "self_loading", "magazine_capacity": 30, "fire_rate_rpm": 650.0, "damage": 15.0, "barrel_length_cm": 40.0, "receiver_length_cm": 35.0, "stock": "fixed", "sight": "red_dot", "magazine_style": "box", "recoil": "medium"},
	"shotgun": {"fire_mode": "semi", "action": "manual", "magazine_capacity": 6, "fire_rate_rpm": 90.0, "damage": 40.0, "barrel_length_cm": 50.0, "receiver_length_cm": 30.0, "stock": "fixed", "sight": "iron", "magazine_style": "box", "recoil": "heavy", "pellets": 8, "spread_degrees": 4.0},
	"sniper": {"fire_mode": "semi", "action": "manual", "magazine_capacity": 5, "fire_rate_rpm": 40.0, "damage": 60.0, "barrel_length_cm": 65.0, "receiver_length_cm": 40.0, "stock": "fixed", "sight": "scope", "magazine_style": "box", "recoil": "heavy"},
}

var id: String = ""
var name: String = "Fabricated Gun"
var description: String = ""
var archetype: String = "pistol"
var fire_mode: String = "semi"
var action: String = "self_loading"
var magazine_capacity: int = 15
var fire_rate_rpm: float = 450.0
var burst_count: int = 3
var pellets: int = 1
var spread_degrees: float = 0.0
var damage: float = 10.0
var barrel_length_cm: float = 10.0
var receiver_length_cm: float = 19.0
var stock: String = "none"
var sight: String = "iron"
var magazine_style: String = "box"
var foregrip: bool = false
var suppressor: bool = false
var body_color: Color = Color(0.1, 0.1, 0.1)
var accent_color: Color = Color(0.3, 0.3, 0.32)
var recoil: String = "medium"
## Which backend produced it ("api", "claude_code", "preset").
var source: String = ""


## JSON Schema for the AI's reply. All fields required and no extras, as
## structured outputs need; ranges are given in descriptions and enforced by
## from_dict().
static func json_schema() -> Dictionary:
	var props := {
		"name": {"type": "string", "description": "Short display name, max 32 characters."},
		"description": {"type": "string", "description": "One sentence of flavour text."},
		"archetype": {"type": "string", "enum": ARCHETYPES, "description": "Overall layout. pistol is one-handed; the others are two-handed long guns."},
		"fire_mode": {"type": "string", "enum": FIRE_MODES},
		"action": {"type": "string", "enum": ACTIONS, "description": "manual = bolt or pump, cycled by hand after every shot."},
		"magazine_capacity": {"type": "integer", "description": "Rounds per magazine, 1-100."},
		"fire_rate_rpm": {"type": "number", "description": "Rounds per minute, 30-1200."},
		"burst_count": {"type": "integer", "description": "Shots per burst, 2-5 (only used for burst)."},
		"pellets": {"type": "integer", "description": "Projectiles per shot, 1-12 (more than 1 for shotguns)."},
		"spread_degrees": {"type": "number", "description": "Cone half-angle, 0-10 degrees (0 for single bullets)."},
		"damage": {"type": "number", "description": "Damage per shot, 1-100."},
		"barrel_length_cm": {"type": "number", "description": "5-80 cm."},
		"receiver_length_cm": {"type": "number", "description": "Body length without barrel or stock, 12-60 cm."},
		"stock": {"type": "string", "enum": STOCKS},
		"sight": {"type": "string", "enum": SIGHTS},
		"magazine_style": {"type": "string", "enum": MAGAZINE_STYLES},
		"foregrip": {"type": "boolean"},
		"suppressor": {"type": "boolean"},
		"body_color": {"type": "string", "description": "Hex colour like #2b2b2b."},
		"accent_color": {"type": "string", "description": "Hex colour like #8a6d3b."},
		"recoil": {"type": "string", "enum": RECOILS},
	}
	return {
		"type": "object",
		"properties": props,
		"required": props.keys(),
		"additionalProperties": false,
	}


## Instructions shared by the AI backends.
static func system_prompt() -> String:
	return "You design guns for a VR shooting-range sandbox game. The player describes a gun in their own words; " \
		+ "you choose values for every field so the game can build it from a kit of parts. " \
		+ "Stay inside the stated ranges, pick the closest archetype, keep numbers plausible for the description, " \
		+ "and invent a short original name rather than a real manufacturer's model name. " \
		+ "If the description is vague, make tasteful choices. Reply with the JSON object only."


static func from_dict(d: Dictionary) -> GunSpec:
	var spec := GunSpec.new()
	spec.archetype = _pick(d.get("archetype"), ARCHETYPES, "pistol")
	var base: Dictionary = ARCHETYPE_DEFAULTS[spec.archetype]
	var merged := base.duplicate()
	for key in d:
		if d[key] != null:
			merged[key] = d[key]

	spec.name = str(merged.get("name", "Fabricated " + spec.archetype.capitalize())).strip_edges().left(32)
	if spec.name.is_empty():
		spec.name = "Fabricated " + spec.archetype.capitalize()
	spec.description = str(merged.get("description", "")).strip_edges().left(200)
	spec.fire_mode = _pick(merged.get("fire_mode"), FIRE_MODES, base.fire_mode)
	spec.action = _pick(merged.get("action"), ACTIONS, base.action)
	spec.magazine_capacity = int(_clamp_num(merged, "magazine_capacity"))
	spec.fire_rate_rpm = _clamp_num(merged, "fire_rate_rpm")
	spec.burst_count = int(_clamp_num(merged, "burst_count", 3))
	spec.pellets = int(_clamp_num(merged, "pellets", 1))
	spec.spread_degrees = _clamp_num(merged, "spread_degrees", 0.0)
	spec.damage = _clamp_num(merged, "damage")
	spec.barrel_length_cm = _clamp_num(merged, "barrel_length_cm")
	spec.receiver_length_cm = _clamp_num(merged, "receiver_length_cm")
	spec.stock = _pick(merged.get("stock"), STOCKS, base.stock)
	spec.sight = _pick(merged.get("sight"), SIGHTS, base.sight)
	spec.magazine_style = _pick(merged.get("magazine_style"), MAGAZINE_STYLES, base.magazine_style)
	spec.foregrip = bool(merged.get("foregrip", false))
	spec.suppressor = bool(merged.get("suppressor", false))
	spec.body_color = _color(merged.get("body_color"), Color(0.1, 0.1, 0.1))
	spec.accent_color = _color(merged.get("accent_color"), Color(0.3, 0.3, 0.32))
	spec.recoil = _pick(merged.get("recoil"), RECOILS, base.recoil)
	spec.source = str(merged.get("source", ""))
	spec.id = str(merged.get("id", ""))

	# Consistency fixes the schema can't express.
	if spec.action == "manual" and spec.fire_mode != "semi":
		spec.fire_mode = "semi" # a bolt or pump can't burst or run auto
	if spec.pellets == 1:
		spec.spread_degrees = minf(spec.spread_degrees, 1.0)
	if spec.archetype == "pistol":
		spec.receiver_length_cm = clampf(spec.receiver_length_cm, 12.0, 30.0)
	if spec.id.is_empty():
		spec.id = make_id(spec.name)
	return spec


static func make_id(p_name: String) -> String:
	var slug := ""
	for c in p_name.to_lower():
		slug += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
	slug = slug.strip_edges().left(24)
	return "%s_%d_%04d" % [slug, Time.get_unix_time_from_system(), randi() % 10000]


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "description": description, "archetype": archetype,
		"fire_mode": fire_mode, "action": action, "magazine_capacity": magazine_capacity,
		"fire_rate_rpm": fire_rate_rpm, "burst_count": burst_count, "pellets": pellets,
		"spread_degrees": spread_degrees, "damage": damage,
		"barrel_length_cm": barrel_length_cm, "receiver_length_cm": receiver_length_cm,
		"stock": stock, "sight": sight, "magazine_style": magazine_style,
		"foregrip": foregrip, "suppressor": suppressor,
		"body_color": "#" + body_color.to_html(false), "accent_color": "#" + accent_color.to_html(false),
		"recoil": recoil, "source": source,
	}


func is_long_gun() -> bool:
	return archetype != "pistol"


## Magazines only fit the gun they were printed for.
func magazine_group() -> String:
	return "mag_" + id


func to_weapon_data() -> WeaponData:
	var data := WeaponData.new()
	data.display_name = name
	data.fire_mode = FIRE_MODES.find(fire_mode) as WeaponData.FireMode
	data.burst_count = burst_count
	data.manual_action = action == "manual"
	data.pellets = pellets
	data.spread_degrees = spread_degrees
	data.magazine_capacity = magazine_capacity
	data.fire_interval = 60.0 / fire_rate_rpm
	data.slide_locks_on_empty = archetype == "pistol" and action == "self_loading"
	data.damage = damage
	data.max_range = {"pistol": 60.0, "smg": 100.0, "shotgun": 50.0, "rifle": 300.0, "sniper": 800.0}[archetype]
	data.hit_impulse = damage * 0.2
	match recoil:
		"light":
			data.recoil_angle = 0.05
			data.haptic_amplitude = 0.4
		"medium":
			data.recoil_angle = 0.12
			data.haptic_amplitude = 0.7
		"heavy":
			data.recoil_angle = 0.25
			data.haptic_amplitude = 1.0
	data.recoil_recover_time = 0.08 if fire_mode == "auto" else 0.12

	# ballistics: longer barrels give a little more speed
	var base_speed: float = {"pistol": 360.0, "smg": 400.0, "rifle": 880.0, "shotgun": 400.0, "sniper": 850.0}[archetype]
	var nominal: float = ARCHETYPE_DEFAULTS[archetype].get("barrel_length_cm", barrel_length_cm)
	data.muzzle_velocity = base_speed * clampf(1.0 + (barrel_length_cm - nominal) / 200.0, 0.85, 1.15)
	data.drag = {"pistol": 0.0018, "smg": 0.0017, "rifle": 0.0008, "shotgun": 0.007, "sniper": 0.0005}[archetype]
	data.zero_distance = 100.0 if sight == "scope" else 25.0
	data.sight_height = {"iron": 0.03, "red_dot": 0.05, "scope": 0.055}.get(sight, 0.03)

	# recoil pattern: the class of gun sets its shape, `recoil` its strength
	var strength: float = {"light": 0.6, "medium": 1.0, "heavy": 1.8}[recoil]
	data.muzzle_climb = strength * {"pistol": 0.014, "smg": 0.008, "rifle": 0.010, "shotgun": 0.045, "sniper": 0.05}[archetype]
	data.side_kick = data.muzzle_climb * (0.6 if fire_mode == "auto" else 0.25)
	data.climb_recovery = 0.1 if archetype in ["pistol", "smg"] else 0.07
	data.haptic_pulses = 3 if archetype in ["shotgun", "sniper"] else 1
	data.haptic_duration = 0.09 if archetype in ["shotgun", "sniper"] else 0.05
	data.shotgun_shells = archetype == "shotgun"
	data.pump_action = archetype == "shotgun" and action == "manual"
	return data


static func _pick(value, allowed: Array, fallback: String) -> String:
	var s := str(value).strip_edges().to_lower() if value != null else ""
	return s if s in allowed else fallback


static func _clamp_num(d: Dictionary, key: String, fallback: float = 0.0) -> float:
	var r: Array = RANGES[key]
	var v = d.get(key, fallback)
	var f: float
	if v is float or v is int:
		f = float(v)
	elif v is String and v.is_valid_float():
		f = v.to_float()
	else:
		f = fallback if fallback != 0.0 else float(r[0])
	return clampf(f, float(r[0]), float(r[1]))


static func _color(value, fallback: Color) -> Color:
	if value is String and Color.html_is_valid(value):
		return Color.html(value)
	return fallback
