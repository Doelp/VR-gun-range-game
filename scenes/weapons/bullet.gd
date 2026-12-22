## One projectile in flight, raycast segment by segment. Lives beside the gun
## in the scene, so it keeps going if the gun is dropped or freed.
class_name Bullet
extends Node3D

const MAX_LIFE := 4.0

signal landed(hit: Dictionary, direction: Vector3)

var velocity: Vector3
var drag: float = 0.001
var max_range: float = 400.0
var hit_mask: int = 0b111
var exclude: Array[RID] = []

var _travelled := 0.0
var _life := 0.0


func _physics_process(delta: float) -> void:
	var s := Ballistics.step(global_position, velocity, drag, delta)
	var next: Vector3 = s[0]
	var query := PhysicsRayQueryParameters3D.create(global_position, next, hit_mask)
	query.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	_travelled += global_position.distance_to(next)
	_life += delta
	if not hit.is_empty():
		landed.emit(hit, velocity.normalized())
		queue_free()
		return
	global_position = next
	velocity = s[1]
	if _travelled >= max_range or _life >= MAX_LIFE:
		landed.emit({}, velocity.normalized())
		queue_free()
