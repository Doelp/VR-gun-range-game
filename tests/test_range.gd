## Ballistics, hand-worked actions, drills, stats, settings, grip offsets and
## the range scene's director.
extends GutTest


# --- ballistics ------------------------------------------------------------

func test_bullets_drop_and_take_time() -> void:
	var near := Ballistics.at_distance(850.0, 0.0005, 0.0, 100.0)
	var far := Ballistics.at_distance(850.0, 0.0005, 0.0, 300.0)
	assert_almost_eq(near.time, 0.12, 0.01)
	assert_between(-near.height, 0.06, 0.09, "drop at 100 m")
	assert_between(-far.height, 0.6, 0.9, "drop at 300 m")
	assert_gt(far.time, near.time * 3.0, "drag slows it")


func test_zero_angle_puts_bullet_on_the_sight_line() -> void:
	var angle := Ballistics.zero_angle(850.0, 0.0005, 100.0, 0.055)
	assert_gt(angle, 0.0)
	assert_almost_eq(Ballistics.at_distance(850.0, 0.0005, angle, 100.0).height, 0.055, 0.001)


func test_spec_sets_ballistics_and_recoil_per_gun() -> void:
	var sniper := GunSpec.from_dict({"archetype": "sniper", "sight": "scope", "recoil": "heavy"}).to_weapon_data()
	var smg := GunSpec.from_dict({"archetype": "smg", "fire_mode": "auto", "recoil": "light"}).to_weapon_data()
	assert_gt(sniper.muzzle_velocity, smg.muzzle_velocity)
	assert_gt(sniper.muzzle_climb, smg.muzzle_climb * 5.0)
	assert_eq(sniper.zero_distance, 100.0)
	var pump := GunSpec.from_dict({"archetype": "shotgun", "action": "manual"}).to_weapon_data()
	assert_true(pump.pump_action)
	assert_true(pump.shotgun_shells)


# --- hand-worked actions -----------------------------------------------------

func test_rack_needs_a_full_stroke_and_return() -> void:
	var g := RackGesture.new(0.035)
	assert_false(g.update(0.02))
	assert_false(g.update(0.0), "half a stroke does nothing")
	assert_false(g.update(0.04))
	assert_false(g.update(0.02))
	assert_true(g.update(0.0))
	assert_false(g.update(0.0), "only once")


func test_letting_go_at_the_back_racks() -> void:
	var g := RackGesture.new(0.035)
	g.update(0.05)
	assert_true(g.release())
	assert_false(g.release())


func test_weapon_bullets_holes_and_casings() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child_autofree(floor_body)
	var world: Node3D = add_child_autofree(Node3D.new())
	var target: RangeTarget = load("res://scenes/targets/target.tscn").instantiate()
	target.position = Vector3(0, 1.56, -10)
	world.add_child(target)
	var gun := GunBuilder.build(GunSpec.from_dict({"archetype": "sniper", "action": "manual"}))
	gun.freeze = true
	gun.position = Vector3(0, 1.5, 0)
	world.add_child(gun)
	var mag := GunBuilder.build_magazine(GunSpec.from_dict(gun.get_meta("gun_spec")))
	world.add_child(mag)
	gun.state.insert_magazine(5)
	gun.work_action()
	await wait_physics_frames(2)
	assert_true(gun.fire())
	var before := world.find_children("*", "RigidBody3D", false, false).size()
	await wait_physics_frames(6)
	assert_eq(target.shots, 1)
	assert_gt(target.last_points, 0)
	assert_eq(target.find_children("*", "MeshInstance3D", false, false)
		.filter(func(n): return n.is_in_group("bullet_holes")).size(), 1)
	gun.work_action()
	assert_eq(world.find_children("*", "RigidBody3D", false, false).size(), before + 1, "bolt throws the case")
	target.reset()
	await wait_physics_frames(2)
	assert_eq(get_tree().get_nodes_in_group("bullet_holes").size(), 0)


# --- drills and stats --------------------------------------------------------

func test_plate_drill_times_until_all_down() -> void:
	var d := Drill.new()
	d.start(Drill.Kind.PLATES, 2, 1.0)
	assert_eq(d.tick(0.5), "")
	assert_eq(d.tick(0.6), "go")
	d.tick(1.25)
	assert_eq(d.target_down(false), "")
	d.tick(0.75)
	assert_eq(d.target_down(false), "done")
	assert_almost_eq(d.score_time(), 2.0, 0.001)
	assert_string_contains(d.summary(), "2.00 s")


