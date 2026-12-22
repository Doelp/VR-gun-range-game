## Cheap range effects: bullet holes, ejected brass, muzzle smoke, one-shot
## sounds, and the echo bus gunshots play through.
class_name Effects
extends RefCounted

const MAX_HOLES := 200
const MAX_CASINGS := 40
const CASING_LIFE := 8.0
const ECHO_BUS := "Gunshots"

static var _holes: Array[Node3D] = []
static var _casings: Array[Node3D] = []


## A dark disc on the surface, parented to what was hit so it moves with it.
static func bullet_hole(parent: Node3D, position: Vector3, normal: Vector3) -> Node3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0055
	mesh.bottom_radius = 0.0055
	mesh.height = 0.001
	mesh.radial_segments = 10
	mesh.rings = 0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.03, 0.03)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	var mark := MeshInstance3D.new()
	mark.mesh = mesh
	mark.add_to_group("bullet_holes")
	parent.add_child(mark)
	var y := normal.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mark.global_transform = Transform3D(Basis(x, y, x.cross(y)), position + y * 0.002)
	_keep(_holes, mark, MAX_HOLES)
	return mark


static func clear_holes(under: Node) -> void:
	for mark in under.get_tree().get_nodes_in_group("bullet_holes"):
		if under.is_ancestor_of(mark):
			mark.queue_free()


## A spent case thrown out of the port with some spin.
static func eject_casing(parent: Node, port: Transform3D, shotgun: bool, sound: AudioStream) -> void:
	var size := Vector2(0.0095, 0.06) if shotgun else Vector2(0.0048, 0.022)
	var mesh := CylinderMesh.new()
	mesh.top_radius = size.x
	mesh.bottom_radius = size.x
	mesh.height = size.y
	mesh.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.7, 0.1, 0.1) if shotgun else Color(0.8, 0.62, 0.25)
	mat.metallic = 0.3 if shotgun else 0.9
	mat.roughness = 0.35
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var shape := CylinderShape3D.new()
	shape.radius = size.x
	shape.height = size.y
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1 # static world only
	body.mass = 0.01
	body.add_child(mi)
	body.add_child(cs)
	parent.add_child(body)
	body.global_transform = port * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)
	body.linear_velocity = port.basis * Vector3(randf_range(1.2, 2.0), randf_range(0.8, 1.5), randf_range(-0.2, 0.5))
	body.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	_keep(_casings, body, MAX_CASINGS)
	# tweens belong to the case, so they die with it
	var tink := body.create_tween()
	tink.tween_interval(0.45)
	tink.tween_callback(func(): play_at(body.get_parent(), sound, body.global_position, -14.0))
	var life := body.create_tween()
	life.tween_interval(CASING_LIFE)
	life.tween_callback(body.queue_free)


static func muzzle_smoke(parent: Node, transform: Transform3D) -> void:
	var smoke := CPUParticles3D.new()
	smoke.one_shot = true
	smoke.emitting = false
	smoke.amount = 8
	smoke.lifetime = 0.9
	smoke.explosiveness = 0.9
	smoke.local_coords = false
	smoke.direction = Vector3(0, 0, -1)
	smoke.spread = 14.0
	smoke.initial_velocity_min = 0.3
	smoke.initial_velocity_max = 1.2
	smoke.damping_min = 1.5
	smoke.damping_max = 2.5
	smoke.gravity = Vector3(0, 0.25, 0)
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.6
	var mesh := SphereMesh.new()
	mesh.radius = 0.018
	mesh.height = 0.036
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.8, 0.8, 0.8, 0.12)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	smoke.mesh = mesh
	parent.add_child(smoke)
	smoke.global_transform = transform
	smoke.emitting = true
	smoke.finished.connect(smoke.queue_free)


## Play a sound at a point; the player frees itself.
static func play_at(parent: Node, stream: AudioStream, position: Vector3, volume_db := 0.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.unit_size = 15.0
	parent.add_child(player)
	player.global_position = position
	player.finished.connect(player.queue_free)
	player.play()


## The bus with the indoor range's short slap-backs and reverb (created once).
static func echo_bus() -> StringName:
	if AudioServer.get_bus_index(ECHO_BUS) == -1:
		AudioServer.add_bus()
		var bus := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, ECHO_BUS)
		var delay := AudioEffectDelay.new()
		delay.tap1_delay_ms = 45.0
		delay.tap1_level_db = -12.0
		delay.tap2_delay_ms = 110.0
		delay.tap2_level_db = -18.0
		delay.feedback_active = false
		AudioServer.add_bus_effect(bus, delay)
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.75
		reverb.wet = 0.2
		reverb.dry = 1.0
		AudioServer.add_bus_effect(bus, reverb)
	return ECHO_BUS


static func _keep(list: Array[Node3D], node: Node3D, limit: int) -> void:
	list.append(node)
	while list.size() > limit:
		var old: Variant = list.pop_front()
		if is_instance_valid(old):
			old.queue_free()
