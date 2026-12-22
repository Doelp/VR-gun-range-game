## The building around the range, made in code like the other range areas:
## walls and ceiling (static world, so they stop bullets and take holes) and
## the ceiling lights. The floors belong to the range and the RangeDirector.
class_name Facility
extends Node3D

const CEILING := 5.0
const WALL := Color(0.42, 0.43, 0.45)
const ROOF := Color(0.16, 0.17, 0.19)


func _ready() -> void:
	# main hall: firing line, lane and shoot house
	wall(Vector2(-10, -113.2), Vector2(21.2, -113.2))
	wall(Vector2(21.2, -113.2), Vector2(21.2, 13.2))
	wall(Vector2(21.2, 13.2), Vector2(-22.2, 13.2))
	# long lane, open to the main hall behind the firing line
	wall(Vector2(-22.2, 13.2), Vector2(-22.2, -322))
	wall(Vector2(-22.2, -322), Vector2(-10, -322))
	wall(Vector2(-10, -322), Vector2(-10, -1.5))
	_slab(Vector3(31.4, 0.2, 126.6), Vector3(5.6, CEILING + 0.1, -50), ROOF)
	_slab(Vector3(12.3, 0.2, 335.4), Vector3(-16.15, CEILING + 0.1, -154.5), ROOF)
	# the floor between the main lane and the shoot house
	_slab(Vector3(11.2, 0.2, 126.4), Vector3(15.6, -0.105, -50), Color(0.3, 0.29, 0.27))
	# and behind the firing line, out to the back wall
	_slab(Vector3(32.4, 0.2, 3.2), Vector3(-6, -0.102, 11.6), Color(0.3, 0.29, 0.27))

	for z in [1.5, -5.0, -11.0, -17.0, -25.0, -40.0, -55.0, -70.0, -85.0, -100.0, -110.0]:
		var near: bool = z > -20.0
		for x in [-5.0, 4.0]:
			lamp(Vector3(x, CEILING - 0.25, z), 9.0 if near else 16.0, 1.2 if near else 1.8)
	for z in [-12.0, 0.0, 9.0]:
		lamp(Vector3(17, CEILING - 0.25, z), 10.0, 1.4)
	var z := 1.0
	while z > -320.0:
		lamp(Vector3(-16, CEILING - 0.25, z), 14.0, 1.6)
		z -= 16.0


## A full-height wall between two points on the floor plan (x, z).
func wall(from: Vector2, to: Vector2, height := CEILING, color := WALL) -> StaticBody3D:
	var along := to - from
	var mid := (from + to) / 2.0
	var body := _slab(Vector3(along.length(), height, 0.2), Vector3(mid.x, height / 2.0, mid.y), color)
	body.rotation.y = -along.angle()
	return body


## A ceiling light: an unshaded panel with an omni light under it.
func lamp(pos: Vector3, reach: float, energy: float, color := Color(1.0, 0.96, 0.9)) -> void:
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, -0.15, 0)
	light.omni_range = reach
	light.light_energy = energy
	light.light_color = color
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.distance_fade_length = 20.0
	add_child(light)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.2, 0.04, 0.3)
	mesh.material = mat
	var panel := MeshInstance3D.new()
	panel.mesh = mesh
	panel.position = pos + Vector3(0, 0.2, 0)
	add_child(panel)


func _slab(size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(mi)
	body.add_child(cs)
	add_child(body)
	return body
