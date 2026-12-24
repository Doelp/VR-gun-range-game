@tool
## A hand-held, magazine-fed gun. Mechanics live in WeaponState; this node
## handles input from the holding controller, launching bullets, the magazine
## snap zone and effects. ManualAction (added here) handles working the action
## by hand. Nodes in group "shot_listeners" hear on_shot_fired(weapon, shot_id)
## and on_shot_impact(weapon, shot_id, collider, position, points).
##
## Expected children (see pistol/pistol.tscn):
##   Model        Node3D, kicked by recoil
##   Model/Slide  Node3D, moved back when cycling / locked open
##   Muzzle       Marker3D, shots travel along its -Z
##   MagWell      XRToolsSnapZone that accepts Magazine nodes
##   ShotAudio, DryFireAudio, MagAudio   AudioStreamPlayer3D (optional)
##   Muzzle/MuzzleFlash  OmniLight3D (optional)
class_name Weapon
extends XRToolsPickable

signal fired(shot_id: int)
## A bullet landed; `hit` is its ray result ({} if it flew out of range).
signal impacted(hit: Dictionary)
signal dry_fired

@export var data: WeaponData
## Physics layers the shot can hit: Static World, Dynamic World, Pickable Objects.
@export_flags_3d_physics var hit_mask: int = 0b111
## Holding controller's button that drops the magazine (Index: A).
@export var eject_magazine_action: String = "ax_button"
## Holding controller's button that racks the slide / releases the slide stop (Index: B).
@export var rack_action: String = "by_button"
## How far back (m) the slide travels when cycling or locked open.
@export var slide_travel: float = 0.03

const CASING_SOUND := preload("res://assets/audio/casing.wav")
const RACK_SOUND := preload("res://assets/audio/rack.wav")
const WALL_SOUND := preload("res://assets/audio/impact_wall.wav")
const PAPER_SOUND := preload("res://assets/audio/impact_paper.wav")
## Recoil never walks the aim further than this (rad).
const MAX_CLIMB := 0.2

static var _next_shot_id := 0

var state: WeaponState
## Ray results of the last shot's landed bullets ({} for one that hit nothing).
var last_hits: Array[Dictionary] = []
var last_hit: Dictionary = {}
var hand_action: ManualAction

var _magazine: Magazine
var _buttons_down: Dictionary = {}
var _slide_cycle: float = 0.0
var _recoil: float = 0.0
var _climb := Vector2.ZERO # x: sideways, y: up (rad)
var _spent_case := false # a manual action holds the empty until worked
var _grip_points: Dictionary = {} # XRToolsGrabPointHand -> authored transform

@onready var _model: Node3D = $Model
@onready var _slide: Node3D = get_node_or_null("Model/Slide")
@onready var _slide_rest: Vector3 = _slide.position if _slide else Vector3.ZERO
@onready var _muzzle: Marker3D = $Muzzle
@onready var _magwell: XRToolsSnapZone = get_node_or_null("MagWell")
@onready var _muzzle_flash: OmniLight3D = get_node_or_null("Muzzle/MuzzleFlash")


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	assert(data != null, "%s has no WeaponData" % name)
	state = WeaponState.new(data)
	action_pressed.connect(func(_p): press_trigger())
	action_released.connect(func(_p): release_trigger())
	dropped.connect(func(_p): release_trigger())
	if _magwell:
		_magwell.has_picked_up.connect(_on_magwell_picked_up)
		# A magazine placed in the well in the editor starts seated.
		if _magwell.picked_up_object is Magazine:
			_on_magwell_picked_up(_magwell.picked_up_object)
	if _muzzle_flash:
		_muzzle_flash.visible = false
	hand_action = ManualAction.new()
	add_child(hand_action)
	var shot := get_node_or_null("ShotAudio") as AudioStreamPlayer3D
	if shot:
		shot.bus = Effects.echo_bus()
	for child in get_children():
		if child is XRToolsGrabPointHand:
			_grip_points[child] = child.transform
			var left: bool = child.hand == XRToolsGrabPointHand.Hand.LEFT
			child.hand_pose = HandPoses.settings(left, child.position.z < -0.1)
	apply_grip_offset()
	add_to_group("weapons")


## What grip offsets are saved under: the kind of gun.
func grip_key() -> String:
	if has_meta("gun_spec"):
		return str(get_meta("gun_spec").get("archetype", "pistol"))
	return data.display_name.to_snake_case()


