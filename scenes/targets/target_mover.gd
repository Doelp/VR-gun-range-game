## Slides its parent side to side (for a moving ring target).
class_name TargetMover
extends Node

var amplitude := 2.5
var speed := 1.0 # m/s
var active := false

var _origin: Vector3
var _phase := 0.0


## Position along the sweep after travelling `distance` metres of it.
static func offset_at(distance: float, amp: float) -> float:
	return pingpong(distance + amp, 2.0 * amp) - amp


func start() -> void:
	if not active:
		_origin = (get_parent() as Node3D).position
		_phase = 0.0
		active = true


func stop() -> void:
	if active:
		active = false
		(get_parent() as Node3D).position = _origin


func _physics_process(delta: float) -> void:
	if active:
		_phase += delta * speed
		(get_parent() as Node3D).position = _origin + Vector3(offset_at(_phase, amplitude), 0, 0)
