## Render a desktop screenshot of the range (no headset needed).
## Needs a display + GPU driver; in a headless Linux box use Xvfb + Mesa:
##   xvfb-run -s "-screen 0 1600x900x24" godot --rendering-driver vulkan \
##       res://tools/screenshot.tscn -- out=/abs/path/screenshot.png [view=fabricator|console|scope|lounge|free from=x,y,z at=x,y,z]
## Default view: the pistol is placed in the right hand, aimed at the 5 m
## target, and fires a few real shots first, so this also exercises the firing
## path end to end. view=fabricator: the fabricator station with a gun printed
## from a fixed spec (no AI call).
extends Node

const SIZE := Vector2i(1600, 900)

## A spec the Claude Code backend produced for "compact suppressed SMG, tan
## with black accents, drum magazine, red dot".
const SAMPLE_SPEC := {"name": "Dune Whisper", "archetype": "smg", "fire_mode": "auto", "action": "self_loading", "magazine_capacity": 50, "fire_rate_rpm": 850.0, "damage": 18.0, "barrel_length_cm": 14.0, "receiver_length_cm": 26.0, "stock": "skeleton", "sight": "red_dot", "magazine_style": "drum", "foregrip": true, "suppressor": true, "body_color": "#c2a878", "accent_color": "#1e1e1e", "recoil": "light", "description": "A compact, quiet bullet hose in desert tan, with a fat drum and a red dot.", "source": "claude_code"}


func _ready() -> void:
	var out := "screenshot.png"
	var view := "range"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.substr(4)
		elif arg.begins_with("view="):
			view = arg.substr(5)

	var tree := get_tree()
	var root := tree.root
	DisplayServer.window_set_size(SIZE)
	var range_scene: Node3D = load("res://scenes/range/range.tscn").instantiate()
	range_scene.get_node("StartXR").free() # no headset: skip OpenXR init
	add_child(range_scene)

	var cam := Camera3D.new()
	cam.fov = 70
	range_scene.add_child(cam)
	cam.look_at_from_position(Vector3(0.05, 1.65, 0.25), Vector3(0, 1.2, -5))
	cam.current = true

	for i in 60:
		await tree.physics_frame

	if view == "fabricator":
		await _fabricator_view(range_scene, cam)
		await _save(root, out)
		print("saved %s" % out)
		tree.quit()
		return

	if view == "console":
		cam.look_at_from_position(Vector3(-0.3, 1.65, 0.1), Vector3(0.85, 1.4, -0.45))
		for i in 30:
			await tree.physics_frame
		await _save(root, out)
		print("saved %s" % out)
		tree.quit()
		return
	if view == "lounge":
		# from a seat on the middle of the long couch
		cam.fov = 80
		cam.look_at_from_position(Vector3(0, 1.45, 8.6), Vector3(0, 1.1, 12.9))
		var tv: Television = range_scene.get_node("Lounge").tv
		if OS.get_cmdline_user_args().has("tv=on"):
			tv.toggle() # mirrors this X display
			for i in 120:
				await tree.process_frame
		await _save(root, out)
		tv.stream.stop()
		print("saved %s" % out)
		tree.quit()
		return
	if view == "free":
		var from := Vector3.ZERO
		var at := Vector3.ZERO
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("from="):
				var v := arg.substr(5).split_floats(",")
				from = Vector3(v[0], v[1], v[2])
			elif arg.begins_with("at="):
				var v := arg.substr(3).split_floats(",")
				at = Vector3(v[0], v[1], v[2])
		cam.fov = 80
		cam.look_at_from_position(from, at)
		await _save(root, out)
		print("saved %s" % out)
		tree.quit()
		return
	if view == "scope":
		await _scope_view(range_scene, cam)
		await _save(root, out)
		print("saved %s" % out)
		tree.quit()
		return

	var pistol: Weapon = range_scene.get_node("Pistol")
	var mag: Magazine = range_scene.get_node("Magazine1")
	var target: Node3D = range_scene.get_node("Target5m")
	pistol.freeze = true
	pistol.global_position = Vector3(0.2, 1.3, -0.5)
	pistol.look_at(target.global_position + Vector3(0.03, 0.02, 0))
	await tree.physics_frame
	pistol.get_node("MagWell").pick_up_object(mag)
	pistol.rack_or_release()
	for i in 5:
		pistol.fire()
		for f in 10:
			await tree.physics_frame

	await _save(root, out)
	print("saved %s; target score %d over %d shots" % [out, target.total_score, target.shots])
	tree.quit()


## A scoped rifle held at the long lane, looking through the glass.
func _scope_view(range_scene: Node3D, cam: Camera3D) -> void:
	var gun := GunBuilder.build(GunSpec.from_dict({"name": "Longshot", "archetype": "sniper",
		"action": "manual", "sight": "scope", "stock": "fixed"}))
	gun.freeze = true
	range_scene.add_child(gun)
	gun.global_position = Vector3(RangeDirector.LONG_LANE_X - 1.0, 1.5, -0.5)
	gun.look_at(gun.global_position + Vector3(0, 0, -100))
	var view: ScopeView = gun.get_node("Model/ScopeView")
	await get_tree().physics_frame
	view.set_process(false) # nobody is holding it: drive the scope by hand
	view._viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view._camera.global_transform = Transform3D(view.global_basis, view.to_global(view.objective_offset))
	var eye := view.global_position + view.global_basis.z * 0.09
	cam.fov = 40
	cam.near = 0.01
	cam.look_at_from_position(eye, view.global_position)
	for i in 20:
		await get_tree().physics_frame


func _fabricator_view(range_scene: Node3D, cam: Camera3D) -> void:
	var fab: Fabricator = range_scene.get_node("Fabricator")
	fab.save_dir = "user://screenshot_guns" # don't touch the real saved guns
	var old := DirAccess.open(fab.save_dir)
	if old:
		for f in old.get_files():
			old.remove(f)
	var spec := GunSpec.from_dict(SAMPLE_SPEC)
	fab.save_spec(spec)
	var gun := fab.print_gun(spec)
	var ui := fab.get_node("Screen/Viewport").get_child(0)
	ui.get_node("%Description").text = "compact suppressed SMG, tan with black accents, drum magazine, red dot"
	fab._set_status("Printed \"%s\" via Claude Code (subscription)." % spec.name)
	for i in 90:
		await get_tree().physics_frame
	gun.freeze = true
	cam.look_at_from_position(Vector3(-0.1, 1.75, 0.65), Vector3(-0.05, 1.15, 1.75))


func _save(root: Viewport, out: String) -> void:
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
