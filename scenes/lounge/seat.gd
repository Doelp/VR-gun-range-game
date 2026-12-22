## One place to sit on a couch. Point a hand at it and pull the trigger; push
## either stick to stand up. Its origin is the top of the cushion, -Z is the
## way you face.
class_name Seat
extends StaticBody3D

## XR Tools' "pointable objects" layer (21), which the hand pointers look for.
const POINTABLE := 1 << 20
## Eye height above the cushion.
const EYE_HEIGHT := 0.7

var _highlight: MeshInstance3D


func _init(size := Vector3(0.7, 0.25, 0.7)) -> void:
	collision_layer = POINTABLE
	collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.8, 1.0, 0.25)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, 0.02, size.z)
	mesh.material = mat
	_highlight = MeshInstance3D.new()
	_highlight.mesh = mesh
	_highlight.position.y = 0.02
	_highlight.visible = false
	add_child(_highlight)


func eye_position() -> Vector3:
	return global_position + Vector3(0, EYE_HEIGHT, 0)


func facing_yaw() -> float:
	var forward := -global_basis.z
	return atan2(-forward.x, -forward.z)


## Where you end up on standing: on the floor just in front of the seat.
func stand_position() -> Vector3:
	var forward := -global_basis.z
	var spot := global_position + Vector3(forward.x, 0, forward.z).normalized() * 0.65
	spot.y = 0.0
	return spot


func pointer_event(event: XRToolsPointerEvent) -> void:
	match event.event_type:
		XRToolsPointerEvent.Type.ENTERED:
			_highlight.visible = true
		XRToolsPointerEvent.Type.EXITED:
			_highlight.visible = false
		XRToolsPointerEvent.Type.PRESSED:
			# a trigger pull with a gun in hand is a shot, not "sit down"
			var pickup := XRToolsFunctionPickup.find_instance(event.pointer)
			if pickup and is_instance_valid(pickup.picked_up_object):
				return
			var rig := get_tree().get_first_node_in_group("player_rig") as PlayerRig
			if rig:
				_highlight.visible = false
				rig.sit(self)