## (Re)apply the saved offset, moving the gun in the hand even while held.
func apply_grip_offset() -> void:
	var offset := GripOffsets.as_transform(GripOffsets.load_offset(grip_key()))
	for point in _grip_points:
		point.transform = _grip_points[point] * offset.affine_inverse()
	if _grab_driver and _grab_driver.primary and _grab_driver.primary.hand_point:
		_grab_driver.primary.transform = _grab_driver.primary.hand_point.get_palm_transform()


## The second hand holding the gun, or null.
func support_controller() -> XRController3D:
	if _grab_driver == null or _grab_driver.secondary == null:
		return null
	return _grab_driver.secondary.controller


## Where the free hand grabs to work the action (global).
func handle_position() -> Vector3:
	return _slide.global_position if _slide else global_position


# A seated magazine is driven by a grab driver that follows the MagWell, so it
# must be dropped before the gun goes away or it keeps chasing a freed node.
func _exit_tree() -> void:
	if not Engine.is_editor_hint() and _magazine:
		eject_magazine()
	super()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for i in state.tick(delta):
		_shot_effects()
	_climb = _climb.move_toward(Vector2.ZERO, data.climb_recovery * delta)
	_sync_magazine()
	_poll_buttons()
	_update_visuals(delta)


## Trigger down (from the holding controller). Fire modes are handled by
## WeaponState: AUTO keeps firing and BURST finishes from _process.
func press_trigger() -> bool:
	if state.press_trigger():
		_shot_effects()
		return true
	_dry_fire()
	return false


func release_trigger() -> void:
	state.release_trigger()


## Fire exactly one round, ignoring fire mode. Returns true if it fired.
func fire() -> bool:
	if state.pull_trigger():
		_shot_effects()
		return true
	_dry_fire()
	return false


func _dry_fire() -> void:
	_play("DryFireAudio")
	dry_fired.emit()


func _shot_effects() -> void:
	_next_shot_id += 1
	var shot_id := _next_shot_id
	last_hits.clear()
	last_hit = {}
	for i in maxi(data.pellets, 1):
		_launch(_aimed(_spread_direction()), shot_id)
	_climb.y = minf(_climb.y + data.muzzle_climb, MAX_CLIMB)
	_climb.x = clampf(_climb.x + randf_range(-data.side_kick, data.side_kick), -MAX_CLIMB, MAX_CLIMB)
	if data.manual_action:
		_spent_case = true
	else:
		_eject_case()
	Effects.muzzle_smoke(_effects_parent(), _muzzle.global_transform)
	_slide_cycle = 1.0
	_recoil = 1.0
	_play("ShotAudio")
	_flash()
	_haptic(data.haptic_amplitude, data.haptic_duration)
	for i in range(1, data.haptic_pulses):
		var pulse := create_tween() # dies with the gun
		pulse.tween_interval(data.haptic_duration * 1.6 * i)
		pulse.tween_callback(_haptic.bind(data.haptic_amplitude * pow(0.6, i), data.haptic_duration))
	fired.emit(shot_id)
	get_tree().call_group("shot_listeners", "on_shot_fired", self, shot_id)


## Zero the sights and add the recoil built up so far.
func _aimed(direction: Vector3) -> Vector3:
	var zero := Ballistics.zero_angle(data.muzzle_velocity, data.drag, data.zero_distance, data.sight_height)
	var right := _muzzle.global_basis.x.normalized()
	var up := _muzzle.global_basis.y.normalized()
	return direction.rotated(right, zero + _climb.y).rotated(up, _climb.x)


func _launch(direction: Vector3, shot_id: int) -> void:
	var bullet := Bullet.new()
	bullet.velocity = direction * data.muzzle_velocity
	bullet.drag = data.drag
	bullet.max_range = data.max_range
	bullet.hit_mask = hit_mask
	bullet.exclude = [get_rid()]
	if _magazine and is_instance_valid(_magazine):
		bullet.exclude.append(_magazine.get_rid())
	bullet.landed.connect(_on_bullet_landed.bind(shot_id))
	_effects_parent().add_child(bullet)
	bullet.global_position = _muzzle.global_position


func _effects_parent() -> Node:
	return get_parent()


func _eject_case() -> void:
	var port := global_transform.orthonormalized()
	port.origin = to_global(Vector3(0.025, _muzzle.position.y + 0.005, -0.05))
	Effects.eject_casing(_effects_parent(), port, data.shotgun_shells, CASING_SOUND)


## Rack, pump or work the bolt: what the hand gesture and the B button do.
func work_action() -> void:
	if _spent_case:
		_spent_case = false
		_eject_case()
	if state.slide_locked and state.has_magazine():
		state.release_slide()
	else:
		state.rack()
	_slide_cycle = 1.0
	Effects.play_at(_effects_parent(), RACK_SOUND, global_position, -4.0)


