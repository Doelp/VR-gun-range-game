## The lounge behind the firing line: leather couches to sit on facing a big
## TV, a bar, a gun display and some clutter. Built in code. World coordinates;
## the TV hangs on the back wall.
class_name Lounge
extends Node3D

const HEIGHT := 3.0
## Middle of the doorway through to the game room, along z.
const DOOR := 9.5
## Cushion height of the couch model at the size used here.
const SEAT_HEIGHT := 0.45
## Guns shown on the wall rack.
const DISPLAY_GUNS := [
	{"name": "Display rifle", "archetype": "rifle", "stock": "fixed", "sight": "iron",
		"body_color": "#2b2b2e", "accent_color": "#6b4a2b"},
	{"name": "Display SMG", "archetype": "smg", "fire_mode": "auto", "suppressor": true,
		"body_color": "#c2a878", "accent_color": "#1e1e1e"},
	{"name": "Display shotgun", "archetype": "shotgun", "action": "manual", "stock": "fixed",
		"body_color": "#1b1b1d", "accent_color": "#7a3b1d"},
]

var seats: Array[Seat] = []
var tv: Television


func _ready() -> void:
	_shell()
	_seating()
	_tv_wall()
	_bar()
	_gun_display()
	_walls_and_corners()
	_lights()


func _plaster() -> Material:
	return Decor.textured("painted_plaster_wall", 2.5, Color(0.5, 0.56, 0.56))


func _walnut(tint := Color.WHITE) -> Material:
	return Decor.textured("walnut_veneer", 1.2, tint)


func _shell() -> void:
	var plaster := _plaster()
	var concrete := Decor.textured("concrete_block_wall", 2.4, Color(0.75, 0.76, 0.78))
	var walnut := _walnut()
	# partition to the range, with a doorway on each side of the fabricator
	for span in [[-10.0, -3.8], [-2.2, 2.2], [3.8, 10.0]]:
		var mid: float = (span[0] + span[1]) / 2.0
		var width: float = span[1] - span[0]
		Decor.box(self, Vector3(width, Facility.CEILING, 0.2), Vector3(mid, Facility.CEILING / 2.0, 4), concrete, true)
		# plaster on the lounge side, between the side walls
		var left := maxf(span[0], -6.0)
		var right := minf(span[1], 6.0)
		Decor.box(self, Vector3(right - left, HEIGHT, 0.02), Vector3((left + right) / 2.0, HEIGHT / 2.0, 4.11), plaster)
	for x in [-3.0, 3.0]:
		Decor.box(self, Vector3(1.6, Facility.CEILING - 2.3, 0.2), Vector3(x, (Facility.CEILING + 2.3) / 2.0, 4),
			concrete, true)
		for side in [-0.83, 0.83]:
			Decor.box(self, Vector3(0.08, 2.34, 0.26), Vector3(x + side, 1.17, 4), walnut)
		Decor.box(self, Vector3(1.74, 0.08, 0.26), Vector3(x, 2.34, 4), walnut)
	# side walls as [x, from z, to z]; the right one has the game room doorway
	for run in [[-6.0, 4.1, 13.1], [6.0, 4.1, DOOR - 1.0], [6.0, DOOR + 1.0, 13.1]]:
		var x: float = run[0]
		var length: float = run[2] - run[1]
		var z: float = (run[1] + run[2]) / 2.0
		Decor.box(self, Vector3(0.2, HEIGHT, length), Vector3(x, HEIGHT / 2.0, z), plaster, true)
		# wood panelling, rail and skirting
		var face: float = x - signf(x) * 0.115
		Decor.box(self, Vector3(0.03, 1.0, length), Vector3(face, 0.5, z), walnut)
		Decor.box(self, Vector3(0.06, 0.05, length), Vector3(face, 1.02, z), _walnut(Color(0.6, 0.6, 0.6)))
		Decor.box(self, Vector3(0.05, 0.12, length), Vector3(face, 0.06, z), Decor.flat(Color(0.05, 0.04, 0.03)))
	Decor.box(self, Vector3(0.2, HEIGHT - 2.4, 2.0), Vector3(6, (HEIGHT + 2.4) / 2.0, DOOR), plaster, true)
	for z in [DOOR - 1.03, DOOR + 1.03]:
		Decor.box(self, Vector3(0.26, 2.44, 0.08), Vector3(6, 1.22, z), walnut)
	Decor.box(self, Vector3(0.26, 0.08, 2.14), Vector3(6, 2.44, DOOR), walnut)
	Decor.box(self, Vector3(12.2, 0.15, 9), Vector3(0, HEIGHT + 0.075, 8.6),
		Decor.textured("painted_plaster_wall", 3.0, Color(0.3, 0.3, 0.32)), true)
	for z in [5.4, 7.6, 9.8, 12.0]:
		Decor.box(self, Vector3(12.0, 0.14, 0.2), Vector3(0, HEIGHT - 0.07, z), _walnut(Color(0.55, 0.5, 0.45)))

	Decor.box(self, Vector3(11.8, 0.006, 8.9), Vector3(0, 0.003, 8.55), Decor.textured("wood_floor", 2.0))
	var y := 0.008
	for layer in [[Vector2(4.4, 3.6), Color(0.75, 0.62, 0.45)], [Vector2(4.1, 3.3), Color(0.35, 0.08, 0.08)],
			[Vector2(3.3, 2.5), Color(0.75, 0.62, 0.45)], [Vector2(3.15, 2.35), Color(0.1, 0.13, 0.22)]]:
		Decor.box(self, Vector3(layer[0].x, 0.004, layer[0].y), Vector3(0, y, 10.7),
			Decor.textured("denim_fabric", 0.5, layer[1]))
		y += 0.003


