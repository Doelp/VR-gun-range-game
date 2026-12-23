## A video tour of the place (no headset needed), with the games playing
## themselves. Record it with Godot's movie writer, then convert:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --xr-mode off --rendering-driver vulkan \
##       --resolution 1280x720 --fixed-fps 30 --write-movie /abs/tour.avi res://tools/tour.tscn
##   ffmpeg -i tour.avi -c:v libx264 -crf 24 -pix_fmt yuv420p -c:a aac tour.mp4
extends Node

## Shots as [seconds, camera from, to, looking at from, to, caption].
const SHOTS := [
	[5.0, Vector3(3.5, 1.9, 2.8), Vector3(0.5, 1.7, 1.4), Vector3(-1, 1.4, -6), Vector3(0, 1.2, -8), "The range"],
	[4.0, Vector3(-16, 1.7, 2.5), Vector3(-16, 1.7, -8), Vector3(-16, 1.4, -40), Vector3(-16, 1.4, -60), "Long lane"],
	[4.0, Vector3(17, 3.4, 3.4), Vector3(17, 4.4, 0.0), Vector3(17, 0.8, -5), Vector3(17, 0.5, -9), "Shoot house"],
	[4.0, Vector3(3.6, 1.8, 2.3), Vector3(-1.8, 1.8, 2.3), Vector3(1, 1.3, 4), Vector3(-1, 1.3, 1), "Fabricator and lounge doors"],
	[6.0, Vector3(3.2, 2.0, 5.0), Vector3(1.2, 1.7, 7.6), Vector3(-2, 1.0, 10), Vector3(0, 1.2, 12.9), "Lounge"],
	[4.0, Vector3(-1.8, 1.8, 8.6), Vector3(-2.2, 1.8, 7.6), Vector3(-5.5, 1.2, 6.2), Vector3(-5.5, 1.3, 7.5), "The bar"],
	[4.0, Vector3(1.5, 1.7, 9.5), Vector3(5.2, 1.7, 9.5), Vector3(7, 1.4, 9.5), Vector3(12, 1.2, 9.0), "Game room"],
	[7.0, Vector3(10.2, 1.75, 6.3), Vector3(10.4, 1.75, 6.0), Vector3(13, 1.6, 5.8), Vector3(13, 1.65, 5.8), "501 darts"],
	[9.0, Vector3(9.3, 2.1, 9.4), Vector3(8.7, 1.85, 9.8), Vector3(8.5, 1.6, 12.5), Vector3(8.5, 1.8, 12.5), "Hoop Rush"],
	[9.0, Vector3(11.3, 1.85, 9.2), Vector3(11.55, 1.65, 9.2), Vector3(12.4, 0.95, 9.2), Vector3(12.5, 0.95, 9.2), "Comet Alley pinball"],
	[5.0, Vector3(10.3, 2.2, 8.2), Vector3(9.8, 1.8, 6.8), Vector3(8.2, 0.7, 5.8), Vector3(8.2, 0.8, 5.9), "Poker table"],
]
const DARTS_SHOT := 7
const HOOPS_SHOT := 8
const PINBALL_SHOT := 9

var _range: Node3D
var _camera := Camera3D.new()
var _caption := Label.new()
var _shot := 0
var _time := 0.0
var _done := {}
var _pull := 0.0


func _ready() -> void:
	Scores.path = "user://tour_arcade.cfg"
	_range = load("res://scenes/range/range.tscn").instantiate()
	_range.get_node("StartXR").free()
	add_child(_range)
	_range.add_child(_camera)
	_camera.fov = 78
	_camera.current = true
	_caption.position = Vector2(40, 640)
	_caption.add_theme_font_size_override("font_size", 34)
	_caption.add_theme_constant_override("outline_size", 10)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_caption)
	# the tour works the table itself
	_range.get_node("GameRoom").pinball.set_physics_process(false)


func _physics_process(delta: float) -> void:
	var shot: Array = SHOTS[_shot]
	var along := smoothstep(0.0, 1.0, _time / shot[0])
	_camera.look_at_from_position(shot[1].lerp(shot[2], along), shot[3].lerp(shot[4], along))
	_caption.text = shot[5]
	var room: GameRoom = _range.get_node("GameRoom")
	match _shot:
		DARTS_SHOT:
			_darts(room.darts)
		HOOPS_SHOT:
			_hoops(room.hoops)
		PINBALL_SHOT:
			_pinball(room.pinball, delta)
	_time += delta
	if _time >= shot[0]:
		_time = 0.0
		_done.clear()
		_shot += 1
		if _shot == SHOTS.size():
			get_tree().quit()
			set_physics_process(false)


## True the first time the shot's clock passes `at`.
func _once(key: String, at: float) -> bool:
	if _time < at or _done.has(key):
		return false
	_done[key] = true
	return true


func _darts(darts: Darts) -> void:
	# triple 20, the bull and double 16, as offsets on the face
	var aims := [Vector2(0.0, 0.103), Vector2.ZERO, Vector2(-0.098, -0.135)]
	for i in 3:
		if _once("dart%d" % i, 1.2 + i * 1.3):
			var from := Vector3(0.1, 1.6, Darts.THROW_DISTANCE - 0.3)
			var aim: Vector2 = aims[i] * Darts.SCALE
			var to := Vector3(aim.x, Darts.HEIGHT + aim.y, 0.06)
			var flight := (from.z - to.z) / 6.0
			var speed := (to - from) / flight
			speed.y += 0.5 * Dart.GRAVITY * flight
			var dart := darts.darts[i]
			dart.global_position = darts.to_global(from)
			dart.throw(darts.global_basis * speed)


func _hoops(hoops: Hoops) -> void:
	if _once("start", 0.3):
		hoops.start()
	for i in 5:
		if _once("shot%d" % i, 1.0 + i * 1.5):
			var ball := hoops.balls[i % hoops.balls.size()]
			var from := Vector3((i % 3 - 1) * 0.2, 1.6, -0.1)
			# a lofted shot through the middle of the rim
			var flight := 0.85
			var speed := (Hoops.HOOP - from) / flight
			speed.y += 0.5 * 9.8 * flight
			ball.global_position = hoops.to_global(from)
			ball.linear_velocity = hoops.global_basis * speed
			ball.angular_velocity = hoops.global_basis * Vector3(6, 0, 0)
			hoops._last[ball] = from


func _pinball(table: Pinball, delta: float) -> void:
	var sim := table.sim
	if _once("start", 0.2):
		sim.start()
	if sim.playing() and sim.in_lane:
		_pull += delta
		sim.set_plunger(_pull < 0.6)
		if _pull >= 0.6:
			_pull = 0.0
	for side in 2:
		# flip when the ball comes down onto this side
		var pivot := PinballSim.flipper_pivot(side)
		var near := absf(sim.position.x - pivot.x) < 0.11 and sim.position.y > 0.34 and sim.position.y < 0.47
		sim.set_flipper(side, near and sim.velocity.y > 0.0)
	sim.advance(delta)
	table.show_state()
