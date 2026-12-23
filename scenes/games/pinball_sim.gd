## The pinball table's own physics, in table coordinates (metres): x to the
## right, y down the slope toward the player. No nodes, so it can be tested.
## The plunger lane runs up the right side.
class_name PinballSim
extends RefCounted

## Things that happened, for sounds: "bumper", "target", "flipper", "drain".
signal event(kind: String)

const BALL := 0.0135
const GRAVITY := 1.5
const MAX_SPEED := 3.5
const STEP := 1.0 / 720.0
const BALLS_PER_GAME := 3
const CENTRE := -0.025
const PIVOT_Y := 0.42
const PIVOT_X := 0.115
const FLIPPER_LENGTH := 0.09
const FLIPPER_RADIUS := 0.008
const REST := 0.5
const RAISED := -0.5
const FLIP_SPEED := 18.0
const BUMPER_RADIUS := 0.035
const BUMPERS := [Vector2(-0.11, -0.27), Vector2(0.06, -0.27), Vector2(-0.025, -0.15)]
const TARGET_RADIUS := 0.016
const TARGETS := [Vector2(-0.115, -0.41), Vector2(-0.055, -0.41), Vector2(0.005, -0.41), Vector2(0.065, -0.41)]
const LANE_X := 0.255
const LANE_REST := Vector2(LANE_X, 0.5 - BALL)

## Fixed walls as [from, to].
const WALLS := [
	[Vector2(-0.28, 0.55), Vector2(-0.28, -0.42)], [Vector2(-0.28, -0.42), Vector2(-0.21, -0.51)],
	[Vector2(-0.21, -0.51), Vector2(-0.09, -0.55)], [Vector2(-0.09, -0.55), Vector2(0.11, -0.55)],
	[Vector2(0.11, -0.55), Vector2(0.21, -0.51)], [Vector2(0.21, -0.51), Vector2(0.28, -0.41)],
	[Vector2(0.28, -0.41), Vector2(0.28, 0.55)],
	# plunger lane: divider and floor
	[Vector2(0.23, -0.3), Vector2(0.23, 0.55)], [Vector2(0.23, 0.5), Vector2(0.28, 0.5)],
	# guides down to the flippers
	[Vector2(-0.28, 0.28), Vector2(CENTRE - PIVOT_X, PIVOT_Y)], [Vector2(0.23, 0.28), Vector2(CENTRE + PIVOT_X, PIVOT_Y)],
]
## Rubber kickers above the flippers.
const SLINGS := [
	[Vector2(-0.215, 0.19), Vector2(-0.16, 0.31)], [Vector2(0.165, 0.19), Vector2(0.11, 0.31)],
]

var position := LANE_REST
var velocity := Vector2.ZERO
var score := 0
var balls_left := 0
var in_lane := true
## Targets still standing.
var targets := [true, true, true, true]
var flipper_up := [false, false]
var flipper_angle := [REST, REST]
var charge := 0.0

var _charging := false
var _flipper_speed := [0.0, 0.0]
var _still := 0.0


func playing() -> bool:
	return balls_left > 0


func start() -> void:
	score = 0
	balls_left = BALLS_PER_GAME
	targets = [true, true, true, true]
	_serve()


func set_flipper(side: int, up: bool) -> void:
	if up and not flipper_up[side]:
		event.emit("flipper")
	flipper_up[side] = up


## Hold to pull the plunger back, let go to launch.
func set_plunger(held: bool) -> void:
	if not playing() or not in_lane:
		_charging = false
		charge = 0.0
		return
	if held:
		_charging = true
	elif _charging:
		_charging = false
		in_lane = false
		velocity = Vector2(0, -lerpf(1.9, 2.8, charge))
		charge = 0.0


func flipper_tip(side: int) -> Vector2:
	var toward := 1.0 if side == 0 else -1.0
	var angle: float = flipper_angle[side]
	return flipper_pivot(side) + Vector2(cos(angle) * toward, sin(angle)) * FLIPPER_LENGTH


static func flipper_pivot(side: int) -> Vector2:
	return Vector2(CENTRE + (-PIVOT_X if side == 0 else PIVOT_X), PIVOT_Y)


