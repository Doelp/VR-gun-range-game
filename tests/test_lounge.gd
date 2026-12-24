## Sitting down, the TV's desktop stream and the building around it all.
extends GutTest


func test_seated_origin_puts_the_head_on_the_seat_facing_forward() -> void:
	# head 1.7 m up, stepped off centre and turned in the play space
	var head := Transform3D(Basis(Vector3.UP, 0.8), Vector3(0.4, 1.7, -0.3))
	var eyes := Vector3(1, 1.15, 9)
	var origin := PlayerRig.seated_origin(eyes, PI, head)
	var placed := origin * head
	assert_almost_eq(placed.origin, eyes, Vector3.ONE * 0.001)
	assert_almost_eq(-placed.basis.z, Vector3(0, 0, 1), Vector3.ONE * 0.001)
	assert_almost_eq(origin.basis.y, Vector3.UP, Vector3.ONE * 0.001, "never tilted")


func test_sit_and_stand() -> void:
	var rig: PlayerRig = load("res://scenes/player/player.tscn").instantiate()
	rig.settings = GameSettings.new()
	rig.settings.path = "user://test_settings.cfg"
	add_child_autofree(rig)
	var lounge: Lounge = add_child_autofree(Lounge.new())
	var seat := lounge.seats[1]
	rig.sit(seat)
	var camera: Node3D = rig.get_node("XRCamera3D")
	assert_almost_eq(camera.global_position, seat.eye_position(), Vector3.ONE * 0.001)
	assert_false(rig.get_node("PlayerBody").enabled)
	rig.stand_up()
	assert_null(rig.seat)
	assert_true(rig.get_node("PlayerBody").enabled)
	assert_almost_eq(camera.global_position.x, seat.stand_position().x, 0.05)
	assert_almost_eq(camera.global_position.z, seat.stand_position().z, 0.2)
	assert_almost_eq(rig.global_position.y, 0.0, 0.05, "back at standing height")


func test_seats_face_the_tv() -> void:
	var lounge: Lounge = add_child_autofree(Lounge.new())
	assert_eq(lounge.seats.size(), 7)
	for seat in lounge.seats:
		var to_tv := lounge.tv.global_position - seat.global_position
		to_tv.y = 0.0
		assert_gt((-seat.global_basis.z).dot(to_tv.normalized()), 0.6)


func test_capture_commands() -> void:
	var windows := DesktopStream.commands("Windows", 1)
	assert_eq(windows.size(), 2)
	assert_string_contains(" ".join(windows[0]), "ddagrab=output_idx=1")
	assert_has(Array(windows[1]), "gdigrab")
	assert_has(Array(DesktopStream.commands("Linux", 0, ":5")[0]), ":5")
	assert_eq(DesktopStream.commands("Android", 0), [])


## Runs a real FFmpeg on a generated test pattern instead of a screen.
func test_stream_reads_frames_and_falls_back() -> void:
	var path := ProcessRunner.find_program("ffmpeg")
	if path.is_empty():
		pending("ffmpeg not installed")
		return
	var stream: DesktopStream = add_child_autofree(DesktopStream.new())
	stream.ffmpeg_path = path
	stream.commands_override = [
		DesktopStream._command(["-f", "lavfi", "-i", "no_such_source"]),
		DesktopStream._command(["-re", "-f", "lavfi", "-i", "color=c=red:size=640x480:rate=30"]),
	]
	stream.start()
	for i in 600:
		if stream.texture != null:
			break
		await wait_seconds(0.02)
	assert_not_null(stream.texture, "second command delivers after the first fails")
	if stream.texture:
		var pixel := stream.texture.get_image().get_pixel(640, 360)
		assert_gt(pixel.r, 0.8)
		assert_lt(pixel.g, 0.2)
	stream.stop()
	assert_false(stream.is_running())


func test_walls_stop_bullets() -> void:
	add_child_autofree(Facility.new())
	await wait_physics_frames(2)
	var space := get_tree().root.world_3d.direct_space_state
	for direction in [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.UP]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(0, 2, 0), Vector3(0, 2, 0) + direction * 60.0, 1)
		assert_false(space.intersect_ray(query).is_empty(), str(direction))


## The scenery must not wall off the way between the range and the lounge.
func test_lounge_doorways_are_open() -> void:
	add_child_autofree(Lounge.new())
	await wait_physics_frames(2)
	var space := get_tree().root.world_3d.direct_space_state
	for x in [-3.0, 3.0]:
		for height in [0.3, 1.2, 2.0]:
			var query := PhysicsRayQueryParameters3D.create(Vector3(x, height, 3.0), Vector3(x, height, 5.0), 1)
			assert_true(space.intersect_ray(query).is_empty(), "%s at %s" % [x, height])
	for child in find_children_of_type(get_children()):
		var world: AABB = child.global_transform * child.get_aabb()
		assert_false(world.intersects(AABB(Vector3(2.4, 0.1, 3.9), Vector3(1.2, 2.0, 0.3))), "scenery in the doorway")


func find_children_of_type(roots: Array) -> Array:
	var found := []
	for root in roots:
		found.append_array(root.find_children("*", "MeshInstance3D", true, false))
	return found


func test_tv_points_map_to_desktop_pixels() -> void:
	var area := Rect2i(1920, 0, 2560, 1440)
	assert_eq(DesktopMouse.desktop_point(Vector2(0.5, 0.5), area), Vector2i(3200, 720))
	assert_eq(DesktopMouse.desktop_point(Vector2(0, 0), area), Vector2i(1920, 0))
	# a 16:10 screen has black bars at the sides
	var narrow := Rect2i(0, 0, 1920, 1200)
	assert_null(DesktopMouse.desktop_point(Vector2(0.02, 0.5), narrow))
	assert_eq(DesktopMouse.desktop_point(Vector2(0.5, 0.5), narrow), Vector2i(960, 600))


func test_tv_mouse_presses_once_and_releases() -> void:
	var mouse: DesktopMouse = add_child_autofree(DesktopMouse.new())
	var sent: Array[String] = []
	mouse.sink = func(line): sent.append(line)
	mouse.move(Vector2i(10, 20))
	mouse.press("left")
	mouse.press("right")
	mouse.press("middle")
	mouse.release()
	mouse.release()
	assert_eq(sent, ["move 10 20", "down left", "up left"] as Array[String])
