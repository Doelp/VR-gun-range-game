## The building around the range, made in code like the other range areas:
## walls and ceiling (static world, so they stop bullets and take holes) and
## the ceiling lights. The floors belong to the range and the RangeDirector.
class_name Facility
extends Node3D

const CEILING := 5.0
const WALL := Color(1.5, 1.52, 1.56)


func _roof() -> Material:
	return Decor.textured("concrete_floor_02", 4.0, Color(0.22, 0.23, 0.26))


func _floor() -> Material:
	return Decor.textured("concrete_floor_02", 3.0, Color(1.1, 1.08, 1.04))


func _ready() -> void:
	# main hall: firing line, lane and shoot house
	wall(Vector2(-10, -113.2), Vector2(21.2, -113.2))
	wall(Vector2(21.2, -113.2), Vector2(21.2, 13.2))
	wall(Vector2(21.2, 13.2), Vector2(-22.2, 13.2))
	# long lane, open to the main hall behind the firing line
	wall(Vector2(-22.2, 13.2), Vector2(-22.2, -322))
	wall(Vector2(-22.2, -322), Vector2(-10, -322))
	wall(Vector2(-10, -322), Vector2(-10, -1.5))
	add_child(RangeDecor.new())
	_ambience()
	_slab(Vector3(31.4, 0.2, 126.6), Vector3(5.6, CEILING + 0.1, -50), _roof())
	_slab(Vector3(12.3, 0.2, 335.4), Vector3(-16.15, CEILING + 0.1, -154.5), _roof())
	# the floor between the main lane and the shoot house
	_slab(Vector3(11.2, 0.2, 126.4), Vector3(15.6, -0.105, -50), _floor())
	# and behind the firing line, out to the back wall
	_slab(Vector3(32.4, 0.2, 3.2), Vector3(-6, -0.102, 11.6), _floor())

	for z in [1.5, -5.0, -11.0, -17.0, -25.0, -40.0, -55.0, -70.0, -85.0, -100.0, -110.0]:
		var near: bool = z > -20.0
		for x in [-5.0, 4.0]:
			lamp(Vector3(x, CEILING - 0.25, z), 9.0 if near else 16.0, 1.2 if near else 1.8)
	# behind the firing line: the wall of signs and the fabricator
	for x in [-5.0, 0.0, 5.0]:
		lamp(Vector3(x, CEILING - 0.25, 2.6), 6.0, 0.9)
	for z in [-12.0, 0.0, 9.0]:
		lamp(Vector3(17, CEILING - 0.25, z), 10.0, 1.4)
	var z := 1.0
	while z > -320.0:
		lamp(Vector3(-16, CEILING - 0.25, z), 14.0, 1.6)
		z -= 16.0


## Quiet ventilation noise, so the building isn't dead silent.
func _ambience() -> void:
	var stream: AudioStreamWAV = load("res://assets/audio/ambience.wav").duplicate()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.name = "Ambience"
	player.stream = stream
	player.volume_db = -30.0
	player.autoplay = true
	add_child(player)


## A full-height wall between two points on the floor plan (x, z).
func wall(from: Vector2, to: Vector2, height := CEILING, material: Material = null) -> Node3D:
	var along := to - from
	var mid := (from + to) / 2.0
	if material == null:
		material = Decor.textured("concrete_block_wall", 2.4, WALL)
	var body := Decor.box(self, Vector3(along.length(), height, 0.2), Vector3(mid.x, height / 2.0, mid.y), material, true)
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
	Decor.box(self, Vector3(1.3, 0.08, 0.4), pos + Vector3(0, 0.21, 0), Decor.flat(Color(0.12, 0.13, 0.14), 0.4, 0.8))
	Decor.box(self, Vector3(1.2, 0.02, 0.3), pos + Vector3(0, 0.16, 0), Decor.glowing(color))


func _slab(size: Vector3, pos: Vector3, material: Material) -> void:
	Decor.box(self, size, pos, material, true)