func test_house_penalises_friendlies() -> void:
	var d := Drill.new()
	d.start(Drill.Kind.HOUSE, 1, 0.0)
	d.tick(0.01)
	d.tick(3.0)
	assert_eq(d.target_down(true), "")
	assert_eq(d.target_down(false), "done")
	assert_almost_eq(d.score_time(), 3.0 + Drill.NO_SHOOT_PENALTY, 0.02)


func test_popup_drill_counts_hits_and_misses() -> void:
	var d := Drill.new()
	d.start(Drill.Kind.POPUP, 0, 0.0)
	d.tick(0.01)
	var events: Array[String] = []
	for i in 200:
		var e := d.tick(0.1)
		if e == "raise" and d.rounds_left % 2 == 0:
			events.append(d.target_down(false))
		events.append(e)
		if d.state == Drill.State.DONE:
			break
	assert_eq(d.state, Drill.State.DONE)
	assert_eq(d.hits + d.misses, Drill.POPUP_ROUNDS)
	assert_eq(d.hits, 5)


func test_stats_accuracy_and_group() -> void:
	var s := RangeStats.new()
	s.shot_fired(1)
	s.shot_fired(2)
	s.target_hit(1, 7, Vector3(0, 0, 0), 9)
	s.target_hit(1, 7, Vector3(0.03, 0.04, 0), 8) # second pellet of shot 1
	assert_eq(s.points, 17)
	assert_eq(s.shots_on_target, 1)
	assert_almost_eq(s.accuracy(), 0.5, 0.001)
	assert_almost_eq(s.group_size(), 0.05, 0.001)
	s.reset()
	assert_eq(s.report().contains("Shots 0"), true)


func test_mover_sweeps_both_ways() -> void:
	assert_almost_eq(TargetMover.offset_at(0.0, 2.0), 0.0, 0.001)
	assert_almost_eq(TargetMover.offset_at(2.0, 2.0), 2.0, 0.001)
	assert_almost_eq(TargetMover.offset_at(6.0, 2.0), -2.0, 0.001)


# --- settings, rig and grip -------------------------------------------------

func _settings() -> GameSettings:
	var s := GameSettings.new()
	s.path = "user://test_settings_%d.cfg" % randi()
	return s


func test_settings_are_clamped_and_persist() -> void:
	var s := _settings()
	s.set_value("snap_angle", 500)
	s.set_value("teleport", "yes please")
	s.set_value("left_handed", true)
	assert_eq(s.get_value("snap_angle"), 90.0)
	assert_eq(s.get_value("teleport"), false)
	var again := GameSettings.new()
	again.path = s.path
	again.load_file()
	assert_eq(again.get_value("left_handed"), true)
	DirAccess.remove_absolute(s.path)


func _floor() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child_autofree(floor_body)


func test_rig_applies_handedness_turning_and_seated_boost() -> void:
	_floor()
	var rig: PlayerRig = load("res://scenes/player/player.tscn").instantiate()
	rig.settings = _settings()
	add_child_autofree(rig)
	await wait_physics_frames(20)
	assert_true(rig.get_node("LeftHand/MovementDirect").enabled)
	assert_false(rig.get_node("RightHand/MovementDirect").enabled)
	assert_true(rig.get_node("RightHand/MovementTurn").enabled)
	assert_false(rig.get_node("LeftHand/FunctionTeleport").enabled)
	var standing := rig.global_position.y
	rig.settings.set_value("left_handed", true)
	rig.settings.set_value("teleport", true)
	rig.settings.set_value("seated_boost", 0.5)
	await wait_physics_frames(90)
	assert_false(rig.get_node("LeftHand/MovementDirect").enabled)
	assert_false(rig.get_node("RightHand/MovementDirect").enabled, "teleporting instead")
	assert_true(rig.get_node("RightHand/FunctionTeleport").enabled)
	assert_true(rig.get_node("LeftHand/MovementTurn").enabled)
	assert_almost_eq(rig.global_position.y - standing, 0.5, 0.08, "view raised")
	rig.settings.set_value("seated_boost", 0.0)
	await wait_physics_frames(90)
	assert_almost_eq(rig.global_position.y, standing, 0.08, "and lowered again")
	DirAccess.remove_absolute(rig.settings.path)


