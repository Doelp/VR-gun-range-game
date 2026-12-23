## The game room next to the lounge: darts, arcade basketball and pinball.
## Built in code, in world coordinates; you come in from the lounge at x = 6.
class_name GameRoom
extends Node3D

const HEIGHT := 3.2
const LEFT := 6.1
const RIGHT := 13.0
const BACK := 13.1

var darts: Darts
var hoops: Hoops
var pinball: Pinball


func _ready() -> void:
	_shell()
	darts = Darts.new()
	darts.name = "Darts"
	darts.position = Vector3(RIGHT - 0.04, 0, 5.8)
	darts.rotation.y = -PI / 2
	add_child(darts)
	hoops = Hoops.new()
	hoops.name = "Hoops"
	hoops.position = Vector3(8.5, 0, 10.6)
	hoops.rotation.y = PI
	add_child(hoops)
	pinball = Pinball.new()
	pinball.name = "Pinball"
	pinball.position = Vector3(12.2, 0, 9.2)
	pinball.rotation.y = -PI / 2
	add_child(pinball)
	_poker_table(Vector3(8.3, 0, 5.9))
	_lights()


func _shell() -> void:
	var concrete := Decor.textured("concrete_block_wall", 2.4, Color(0.75, 0.76, 0.78))
	var brick := Decor.textured("red_brick_03", 2.0, Color(0.7, 0.6, 0.55))
	var width := RIGHT - LEFT
	var mid := (RIGHT + LEFT) / 2.0
	# the partition to the range carries on past the lounge's piece
	Decor.box(self, Vector3(RIGHT - 10.0 + 0.2, Facility.CEILING, 0.2),
		Vector3((RIGHT + 10.0) / 2.0 + 0.1, Facility.CEILING / 2.0, 4), concrete, true)
	Decor.box(self, Vector3(0.2, HEIGHT, BACK - 4.0), Vector3(RIGHT + 0.1, HEIGHT / 2.0, (BACK + 4.0) / 2.0), brick, true)
	Decor.box(self, Vector3(width, HEIGHT, 0.04), Vector3(mid, HEIGHT / 2.0, BACK - 0.02), brick, true)
	Decor.box(self, Vector3(width, 0.15, BACK - 4.1), Vector3(mid, HEIGHT + 0.075, (BACK + 4.1) / 2.0),
		Decor.textured("painted_plaster_wall", 3.0, Color(0.22, 0.22, 0.25)), true)
	var carpet := Decor.textured("denim_fabric", 0.8, Color(0.22, 0.14, 0.3))
	Decor.box(self, Vector3(width, 0.006, BACK - 4.1), Vector3(mid, 0.003, (BACK + 4.1) / 2.0), carpet)
	# and through the doorway to the lounge's floor boards
	Decor.box(self, Vector3(0.22, 0.006, 2.0), Vector3(5.99, 0.003, Lounge.DOOR), carpet)
	for stripe in [[1.05, Color(1.0, 0.3, 0.6)], [2.6, Color(0.2, 0.7, 1.0)]]:
		Decor.box(self, Vector3(width, 0.03, 0.02), Vector3(mid, stripe[0], 4.11), Decor.glowing(stripe[1]))
		Decor.box(self, Vector3(width, 0.03, 0.02), Vector3(mid, stripe[0], BACK - 0.05), Decor.glowing(stripe[1]))
	Decor.sign(self, "GAME ROOM", Vector3(5.86, 2.55, 9.5), -PI / 2, Vector2(1.3, 0.3),
		Color(0.03, 0.02, 0.08), Color(0.35, 0.85, 1.0))