func _spread_direction() -> Vector3:
	var forward := -_muzzle.global_basis.z.normalized()
	if data.spread_degrees <= 0.0:
		return forward
	# uniform over the cone's disc
	var angle := deg_to_rad(data.spread_degrees) * sqrt(randf())
	var around := randf() * TAU
	var tilt_axis := _muzzle.global_basis.x.rotated(forward, around).normalized()
	return forward.rotated(tilt_axis, angle)


## Drop the seated magazine out of the well, keeping its remaining rounds.
func eject_magazine() -> void:
	if _magazine and _magwell:
		_magwell.drop_object()
	_magazine_removed()


func rack_or_release() -> void:
	work_action()


func _on_magwell_picked_up(what: Node3D) -> void:
	var mag := what as Magazine
	if mag == null or not state.insert_magazine(mag.rounds):
		return
	_magazine = mag
	mag.rounds = 0 # the rounds now live in WeaponState until ejected
	_play("MagAudio")


# The magazine can also leave the well by being grabbed out by hand.
func _sync_magazine() -> void:
	if _magazine == null:
		return
	if not is_instance_valid(_magazine) or _magwell == null \
			or _magwell.picked_up_object != _magazine:
		_magazine_removed()


func _magazine_removed() -> void:
	var rounds := state.eject_magazine()
	if _magazine and is_instance_valid(_magazine):
		_magazine.rounds = maxi(rounds, 0)
	_magazine = null


func _poll_buttons() -> void:
	var controller := get_picked_up_by_controller()
	if controller == null:
		_buttons_down.clear()
		return
	if _pressed_now(controller, eject_magazine_action):
		eject_magazine()
	if _pressed_now(controller, rack_action) and GameSettings.current().get_value("button_reload"):
		rack_or_release()


func _pressed_now(controller: XRController3D, action: String) -> bool:
	var down := controller.is_button_pressed(action)
	var was_down: bool = _buttons_down.get(action, false)
	_buttons_down[action] = down
	return down and not was_down


func _on_bullet_landed(hit: Dictionary, direction: Vector3, shot_id: int) -> void:
	last_hits.append(hit)
	if last_hit.is_empty():
		last_hit = hit
	impacted.emit(hit)
	if hit.is_empty():
		return
	var collider: Object = hit.collider
	var info := {
		"position": hit.position,
		"normal": hit.normal,
		"direction": direction,
		"damage": data.damage / maxi(data.pellets, 1),
		"weapon": self,
	}
	var points := 0
	if collider.has_method("hit"):
		var result = collider.hit(info)
		points = result if result is int else 0
	if collider is RigidBody3D and not collider.freeze:
		collider.apply_impulse(direction * data.hit_impulse / maxi(data.pellets, 1), hit.position - collider.global_position)
	if collider is Node3D:
		Effects.bullet_hole(collider, hit.position, hit.normal)
	# one smack per shot; steel has its own ring
	if last_hits.size() == 1 and not collider is PopTarget:
		Effects.play_at(_effects_parent(), PAPER_SOUND if collider is RangeTarget else WALL_SOUND,
			hit.position, -6.0)
	get_tree().call_group("shot_listeners", "on_shot_impact", self, shot_id, collider, hit.position, points)


func _update_visuals(delta: float) -> void:
	_recoil = move_toward(_recoil, 0.0, delta / maxf(data.recoil_recover_time, 0.001))
	_model.rotation.x = data.recoil_angle * _recoil + _climb.y
	_model.rotation.y = _climb.x
	_slide_cycle = move_toward(_slide_cycle, 0.0, delta / 0.06)
	if _slide:
		var back := 1.0 if state.slide_locked else _slide_cycle
		var drawn := maxf(slide_travel * back, hand_action.travel if hand_action else 0.0)
		_slide.position = _slide_rest + Vector3(0, 0, drawn)


func _flash() -> void:
	if _muzzle_flash == null:
		return
	_muzzle_flash.visible = true
	get_tree().create_timer(0.04).timeout.connect(func(): _muzzle_flash.visible = false)


func _haptic(amplitude: float, duration: float) -> void:
	var controller := get_picked_up_by_controller()
	if controller:
		controller.trigger_haptic_pulse("haptic", 0.0,
			amplitude * GameSettings.current().get_value("haptics"), duration, 0.0)


func _play(player_name: String) -> void:
	var player := get_node_or_null(player_name) as AudioStreamPlayer3D
	if player and player.stream:
		player.play()
