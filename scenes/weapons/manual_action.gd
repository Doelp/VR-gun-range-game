## Working a gun's action by hand: grip the slide / charging handle / bolt with
## the free hand and draw it back, or, on a pump gun, slide the support hand
## back and forward. Added to every Weapon.
class_name ManualAction
extends Node

## How close (m) the free hand must be to the handle to grab it.
const REACH := 0.09
const PUMP_STROKE := 0.05

var weapon: Weapon
## Metres the handle is currently drawn back by hand (for the visuals).
var travel := 0.0

var _gesture := RackGesture.new()
var _hand: XRController3D
var _near: XRToolsFunctionPickup
var _start := 0.0
var _pump := RackGesture.new(PUMP_STROKE)
var _pump_hand: XRController3D
var _pump_base := 0.0


func _ready() -> void:
	weapon = get_parent() as Weapon


func _exit_tree() -> void:
	_set_near(null)


func _process(_delta: float) -> void:
	var holder := weapon.get_picked_up_by_controller()
	if holder == null:
		_cancel()
		return
	if weapon.data.pump_action:
		_update_pump(holder)
	else:
		_update_handle(holder)


func _update_handle(holder: XRController3D) -> void:
	if _hand:
		if not is_instance_valid(_hand) or _hand.get_float("grip") < 0.3:
			if _gesture.release():
				weapon.work_action()
			_hand = null
			travel = 0.0
			return
		var drawn := weapon.to_local(_hand.global_position).z - _start
		travel = clampf(drawn, 0.0, _gesture.pull + 0.01)
		if _gesture.update(drawn):
			weapon.work_action()
		return
	var free := _free_hand(holder)
	var near := free != null and free.global_position.distance_to(weapon.handle_position()) <= REACH
	# stop the hand's own pickup from grabbing the gun while it reaches for the handle
	_set_near(XRToolsFunctionPickup.find_instance(free) if near else null)
	if near and free.get_float("grip") > 0.6:
		_hand = free
		_start = weapon.to_local(free.global_position).z
		_gesture.release()


## The support hand's distance from the grip hand, shrinking and growing again.
func _update_pump(holder: XRController3D) -> void:
	var support := weapon.support_controller()
	if support == null:
		_pump_hand = null
		travel = 0.0
		return
	var forward := -weapon.global_basis.z
	var spread := (support.global_position - holder.global_position).dot(forward)
	if support != _pump_hand:
		_pump_hand = support
		_pump_base = spread
		_pump.release()
	_pump_base = maxf(_pump_base, spread)
	var drawn := _pump_base - spread
	travel = clampf(drawn, 0.0, PUMP_STROKE)
	if _pump.update(drawn):
		weapon.work_action()


func _free_hand(holder: XRController3D) -> XRController3D:
	for node in get_tree().root.find_children("*", "XRController3D", true, false):
		var c := node as XRController3D
		if c == holder or not c.get_is_active():
			continue
		var pickup := XRToolsFunctionPickup.find_instance(c)
		if pickup and not is_instance_valid(pickup.picked_up_object):
			return c
	return null


func _set_near(pickup: XRToolsFunctionPickup) -> void:
	if pickup == _near:
		return
	if is_instance_valid(_near):
		_near.enabled = true
	_near = pickup
	if _near:
		_near.enabled = false


func _cancel() -> void:
	_hand = null
	_pump_hand = null
	travel = 0.0
	_set_near(null)
