@tool
## A hand-held, magazine-fed gun. Mechanics live in WeaponState; this node
## handles input from the holding controller, the hitscan shot, the magazine
## snap zone and effects.
##
## Expected children (see pistol/pistol.tscn):
##   Model        Node3D, kicked by recoil
##   Model/Slide  Node3D, moved back when cycling / locked open
##   Muzzle       Marker3D, shots travel along its -Z
##   MagWell      XRToolsSnapZone that accepts Magazine nodes
##   ShotAudio, DryFireAudio, MagAudio   AudioStreamPlayer3D (optional)
##   MuzzleFlash  OmniLight3D (optional)
class_name Weapon
extends XRToolsPickable

## `hit` is the first pellet's ray result ({} on a miss).
signal fired(hit: Dictionary)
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

const MAX_IMPACT_MARKS := 64

var state: WeaponState
## Last shot's ray results, one per pellet ({} for a pellet that hit nothing).
var last_hits: Array[Dictionary] = []
## First pellet of the last shot. Handy for tests and UI.
var last_hit: Dictionary = {}

var _magazine: Magazine
var _buttons_down: Dictionary = {}
var _slide_cycle: float = 0.0
var _recoil: float = 0.0
var _impact_marks: Array[Node3D] = []

@onready var _model: Node3D = $Model
@onready var _slide: Node3D = get_node_or_null("Model/Slide")
@onready var _slide_rest: Vector3 = _slide.position if _slide else Vector3.ZERO
@onready var _muzzle: Marker3D = $Muzzle
@onready var _magwell: XRToolsSnapZone = get_node_or_null("MagWell")
@onready var _muzzle_flash: OmniLight3D = get_node_or_null("MuzzleFlash")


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
	last_hits.clear()
	for i in maxi(data.pellets, 1):
		last_hits.append(_cast_shot(_spread_direction()))
	last_hit = last_hits[0]
	_slide_cycle = 1.0
	_recoil = 1.0
	_play("ShotAudio")
	_flash()
	_haptic(data.haptic_amplitude, data.haptic_duration)
	fired.emit(last_hit)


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
	if state.slide_locked and state.has_magazine():
		state.release_slide()
	else:
		state.rack()
	_slide_cycle = 1.0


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
	if _pressed_now(controller, rack_action):
		rack_or_release()


func _pressed_now(controller: XRController3D, action: String) -> bool:
	var down := controller.is_button_pressed(action)
	var was_down: bool = _buttons_down.get(action, false)
	_buttons_down[action] = down
	return down and not was_down


func _cast_shot(dir: Vector3) -> Dictionary:
	var from := _muzzle.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * data.max_range, hit_mask)
	query.exclude = [get_rid()]
	if _magazine and is_instance_valid(_magazine):
		query.exclude.append(_magazine.get_rid())
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return hit

	var collider: Object = hit.collider
	var info := {
		"position": hit.position,
		"normal": hit.normal,
		"direction": dir,
		"damage": data.damage / maxi(data.pellets, 1),
		"weapon": self,
	}
	if collider.has_method("hit"):
		collider.hit(info)
	if collider is RigidBody3D and not collider.freeze:
		collider.apply_impulse(dir * data.hit_impulse / maxi(data.pellets, 1), hit.position - collider.global_position)
	_add_impact_mark(collider as Node3D, hit.position, hit.normal)
	return hit


func _add_impact_mark(parent: Node3D, pos: Vector3, normal: Vector3) -> void:
	if parent == null:
		return
	var mark := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.006
	mesh.height = 0.012
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.05)
	mesh.material = mat
	mark.mesh = mesh
	parent.add_child(mark)
	mark.global_position = pos + normal * 0.002
	_impact_marks.append(mark)
	while _impact_marks.size() > MAX_IMPACT_MARKS:
		var old: Node3D = _impact_marks.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func _update_visuals(delta: float) -> void:
	_recoil = move_toward(_recoil, 0.0, delta / maxf(data.recoil_recover_time, 0.001))
	_model.rotation.x = data.recoil_angle * _recoil
	_slide_cycle = move_toward(_slide_cycle, 0.0, delta / 0.06)
	if _slide:
		var back := 1.0 if state.slide_locked else _slide_cycle
		_slide.position = _slide_rest + Vector3(0, 0, slide_travel * back)


func _flash() -> void:
	if _muzzle_flash == null:
		return
	_muzzle_flash.visible = true
	get_tree().create_timer(0.04).timeout.connect(func(): _muzzle_flash.visible = false)


func _haptic(amplitude: float, duration: float) -> void:
	var controller := get_picked_up_by_controller()
	if controller:
		controller.trigger_haptic_pulse("haptic", 0.0, amplitude, duration, 0.0)


func _play(player_name: String) -> void:
	var player := get_node_or_null(player_name) as AudioStreamPlayer3D
	if player and player.stream:
		player.play()
