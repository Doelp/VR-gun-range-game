## The firing line: numbered booths side by side, and an unseen barrier that
## keeps players behind it while bullets and thrown things pass. Guns and
## magazines that end up downrange come back to the nearest bench.
class_name FiringLine
extends Node3D

## Physics layer 4: players (and their teleport) collide with it, shots don't.
const BARRIER_LAYER := 1 << 3
const Z := -1.2
## Booth centres, lane 1 to 5. Lane 3 is the one built into the range scene,
## lane 2 looks at the cans and lane 4 at the plate rack.
const BOOTHS := [-6.5, -3.2, 0.0, 3.5, 6.5]
const SCENE_BOOTH := 2
## Booths with their own paper target, and where it starts (metres).
const PAPER := {0: 7.0, 4: 20.0}
const MIN_DISTANCE := 5.0
const MAX_DISTANCE := 50.0
const DISTANCE_STEP := 5.0
const RETURN_AFTER := 2.0
const BENCH_Y := 1.03
const MAGAZINES := 3
## The gun each booth keeps. Lane 3 has the range scene's own pistol.
const GUNS := {
	0: {"name": "Booth pistol", "archetype": "pistol", "body_color": "#222226", "accent_color": "#8a8f96"},
	1: {"name": "Booth SMG", "archetype": "smg", "fire_mode": "auto", "stock": "skeleton",
		"suppressor": true, "body_color": "#2a2c30", "accent_color": "#c2a878"},
	3: {"name": "Booth rifle", "archetype": "rifle", "stock": "fixed", "sight": "red_dot", "foregrip": true,
		"body_color": "#33382c", "accent_color": "#1c1c1e"},
	4: {"name": "Booth marksman", "archetype": "sniper", "action": "manual", "stock": "fixed", "sight": "scope",
		"body_color": "#2b2b2e", "accent_color": "#6b4a2b"},
}

## Lane index to its paper target.
var targets := {}
## Lane index to its guns and magazines, each with where it belongs.
var kits := {}

var _readouts := {}
var _strays := {}
var _homes := {}


func _ready() -> void:
	_barrier()
	for i in BOOTHS.size():
		_booth(i)
	_rails()
	for lane in GUNS:
		_stock(lane)
	_adopt_scene_pistol.call_deferred()


func set_distance(lane: int, metres: float) -> void:
	var target: RangeTarget = targets[lane]
	target.position.z = -clampf(metres, MIN_DISTANCE, MAX_DISTANCE)
	target.reset()
	_readouts[lane].text = "%d m" % roundi(-target.position.z)


func distance(lane: int) -> float:
	return -(targets[lane] as Node3D).position.z


## Where something lost downrange at `x` is put back.
static func bench_spot(x: float) -> Vector3:
	if x < -10.0:
		return Vector3(RangeDirector.LONG_LANE_X, BENCH_Y, -0.8)
	var best: float = BOOTHS[0]
	for booth in BOOTHS:
		if absf(booth - x) < absf(best - x):
			best = booth
	return Vector3(best + 0.35, BENCH_Y, -0.8)


static func is_downrange(at: Vector3) -> bool:
	return at.z < Z - 0.15 and at.x < 13.0


## Put a booth's guns and magazines back and fill the magazines. Anything in a
## hand stays there.
func restock(lane: int) -> void:
	for entry in kits.get(lane, []):
		var item: XRToolsPickable = entry.item
		var gun := item as Weapon
		if gun and not gun.is_picked_up():
			gun.eject_magazine()
	for entry in kits.get(lane, []):
		var item: XRToolsPickable = entry.item
		if item.is_picked_up():
			continue
		if item is Magazine:
			item.rounds = item.capacity
		_place(item, entry.home, item is Weapon)


func home_of(item: XRToolsPickable) -> Transform3D:
	return _homes.get(item.get_instance_id(), Transform3D(Basis(), bench_spot(item.global_position.x)))


