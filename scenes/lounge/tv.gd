## The lounge TV. Point at the screen and pull the trigger to turn the desktop
## mirror on or off, or talk to it (TvRemote). Its picture faces local +Z.
class_name Television
extends StaticBody3D

const SCREEN := Vector2(3.2, 1.8)
const IDLE_TEXT := "Point here and pull the trigger\nto watch your desktop.\nOr hold B and say \"search YouTube for...\""

var stream: DesktopStream
var remote: TvRemote

var _material: StandardMaterial3D
var _label: Label3D
var _note: Label3D
var _note_left := 0.0


func _ready() -> void:
	add_to_group("tv")
	collision_layer = Seat.POINTABLE
	collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(SCREEN.x, SCREEN.y, 0.02)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.02, 0.02, 0.02)
	var frame := BoxMesh.new()
	frame.size = Vector3(SCREEN.x + 0.08, SCREEN.y + 0.08, 0.06)
	frame.material = frame_mat
	var frame_mi := MeshInstance3D.new()
	frame_mi.mesh = frame
	frame_mi.position.z = -0.04
	add_child(frame_mi)

	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var quad := QuadMesh.new()
	quad.size = SCREEN
	quad.material = _material
	var screen := MeshInstance3D.new()
	screen.name = "Screen"
	screen.mesh = quad
	add_child(screen)

	_label = Label3D.new()
	_label.font_size = 64
	_label.pixel_size = 0.0018
	_label.width = 1600.0
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.position.z = 0.02
	add_child(_label)

	_note = Label3D.new()
	_note.font_size = 56
	_note.pixel_size = 0.0018
	_note.outline_size = 16
	_note.position = Vector3(0, -0.55, 0.03)
	_note.render_priority = 2
	_note.outline_render_priority = 1
	add_child(_note)

	stream = DesktopStream.new()
	stream.status_changed.connect(_on_status)
	add_child(stream)
	remote = TvRemote.new()
	remote.tv = self
	add_child(remote)
	_off()


func is_on() -> bool:
	return stream.is_running()


func toggle() -> void:
	if stream.is_running():
		stream.stop()
		_off()
	else:
		_material.albedo_color = Color.BLACK
		stream.monitor = int(GameSettings.current().get_value("tv_monitor"))
		stream.start()


## Capture the next monitor along (saved in the settings).
func next_monitor() -> void:
	var count := maxi(1, DisplayServer.get_screen_count())
	var next := (int(GameSettings.current().get_value("tv_monitor")) + 1) % count
	GameSettings.current().set_value("tv_monitor", float(next))
	if is_on():
		stream.stop()
		toggle()


## A message over the picture, gone after a few seconds unless it should stay.
func say(text: String, brief := true) -> void:
	_note.text = text
	_note_left = 6.0 if brief else 45.0


func pointer_event(event: XRToolsPointerEvent) -> void:
	if event.event_type != XRToolsPointerEvent.Type.PRESSED:
		return
	var pickup := XRToolsFunctionPickup.find_instance(event.pointer)
	if pickup == null or not is_instance_valid(pickup.picked_up_object):
		toggle()


func _off() -> void:
	_material.albedo_texture = null
	_material.albedo_color = Color(0.03, 0.03, 0.04)
	_label.text = IDLE_TEXT


func _on_status(text: String) -> void:
	_label.text = text
	if not stream.is_running():
		_material.albedo_texture = null
		_material.albedo_color = Color(0.03, 0.03, 0.04)


func _process(delta: float) -> void:
	if _note_left > 0.0:
		_note_left -= delta
		if _note_left <= 0.0:
			_note.text = ""
	if stream.texture != null and _material.albedo_texture != stream.texture:
		_material.albedo_texture = stream.texture
		_material.albedo_color = Color.WHITE
