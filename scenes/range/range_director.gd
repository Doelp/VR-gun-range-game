## Runs the range beyond the basic lane: builds the steel rack, pop-ups, long
## lane and shoot house, moves the lane target, resets things, runs drills and
## keeps the scoreboard.
class_name RangeDirector
extends Node3D

signal updated

const BUZZER := preload("res://assets/audio/buzzer.wav")
const TARGET_SCENE := preload("res://scenes/targets/target.tscn")
const MIN_DISTANCE := 5.0
const MAX_DISTANCE := 100.0
const LONG_LANE_X := -16.0
const HOUSE_X := 17.0
const PLACES := {
	"Firing line": Vector3(0, 0, 0),
	"Long range": Vector3(LONG_LANE_X, 0, 0),
	"Shoot house": Vector3(HOUSE_X, 0, 3),
	"Lounge": Vector3(3, 0, 5),
	"Game room": Vector3(7.5, 0, 8),
}
## Yaw to arrive with, where it isn't downrange.
const FACING := {"Lounge": PI, "Game room": -PI / 2}
const BEST_PATH := "user://drill_best.cfg"

## The adjustable lane target and the knock-over cans (in the range scene).
@export var lane_target: Node3D
@export var cans: Array[RigidBody3D] = []

var stats := RangeStats.new()
var drill := Drill.new()
var plates: Array[PopTarget] = []
var popups: Array[PopTarget] = []
var house: Array[PopTarget] = []
var movers: Array[PopTarget] = []
var long_targets: Array[RangeTarget] = []
var mover: TargetMover
var firing_line: FiringLine
var best_path := BEST_PATH

var _can_homes: Array[Transform3D] = []
var _board: Label3D
var _raised: PopTarget
var _lit: PopTarget
var _mover_time := 0.0


func _ready() -> void:
	add_to_group("range_director")
	add_to_group("shot_listeners")
	for can in cans:
		_can_homes.append(can.global_transform)
	firing_line = FiringLine.new()
	firing_line.name = "FiringLine"
	add_child(firing_line)
	_build_plates()
	_build_popups()
	_build_movers()
	_build_long_lane()
	_build_house()
	_build_board()
	if lane_target:
		mover = TargetMover.new()
		lane_target.add_child(mover)
	_refresh()


func lane_distance() -> float:
	return -lane_target.position.z if lane_target else 0.0


func set_lane_distance(metres: float) -> void:
	if lane_target == null:
		return
	var moving := mover.active
	mover.stop()
	lane_target.position = Vector3(0, lane_target.position.y, -clampf(metres, MIN_DISTANCE, MAX_DISTANCE))
	if moving:
		mover.start()
	_refresh()


func set_moving(on: bool) -> void:
	if mover:
		if on:
			mover.start()
		else:
			mover.stop()


func reset_cans() -> void:
	for i in cans.size():
		var can := cans[i]
		can.linear_velocity = Vector3.ZERO
		can.angular_velocity = Vector3.ZERO
		PhysicsServer3D.body_set_state(can.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, _can_homes[i])
		can.global_transform = _can_homes[i]
		Effects.clear_holes(can)


## Stand everything back up, wipe holes and zero the scoreboard.
func reset_all() -> void:
	drill.stop()
	stats.reset()
	for t in plates + house:
		t.set_up(true)
		Effects.clear_holes(t)
	for t in popups:
		t.set_up(false)
	_clear_drill_targets()
	for t in find_children("*", "RangeTarget", true, false):
		t.reset()
	if lane_target:
		lane_target.reset()
	reset_cans()
	_refresh()


func start_drill(kind: Drill.Kind, delay := -1.0) -> void:
	for t in plates + house:
		t.set_up(true)
	for t in popups:
		t.set_up(false)
	_clear_drill_targets()
	_mover_time = 0.0
	var count := plates.size() if kind == Drill.Kind.PLATES else \
		house.filter(func(t): return not t.no_shoot).size()
	drill.start(kind, count, delay if delay >= 0.0 else randf_range(1.5, 3.5))
	if kind == Drill.Kind.HOUSE:
		go_to("Shoot house")
	else:
		go_to("Firing line")
	if kind == Drill.Kind.MOVERS:
		for t in movers:
			t.visible = true
			t.set_up(true, false)
	_refresh()


func stop_drill() -> void:
	drill.stop()
	for t in popups:
		t.set_up(false)
	_clear_drill_targets()
	_refresh()


func go_to(place: String) -> void:
	var rig := get_tree().get_first_node_in_group("player_rig") as Node3D
	if rig == null or not PLACES.has(place):
		return
	if rig is PlayerRig:
		rig.stand_up()
	var body := rig.get_node_or_null("PlayerBody") as XRToolsPlayerBody
	if body:
		body.teleport(Transform3D(Basis(Vector3.UP, FACING.get(place, 0.0)), PLACES[place]))
		body.velocity = Vector3.ZERO


func best_time(kind: Drill.Kind) -> float:
	var cfg := ConfigFile.new()
	cfg.load(best_path)
	return float(cfg.get_value("best", Drill.NAMES[kind], 0.0))


