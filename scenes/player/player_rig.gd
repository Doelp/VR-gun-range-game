## Applies GameSettings to the player: which stick moves and turns, snap or
## smooth turning, teleporting, and a height boost for seated play.
class_name PlayerRig
extends XROrigin3D

var settings: GameSettings

var _stilt: CollisionShape3D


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
	XRToolsUserSettings.haptics_scale = settings.get_value("haptics")
	_set_boost(settings.get_value("seated_boost"))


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
