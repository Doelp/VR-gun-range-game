## An arcade basketball machine: a sloped cage that rolls the balls back to
## you, a hoop, a clock and a start button. You stand at local +Z and shoot
## toward -Z.
class_name Hoops
extends Node3D

const BALLS := 3
const BALL_RADIUS := 0.085
const HOOP := Vector3(0, 2.02, -1.93)
const HOOP_RADIUS := 0.17
const WIDTH := 1.1
const LENGTH := 2.2
const LOW := 0.85
const HIGH := 1.2
const BOUNCE := preload("res://assets/audio/ball_bounce.wav")
const SWISH := preload("res://assets/audio/swish.wav")
const BUZZER := preload("res://assets/audio/buzzer.wav")

var rules := HoopRules.new()
var balls: Array[XRToolsPickable] = []

var _label: Label3D
var _last := {}
var _lost := {}


func _ready() -> void:
	_cage()
	_hoop()
	_label = Label3D.new()
	_label.position = Vector3(0, 2.72, -2.1)
	_label.font_size = 72
	_label.pixel_size = 0.0022
	_label.outline_size = 12
	add_child(_label)
	var button := ArcadeButton.new("START")
	button.position = Vector3(WIDTH / 2.0 + 0.14, 1.15, 0.0)
	button.pressed.connect(start)
	add_child(button)
	for i in BALLS:
		_add_ball(i)
	_refresh()


func start() -> void:
	rules.start()
	for i in balls.size():
		if not balls[i].is_picked_up():
			_reset_ball(i)
	_refresh()


func ball_home(i: int) -> Vector3:
	return Vector3((i - (BALLS - 1) / 2.0) * 0.28, LOW + BALL_RADIUS + 0.05, -0.16)


func _physics_process(delta: float) -> void:
	if rules.tick(delta):
		Scores.submit("hoops", rules.score)
		Effects.play_at(self, BUZZER, to_global(HOOP))
		_refresh()
	elif rules.running():
		_refresh()
	for i in balls.size():
		var ball := balls[i]
		var at := to_local(ball.global_position)
		if ball.is_picked_up():
			_lost[ball] = 0.0
		else:
			if HoopRules.went_through(_last[ball], at, HOOP, HOOP_RADIUS):
				rules.basket()
				Effects.play_at(self, SWISH, to_global(HOOP))
				_refresh()
			# a ball thrown out of the machine comes back after a moment
			var inside := absf(at.x) < WIDTH / 2.0 + 0.1 and at.z < 0.15 and at.z > -LENGTH - 0.1 and at.y > 0.5
			_lost[ball] = 0.0 if inside else _lost[ball] + delta
			if _lost[ball] > 3.0:
				_reset_ball(i)
				at = to_local(ball.global_position)
		_last[ball] = at


func _reset_ball(i: int) -> void:
	var ball := balls[i]
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.global_position = to_global(ball_home(i))
	ball.reset_physics_interpolation()
	_last[ball] = ball_home(i)
	_lost[ball] = 0.0


func _refresh() -> void:
	if rules.running():
		_label.text = "%d\n%d s" % [rules.score, ceili(rules.time_left)]
	else:
		_label.text = "SCORE %d\nBEST %d" % [rules.score, Scores.best("hoops")]


func _add_ball(i: int) -> void:
	var ball := XRToolsPickable.new()
	ball.name = "Ball%d" % i
	ball.collision_layer = 4
	ball.collision_mask = 1 | 2 | 4
	ball.mass = 0.3
	ball.continuous_cd = true
	ball.contact_monitor = true
	ball.max_contacts_reported = 2
	var physics := PhysicsMaterial.new()
	physics.bounce = 0.6
	physics.friction = 0.6
	ball.physics_material_override = physics
	var shape := SphereShape3D.new()
	shape.radius = BALL_RADIUS
	var cs := CollisionShape3D.new()
	cs.shape = shape
	ball.add_child(cs)
	var mesh := SphereMesh.new()
	mesh.radius = BALL_RADIUS
	mesh.height = BALL_RADIUS * 2.0
	mesh.material = Decor.flat(Color(0.85, 0.35, 0.05), 0.75)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	ball.add_child(mi)
	# seams
	for turn in [Vector3.ZERO, Vector3(PI / 2, 0, 0), Vector3(0, 0, PI / 2)]:
		var seam := TorusMesh.new()
		seam.inner_radius = BALL_RADIUS - 0.002
		seam.outer_radius = BALL_RADIUS + 0.001
		seam.material = Decor.flat(Color(0.04, 0.02, 0.01), 0.8)
		var ring := MeshInstance3D.new()
		ring.mesh = seam
		ring.rotation = turn
		ball.add_child(ring)
	ball.position = ball_home(i)
	add_child(ball)
	ball.body_entered.connect(func(_body):
		if ball.linear_velocity.length() > 0.8:
			Effects.play_at(self, BOUNCE, ball.global_position, -8.0))
	balls.append(ball)
	_last[ball] = ball_home(i)
	_lost[ball] = 0.0


