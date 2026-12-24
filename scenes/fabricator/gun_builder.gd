## Builds a working Weapon (and matching Magazines) from a GunSpec out of a
## kit of primitive parts. Layout convention, as for hand-made guns: the
## origin is where the hand holds the grip, barrel along -Z, +Y up.
##
## The node names Weapon relies on (Model, Model/Slide, Muzzle, MagWell, audio,
## MuzzleFlash) are created here; swap primitives for modelled parts later
## without changing that contract.
class_name GunBuilder
extends RefCounted

const SNAP_ZONE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")
const GRAB_LEFT := preload("res://addons/godot-xr-tools/objects/grab_points/grab_point_hand_left.tscn")
const GRAB_RIGHT := preload("res://addons/godot-xr-tools/objects/grab_points/grab_point_hand_right.tscn")
const SHOT_SOUND := preload("res://assets/audio/pistol_shot.wav")
const DRY_SOUND := preload("res://assets/audio/dry_fire.wav")
const MAG_SOUND := preload("res://assets/audio/mag_in.wav")
const SUPPRESSED_SOUND := preload("res://assets/audio/suppressed_shot.wav")
const BIG_SOUND := preload("res://assets/audio/heavy_shot.wav")
const RIFLE_SOUND := preload("res://assets/audio/rifle_shot.wav")
const SHOTGUN_SOUND := preload("res://assets/audio/shotgun_shot.wav")

const GRIP_RAKE := 0.26 # rad, ~15 degrees

const PITCH := {"pistol": 1.0, "smg": 1.15, "rifle": 0.85, "shotgun": 0.7, "sniper": 0.6}
const MASS := {"pistol": 0.8, "smg": 2.5, "rifle": 3.5, "shotgun": 3.5, "sniper": 5.0}