func _seating() -> void:
	_couch(Vector3(0, 0, 9.4), PI, 3, 1.25)
	_couch(Vector3(-2.7, 0, 11.0), -PI / 2 - 0.3, 2, 1.1)
	_couch(Vector3(2.7, 0, 11.0), PI / 2 + 0.3, 2, 1.1)

	Decor.model(self, "modern_coffee_table_01", Vector3(0, 0.02, 10.8), PI / 2)
	Decor.blocker(self, Vector3(1.2, 0.4, 0.6), Vector3(0, 0.2, 10.8))
	Decor.model(self, "potted_plant_04", Vector3(0.35, 0.41, 10.8))
	# remote and a couple of drinks
	Decor.box(self, Vector3(0.05, 0.015, 0.18), Vector3(-0.2, 0.418, 10.72), Decor.flat(Color(0.03, 0.03, 0.03), 0.3)) \
		.rotation.y = 0.4
	for spot in [Vector3(-0.4, 0.47, 10.9), Vector3(0.05, 0.47, 10.95)]:
		Decor.cylinder(self, 0.035, 0.12, spot, Decor.flat(Color(0.55, 0.3, 0.08), 0.1, 0.4))

	for x in [-1.65, 1.65]:
		Decor.model(self, "side_table_01", Vector3(x, 0, 9.4), PI)
		Decor.blocker(self, Vector3(0.55, 0.55, 0.45), Vector3(x, 0.28, 9.4))
		Decor.cylinder(self, 0.09, 0.03, Vector3(x, 0.565, 9.4), Decor.flat(Color(0.2, 0.15, 0.08), 0.3, 0.8))
		Decor.cylinder(self, 0.015, 0.3, Vector3(x, 0.72, 9.4), Decor.flat(Color(0.2, 0.15, 0.08), 0.3, 0.8))
		Decor.cylinder(self, 0.13, 0.18, Vector3(x, 0.93, 9.4), Decor.glowing(Color(1.0, 0.82, 0.55)))


