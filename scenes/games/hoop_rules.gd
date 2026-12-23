## The arcade basketball round: a timed game where baskets in the closing
## seconds count extra. No nodes.
class_name HoopRules
extends RefCounted

const LENGTH := 45.0
const BONUS_TIME := 10.0

var score := 0
var time_left := 0.0


## Whether a ball moving from `from` to `to` dropped down through a hoop.
static func went_through(from: Vector3, to: Vector3, hoop: Vector3, radius: float) -> bool:
	if from.y < hoop.y or to.y >= hoop.y:
		return false
	var at := from.lerp(to, (from.y - hoop.y) / (from.y - to.y))
	return Vector2(at.x - hoop.x, at.z - hoop.z).length() < radius


func running() -> bool:
	return time_left > 0.0


func start() -> void:
	score = 0
	time_left = LENGTH


func basket() -> void:
	if running():
		score += 3 if time_left <= BONUS_TIME else 2


## Returns true on the step the clock runs out.
func tick(delta: float) -> bool:
	if not running():
		return false
	time_left = maxf(0.0, time_left - delta)
	return time_left == 0.0
