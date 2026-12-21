## Render a desktop screenshot of the range (no headset needed).
## Needs a display + GPU driver; in a headless Linux box use Xvfb + Mesa:
##   xvfb-run -s "-screen 0 1600x900x24" godot --rendering-driver vulkan \
##       res://tools/screenshot.tscn -- out=/abs/path/screenshot.png
## The pistol is placed in the right hand, aimed at the 5 m target, and fires
## a few real shots first, so this also exercises the firing path end to end.
extends Node

const SIZE := Vector2i(1600, 900)


func _ready() -> void:
	var out := "screenshot.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.substr(4)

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

	for i in 30:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("saved %s (%dx%d); target score %d over %d shots" % [out, img.get_width(), img.get_height(), target.total_score, target.shots])
	tree.quit()
