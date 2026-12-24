## A push button in the game room: point a hand at it and pull the trigger.
class_name ArcadeButton
extends StaticBody3D

signal pressed

const CLICK := preload("res://assets/audio/ui_click.wav")

var _face: MeshInstance3D


func _init(text := "START", size := Vector2(0.22, 0.09), color := Color(0.75, 0.12, 0.08)) -> void:
	collision_layer = Seat.POINTABLE
	collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y, 0.05)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	_face = Decor.box(self, Vector3(size.x, size.y, 0.03), Vector3.ZERO, Decor.flat(color, 0.35)) as MeshInstance3D
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.outline_size = 8
	label.pixel_size = minf(size.x * 0.85 / (maxi(text.length(), 1) * 36.0), size.y / 90.0)
	label.position.z = 0.017
	add_child(label)


func press() -> void:
	if is_inside_tree():
		Effects.play_at(get_parent(), CLICK, global_position, -8.0)
	pressed.emit()


func pointer_event(event: XRToolsPointerEvent) -> void:
	match event.event_type:
		XRToolsPointerEvent.Type.ENTERED:
			_face.scale = Vector3.ONE * 1.08
		XRToolsPointerEvent.Type.EXITED:
			_face.scale = Vector3.ONE
		XRToolsPointerEvent.Type.PRESSED:
			# a trigger pull with a gun in hand is a shot, not a button press
			var pickup := XRToolsFunctionPickup.find_instance(event.pointer)
			if pickup == null or not is_instance_valid(pickup.picked_up_object):
				press()