func on_shot_fired(_weapon: Weapon, shot_id: int) -> void:
	stats.shot_fired(shot_id)
	_refresh()


func on_shot_impact(_weapon: Weapon, shot_id: int, collider: Object, position: Vector3, points: int) -> void:
	if collider is RangeTarget or collider is PopTarget:
		stats.target_hit(shot_id, collider.get_instance_id(), position, points)
		if drill.kind == Drill.Kind.SCORE:
			drill.add_points(points * distance_multiplier(-position.z))
		_refresh()


## Farther hits are worth more: x1 to 10 m, x2 to 20 m and so on.
static func distance_multiplier(metres: float) -> int:
	return clampi(ceili(metres / 10.0), 1, 30)


func _process(delta: float) -> void:
	if drill.state == Drill.State.IDLE or drill.state == Drill.State.DONE:
		return
	_act(drill.tick(delta))
	if drill.kind == Drill.Kind.MOVERS and drill.state == Drill.State.RUNNING:
		_mover_time += delta
		for i in movers.size():
			# each at its own speed, the far one quickest
			movers[i].position.x = TargetMover.offset_at(_mover_time * (1.2 + i * 0.6) + i * 2.0, 4.5)
	_refresh()


func _act(event: String) -> void:
	match event:
		"go":
			Effects.play_at(self, BUZZER, _listener_position())
		"raise":
			_raised = popups[randi() % popups.size()]
			_raised.set_up(true)
		"drop":
			if _raised:
				_raised.set_up(false)
		"light":
			_lit = plates[randi() % plates.size()]
			_lit.set_lit(true)
		"done":
			if _raised:
				_raised.set_up(false)
			_record_best()
			_clear_drill_targets()


func _on_knocked_down(target: PopTarget) -> void:
	if drill.state == Drill.State.RUNNING and drill.kind == Drill.Kind.REACTION and target in plates:
		var right := target.lit
		target.set_lit(false)
		_stand_again(target, 0.3)
		_act(drill.reaction_hit(right, randf_range(0.5, 1.8)))
	elif drill.state == Drill.State.RUNNING and drill.kind == Drill.Kind.MOVERS and target in movers:
		drill.add_points(10 * (movers.find(target) + 1))
		_stand_again(target, 1.0)
	elif drill.kind != Drill.Kind.REACTION and not Drill.is_points(drill.kind):
		_act(drill.target_down(target.no_shoot))
	_refresh()


func _stand_again(target: PopTarget, after: float) -> void:
	var tween := target.create_tween()
	tween.tween_interval(after)
	tween.tween_callback(func():
		if drill.state == Drill.State.RUNNING:
			target.set_up(true))


## Put the lights out and the moving targets away.
func _clear_drill_targets() -> void:
	_lit = null
	for t in plates:
		t.set_lit(false)
		if not t.up and drill.kind == Drill.Kind.REACTION:
			t.set_up(true)
	for t in movers:
		t.set_up(false, false)
		t.visible = false


func _record_best() -> void:
	var kind := drill.kind
	if kind == Drill.Kind.POPUP or (kind == Drill.Kind.REACTION and drill.rounds_left > 0) \
			or (kind in [Drill.Kind.PLATES, Drill.Kind.HOUSE] and drill.targets_left > 0):
		return
	var best := best_time(kind)
	var better: bool = drill.result() > best if Drill.is_points(kind) else best == 0.0 or drill.result() < best
	if better:
		var cfg := ConfigFile.new()
		cfg.load(best_path)
		cfg.set_value("best", Drill.NAMES[kind], drill.result())
		cfg.save(best_path)


func board_text() -> String:
	var lines := [drill.summary()]
	if drill.kind != Drill.Kind.POPUP and best_time(drill.kind) > 0.0:
		var unit := "%.0f points" if Drill.is_points(drill.kind) else "%.2f s"
		lines.append("Best %s: %s" % [Drill.NAMES[drill.kind], unit % best_time(drill.kind)])
	lines.append("")
	lines.append(stats.report())
	return "\n".join(lines)


func _refresh() -> void:
	if _board:
		_board.text = board_text()
	updated.emit()


func _listener_position() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera else global_position


# --- construction -----------------------------------------------------------

func _add_pop(list: Array[PopTarget], target: PopTarget, pos: Vector3) -> PopTarget:
	target.position = pos
	target.knocked_down.connect(_on_knocked_down)
	add_child(target)
	list.append(target)
	return target


func _build_plates() -> void:
	_box(Vector3(2.2, 0.08, 0.08), Vector3(3.5, 0.96, -10), Color(0.2, 0.2, 0.22))
	for i in 5:
		_add_pop(plates, PopTarget.create(Vector2(0.2, 0.2), Color(0.9, 0.9, 0.88), true),
			Vector3(2.7 + 0.4 * i, 1.0, -10))


