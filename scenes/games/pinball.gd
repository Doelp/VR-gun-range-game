## The pinball cabinet. Stand at its near end (local +Z) with empty hands: each
## trigger works its flipper. With a ball waiting, hold a trigger to pull the
## plunger and let go to launch. With no game on, a trigger starts one.
class_name Pinball
extends Node3D

const HEIGHT := 0.98
const TILT := deg_to_rad(6.5)
const SOUNDS := {
	"bumper": preload("res://assets/audio/bumper.wav"),
	"target": preload("res://assets/audio/steel_ding.wav"),
	"flipper": preload("res://assets/audio/flipper.wav"),
	"drain": preload("res://assets/audio/buzzer.wav"),
}

var sim := PinballSim.new()

var _table: Node3D
var _ball: Node3D
var _plunger: Node3D
var _flippers: Array[Node3D] = []
var _targets: Array[Node3D] = []
var _label: Label3D
var _was_held := [true, true]
var _was_playing := false


func _ready() -> void:
	_cabinet()
	_playfield()
	sim.event.connect(_on_event)
	_refresh()


## Is a head at `local` (cabinet coordinates) where a player would stand?
static func is_at_table(local: Vector3) -> bool:
	return absf(local.x) < 0.55 and local.z > 0.4 and local.z < 1.4


## Act on the two triggers (left, right).
func control(left: bool, right: bool) -> void:
	var held := [left, right]
	if not sim.playing():
		# a fresh pull, not one still held from the last ball
		if (left and not _was_held[0]) or (right and not _was_held[1]):
			sim.start()
			_was_held = [true, true]
			sim.set_plunger(false)
			return
	else:
		for side in 2:
			sim.set_flipper(side, held[side])
		if sim.in_lane:
			if (left and not _was_held[0]) or (right and not _was_held[1]):
				sim.set_plunger(true)
			elif not left and not right:
				sim.set_plunger(false)
	_was_held = held


func _physics_process(delta: float) -> void:
	var held := _triggers()
	control(held[0], held[1])
	sim.advance(delta)
	show_state()


## Move the ball, flippers, targets and score to match the simulation.
func show_state() -> void:
	_ball.visible = sim.playing()
	_ball.position = _on_table(sim.position, PinballSim.BALL)
	_plunger.position = _on_table(Vector2(PinballSim.LANE_X, 0.53 + sim.charge * 0.05), 0.012)
	for side in 2:
		var tip := sim.flipper_tip(side) - PinballSim.flipper_pivot(side)
		_flippers[side].rotation.y = atan2(-tip.y, tip.x)
	for i in _targets.size():
		_targets[i].visible = sim.targets[i]
	if sim.playing() or _was_playing:
		_refresh()
	if _was_playing and not sim.playing():
		Scores.submit("pinball", sim.score)
		_refresh()
	_was_playing = sim.playing()


## Which triggers are pulled by an empty hand of a player at the table.
func _triggers() -> Array:
	var held := [false, false]
	var rig := get_tree().get_first_node_in_group("player_rig") as Node3D
	if rig == null:
		return held
	var camera := rig.get_node_or_null("XRCamera3D") as Node3D
	if camera == null or not is_at_table(to_local(camera.global_position)):
		return held
	for side in 2:
		var hand := rig.get_node_or_null(["LeftHand", "RightHand"][side]) as XRController3D
		if hand == null:
			continue
		var pickup := XRToolsFunctionPickup.find_instance(hand)
		if pickup and is_instance_valid(pickup.picked_up_object):
			continue
		held[side] = hand.is_button_pressed("trigger_click")
	return held


func _on_event(kind: String) -> void:
	Effects.play_at(self, SOUNDS[kind], _table.to_global(_on_table(sim.position, 0.0)), -6.0)


func _refresh() -> void:
	if sim.playing():
		_label.text = "%d\nball %d of %d" % [sim.score,
			PinballSim.BALLS_PER_GAME - sim.balls_left + 1, PinballSim.BALLS_PER_GAME]
	else:
		_label.text = "%d\nBEST %d\npull a trigger" % [sim.score, Scores.best("pinball")]


func _on_table(at: Vector2, up: float) -> Vector3:
	return Vector3(at.x, up, at.y)