static func build(spec: GunSpec) -> Weapon:
	var gun := Weapon.new()
	gun.name = spec.name.validate_node_name()
	gun.data = spec.to_weapon_data()
	gun.collision_layer = 4 # Pickable Objects
	gun.collision_mask = 196615
	gun.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	gun.mass = MASS[spec.archetype]
	gun.set_meta("gun_spec", spec.to_dict())
	if spec.is_long_gun():
		gun.second_hand_grab = XRToolsPickable.SecondHandGrab.SECOND

	var body_mat := _mat(spec.body_color, 0.2, 0.7)
	var accent_mat := _mat(spec.accent_color, 0.7, 0.35)
	var metal_mat := _mat(Color(0.08, 0.08, 0.09), 0.85, 0.3)

	var model := Node3D.new()
	model.name = "Model"
	gun.add_child(model)

	var pistol := spec.archetype == "pistol"
	var length := spec.receiver_length_cm / 100.0
	var barrel := spec.barrel_length_cm / 100.0
	var width := 0.03 if pistol else 0.042
	var rear_z := 0.04 if pistol else 0.12
	var front_z := rear_z - length
	var top_y := 0.075 if pistol else 0.08
	var bore_y := 0.06

	# --- receiver / frame + the moving part Weapon animates ("Slide") ---
	var slide: MeshInstance3D
	var dark_mat := _mat(Color(0.025, 0.025, 0.03), 0.6, 0.5)
	if pistol:
		GunParts.pistol(model, length, width, rear_z, body_mat, accent_mat, dark_mat)
		slide = model.get_node("Slide")
	else:
		# upper with a sloped nose over a lower that flares into the magazine well
		GunParts.part(model, "Receiver", [Vector2(front_z, 0.042), Vector2(front_z, 0.07), Vector2(front_z + 0.02, 0.08),
			Vector2(rear_z - 0.012, 0.08), Vector2(rear_z, 0.064), Vector2(rear_z, 0.042)], width, body_mat)
		GunParts.part(model, "Lower", [Vector2(front_z + 0.015, 0.042), Vector2(-0.125, 0.04), Vector2(-0.128, 0.004),
			Vector2(-0.062, 0.004), Vector2(-0.052, 0.022), Vector2(0.03, 0.022), Vector2(rear_z - 0.008, 0.042)],
			width * 0.9, body_mat)
		# charging handle on the right, moves back when the action cycles
		slide = GunParts.part(model, "Slide", [Vector2(-0.022, -0.006), Vector2(-0.022, 0.006), Vector2(0.016, 0.006),
			Vector2(0.024, -0.008), Vector2(0.012, -0.008)], 0.012, accent_mat,
			Vector3(width / 2 + 0.006, 0.062, rear_z - 0.06), 0.002)
		GunParts.part(model, "EjectionPort", [Vector2(-0.04, -0.009), Vector2(-0.04, 0.009), Vector2(0.03, 0.009),
			Vector2(0.03, -0.009)], 0.002, dark_mat, Vector3(width / 2, 0.06, rear_z - 0.12), 0.0005)
		var teeth := int((length - 0.05) / 0.02)
		for i in teeth:
			_box(model, "Rail%d" % i, Vector3(width * 0.55, 0.005, 0.009), Vector3(0, 0.0825, front_z + 0.03 + i * 0.02), dark_mat)

	# --- barrel, handguard, suppressor, muzzle ---
	var muzzle_z: float
	if pistol:
		muzzle_z = minf(front_z, -barrel)
		if muzzle_z < front_z - 0.002:
			_cylinder(model, "Barrel", 0.009, front_z - muzzle_z, Vector3(0, bore_y, (front_z + muzzle_z) / 2), metal_mat)
	else:
		muzzle_z = front_z - barrel
		_cylinder(model, "Barrel", 0.011 if spec.archetype != "shotgun" else 0.015, barrel, Vector3(0, bore_y, front_z - barrel / 2), metal_mat)
		var guard_len := barrel * 0.55
		var g := guard_len / 2.0
		var guard := GunParts.part(model, "Handguard", [Vector2(-g, -0.012), Vector2(-g, 0.016), Vector2(-g + 0.012, 0.024),
			Vector2(g, 0.024), Vector2(g, -0.024), Vector2(-g + 0.018, -0.024)], width * 0.95, body_mat,
			Vector3(0, bore_y - 0.005, front_z - g), 0.009)
		for i in int((guard_len - 0.03) / 0.028):
			_box(guard, "Vent%d" % i, Vector3(width * 0.97, 0.01, 0.015), Vector3(0, 0.004, -g + 0.03 + i * 0.028), dark_mat)
		if spec.foregrip:
			var fg := GunParts.part(model, "Foregrip", [Vector2(-0.016, 0.045), Vector2(0.016, 0.045), Vector2(0.012, 0.02),
				Vector2(0.014, -0.04), Vector2(0.008, -0.046), Vector2(-0.012, -0.046), Vector2(-0.016, -0.038),
				Vector2(-0.012, 0.02)], 0.028, body_mat, Vector3(0, bore_y - 0.07, front_z - guard_len * 0.55), 0.007)
			fg.rotation.x = -0.15
	if spec.suppressor:
		var supp_len := 0.16 if not pistol else 0.13
		_cylinder(model, "Suppressor", 0.019, supp_len, Vector3(0, bore_y, muzzle_z - supp_len / 2), metal_mat)
		muzzle_z -= supp_len

	# --- muzzle device ---
	if not pistol and not spec.suppressor:
		_cylinder(model, "MuzzleBrake", 0.015 if spec.archetype != "shotgun" else 0.019, 0.04,
			Vector3(0, bore_y, muzzle_z + 0.02), dark_mat)

	# --- grip and trigger (a pistol already has them) ---
	if not pistol:
		GunParts.grip(model, width * 0.9, body_mat, dark_mat)
		GunParts.trigger(model, metal_mat, body_mat)

	# --- stock ---
	var stock_len := 0.0
	if spec.stock == "fixed":
		stock_len = 0.3
		GunParts.part(model, "Stock", [Vector2(rear_z, 0.028), Vector2(rear_z, 0.066), Vector2(rear_z + 0.1, 0.066),
			Vector2(rear_z + 0.14, 0.075), Vector2(rear_z + stock_len - 0.01, 0.068), Vector2(rear_z + stock_len - 0.01, -0.068),
			Vector2(rear_z + stock_len - 0.06, -0.062), Vector2(rear_z + 0.08, 0.012)], 0.038, body_mat, Vector3.ZERO, 0.01)
		GunParts.part(model, "ButtPad", [Vector2(-0.01, 0.07), Vector2(0.012, 0.064), Vector2(0.012, -0.064),
			Vector2(-0.01, -0.07)], 0.042, dark_mat, Vector3(0, 0, rear_z + stock_len), 0.006)
	elif spec.stock == "skeleton":
		stock_len = 0.26
		_box(model, "StockTop", Vector3(0.015, 0.015, stock_len), Vector3(0, 0.06, rear_z + stock_len / 2), metal_mat)
		_box(model, "StockBottom", Vector3(0.015, 0.015, stock_len), Vector3(0, -0.01, rear_z + stock_len / 2), metal_mat)
		_box(model, "ButtPad", Vector3(0.03, 0.11, 0.015), Vector3(0, 0.02, rear_z + stock_len), accent_mat)

	# --- sights ---
	match spec.sight:
		"iron":
			_box(model, "FrontSight", Vector3(0.004, 0.012, 0.004), Vector3(0, top_y + 0.006, (front_z if pistol else muzzle_z + 0.03)), accent_mat)
			_box(model, "RearSight", Vector3(0.02, 0.01, 0.005), Vector3(0, top_y + 0.005, rear_z - 0.02), accent_mat)
		"red_dot":
			_box(model, "RedDotBody", Vector3(0.03, 0.03, 0.045), Vector3(0, top_y + 0.017, rear_z - 0.06), metal_mat)
			var dot := _box(model, "RedDot", Vector3(0.003, 0.003, 0.001), Vector3(0, top_y + 0.02, rear_z - 0.084), null)
			dot.material_override = _emissive(Color(1, 0.1, 0.05))
		"scope":
			var scope_len := 0.25 if not pistol else 0.14
			_cylinder(model, "Scope", 0.018, scope_len, Vector3(0, top_y + 0.035, rear_z - length * 0.45), metal_mat)
			_box(model, "ScopeRingFront", Vector3(0.01, 0.03, 0.012), Vector3(0, top_y + 0.015, rear_z - length * 0.45 - scope_len * 0.3), metal_mat)
			_box(model, "ScopeRingRear", Vector3(0.01, 0.03, 0.012), Vector3(0, top_y + 0.015, rear_z - length * 0.45 + scope_len * 0.3), metal_mat)
			var view := ScopeView.new()
			view.name = "ScopeView"
			view.magnification = 6.0 if spec.archetype == "sniper" else 3.0
			view.position = Vector3(0, top_y + 0.035, rear_z - length * 0.45 + scope_len / 2 + 0.002)
			view.objective_offset = Vector3(0, 0, -scope_len - 0.02)
			model.add_child(view)

	slide.name = "Slide" # Weapon looks it up by this path

	# --- muzzle marker and flash ---
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, bore_y, muzzle_z)
	gun.add_child(muzzle)
	if not spec.suppressor:
		var flash := OmniLight3D.new()
		flash.name = "MuzzleFlash"
		flash.position = Vector3(0, 0, -0.03)
		flash.light_color = Color(1, 0.8, 0.45)
		flash.light_energy = 4.0
		flash.omni_range = 1.5
		muzzle.add_child(flash)

	# --- collision ---
	var upper_len := (rear_z - muzzle_z) + stock_len
	_shape(gun, "UpperShape", Vector3(width + 0.01, 0.07, upper_len), Vector3(0, 0.05, rear_z + stock_len - upper_len / 2))
	var grip_shape := _shape(gun, "GripShape", Vector3(width + 0.004, 0.11, 0.047), Vector3(0, -0.03, 0.012))
	grip_shape.rotation.x = GRIP_RAKE

	# --- magazine well (XR Tools snap zone) ---
	var well: XRToolsSnapZone = SNAP_ZONE.instantiate()
	well.name = "MagWell"
	well.snap_require = spec.magazine_group()
	if pistol:
		well.position = Vector3(0, 0.02, -0.001)
		well.rotation.x = GRIP_RAKE
	else:
		well.position = Vector3(0, 0.03, -0.09)
	gun.add_child(well)
	var well_shape: CollisionShape3D = well.get_node("CollisionShape3D")
	var sphere := SphereShape3D.new()
	sphere.radius = 0.07
	well_shape.shape = sphere
	well_shape.position = Vector3(0, -0.1 if pistol else -0.12, 0)

	# --- grab points: strong hand on the grip, support hand on the handguard ---
	gun.add_child(_grab(GRAB_RIGHT, Vector3.ZERO))
	if pistol:
		gun.add_child(_grab(GRAB_LEFT, Vector3.ZERO))
	else:
		gun.add_child(_grab(GRAB_LEFT, Vector3(0, bore_y - 0.04, front_z - barrel * 0.3)))

	# --- audio ---
	var sound: AudioStream = SHOT_SOUND
	if spec.suppressor:
		sound = SUPPRESSED_SOUND
	elif spec.archetype == "shotgun":
		sound = SHOTGUN_SOUND
	elif spec.archetype == "rifle":
		sound = RIFLE_SOUND
	elif spec.archetype == "sniper":
		sound = BIG_SOUND
	var shot := _audio(gun, "ShotAudio", sound)
	shot.pitch_scale = PITCH[spec.archetype]
	shot.volume_db = -8.0 if spec.suppressor else 0.0
	shot.unit_size = 4.0 if spec.suppressor else 20.0
	_audio(gun, "DryFireAudio", DRY_SOUND)
	_audio(gun, "MagAudio", MAG_SOUND)
	return gun


