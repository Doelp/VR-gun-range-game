## Builds fabricated guns into a physics world and fires them.
extends GutTest

var target: RangeTarget


func before_each() -> void:
	target = add_child_autofree(load("res://scenes/targets/target.tscn").instantiate())
	target.position = Vector3(0, 1.5, -6)
	await wait_physics_frames(2)


func _build(dict: Dictionary) -> Array:
	var spec := GunSpec.from_dict(dict)
	var gun: Weapon = GunBuilder.build(spec)
	gun.freeze = true
	add_child_autofree(gun)
	gun.global_position = Vector3(0, 1.5, 0)
	await wait_physics_frames(1)
	# aim the muzzle at the bullseye
	var muzzle: Node3D = gun.get_node("Muzzle")
	gun.look_at(target.global_position - (muzzle.global_position - gun.global_position) * Vector3(1, 1, 0))
	await wait_physics_frames(2)
	var mag: Magazine = GunBuilder.build_magazine(spec)
	add_child_autofree(mag)
	gun.get_node("MagWell").pick_up_object(mag)
	gun.rack_or_release()
	return [spec, gun, mag]


func test_every_archetype_builds_and_hits() -> void:
	for archetype in GunSpec.ARCHETYPES:
		target.reset()
		var built: Array = await _build({"archetype": archetype, "spread_degrees": 0.5})
		var gun: Weapon = built[1]
		for n in ["Model", "Model/Slide", "Muzzle", "MagWell", "ShotAudio", "GrabPointHandRight", "GrabPointHandLeft"]:
			assert_not_null(gun.get_node_or_null(n), "%s has %s" % [archetype, n])
		assert_true(gun.fire(), archetype + " fires")
		await wait_physics_frames(10)
		assert_gt(target.shots, 0, archetype + " hits the target")
		gun.eject_magazine()


func test_options_add_parts() -> void:
	var built: Array = await _build({"archetype": "rifle", "suppressor": true, "foregrip": true,
		"sight": "scope", "stock": "skeleton", "magazine_style": "drum"})
	var gun: Weapon = built[1]
	for n in ["Model/Suppressor", "Model/Foregrip", "Model/Scope", "Model/StockTop"]:
		assert_not_null(gun.get_node_or_null(n), n)
	assert_null(gun.get_node_or_null("Muzzle/MuzzleFlash"), "no flash when suppressed")
	assert_not_null(built[2].get_node_or_null("Drum"))
	assert_eq(gun.second_hand_grab, XRToolsPickable.SecondHandGrab.SECOND)


func test_suppressor_moves_muzzle_forward() -> void:
	var plain: Weapon = (await _build({"archetype": "smg", "suppressor": false}))[1]
	var quiet: Weapon = (await _build({"archetype": "smg", "suppressor": true}))[1]
	assert_lt(quiet.get_node("Muzzle").position.z, plain.get_node("Muzzle").position.z)


func test_magazine_matches_only_its_gun() -> void:
	var built: Array = await _build({"archetype": "pistol", "magazine_capacity": 12})
	var spec: GunSpec = built[0]
	var gun: Weapon = built[1]
	var mag: Magazine = built[2]
	assert_eq(gun.get_node("MagWell").snap_require, spec.magazine_group())
	assert_true(mag.is_in_group(spec.magazine_group()))
	var other := GunSpec.from_dict({"archetype": "pistol"})
	assert_ne(other.magazine_group(), spec.magazine_group())
	assert_eq(gun.state.total_rounds(), 12)


func test_shotgun_fires_pellets() -> void:
	var built: Array = await _build({"archetype": "shotgun", "pellets": 8, "spread_degrees": 1.0})
	var gun: Weapon = built[1]
	assert_true(gun.fire())
	await wait_physics_frames(10)
	assert_eq(gun.last_hits.size(), 8)
	assert_eq(target.shots, 8)
	assert_false(gun.fire(), "pump must be racked")
