## Where each kind of gun sits in the hand, nudged live from the debug tab and
## saved to user://grip_offsets.cfg. Offsets are in hand space: position in
## metres and pitch in degrees (positive tips the muzzle up).
class_name GripOffsets
extends RefCounted

const PATH := "user://grip_offsets.cfg"
const MAX_POS := 0.15
const MAX_PITCH := 45.0

static var path := PATH


static func load_offset(key: String) -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(path)
	var pos = cfg.get_value(key, "position", Vector3.ZERO)
	var pitch = cfg.get_value(key, "pitch", 0.0)
	return {
		"position": pos if pos is Vector3 else Vector3.ZERO,
		"pitch": float(pitch),
	}


static func save_offset(key: String, position: Vector3, pitch: float) -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	var limit := Vector3.ONE * MAX_POS
	cfg.set_value(key, "position", position.clamp(-limit, limit))
	cfg.set_value(key, "pitch", clampf(pitch, -MAX_PITCH, MAX_PITCH))
	cfg.save(path)


## The gun's offset from the hand as a transform.
static func as_transform(offset: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(offset.pitch)), offset.position)