func _cage() -> void:
	var paint := Decor.flat(Color(0.05, 0.1, 0.35), 0.35, 0.3)
	var trim := Decor.glowing(Color(1.0, 0.45, 0.1))
	var steel := Decor.flat(Color(0.5, 0.52, 0.55), 0.3, 0.9)
	# the floor of the cage, high at the hoop so balls roll back
	var slope := atan2(HIGH - LOW, LENGTH)
	var floor := Decor.box(self, Vector3(WIDTH, 0.04, Vector2(LENGTH, HIGH - LOW).length()),
		Vector3(0, (LOW + HIGH) / 2.0 - 0.02, -LENGTH / 2.0), Decor.flat(Color(0.1, 0.1, 0.12), 0.8), true)
	floor.rotation.x = slope
	Decor.box(self, Vector3(WIDTH, 0.09, 0.04), Vector3(0, LOW + 0.02, 0.02), paint, true)
	Decor.box(self, Vector3(WIDTH, 0.02, 0.05), Vector3(0, LOW + 0.075, 0.02), trim)
	Decor.box(self, Vector3(WIDTH, LOW - 0.05, 0.06), Vector3(0, (LOW - 0.05) / 2.0, 0.0), paint, true)
	for side in [-1.0, 1.0]:
		var x: float = side * (WIDTH / 2.0 + 0.025)
		# unseen netting keeps the balls in; only its ropes are drawn
		Decor.blocker(self, Vector3(0.05, 2.2, LENGTH), Vector3(x, 1.8, -LENGTH / 2.0))
		Decor.box(self, Vector3(0.06, 0.3, LENGTH), Vector3(x, 0.95, -LENGTH / 2.0), paint)
		for z in [0.0, -LENGTH]:
			Decor.box(self, Vector3(0.06, 2.6, 0.06), Vector3(x, 1.3, z), steel)
		for y in [1.5, 1.9, 2.3, 2.6]:
			Decor.box(self, Vector3(0.012, 0.012, LENGTH), Vector3(x, y, -LENGTH / 2.0), steel)
		for i in 9:
			Decor.box(self, Vector3(0.008, 1.5, 0.008), Vector3(x, 1.85, -0.22 * (i + 1)), steel)
	Decor.box(self, Vector3(WIDTH, 3.0, 0.05), Vector3(0, 1.5, -LENGTH - 0.03), paint, true)
	Decor.sign(self, "HOOP RUSH", Vector3(0, 1.5, -LENGTH), 0.0, Vector2(0.8, 0.22),
		Color(0.02, 0.02, 0.05), Color(1.0, 0.6, 0.15))


func _hoop() -> void:
	Decor.box(self, Vector3(0.7, 0.5, 0.03), Vector3(0, HOOP.y + 0.2, HOOP.z - HOOP_RADIUS - 0.04),
		Decor.flat(Color(0.85, 0.87, 0.9), 0.2), true)
	var orange := Decor.flat(Color(0.95, 0.3, 0.02), 0.3, 0.5)
	var rim := TorusMesh.new()
	rim.inner_radius = HOOP_RADIUS
	rim.outer_radius = HOOP_RADIUS + 0.022
	rim.material = orange
	var mi := MeshInstance3D.new()
	mi.mesh = rim
	mi.position = HOOP
	add_child(mi)
	Decor.box(self, Vector3(0.12, 0.03, 0.06), HOOP + Vector3(0, 0, -HOOP_RADIUS - 0.02), orange)
	var body := StaticBody3D.new()
	body.position = HOOP
	add_child(body)
	for i in 16:
		var shape := SphereShape3D.new()
		shape.radius = 0.012
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0)) * (HOOP_RADIUS + 0.011)
		body.add_child(cs)
	var rope := Decor.flat(Color(0.85, 0.85, 0.85), 0.9)
	for i in 12:
		var a := TAU * i / 12.0
		var top := HOOP + Vector3(cos(a), 0, sin(a)) * HOOP_RADIUS
		var bottom := HOOP + Vector3(cos(a + 0.3) * 0.11, -0.2, sin(a + 0.3) * 0.11)
		var strand := Decor.cylinder(self, 0.003, top.distance_to(bottom), (top + bottom) / 2.0, rope)
		strand.basis = Basis(Quaternion(Vector3.UP, (top - bottom).normalized()))