func _register(lane: int, item: XRToolsPickable, home: Transform3D) -> void:
	kits.get_or_add(lane, []).append({"item": item, "home": home})
	_homes[item.get_instance_id()] = home


## The gun on a cradle above the bench, its magazines laid out in front.
func _stock(lane: int) -> void:
	var x: float = BOOTHS[lane]
	var spec := GunSpec.from_dict(GUNS[lane])
	var gun := GunBuilder.build(spec)
	# side on: the barrel points along -x
	var rear := 0.04 if spec.archetype == "pistol" else (0.42 if spec.stock != "none" else 0.12)
	var middle := ((gun.get_node("Muzzle") as Node3D).position.z + rear) / 2.0
	var home := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x - middle, 1.07, -0.93))
	gun.freeze = true
	gun.release_mode = XRToolsPickable.ReleaseMode.UNFROZEN
	gun.transform = home
	add_child(gun)
	_register(lane, gun, home)
	var wood := Decor.textured("walnut_veneer", 1.0, Color(0.6, 0.6, 0.6))
	for z in [-0.12, 0.03] if spec.archetype == "pistol" else [-0.3, 0.2]:
		var at := home * Vector3(0, 0, z)
		Decor.box(self, Vector3(0.03, at.y - 0.945, 0.07), Vector3(at.x, (at.y - 0.015 + 0.93) / 2.0, at.z), wood)
	for i in MAGAZINES:
		var mag := GunBuilder.build_magazine(spec)
		# lying flat on the bench
		var spot := Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x - 0.4 + i * 0.3, 0.95, -0.68))
		mag.transform = spot
		add_child(mag)
		_register(lane, mag, spot)
	_restock_button(lane)


func _adopt_scene_pistol() -> void:
	var scene := get_parent().get_parent()
	for n in ["Pistol", "Magazine1", "Magazine2"]:
		var item := scene.get_node_or_null(n) as XRToolsPickable
		if item:
			_register(SCENE_BOOTH, item, item.global_transform)
	if kits.has(SCENE_BOOTH):
		_restock_button(SCENE_BOOTH)


func _restock_button(lane: int) -> void:
	var button := ArcadeButton.new("RESTOCK", Vector2(0.24, 0.09), Color(0.1, 0.4, 0.15))
	button.name = "Restock%d" % (lane + 1)
	# on the left wall of the booth
	button.position = Vector3(BOOTHS[lane] - 0.83, 1.3, -0.45)
	button.rotation.y = PI / 2
	button.pressed.connect(restock.bind(lane))
	add_child(button)


func _place(item: XRToolsPickable, home: Transform3D, hold: bool) -> void:
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.freeze = hold
	PhysicsServer3D.body_set_state(item.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, home)
	item.global_transform = home
	item.sleeping = false


func _physics_process(delta: float) -> void:
	for node in get_tree().get_nodes_in_group("weapons") + get_tree().get_nodes_in_group("magazines"):
		var item := node as XRToolsPickable
		if item.is_picked_up() or not is_downrange(item.global_position):
			_strays.erase(item.get_instance_id())
			continue
		var id := item.get_instance_id()
		_strays[id] = _strays.get(id, 0.0) + delta
		if _strays[id] >= RETURN_AFTER:
			_strays.erase(id)
			_return(item)


func _return(item: XRToolsPickable) -> void:
	_place(item, home_of(item), item is Weapon and _homes.has(item.get_instance_id()))


## Full height, so a teleport can't arc over it, and around the shoot house
## too, whose walls are low enough to teleport across.
func _barrier() -> void:
	for run in [[Vector2(-22.2, Z), Vector2(13.0, Z)], [Vector2(13.0, -14.0), Vector2(13.0, Z)],
			[Vector2(13.0, -14.0), Vector2(21.2, -14.0)]]:
		var along: Vector2 = run[1] - run[0]
		var mid: Vector2 = (run[0] + run[1]) / 2.0
		var body := Decor.blocker(self, Vector3(along.length(), Facility.CEILING, 0.06),
			Vector3(mid.x, Facility.CEILING / 2.0, mid.y))
		body.collision_layer = BARRIER_LAYER
		body.collision_mask = 0
		body.rotation.y = -along.angle()