func _tv_wall() -> void:
	Decor.box(self, Vector3(11.8, HEIGHT, 0.04), Vector3(0, HEIGHT / 2.0, 13.08),
		Decor.textured("red_brick_03", 2.0, Color(0.7, 0.6, 0.55)), true)
	Decor.box(self, Vector3(2.9, 0.42, 0.42), Vector3(0, 0.27, 12.75), _walnut(), true)
	for x in [-1.35, 1.35]:
		Decor.box(self, Vector3(0.06, 0.06, 0.3), Vector3(x, 0.03, 12.75), Decor.flat(Color.BLACK))
	for x in [-0.72, 0.0, 0.72]:
		Decor.box(self, Vector3(0.68, 0.3, 0.01), Vector3(x, 0.27, 12.535), _walnut(Color(0.7, 0.7, 0.7)))
		Decor.box(self, Vector3(0.18, 0.015, 0.02), Vector3(x, 0.36, 12.525), Decor.flat(Color(0.6, 0.5, 0.3), 0.3, 0.9))
	var black := Decor.flat(Color(0.025, 0.025, 0.028), 0.45)
	Decor.box(self, Vector3(1.4, 0.1, 0.12), Vector3(0, 0.53, 12.7), black)
	# floorstanding speakers
	for x in [-2.15, 2.15]:
		Decor.box(self, Vector3(0.34, 1.15, 0.32), Vector3(x, 0.575, 12.8), black, true)
		for cone in [[0.11, 0.32], [0.11, 0.62], [0.05, 0.93]]:
			var disc := Decor.cylinder(self, cone[0], 0.02, Vector3(x, cone[1], 12.635),
				Decor.flat(Color(0.12, 0.12, 0.13), 0.3, 0.6))
			disc.rotation.x = PI / 2
	# strip lights washing the brick beside the TV
	for x in [-2.7, 2.7]:
		Decor.box(self, Vector3(0.04, 1.8, 0.03), Vector3(x, 1.65, 13.04), Decor.glowing(Color(1.0, 0.55, 0.2)))
	for x in [-4.6, 4.6]:
		Decor.model(self, "potted_plant_02", Vector3(x, 0, 12.55), PI, 1.3)
		Decor.blocker(self, Vector3(0.5, 0.9, 0.5), Vector3(x, 0.45, 12.55))

	tv = Television.new()
	tv.name = "TV"
	tv.position = Vector3(0, 1.65, 12.96)
	tv.rotation.y = PI
	add_child(tv)


func _bar() -> void:
	var walnut := _walnut()
	Decor.box(self, Vector3(0.55, 1.05, 2.4), Vector3(-4.7, 0.525, 6.4), walnut, true)
	Decor.box(self, Vector3(0.7, 0.05, 2.55), Vector3(-4.68, 1.075, 6.4), _walnut(Color(0.45, 0.4, 0.38)), true)
	for y in [1.45, 1.85]:
		Decor.box(self, Vector3(0.22, 0.03, 2.2), Vector3(-5.77, y, 6.4), walnut)
		for i in 11:
			var tint: Color = [Color(0.1, 0.3, 0.12), Color(0.5, 0.25, 0.05), Color(0.55, 0.6, 0.65)][(i * 2 + int(y > 1.6)) % 3]
			var glass := Decor.flat(tint, 0.08, 0.5)
			var at := Vector3(-5.77, y + 0.13, 5.45 + i * 0.19)
			Decor.cylinder(self, 0.04, 0.22, at, glass)
			Decor.cylinder(self, 0.014, 0.09, at + Vector3(0, 0.15, 0), glass)
	var leather := Decor.flat(Color(0.2, 0.05, 0.04), 0.5)
	var steel := Decor.flat(Color(0.55, 0.57, 0.6), 0.25, 0.9)
	for z in [5.7, 6.4, 7.1]:
		Decor.cylinder(self, 0.17, 0.08, Vector3(-4.0, 0.74, z), leather)
		Decor.cylinder(self, 0.025, 0.7, Vector3(-4.0, 0.36, z), steel)
		Decor.cylinder(self, 0.19, 0.03, Vector3(-4.0, 0.015, z), steel)
		Decor.blocker(self, Vector3(0.34, 0.78, 0.34), Vector3(-4.0, 0.39, z))
	Decor.sign(self, "THE BACKSTOP", Vector3(-5.87, 2.35, 6.4), PI / 2, Vector2(1.9, 0.35),
		Color(0.05, 0.02, 0.02), Color(1.0, 0.45, 0.2))


func _gun_display() -> void:
	Decor.box(self, Vector3(0.04, 1.5, 1.7), Vector3(5.87, 1.9, 6.6), Decor.textured("denim_fabric", 0.5,
		Color(0.16, 0.2, 0.16)))
	for edge in [[Vector3(0.07, 0.06, 1.82), Vector3(0, 0.78, 0)], [Vector3(0.07, 0.06, 1.82), Vector3(0, -0.78, 0)],
			[Vector3(0.07, 1.5, 0.06), Vector3(0, 0, 0.88)], [Vector3(0.07, 1.5, 0.06), Vector3(0, 0, -0.88)]]:
		Decor.box(self, edge[0], Vector3(5.85, 1.9, 6.6) + edge[1], _walnut())
	for i in DISPLAY_GUNS.size():
		# only the model: a display piece can't be picked up or fired
		var gun := GunBuilder.build(GunSpec.from_dict(DISPLAY_GUNS[i]))
		var model: Node3D = gun.get_node("Model")
		gun.remove_child(model)
		gun.free()
		model.position = Vector3(5.8, 2.4 - i * 0.48, 6.6)
		add_child(model)


