## The range's fit-out: ceiling steel, acoustic panels, floor markings, the
## bullet trap, distance signs and the gear behind the firing line. Looks only,
## apart from boxes placed where bullets or players should stop.
class_name RangeDecor
extends Node3D

const YELLOW := Color(0.92, 0.7, 0.08)
const RED := Color(0.55, 0.09, 0.07)


func _ready() -> void:
	_ceiling()
	_walls()
	_floor()
	_bullet_trap()
	_distance_signs()
	_firing_line_gear()


func _ceiling() -> void:
	var steel := Decor.textured("metal_plate", 1.5, Color(0.4, 0.42, 0.46))
	for i in 20:
		Decor.box(self, Vector3(31.2, 0.25, 0.18), Vector3(5.6, 4.86, 10.0 - i * 6.5), steel)
	var duct := Decor.flat(Color(0.5, 0.52, 0.55), 0.35, 0.8)
	for x in [-8.6, 9.0]:
		var run := Decor.cylinder(self, 0.3, 122.0, Vector3(x, 4.45, -51), duct)
		run.rotation.x = PI / 2
	for i in 34:
		Decor.box(self, Vector3(12.0, 0.25, 0.18), Vector3(-16.1, 4.86, 8.0 - i * 10.0), steel)


func _walls() -> void:
	var foam := Decor.textured("denim_fabric", 0.6, Color(0.3, 0.32, 0.38))
	var stripe := Decor.flat(RED, 0.7)
	# baffles that stand off both side walls of the main hall
	for i in 24:
		var z := -2.0 - i * 4.6
		for x in [-9.82, 21.02]:
			Decor.box(self, Vector3(0.12, 2.4, 2.6), Vector3(x, 2.5, z), foam, true)
	for x in [-9.885, 21.085]:
		Decor.box(self, Vector3(0.02, 0.14, 112.0), Vector3(x, 1.05, -57), stripe)
	# and along the long lane
	for i in 32:
		var z := -4.0 - i * 10.0
		for x in [-22.02, -10.18]:
			Decor.box(self, Vector3(0.12, 2.4, 4.0), Vector3(x, 2.5, z), foam, true)
	for trim in [-9.92, -0.92, 0.92]:
		Decor.box(self, Vector3(0.14, 0.06, 1.44), Vector3(trim, 2.23, -0.6) if absf(trim) < 1.0
			else Vector3(trim, 1.05, -0.6), Decor.flat(YELLOW, 0.5))
	Decor.sign(self, "1", Vector3(0, 3.1, -1.2), 0.0, Vector2(0.45, 0.45), YELLOW, Color.BLACK)


func _floor() -> void:
	var mat := Decor.textured("rubber_tiles", 1.2, Color(0.45, 0.45, 0.48))
	Decor.box(self, Vector3(12.0, 0.006, 4.4), Vector3(0, 0.003, 1.7), mat)
	var paint := Decor.flat(YELLOW, 0.6)
	Decor.box(self, Vector3(18.0, 0.004, 0.1), Vector3(0, 0.008, -1.35), paint)
	for x in [-1.9, 1.9]:
		for i in 36:
			Decor.box(self, Vector3(0.06, 0.004, 1.6), Vector3(x, 0.004, -3.0 - i * 3.0), paint)


## Steel hoods over slanted rubber slats in front of both backstops.
func _bullet_trap() -> void:
	var rubber := Decor.textured("rubber_tiles", 1.0, Color(0.28, 0.27, 0.27))
	var steel := Decor.textured("metal_plate", 1.5, Color(0.5, 0.5, 0.52))
	for trap in [[0.0, -110.6, 19.6], [-16.0, -318.0, 11.6]]:
		for i in 6:
			var slat := Decor.box(self, Vector3(trap[2], 0.9, 0.06),
				Vector3(trap[0], 0.45 + i * 0.7, trap[1]), rubber)
			slat.rotation.x = -0.45
		Decor.box(self, Vector3(trap[2], 0.6, 0.8), Vector3(trap[0], 4.6, trap[1] + 0.2), steel)


func _distance_signs() -> void:
	for d in [5, 10, 15, 25, 50, 75, 100]:
		Decor.sign(self, "%d m" % d, Vector3(-3.6, 3.7, -d), 0.0, Vector2(0.9, 0.45), YELLOW, Color.BLACK)
		Decor.box(self, Vector3(0.02, 0.8, 0.02), Vector3(-3.6, 4.4, -d), Decor.flat(Color.BLACK))


func _firing_line_gear() -> void:
	var back := 3.87 # just in front of the lounge partition, facing downrange
	Decor.sign(self, "RANGE RULES\n\nTreat every gun as loaded\nMuzzle downrange\nFinger off the trigger\nKnow your target",
		Vector3(-1.3, 1.9, back), PI, Vector2(1.3, 1.1))
	Decor.sign(self, "EYES AND EARS\nON", Vector3(1.3, 2.1, back), PI, Vector2(1.0, 0.6), YELLOW, Color.BLACK)
	Decor.sign(self, "LOUNGE", Vector3(-3.0, 2.55, back), PI, Vector2(1.2, 0.3), RED)
	Decor.sign(self, "LOUNGE", Vector3(3.0, 2.55, back), PI, Vector2(1.2, 0.3), RED)

	# ammo shelving on the right
	var steel := Decor.flat(Color(0.2, 0.22, 0.25), 0.4, 0.8)
	for x in [4.6, 6.8]:
		for z in [3.4, 3.8]:
			Decor.box(self, Vector3(0.05, 2.0, 0.05), Vector3(x, 1.0, z), steel)
	for y in [0.35, 0.9, 1.45, 2.0]:
		Decor.box(self, Vector3(2.25, 0.04, 0.5), Vector3(5.7, y, 3.6), steel)
	Decor.blocker(self, Vector3(2.3, 2.0, 0.5), Vector3(5.7, 1.0, 3.6))
	for y in [0.92, 1.47]:
		for i in 9:
			if (i + int(y > 1.0)) % 4 != 3:
				Decor.model(self, "ammo_box", Vector3(4.82 + i * 0.22, y, 3.6), PI)
	Decor.model(self, "metal_toolbox", Vector3(5.1, 0.37, 3.6), PI)
	Decor.model(self, "wooden_crate_01", Vector3(6.2, 0.37, 3.6), PI)

	# crates and barrels on the left
	Decor.model(self, "old_military_crate", Vector3(-5.4, 0.0, 3.4), PI)
	Decor.model(self, "wooden_crate_01", Vector3(-7.3, 0.0, 3.5), PI)
	Decor.model(self, "wooden_crate_01", Vector3(-7.25, 0.35, 3.52), PI + 0.15)
	Decor.model(self, "Barrel_01", Vector3(-8.4, 0.0, 3.4))
	Decor.model(self, "Barrel_01", Vector3(-9.1, 0.0, 3.2), 1.9)
	Decor.blocker(self, Vector3(5.0, 0.6, 0.7), Vector3(-7.2, 0.3, 3.45))
	Decor.model(self, "korean_fire_extinguisher_01", Vector3(4.15, 0.0, 3.7), PI)
	for x in [-6.0, 0.0, 8.0]:
		Decor.model(self, "industrial_wall_lamp", Vector3(x, 3.2, 3.9), PI)
