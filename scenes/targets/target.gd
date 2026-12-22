## A paper ring target. Anything a shot hits gets `hit(info)` called on it;
## this one scores by distance from the centre in its local XY plane.
class_name RangeTarget
extends StaticBody3D

signal scored(points: int, total: int)

## Radius of the outermost scoring ring, in metres.
@export var radius: float = 0.25
@export var rings: int = 10

var total_score: int = 0
var shots: int = 0
var last_points: int = 0

@onready var _label: Label3D = get_node_or_null("ScoreLabel")


## Points for a hit `offset` metres from the centre: `rings` in the bullseye,
## 1 in the outer ring, 0 outside.
static func score_for_offset(offset: Vector2, p_radius: float, p_rings: int) -> int:
	var r := offset.length()
	if r >= p_radius:
		return 0
	return p_rings - int(floor(r / (p_radius / p_rings)))


func _ready() -> void:
	_update_label()


## Returns the points scored.
func hit(info: Dictionary) -> int:
	var local := to_local(info.position)
	last_points = score_for_offset(Vector2(local.x, local.y), radius, rings)
	shots += 1
	total_score += last_points
	_update_label()
	scored.emit(last_points, total_score)
	return last_points


func reset() -> void:
	total_score = 0
	shots = 0
	last_points = 0
	_update_label()
	if is_inside_tree():
		Effects.clear_holes(self)


func _update_label() -> void:
	if _label:
		_label.text = "Last %d   Total %d   Shots %d" % [last_points, total_score, shots]