## How far a magazine's body reaches below its origin (it hangs along -Y).
static func magazine_length(spec: GunSpec) -> float:
	var pistol := spec.archetype == "pistol"
	match spec.magazine_style:
		"stick":
			return 0.13 if pistol else 0.24
		"drum":
			return 0.08 + 0.04 + (0.05 if pistol else 0.065)
	return 0.11 if pistol else 0.15


static func build_magazine(spec: GunSpec, rounds: int = -1) -> Magazine:
	var mag := Magazine.new()
	mag.name = "Magazine"
	mag.collision_layer = 4
	mag.collision_mask = 196615
	mag.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	mag.mass = 0.25
	mag.capacity = spec.magazine_capacity
	mag.rounds = spec.magazine_capacity if rounds < 0 else rounds
	mag.add_to_group(spec.magazine_group(), true)

	var mat := _mat(spec.body_color.darkened(0.2), 0.5, 0.5)
	var pistol := spec.archetype == "pistol"
	var size: Vector3
	match spec.magazine_style:
		"stick":
			size = Vector3(0.026, 0.13 if pistol else 0.24, 0.034 if pistol else 0.04)
		"drum":
			size = Vector3(0.026, 0.08, 0.04)
		_:
			size = Vector3(0.024, 0.11, 0.034) if pistol else Vector3(0.028, 0.15, 0.06)
	# origin at the top, body hanging down (it slides up into the well)
	var half := size.z / 2.0
	var curve := 0.016 if spec.magazine_style == "standard" and not pistol else 0.0
	var rake := 0.008 if pistol else 0.0
	GunParts.part(mag, "Body", [Vector2(-half, 0), Vector2(half, 0), Vector2(half + rake - curve * 0.4, -size.y * 0.55),
		Vector2(half + rake - curve, -size.y), Vector2(-half + rake - curve, -size.y),
		Vector2(-half + rake - curve * 0.4, -size.y * 0.55)], size.x, mat, Vector3.ZERO, 0.004)
	_box(mag, "Floorplate", Vector3(size.x * 1.18, 0.012, size.z * 1.12), Vector3(0, -size.y, rake - curve), mat)
	_shape(mag, "CollisionShape3D", size, Vector3(0, -size.y / 2, 0))
	if spec.magazine_style == "drum":
		var drum := _cylinder(mag, "Drum", 0.065 if not pistol else 0.05, 0.05, Vector3(0, -size.y - 0.04, 0), mat)
		drum.rotation = Vector3(0, 0, PI / 2) # axis across the gun
		_shape(mag, "DrumShape", Vector3(0.05, 0.13, 0.13), Vector3(0, -size.y - 0.04, 0))
	var round_mesh := CapsuleMesh.new()
	round_mesh.radius = 0.0045
	round_mesh.height = 0.028 if spec.archetype != "shotgun" else 0.05
	round_mesh.material = _mat(Color(0.78, 0.6, 0.25) if spec.archetype != "shotgun" else Color(0.7, 0.1, 0.1), 1.0, 0.3)
	var top := MeshInstance3D.new()
	top.name = "TopRound"
	top.mesh = round_mesh
	top.rotation.x = PI / 2
	top.position = Vector3(0, 0.004, 0)
	mag.add_child(top)
	return mag


static func _box(parent: Node, n: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## Cylinder along Z (barrels, scopes, suppressors).
static func _cylinder(parent: Node, n: String, radius: float, length: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.x = PI / 2
	parent.add_child(mi)
	return mi


static func _shape(parent: Node, n: String, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var cs := CollisionShape3D.new()
	cs.name = n
	cs.shape = box
	cs.position = pos
	parent.add_child(cs)
	return cs


static func _grab(scene: PackedScene, pos: Vector3) -> Node3D:
	var gp: Node3D = scene.instantiate()
	gp.position = pos
	return gp


static func _audio(parent: Node, n: String, stream: AudioStream) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = n
	p.stream = stream
	parent.add_child(p)
	return p


static func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


static func _emissive(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 3.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