func _walls_and_corners() -> void:
	for z in [8.7, 10.3]:
		Decor.model(self, "wooden_bookshelf_worn", Vector3(-5.6, 0, z), PI / 2)
	Decor.blocker(self, Vector3(0.6, 2.1, 3.0), Vector3(-5.6, 1.05, 9.5))
	_books()
	Decor.model(self, "ArmChair_01", Vector3(4.9, 0, 11.0), -PI / 2 - 0.4)
	Decor.blocker(self, Vector3(0.8, 0.9, 0.8), Vector3(4.9, 0.45, 11.0))
	Decor.model(self, "potted_plant_02", Vector3(5.4, 0, 4.7), -0.6, 1.2)
	Decor.model(self, "potted_plant_02", Vector3(-5.4, 0, 4.7), 0.6, 1.2)
	# posters on the range side of the room
	var posters := [["GROUP TIGHT\n\n(  o  )\n\nSHOOT OFTEN", Color(0.55, 0.12, 0.08)],
		["SIGHT PICTURE\nBREATHE\nSQUEEZE", Color(0.1, 0.18, 0.3)]]
	for i in 2:
		Decor.sign(self, posters[i][0], Vector3(-0.8 + i * 1.6, 1.75, 4.14), 0.0, Vector2(0.8, 1.1), posters[i][1])
	Decor.model(self, "wall_clock", Vector3(0, 2.6, 4.13), 0.0, 1.4)


## Rows of spines on the two bookshelves.
func _books() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 # the same shelves every time
	var spines: Array[Color] = [Color(0.35, 0.08, 0.07), Color(0.07, 0.16, 0.3), Color(0.08, 0.22, 0.12),
		Color(0.55, 0.42, 0.2), Color(0.12, 0.11, 0.1), Color(0.6, 0.55, 0.45)]
	for shelf in [8.7, 10.3]:
		for y in [0.437, 0.837, 1.237, 1.637]:
			var z: float = shelf - 0.58
			while z < shelf + 0.35:
				var thick := rng.randf_range(0.03, 0.065)
				var tall := rng.randf_range(0.2, 0.31)
				Decor.box(self, Vector3(0.2, tall, thick - 0.004), Vector3(-5.6, y + tall / 2.0, z + thick / 2.0),
					Decor.flat(spines[rng.randi() % spines.size()], 0.7))
				z += thick


## A couch at `pos` whose front faces local -Z turned by `yaw`.
func _couch(pos: Vector3, yaw: float, places: int, size: float) -> void:
	var couch := Node3D.new()
	couch.position = pos
	couch.rotation.y = yaw
	add_child(couch)
	Decor.model(couch, "sofa_02", Vector3.ZERO, PI, size)
	Decor.blocker(couch, Vector3(1.8 * size, 0.38, 0.75), Vector3(0, 0.19, 0.02))
	Decor.blocker(couch, Vector3(1.8 * size, 0.45, 0.2), Vector3(0, 0.6, 0.36))
	var spacing := 1.38 * size / places
	for i in places:
		var seat := Seat.new(Vector3(spacing - 0.04, 0.16, 0.55))
		seat.position = Vector3((i - (places - 1) / 2.0) * spacing, SEAT_HEIGHT, -0.05)
		couch.add_child(seat)
		seats.append(seat)


func _lights() -> void:
	for spot in [Vector3(-1.65, 1.2, 9.4), Vector3(1.65, 1.2, 9.4)]:
		_light(spot, 3.5, 0.5, Color(1.0, 0.75, 0.45))
	_light(Vector3(4.8, 2.6, 6.6), 2.5, 0.8, Color(1.0, 0.9, 0.75)) # on the gun display
	for x in [-2.7, 2.7]:
		_light(Vector3(x, 1.7, 12.6), 3.0, 0.7, Color(1.0, 0.55, 0.25))
	for spot in [Vector3(-3.6, 2.6, 6.4), Vector3(3.6, 2.6, 6.6), Vector3(0, 2.6, 7.0), Vector3(0, 2.6, 11.0)]:
		_light(spot, 6.0, 0.65, Color(1.0, 0.86, 0.68))
		Decor.cylinder(self, 0.12, 0.02, Vector3(spot.x, HEIGHT - 0.01, spot.z), Decor.glowing(Color(1.0, 0.92, 0.78)))


func _light(pos: Vector3, reach: float, energy: float, color: Color) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.omni_range = reach
	light.light_energy = energy
	light.light_color = color
	add_child(light)
