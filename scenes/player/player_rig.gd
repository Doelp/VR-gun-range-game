## Applies GameSettings to the player: which stick moves and turns, snap or
## smooth turning, teleporting, and a height boost for seated play. Also sits
## the player down on a couch.
class_name PlayerRig
extends XROrigin3D

var settings: GameSettings

## The couch seat in use, or null when up and about.
var seat: Seat

var _stilt: CollisionShape3D
var _stick_centred := false


func _ready() -> void:
	add_to_group("player_rig")
	if settings == null:
		settings = GameSettings.current()
	settings.changed.connect(apply)
	apply()


func apply() -> void:
	var move := "RightHand" if settings.get_value("left_handed") else "LeftHand"
	var turn := "LeftHand" if settings.get_value("left_handed") else "RightHand"
	var teleport: bool = settings.get_value("teleport")
	for hand in ["LeftHand", "RightHand"]:
		var direct := get_node(hand + "/MovementDirect") as XRToolsMovementDirect
		direct.enabled = hand == move and not teleport
		direct.max_speed = settings.get_value("move_speed")
		var turning := get_node(hand + "/MovementTurn") as XRToolsMovementTurn
		turning.enabled = hand == turn
		turning.turn_mode = XRToolsMovementTurn.TurnMode.SNAP if settings.get_value("snap_turn") \
			else XRToolsMovementTurn.TurnMode.SMOOTH
		turning.step_turn_angle = settings.get_value("snap_angle")
		turning.smooth_turn_speed = settings.get_value("turn_speed")
		var port = get_node(hand + "/FunctionTeleport")
		port.enabled = hand == move and teleport
		if seat:
			port.enabled = false
	XRToolsUserSettings.haptics_scale = settings.get_value("haptics")
	_set_boost(settings.get_value("seated_boost"))


## Where the origin has to be so that a head at `head` (relative to the origin)
## ends up at `eyes`, looking along `yaw`.
static func seated_origin(eyes: Vector3, yaw: float, head: Transform3D) -> Transform3D:
	var forward := -head.basis.z
	var basis := Basis(Vector3.UP, yaw - atan2(-forward.x, -forward.z))
	return Transform3D(basis, eyes - basis * head.origin)


## Sit on `target`. The player body is switched off so nothing moves or drops
## the view until standing up again.
func sit(target: Seat) -> void:
	seat = target
	_stick_centred = false
	(get_node("PlayerBody") as XRToolsPlayerBody).enabled = false
	for hand in ["LeftHand", "RightHand"]:
		get_node(hand + "/FunctionTeleport").enabled = false
	global_transform = seated_origin(seat.eye_position(), seat.facing_yaw(),
		(get_node("XRCamera3D") as Node3D).transform)


func stand_up() -> void:
	if seat == null:
		return
	var spot := Transform3D(Basis(Vector3.UP, seat.facing_yaw()), seat.stand_position())
	seat = null
	var body := get_node("PlayerBody") as XRToolsPlayerBody
	# the body stayed where you sat down from, so XRToolsPlayerBody.teleport
	# would carry that offset along: place the body and the origin outright
	var head := (get_node("XRCamera3D") as Node3D).transform
	global_transform = seated_origin(spot.origin + Vector3(0, head.origin.y, 0),
		spot.basis.get_euler().y, head)
	body.global_transform = spot
	body.enabled = true
	body.velocity = Vector3.ZERO
	apply()


func _process(_delta: float) -> void:
	if seat == null:
		return
	var push := 0.0
	for hand in ["LeftHand", "RightHand"]:
		push = maxf(push, (get_node(hand) as XRController3D).get_vector2("primary").length())
	# the stick that walked us here may still be held: wait for it to centre
	if push < 0.3:
		_stick_centred = true
	elif push > 0.7 and _stick_centred:
		stand_up()


## Raise the view by standing the player body on an invisible stilt: the body
## rests `boost` metres above the floor and takes the XR origin with it.
func _set_boost(boost: float) -> void:
	var body := get_node("PlayerBody")
	if _stilt == null:
		if boost <= 0.0:
			return
		_stilt = CollisionShape3D.new()
		_stilt.name = "Stilt"
		var sphere := SphereShape3D.new()
		sphere.radius = 0.05
		_stilt.shape = sphere
		body.add_child(_stilt)
	_stilt.disabled = boost <= 0.0
	_stilt.position = Vector3(0, -boost + 0.05, 0)
