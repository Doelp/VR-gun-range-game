## Integration: the real pistol, magazine and target scenes in a physics world.
extends GutTest

var pistol: Weapon
var target: RangeTarget


func before_each() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child_autofree(floor_body)

	target = add_child_autofree(load("res://scenes/targets/target.tscn").instantiate())
	target.position = Vector3(0, 1.5, -5)

	pistol = add_child_autofree(load("res://scenes/weapons/pistol/pistol.tscn").instantiate())
	pistol.freeze = true
	pistol.position = Vector3(0, 1.5, 0)
	await wait_physics_frames(2)
	# aim the muzzle (not the grip) at the bullseye
	pistol.look_at(target.global_position + (pistol.global_position - pistol.get_node("Muzzle").global_position) * Vector3(1, 1, 0))
	await wait_physics_frames(2)


func _load_pistol(rounds := 15) -> Magazine:
	var mag: Magazine = add_child_autofree(load("res://scenes/weapons/pistol/pistol_magazine.tscn").instantiate())
	mag.rounds = rounds
	pistol.get_node("MagWell").pick_up_object(mag)
	return mag


func test_starts_unloaded_and_dry_fires() -> void:
	watch_signals(pistol)
	assert_false(pistol.fire())
	assert_signal_emitted(pistol, "dry_fired")


func test_magazine_seats_through_snap_zone() -> void:
	_load_pistol(15)
	assert_true(pistol.state.has_magazine())
	assert_eq(pistol.state.magazine_rounds, 15)


func test_shot_hits_target() -> void:
	_load_pistol()
	pistol.rack_or_release()
	assert_true(pistol.fire())
	assert_eq(target.shots, 0, "the bullet takes time to get there")
	await wait_physics_frames(10)
	assert_eq(target.shots, 1)
	assert_gt(target.last_points, 0)


func test_eject_returns_rounds_to_magazine() -> void:
	var mag := _load_pistol(15)
	pistol.rack_or_release()
	pistol.fire()
	pistol.eject_magazine()
	assert_false(pistol.state.has_magazine())
	assert_eq(mag.rounds, 13, "one chambered, one fired")
	assert_true(pistol.state.chambered)


func test_grabbing_magazine_out_by_hand_counts_as_eject() -> void:
	var mag := _load_pistol(10)
	# What XRToolsFunctionPickup does when a hand grabs from a snap zone
	pistol.get_node("MagWell").drop_object()
	await wait_physics_frames(1)
	assert_false(pistol.state.has_magazine())
	assert_eq(mag.rounds, 10)


func test_muzzle_flash_is_off_until_a_shot() -> void:
	var flash: OmniLight3D = pistol.get_node("Muzzle/MuzzleFlash")
	assert_false(flash.visible)
	_load_pistol()
	pistol.rack_or_release()
	pistol.fire()
	assert_true(flash.visible)
	await wait_seconds(0.2)
	assert_false(flash.visible)
