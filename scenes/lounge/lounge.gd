## The lounge behind the firing line: couches to sit on facing a big TV.
## Built in code. World coordinates; the TV hangs on the back wall.
class_name Lounge
extends Node3D

const HEIGHT := 3.0
const WALL := Color(0.3, 0.33, 0.36)
const FABRIC := Color(0.16, 0.24, 0.34)
const WOOD := Color(0.3, 0.2, 0.12)

var seats: Array[Seat] = []
var tv: Television


func _ready() -> void:
	# partition to the range, with a doorway on each side of the fabricator
	for span in [[-10.0, -3.8], [-2.2, 2.2], [3.8, 10.0]]:
		_box(Vector3(span[1] - span[0], Facility.CEILING, 0.2),
			Vector3((span[0] + span[1]) / 2.0, Facility.CEILING / 2.0, 4), WALL)
	for x in [-3.0, 3.0]:
		_box(Vector3(1.6, Facility.CEILING - 2.3, 0.2), Vector3(x, (Facility.CEILING + 2.3) / 2.0, 4), WALL)
	for x in [-6.0, 6.0]:
		_box(Vector3(0.2, HEIGHT, 9), Vector3(x, HEIGHT / 2.0, 8.6), WALL)
	_box(Vector3(12.2, 0.15, 9), Vector3(0, HEIGHT + 0.075, 8.6), Color(0.2, 0.2, 0.22))

	_box(Vector3(11.8, 0.006, 8.9), Vector3(0, 0.003, 8.55), Color(0.36, 0.25, 0.16), false)
	_box(Vector3(4.2, 0.008, 3.2), Vector3(0, 0.01, 10.8), Color(0.45, 0.16, 0.14), false)

	_couch(Vector3(0, 0, 9.4), PI, 3)
	_couch(Vector3(-2.9, 0, 11.1), -PI / 2 - 0.3, 2)
	_couch(Vector3(2.9, 0, 11.1), PI / 2 + 0.3, 2)

	_box(Vector3(1.2, 0.05, 0.6), Vector3(0, 0.4, 10.9), WOOD)
	for x in [-0.5, 0.5]:
		_box(Vector3(0.06, 0.38, 0.5), Vector3(x, 0.19, 10.9), WOOD)

	_box(Vector3(2.4, 0.4, 0.4), Vector3(0, 0.2, 12.75), WOOD)
	tv = Television.new()
	tv.name = "TV"
	tv.position = Vector3(0, 1.65, 12.88)
	tv.rotation.y = PI
	add_child(tv)

	for x in [-3.5, 3.5]:
		_light(Vector3(x, 2.6, 7.5))
		_light(Vector3(x, 2.6, 11.5))


## A couch at `pos` whose front faces local -Z turned by `yaw`.
func _couch(pos: Vector3, yaw: float, places: int) -> void:
	var couch := Node3D.new()
	couch.position = pos
	couch.rotation.y = yaw
	add_child(couch)
	var width := places * 0.75
	_box(Vector3(width, 0.3, 0.9), Vector3(0, 0.15, 0), FABRIC.darkened(0.25), true, couch)
	_box(Vector3(width, 0.55, 0.22), Vector3(0, 0.68, 0.34), FABRIC, true, couch)
	for side in [-1.0, 1.0]:
		_box(Vector3(0.2, 0.62, 0.9), Vector3(side * (width / 2.0 + 0.1), 0.31, 0), FABRIC, true, couch)
	for i in places:
		var x := (i - (places - 1) / 2.0) * 0.75
		_box(Vector3(0.72, 0.15, 0.66), Vector3(x, 0.375, -0.11), FABRIC.lightened(0.08), true, couch)
		var seat := Seat.new(Vector3(0.72, 0.2, 0.66))
		seat.position = Vector3(x, 0.45, -0.1)
		couch.add_child(seat)
		seats.append(seat)


func _light(pos: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.omni_range = 6.0
	light.light_energy = 0.6
	light.light_color = Color(1.0, 0.82, 0.6)
	add_child(light)


func _box(size: Vector3, pos: Vector3, color: Color, solid := true, parent: Node3D = self) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var node: Node3D = mi
	if solid:
		node = StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		var cs := CollisionShape3D.new()
		cs.shape = shape
		node.add_child(mi)
		node.add_child(cs)
	node.position = pos
	parent.add_child(node)
