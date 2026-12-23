## Darts and hoop scoring, the pinball physics and the game room.
extends GutTest


func before_each() -> void:
	Scores.path = "user://test_arcade.cfg"
	DirAccess.remove_absolute(Scores.path)


func after_all() -> void:
	DirAccess.remove_absolute("user://test_arcade.cfg")
	Scores.path = "user://arcade.cfg"


func _at(radius: float, degrees: float) -> Vector2:
	return Vector2(sin(deg_to_rad(degrees)), cos(deg_to_rad(degrees))) * radius


func test_dart_scoring() -> void:
	assert_eq(DartRules.score(Vector2.ZERO), 50)
	assert_eq(DartRules.score(_at(0.012, 90)), 25)
	assert_eq(DartRules.score(_at(0.05, 0)), 20)
	assert_eq(DartRules.score(_at(0.103, 0)), 60)
	assert_eq(DartRules.score(_at(0.166, 90)), 12, "double six, to the right")
	assert_eq(DartRules.score(_at(0.05, 180)), 3)
	assert_eq(DartRules.score(_at(0.05, 351)), 20, "sectors are centred")
	assert_eq(DartRules.score(_at(0.05, 342)), 5)
	assert_eq(DartRules.score(_at(0.2, 0)), 0)


func test_counting_down_and_busting() -> void:
	var rules := DartRules.new()
	rules.add(60)
	rules.add(60)
	rules.add(60)
	assert_eq(rules.remaining, 321)
	assert_eq(rules.turn, 180)
	rules.remaining = 50
	rules.add(20)
	rules.add(40)
	assert_true(rules.is_bust())
	assert_eq(rules.remaining, 50, "the turn is undone")
	rules.add(1)
	assert_eq(rules.remaining, 50, "and stays undone")
	rules.add(50)
	assert_eq(rules.remaining, 0)


func test_thrown_dart_sticks_and_scores() -> void:
	var darts: Darts = add_child_autofree(Darts.new())
	await wait_physics_frames(2)
	var dart := darts.darts[0]
	# aimed flat at the triple 20 from close up, allowing for the drop
	var speed := 8.0
	var from := Vector3(0, Darts.HEIGHT + 0.103 * Darts.SCALE, 0.6)
	var time := (from.z - 0.03) / speed
	dart.global_position = from
	dart.throw(Vector3(0, 0.5 * Dart.GRAVITY * time, -speed))
	await wait_physics_frames(30)
	assert_false(dart.flying)
	assert_eq(darts.rules.turn, 60)
	assert_eq(darts.rules.remaining, 441)


func test_hoop_crossing() -> void:
	var hoop := Vector3(0, 2, -2)
	assert_true(HoopRules.went_through(Vector3(0, 2.1, -2), Vector3(0, 1.9, -2), hoop, 0.17))
	assert_false(HoopRules.went_through(Vector3(0, 1.9, -2), Vector3(0, 2.1, -2), hoop, 0.17), "from below")
	assert_false(HoopRules.went_through(Vector3(0.3, 2.1, -2), Vector3(0.3, 1.9, -2), hoop, 0.17), "outside")


func test_hoop_round() -> void:
	var rules := HoopRules.new()
	rules.basket()
	assert_eq(rules.score, 0, "nothing before the start")
	rules.start()
	rules.basket()
	rules.tick(HoopRules.LENGTH - 5.0)
	rules.basket()
	assert_eq(rules.score, 5)
	assert_true(rules.tick(6.0))
	assert_false(rules.running())


func test_dropped_ball_scores_and_rolls_back() -> void:
	var hoops: Hoops = add_child_autofree(Hoops.new())
	hoops.start()
	await wait_physics_frames(2)
	var ball := hoops.balls[0]
	ball.global_position = Hoops.HOOP + Vector3(0, 0.3, 0)
	ball.linear_velocity = Vector3.ZERO
	hoops._last[ball] = ball.position
	await wait_seconds(4.0)
	assert_eq(hoops.rules.score, 2)
	assert_gt(ball.position.z, -0.6, "rolled back down to the player")
	assert_gt(ball.position.y, Hoops.LOW)


func _inside(sim: PinballSim) -> bool:
	return absf(sim.position.x) < 0.28 and sim.position.y > -0.55 and sim.position.y < 0.6


func test_pinball_launches_scores_and_drains() -> void:
	var sim := PinballSim.new()
	sim.start()
	for power in [0.2, 0.9, 0.55]:
		assert_true(sim.in_lane)
		sim.set_plunger(true)
		sim.advance(0.05)
		sim.charge = power
		sim.set_plunger(false)
		var time := 0.0
		var balls := sim.balls_left
		var left_lane := false
		while sim.balls_left == balls and not sim.in_lane and time < 180.0:
			sim.advance(1.0 / 90.0)
			time += 1.0 / 90.0
			left_lane = left_lane or sim.position.x < 0.2
			if not _inside(sim):
				fail_test("ball escaped at %s" % sim.position)
				return
		assert_true(left_lane, "the launch reaches the table")
		assert_lt(time, 180.0, "the ball drains eventually")
	assert_false(sim.playing())


func test_flipper_throws_the_ball_up() -> void:
	var sim := PinballSim.new()
	sim.start()
	sim.in_lane = false
	sim.position = sim.flipper_tip(0).lerp(PinballSim.flipper_pivot(0), 0.35) + Vector2(0, -0.022)
	sim.set_flipper(0, true)
	sim.advance(0.05)
	assert_lt(sim.velocity.y, -0.5)


func test_pinball_triggers_start_and_launch() -> void:
	var table: Pinball = add_child_autofree(Pinball.new())
	table.control(true, false)
	assert_false(table.sim.playing(), "a trigger already held does nothing")
	table.control(false, false)
	table.control(false, true)
	assert_true(table.sim.playing())
	table.control(false, true)
	assert_true(table.sim.in_lane, "the starting pull doesn't launch")
	table.control(false, false)
	table.control(false, true)
	table.sim.advance(0.04)
	table.control(false, false)
	assert_false(table.sim.in_lane)
	assert_true(Pinball.is_at_table(Vector3(0, 1.7, 0.9)))
	assert_false(Pinball.is_at_table(Vector3(0, 1.7, -1.0)))


func test_best_scores() -> void:
	assert_true(Scores.submit("hoops", 10))
	assert_false(Scores.submit("hoops", 8))
	assert_eq(Scores.best("hoops"), 10)


## The way from the lounge into the game room is clear.
func test_game_room_doorway_is_open() -> void:
	add_child_autofree(Lounge.new())
	add_child_autofree(GameRoom.new())
	await wait_physics_frames(2)
	var space := get_tree().root.world_3d.direct_space_state
	for z in [8.8, 9.5, 10.2]:
		for height in [0.3, 1.2, 2.0]:
			var query := PhysicsRayQueryParameters3D.create(Vector3(5.2, height, z), Vector3(7.0, height, z), 1)
			assert_true(space.intersect_ray(query).is_empty(), "%s at %s" % [z, height])