## Only for looks: an oval felt table with chairs, cards and chips.
func _poker_table(at: Vector3) -> void:
	var table := Node3D.new()
	table.name = "PokerTable"
	table.position = at
	add_child(table)
	var wood := Decor.textured("walnut_veneer", 1.2)
	var leather := Decor.flat(Color(0.09, 0.04, 0.03), 0.45)
	for layer in [[0.62, 0.06, 0.74, wood], [0.61, 0.05, 0.775, leather],
			[0.52, 0.012, 0.797, Decor.flat(Color(0.02, 0.22, 0.09), 0.95)]]:
		Decor.cylinder(table, layer[0], layer[1], Vector3(0, layer[2], 0), layer[3]).scale.x = 1.6
	Decor.cylinder(table, 0.12, 0.7, Vector3(0, 0.35, 0), wood)
	Decor.cylinder(table, 0.42, 0.04, Vector3(0, 0.02, 0), wood).scale.x = 1.4
	Decor.blocker(table, Vector3(1.9, 0.8, 1.2), Vector3(0, 0.4, 0))

	var white := Decor.flat(Color(0.9, 0.9, 0.86), 0.6)
	var back := Decor.flat(Color(0.45, 0.04, 0.05), 0.6)
	# the flop, turn and river
	var faces := ["A\u2660", "K\u2665", "Q\u2663", "J\u2666", "10\u2660"]
	for i in faces.size():
		var x := (i - 2) * 0.075
		Decor.box(table, Vector3(0.063, 0.001, 0.088), Vector3(x, 0.804, 0), white)
		var label := Label3D.new()
		label.text = faces[i]
		label.font_size = 48
		label.pixel_size = 0.0006
		label.outline_size = 0
		label.modulate = Color(0.75, 0.05, 0.05) if i % 2 == 1 else Color(0.05, 0.05, 0.05)
		label.position = Vector3(x, 0.806, 0)
		label.rotation.x = -PI / 2
		table.add_child(label)
	var chips := [Color(0.7, 0.05, 0.05), Color(0.05, 0.15, 0.6), Color(0.02, 0.02, 0.02), Color(0.85, 0.85, 0.85)]
	for place in [Vector3(-0.5, 0, -0.33), Vector3(0.5, 0, -0.33), Vector3(-0.5, 0, 0.33), Vector3(0.5, 0, 0.33),
			Vector3(0, 0, -0.18)]:
		for stack in 3:
			var tall := 0.012 + 0.008 * ((stack + int(place.x * 4)) % 3 + 1)
			Decor.cylinder(table, 0.02, tall, place + Vector3((stack - 1) * 0.045, 0.803 + tall / 2.0, 0),
				Decor.flat(chips[(stack + int(place.z * 10) + 8) % chips.size()], 0.4))
		if absf(place.x) > 0.1:
			for card in 2:
				Decor.box(table, Vector3(0.063, 0.001, 0.088), place * Vector3(1.0, 0, 0.6) +
					Vector3(card * 0.03, 0.804 + card * 0.001, 0), back).rotation.y = card * 0.25

	for seat in [[Vector3(-0.55, 0, -0.85), 0.0], [Vector3(0.55, 0, -0.85), 0.0], [Vector3(-0.55, 0, 0.85), PI],
			[Vector3(0.55, 0, 0.85), PI], [Vector3(-1.25, 0, 0), PI / 2], [Vector3(1.25, 0, 0), -PI / 2]]:
		_chair(table, seat[0], seat[1], wood, leather)


## A chair facing local +Z turned by `yaw`.
func _chair(parent: Node, pos: Vector3, yaw: float, wood: Material, leather: Material) -> void:
	var chair := Node3D.new()
	chair.position = pos
	chair.rotation.y = yaw
	parent.add_child(chair)
	for x in [-0.18, 0.18]:
		for z in [-0.18, 0.18]:
			Decor.box(chair, Vector3(0.04, 0.45, 0.04), Vector3(x, 0.225, z), wood)
		Decor.box(chair, Vector3(0.04, 0.5, 0.04), Vector3(x, 0.71, -0.18), wood)
	Decor.box(chair, Vector3(0.44, 0.07, 0.44), Vector3(0, 0.485, 0), leather)
	Decor.box(chair, Vector3(0.4, 0.26, 0.05), Vector3(0, 0.82, -0.18), leather)
	Decor.blocker(chair, Vector3(0.44, 0.95, 0.44), Vector3(0, 0.475, 0))


func _lights() -> void:
	for spot in [Vector3(8.0, 2.9, 6.0), Vector3(11.2, 2.9, 5.8), Vector3(8.2, 2.9, 9.6), Vector3(11.0, 2.9, 9.4),
			Vector3(8.5, 2.9, 12.3), Vector3(11.5, 2.9, 12.0)]:
		var light := OmniLight3D.new()
		light.position = spot
		light.omni_range = 5.0
		light.light_energy = 0.65
		light.light_color = Color(1.0, 0.9, 0.82)
		add_child(light)
		Decor.cylinder(self, 0.12, 0.02, Vector3(spot.x, HEIGHT - 0.01, spot.z), Decor.glowing(Color(1.0, 0.92, 0.82)))