func _booth(lane: int) -> void:
	var x: float = BOOTHS[lane]
	var yellow := Decor.flat(RangeDecor.YELLOW, 0.5)
	Decor.sign(self, str(lane + 1), Vector3(x, 3.1, Z), 0.0, Vector2(0.45, 0.45), RangeDecor.YELLOW, Color.BLACK)
	for side in [-0.92, 0.92]:
		Decor.box(self, Vector3(0.14, 0.06, 1.44), Vector3(x + side, 2.23, -0.6), yellow)
	if lane != SCENE_BOOTH:
		var concrete := Decor.textured("concrete_block_wall", 2.4, Facility.WALL)
		Decor.box(self, Vector3(1.6, 0.06, 0.6), Vector3(x, 0.9, -0.85), Decor.textured("walnut_veneer", 1.0), true)
		Decor.box(self, Vector3(1.4, 0.87, 0.4), Vector3(x, 0.435, -0.85), concrete)
		for side in [-0.9, 0.9]:
			Decor.box(self, Vector3(0.1, 2.2, 1.4), Vector3(x + side, 1.1, -0.6), concrete, true)
	if PAPER.has(lane):
		_paper(lane, x)


## A target on its own carrier, with buttons on the booth wall to move it.
func _paper(lane: int, x: float) -> void:
	var target: RangeTarget = RangeDirector.TARGET_SCENE.instantiate()
	target.position = Vector3(x, 1.45, -5)
	add_child(target)
	targets[lane] = target
	var wall := x + 0.83
	var readout := Label3D.new()
	readout.font_size = 64
	readout.pixel_size = 0.001
	readout.outline_size = 10
	readout.position = Vector3(wall, 1.52, -0.45)
	readout.rotation.y = -PI / 2
	add_child(readout)
	_readouts[lane] = readout
	for spec in [["FARTHER", 1.36, DISTANCE_STEP], ["NEARER", 1.24, -DISTANCE_STEP]]:
		var button := ArcadeButton.new(spec[0], Vector2(0.24, 0.09), Color(0.1, 0.25, 0.5))
		button.name = "%s%d" % [spec[0].capitalize(), lane + 1]
		button.position = Vector3(wall, spec[1], -0.45)
		button.rotation.y = -PI / 2
		var step: float = spec[2]
		# from 7 m the steps go to 10, 15... and back down to 5
		button.pressed.connect(func():
			var next := snappedf(distance(lane) + step, DISTANCE_STEP)
			set_distance(lane, next))
		add_child(button)
	set_distance(lane, PAPER[lane])


## Waist-high rails between the booths, to show where the line is.
func _rails() -> void:
	var steel := Decor.textured("metal_plate", 1.5, Color(0.45, 0.46, 0.5))
	var edges := [-22.1, RangeDirector.LONG_LANE_X - 0.85, RangeDirector.LONG_LANE_X + 0.85]
	for booth in BOOTHS:
		edges.append_array([booth - 0.85, booth + 0.85])
	edges.append(13.0)
	for i in range(0, edges.size(), 2):
		var width: float = edges[i + 1] - edges[i]
		var mid: float = (edges[i] + edges[i + 1]) / 2.0
		Decor.box(self, Vector3(width, 0.07, 0.07), Vector3(mid, 1.0, Z), steel)
		for n in int(width / 1.6) + 1:
			Decor.box(self, Vector3(0.06, 1.0, 0.06), Vector3(edges[i] + 0.05 + n * 1.6, 0.5, Z), steel)