func _build_popups() -> void:
	for pos in [Vector3(-2.2, 0, -8), Vector3(-0.8, 0, -13), Vector3(0.9, 0, -9),
			Vector3(2.4, 0, -14), Vector3(-3.5, 0, -18), Vector3(3.8, 0, -20)]:
		_box(Vector3(0.1, 0.9, 0.1), pos + Vector3(0, 0.45, -0.06), Color(0.3, 0.22, 0.14))
		var t := _add_pop(popups, PopTarget.create(Vector2(0.35, 0.55), Color(0.9, 0.55, 0.15)), pos + Vector3(0, 0.9, 0))
		t.set_up(false, false)


## Three silhouettes that cross the range, only out during their drill.
func _build_movers() -> void:
	for z in [-11.5, -15.5, -19.0]:
		var t := _add_pop(movers, PopTarget.create(Vector2(0.4, 0.5), Color(0.2, 0.4, 0.85)), Vector3(0, 1.1, z))
		t.set_up(false, false)
		t.visible = false


func _build_long_lane() -> void:
	_box(Vector3(12, 0.2, 340), Vector3(LONG_LANE_X, -0.1, -160), Color.WHITE, Decor.textured("concrete_floor_02", 3.0, Color(0.6, 0.6, 0.58)))
	_box(Vector3(14, 8, 3), Vector3(LONG_LANE_X, 4, -320), Color.WHITE, Decor.textured("concrete_block_wall", 2.4, Color(0.4, 0.38, 0.36)))
	_box(Vector3(1.6, 0.06, 0.6), Vector3(LONG_LANE_X, 0.9, -0.85), Color.WHITE, Decor.textured("walnut_veneer", 1.0))
	var x := -3.0
	for d in [50, 100, 200, 300]:
		var t: RangeTarget = TARGET_SCENE.instantiate()
		t.position = Vector3(LONG_LANE_X + x, 1.6, -d)
		add_child(t)
		# farther targets are bigger so they can be seen at all
		var factor: float = 1.0 + d / 80.0
		t.scale = Vector3(factor, factor, 1.0)
		long_targets.append(t)
		var sign := Label3D.new()
		sign.text = "%d m" % d
		sign.pixel_size = 0.004 * factor
		sign.font_size = 96
		sign.position = Vector3(LONG_LANE_X + x, 1.6 + 0.4 * factor, -d)
		add_child(sign)
		x += 2.0


## A short course: walk in from +Z and clear three rooms. Green-shirted
## targets are friendlies.
func _build_house() -> void:
	var wall := Decor.textured("wood_floor", 2.4, Color(0.95, 0.85, 0.65))
	_box(Vector3(8, 0.2, 18), Vector3(HOUSE_X, -0.1, -5), Color.WHITE, Decor.textured("concrete_floor_02", 2.0, Color(0.5, 0.5, 0.5)))
	for side in [-4.0, 4.0]:
		_box(Vector3(0.15, 2.4, 18), Vector3(HOUSE_X + side, 1.2, -5), Color.WHITE, wall)
	_box(Vector3(8, 2.4, 0.15), Vector3(HOUSE_X, 1.2, -14), Color.WHITE, wall)
	# inner walls with a doorway, alternating sides
	_box(Vector3(5.6, 2.4, 0.15), Vector3(HOUSE_X - 1.2, 1.2, -1), Color.WHITE, wall)
	_box(Vector3(5.6, 2.4, 0.15), Vector3(HOUSE_X + 1.2, 1.2, -7), Color.WHITE, wall)
	var foes := [Vector3(2.8, 0.9, -0.2), Vector3(-2.8, 0.9, -4), Vector3(1.0, 0.9, -6.4),
		Vector3(2.6, 0.9, -10), Vector3(-2.0, 0.9, -13), Vector3(3.0, 0.9, -13.2)]
	var friends := [Vector3(1.0, 0.9, -4.5), Vector3(-0.3, 0.9, -12)]
	for p in foes:
		_add_pop(house, PopTarget.create(Vector2(0.4, 0.7), Color(0.75, 0.2, 0.15)), p + Vector3(HOUSE_X, 0, 0))
	for p in friends:
		var t := PopTarget.create(Vector2(0.4, 0.7), Color(0.15, 0.6, 0.25))
		t.no_shoot = true
		_add_pop(house, t, p + Vector3(HOUSE_X, 0, 0))
	for t in house:
		_box(Vector3(0.08, 0.9, 0.08), t.position + Vector3(0, -0.45, -0.05), Color(0.3, 0.22, 0.14))


func _build_board() -> void:
	_board = Label3D.new()
	_board.name = "Scoreboard"
	_board.font_size = 48
	_board.pixel_size = 0.0006
	_board.outline_size = 8
	_board.position = Vector3(-0.83, 1.5, -0.6)
	_board.rotation.y = PI / 2
	add_child(_board)


func _box(size: Vector3, pos: Vector3, color: Color, material: Material = null) -> StaticBody3D:
	var mat := material if material else Decor.flat(color, 0.95)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(mi)
	body.add_child(cs)
	add_child(body)
	return body
