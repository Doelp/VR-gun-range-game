@tool
## A throwing dart. Once let go it flies point-first under gravity (its own
## integration, not the physics engine) and sticks in whatever it hits first.
## Its origin is where the fingers hold it; the point is toward -Z.
class_name Dart
extends XRToolsPickable

## Emitted once per throw. `body` is null if the dart just fell out of the world.
signal landed(dart: Dart, body: Node, point: Vector3)

const TIP := 0.07
const GRAVITY := 9.8
const THUNK := preload("res://assets/audio/dart_thunk.wav")

var flying := false
var velocity := Vector3.ZERO
var home := Transform3D.IDENTITY


func _init() -> void:
	collision_layer = 4
	collision_mask = 0
	mass = 0.025
	freeze = true
	release_mode = ReleaseMode.FROZEN
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.05, 0.05, 0.16)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	dropped.connect(func(_p): throw(linear_velocity))


## The flights and barrel, in the team colour.
func build_model(color: Color) -> void:
	var steel := Decor.flat(Color(0.75, 0.76, 0.8), 0.25, 0.9)
	var parts := [[0.0015, 0.04, -0.05], [0.0055, 0.05, -0.005], [0.0025, 0.045, 0.042]]
	for part in parts:
		Decor.cylinder(self, part[0], part[1], Vector3(0, 0, part[2]), steel).rotation.x = PI / 2
	var flight := Decor.flat(color, 0.6)
	Decor.box(self, Vector3(0.034, 0.001, 0.035), Vector3(0, 0, 0.078), flight)
	Decor.box(self, Vector3(0.001, 0.034, 0.035), Vector3(0, 0, 0.078), flight)


func pick_up(by: Node3D) -> void:
	flying = false
	# sit it in the hand pointing where the hand points
	if not is_picked_up():
		global_transform = by.global_transform
	super(by)


func throw(speed: Vector3) -> void:
	velocity = speed
	flying = true
	freeze = true
	linear_velocity = Vector3.ZERO


func go_home() -> void:
	flying = false
	freeze = true
	global_transform = home


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not flying or is_picked_up():
		return
	var from := global_position
	var forward := velocity.normalized() if velocity.length() > 0.2 else -global_basis.z
	var to := from + velocity * delta + Vector3(0, -0.5 * GRAVITY * delta * delta, 0)
	velocity.y -= GRAVITY * delta
	var query := PhysicsRayQueryParameters3D.create(from, to + forward * TIP, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var up := Vector3.UP if absf(forward.y) < 0.98 else Vector3.RIGHT
	var basis := Basis.looking_at(forward, up)
	if not hit.is_empty():
		flying = false
		global_transform = Transform3D(basis, hit.position - forward * (TIP - 0.008))
		Effects.play_at(get_parent(), THUNK, hit.position, -4.0)
		landed.emit(self, hit.collider, hit.position)
		return
	global_transform = Transform3D(basis, to)
	if to.y < -2.0:
		flying = false
		landed.emit(self, null, to)