func test_grip_offset_moves_the_grab_point() -> void:
	var old := GripOffsets.path
	GripOffsets.path = "user://test_grip_%d.cfg" % randi()
	var gun: Weapon = add_child_autofree(load("res://scenes/weapons/pistol/pistol.tscn").instantiate())
	gun.freeze = true
	var point: Node3D = gun.get_node("GrabPointHandRight")
	var base := point.transform
	GripOffsets.save_offset(gun.grip_key(), Vector3(0, 0, -0.02), 0.0)
	gun.apply_grip_offset()
	# moving the gun forward in the hand moves the grab point back on the gun
	assert_almost_eq((point.transform.origin - base.origin).length(), 0.02, 0.0001)
	GripOffsets.save_offset(gun.grip_key(), Vector3(9, 0, 0), 0.0)
	assert_almost_eq(GripOffsets.load_offset(gun.grip_key()).position.x, GripOffsets.MAX_POS, 0.0001)
	DirAccess.remove_absolute(GripOffsets.path)
	GripOffsets.path = old


# --- the range scene ---------------------------------------------------------

# loaded up front: the XR viewport scene logs a harmless engine error on first load
const RANGE := preload("res://scenes/range/range.tscn")

func _range() -> Node3D:
	var scene: Node3D = RANGE.instantiate()
	scene.get_node("StartXR").free()
	scene.get_node("Fabricator").free()
	scene.get_node("Console").free() # its viewport needs a real renderer
	var director: RangeDirector = scene.get_node("Director")
	director.best_path = "user://test_best_%d.cfg" % randi()
	add_child_autofree(scene)
	return scene


func test_director_builds_range_and_moves_lane_target() -> void:
	var scene := _range()
	var d: RangeDirector = scene.get_node("Director")
	await wait_physics_frames(2)
	assert_eq(d.plates.size(), 5)
	assert_eq(d.long_targets.size(), 4)
	assert_gt(d.popups.size(), 3)
	assert_gt(d.house.filter(func(t): return t.no_shoot).size(), 0)
	d.set_lane_distance(500.0)
	assert_eq(d.lane_distance(), RangeDirector.MAX_DISTANCE)
	d.set_lane_distance(25.0)
	assert_almost_eq(scene.get_node("Target5m").position.z, -25.0, 0.001)


func test_director_runs_a_plate_drill_and_saves_the_best_time() -> void:
	var scene := _range()
	var d: RangeDirector = scene.get_node("Director")
	await wait_physics_frames(2)
	d.start_drill(Drill.Kind.PLATES, 0.0)
	await wait_process_frames(5) # the drill clock runs in _process
	for plate in d.plates:
		assert_gt(plate.hit({"position": plate.global_position}), 0)
	assert_eq(d.drill.state, Drill.State.DONE)
	assert_gt(d.best_time(Drill.Kind.PLATES), 0.0)
	d.reset_all()
	assert_true(d.plates[0].up)
	DirAccess.remove_absolute(d.best_path)


func test_reset_cans_puts_them_back() -> void:
	var scene := _range()
	var d: RangeDirector = scene.get_node("Director")
	await wait_physics_frames(20)
	var can: RigidBody3D = scene.get_node("Can1")
	var home := can.global_position
	can.apply_impulse(Vector3(0.1, 0.1, -0.2))
	await wait_physics_frames(30)
	d.reset_cans()
	await wait_physics_frames(2)
	assert_lt(can.global_position.distance_to(home), 0.05)


func test_console_builds_and_reports() -> void:
	var ui: Control = load("res://scenes/console/console_ui.tscn").instantiate()
	add_child_autofree(ui)
	await wait_frames(2)
	assert_eq(ui.tabs.get_tab_count(), 3)
	Diagnostics.clear()
	Diagnostics.report("something broke")
	assert_string_contains(ui.debug_text(), "something broke")
	assert_null(ui.held_weapon())
	ui.nudge_grip(Vector3.ONE, 1.0) # nothing held: no-op
	Diagnostics.clear()


# --- the firing line ----------------------------------------------------------

func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	return get_tree().root.world_3d.direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, mask))