func advance(delta: float) -> void:
	if _charging:
		charge = minf(1.0, charge + delta / 0.8)
	var left := minf(delta, 0.05)
	while left > 0.0:
		var h := minf(STEP, left)
		left -= h
		_step(h)


func _serve() -> void:
	position = LANE_REST
	velocity = Vector2.ZERO
	in_lane = true
	_still = 0.0
	_charging = false
	charge = 0.0


func _step(h: float) -> void:
	for side in 2:
		var goal := RAISED if flipper_up[side] else REST
		var next := move_toward(flipper_angle[side], goal, FLIP_SPEED * h)
		_flipper_speed[side] = (next - flipper_angle[side]) / h
		flipper_angle[side] = next
	if not playing() or in_lane:
		return
	velocity.y += GRAVITY * h
	velocity = velocity.limit_length(MAX_SPEED)
	position += velocity * h

	for wall in WALLS:
		_bounce_segment(wall[0], wall[1], 0.0, 0.45)
	for sling in SLINGS:
		if _bounce_segment(sling[0], sling[1], 0.004, 0.5) > 0.25:
			velocity += (position - _closest(sling[0], sling[1])).normalized() * 0.55
			_add(10, "bumper")
	for side in 2:
		_bounce_flipper(side)
	for bumper in BUMPERS:
		var normal := _bounce_circle(bumper, BUMPER_RADIUS, 0.4)
		if normal != Vector2.ZERO:
			velocity = velocity.slide(normal) * 0.5 + normal * 1.1
			_add(100, "bumper")
	for i in TARGETS.size():
		if targets[i] and _bounce_circle(TARGETS[i], TARGET_RADIUS, 0.6) != Vector2.ZERO:
			targets[i] = false
			_add(500, "target")
			if not targets.has(true):
				targets = [true, true, true, true]
				_add(2000, "target")

	# a weak launch rolls back to the plunger
	if position.x > 0.23 and position.y > 0.47 and velocity.length() < 0.15:
		_serve()
		return
	# nudge a ball that has come to rest somewhere
	_still = _still + h if velocity.length() < 0.03 else 0.0
	if _still > 1.5:
		_still = 0.0
		velocity = Vector2(0.25 if position.x < CENTRE else -0.25, -0.4)
	if position.y > 0.57:
		balls_left -= 1
		event.emit("drain")
		if playing():
			_serve()


func _add(points: int, kind: String) -> void:
	score += points
	event.emit(kind)


func _closest(a: Vector2, b: Vector2) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(position, a, b)


## Push the ball out of a segment and reflect it; returns how hard it hit.
func _bounce_segment(a: Vector2, b: Vector2, radius: float, bounce: float,
		surface := Vector2.ZERO) -> float:
	var at := _closest(a, b)
	var away := position - at
	var distance := away.length()
	if distance >= BALL + radius or distance == 0.0:
		return 0.0
	var normal := away / distance
	position = at + normal * (BALL + radius)
	var into := (velocity - surface).dot(normal)
	if into >= 0.0:
		return 0.0
	velocity -= normal * into * (1.0 + bounce)
	return -into


func _bounce_flipper(side: int) -> void:
	var pivot := flipper_pivot(side)
	var tip := flipper_tip(side)
	# how fast the rubber is moving where the ball touches it
	var arm := Geometry2D.get_closest_point_to_segment(position, pivot, tip) - pivot
	var spin: float = _flipper_speed[side] * (1.0 if side == 0 else -1.0)
	_bounce_segment(pivot, tip, FLIPPER_RADIUS, 0.3, Vector2(-arm.y, arm.x) * spin)


## Returns the surface normal if the ball hit the circle, else zero.
func _bounce_circle(centre: Vector2, radius: float, bounce: float) -> Vector2:
	var away := position - centre
	var distance := away.length()
	if distance >= BALL + radius or distance == 0.0:
		return Vector2.ZERO
	var normal := away / distance
	position = centre + normal * (BALL + radius)
	var into := velocity.dot(normal)
	if into < 0.0:
		velocity -= normal * into * (1.0 + bounce)
	return normal