func _cabinet() -> void:
	var paint := Decor.flat(Color(0.12, 0.03, 0.2), 0.3, 0.3)
	var steel := Decor.flat(Color(0.55, 0.57, 0.6), 0.25, 0.9)
	for x in [-0.29, 0.29]:
		for z in [-0.52, 0.52]:
			Decor.box(self, Vector3(0.06, HEIGHT - 0.12, 0.06), Vector3(x, (HEIGHT - 0.12) / 2.0, z), steel)
	var body := Decor.box(self, Vector3(0.64, 0.16, 1.18), Vector3(0, HEIGHT - 0.115, 0), paint, true)
	body.rotation.x = TILT
	# the backbox stands at the far end
	Decor.box(self, Vector3(0.66, 0.6, 0.14), Vector3(0, HEIGHT + 0.4, -0.66), paint, true)
	Decor.box(self, Vector3(0.6, 0.54, 0.01), Vector3(0, HEIGHT + 0.4, -0.585),
		Decor.flat(Color(0.015, 0.01, 0.04), 0.9))
	var title := Label3D.new()
	title.text = "COMET ALLEY"
	title.font_size = 64
	title.pixel_size = 0.0012
	title.modulate = Color(1.0, 0.7, 0.2)
	title.position = Vector3(0, HEIGHT + 0.6, -0.577)
	add_child(title)
	_label = Label3D.new()
	_label.font_size = 56
	_label.pixel_size = 0.0012
	_label.position = Vector3(0, HEIGHT + 0.34, -0.577)
	add_child(_label)


func _playfield() -> void:
	_table = Node3D.new()
	_table.position.y = HEIGHT
	_table.rotation.x = TILT
	add_child(_table)
	Decor.box(_table, Vector3(0.58, 0.01, 1.12), Vector3(0, -0.005, 0), Decor.flat(Color(0.02, 0.04, 0.12), 0.7))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 # the same stars every time
	for i in 70:
		var star := Vector2(rng.randf_range(-0.27, 0.22), rng.randf_range(-0.53, 0.53))
		Decor.cylinder(_table, rng.randf_range(0.001, 0.003), 0.0006, _on_table(star, 0.0004),
			Decor.glowing(Color(0.7, 0.8, 1.0)))
	var rail := Decor.flat(Color(0.75, 0.76, 0.8), 0.2, 0.9)
	var rubber := Decor.glowing(Color(1.0, 0.25, 0.35))
	for wall in PinballSim.WALLS:
		_bar(wall[0], wall[1], 0.006, 0.035, rail)
	for sling in PinballSim.SLINGS:
		_bar(sling[0], sling[1], 0.012, 0.025, rubber)
	for bumper in PinballSim.BUMPERS:
		Decor.cylinder(_table, PinballSim.BUMPER_RADIUS, 0.03, _on_table(bumper, 0.015),
			Decor.flat(Color(0.8, 0.82, 0.85), 0.2, 0.8))
		Decor.cylinder(_table, PinballSim.BUMPER_RADIUS * 0.8, 0.008, _on_table(bumper, 0.034),
			Decor.glowing(Color(1.0, 0.55, 0.1)))
	for target in PinballSim.TARGETS:
		_targets.append(Decor.cylinder(_table, PinballSim.TARGET_RADIUS, 0.03, _on_table(target, 0.015),
			Decor.glowing(Color(0.2, 0.9, 0.5))))
	for side in 2:
		var pivot := Node3D.new()
		pivot.position = _on_table(PinballSim.flipper_pivot(side), 0.014)
		_table.add_child(pivot)
		Decor.box(pivot, Vector3(PinballSim.FLIPPER_LENGTH, 0.02, PinballSim.FLIPPER_RADIUS * 2.0),
			Vector3(PinballSim.FLIPPER_LENGTH / 2.0, 0, 0), Decor.flat(Color(0.95, 0.85, 0.2), 0.35))
		_flippers.append(pivot)
	_plunger = Decor.box(_table, Vector3(0.026, 0.024, 0.03), Vector3.ZERO, rail)
	var mesh := SphereMesh.new()
	mesh.radius = PinballSim.BALL
	mesh.height = PinballSim.BALL * 2.0
	# bright rather than chrome: with little to reflect, chrome looks black
	mesh.material = Decor.glowing(Color(0.92, 0.95, 1.0))
	var ball := MeshInstance3D.new()
	ball.mesh = mesh
	_table.add_child(ball)
	_ball = ball
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.45, 0)
	light.omni_range = 1.2
	light.light_energy = 0.5
	light.light_specular = 0.0
	_table.add_child(light)


func _bar(from: Vector2, to: Vector2, thick: float, tall: float, material: Material) -> void:
	var along := to - from
	var mid := (from + to) / 2.0
	var bar := Decor.box(_table, Vector3(along.length() + thick, tall, thick), _on_table(mid, tall / 2.0), material)
	bar.rotation.y = -along.angle()