func test_players_stop_at_the_line_but_shots_pass() -> void:
	var scene := _range()
	await wait_physics_frames(2)
	var player_mask: int = scene.get_node("Player/PlayerBody").collision_mask
	for x in [-16.0, -8.0, -4.9, -1.9, 1.7, 5.0, 10.0, 12.5]:
		var from := Vector3(x, 1.8, 0.5)
		var to := Vector3(x, 1.8, -3.0)
		assert_false(_ray(from, to, player_mask).is_empty(), "blocked at %s" % x)
		assert_true(_ray(from, to, Weapon.new().hit_mask).is_empty(), "shots pass at %s" % x)
	# the shoot house stays open from behind, but not out of its side
	assert_true(_ray(Vector3(17, 1.8, 3), Vector3(17, 1.8, -0.5), player_mask).is_empty())
	assert_false(_ray(Vector3(14, 3.5, -5), Vector3(11, 3.5, -5), player_mask).is_empty())


func test_booths_have_targets_that_move() -> void:
	var scene := _range()
	var line: FiringLine = scene.get_node("Director").firing_line
	assert_eq(line.targets.size(), 2)
	assert_eq(line.distance(0), 7.0)
	(line.get_node("Farther1") as ArcadeButton).press()
	assert_eq(line.distance(0), 10.0)
	for i in 5:
		(line.get_node("Nearer1") as ArcadeButton).press()
	assert_eq(line.distance(0), FiringLine.MIN_DISTANCE)


func test_things_lost_downrange_come_back() -> void:
	var scene := _range()
	await wait_physics_frames(2)
	var pistol: Node3D = scene.get_node("Pistol")
	var mag: Node3D = scene.get_node("Magazine1")
	pistol.global_position = Vector3(3.0, 0.3, -6)
	mag.global_position = Vector3(-6.0, 0.3, -4)
	var line: FiringLine = scene.get_node("Director").firing_line
	await wait_seconds(FiringLine.RETURN_AFTER + 1.0)
	assert_lt(pistol.global_position.distance_to(line.home_of(pistol).origin), 0.2)
	assert_lt(mag.global_position.distance_to(line.home_of(mag).origin), 0.2)


func test_every_booth_has_a_gun_and_restocks() -> void:
	var scene := _range()
	var line: FiringLine = scene.get_node("Director").firing_line
	await wait_physics_frames(30)
	assert_eq(line.kits.size(), 5)
	var gun: Weapon = line.kits[3][0].item
	var mag: Magazine = line.kits[3][1].item
	assert_lt(gun.global_position.distance_to(line.kits[3][0].home.origin), 0.01, "rests on its cradle")
	assert_lt(mag.global_position.y - 0.93, 0.05)
	assert_gt(mag.global_position.y, 0.9, "on the bench, not through it")
	mag.rounds = 0
	gun.global_position = Vector3(2, 1, 1)
	(line.get_node("Restock4") as ArcadeButton).press()
	await wait_physics_frames(2)
	assert_eq(mag.rounds, mag.capacity)
	assert_lt(gun.global_position.distance_to(line.kits[3][0].home.origin), 0.01)


func test_reaction_drill_rules() -> void:
	var d := Drill.new()
	d.start(Drill.Kind.REACTION, 0, 0.0)
	d.tick(0.01)
	assert_eq(d.reaction_hit(true), "", "nothing is lit yet")
	assert_eq(d.penalties, 1)
	d.penalties = 0
	var last := ""
	for i in Drill.REACTION_ROUNDS:
		assert_eq(d.tick(1.1), "light")
		d.tick(0.5)
		last = d.reaction_hit(true, 1.0)
	assert_eq(last, "done")
	assert_almost_eq(d.reaction_time(), 0.5, 0.001)


func test_points_drills() -> void:
	var d := Drill.new()
	d.start(Drill.Kind.SCORE, 0, 0.0)
	d.tick(0.01)
	d.add_points(8 * RangeDirector.distance_multiplier(25.0))
	assert_eq(d.score, 24)
	assert_eq(d.tick(Drill.SCORE_TIME), "done")
	d.add_points(10)
	assert_eq(d.score, 24, "nothing after the clock")


func test_moving_targets_drill_runs_and_tidies_up() -> void:
	var scene := _range()
	var d: RangeDirector = scene.get_node("Director")
	await wait_physics_frames(2)
	assert_false(d.movers[0].visible)
	d.start_drill(Drill.Kind.MOVERS, 0.0)
	await wait_process_frames(5)
	assert_true(d.movers[2].visible and d.movers[2].up)
	assert_gt(d.movers[2].hit({"position": d.movers[2].global_position}), 0)
	assert_eq(d.drill.score, 30)
	d.stop_drill()
	assert_false(d.movers[0].visible)
	DirAccess.remove_absolute(d.best_path)
