## Standard dartboard scoring and a count-down game from 501. No nodes.
class_name DartRules
extends RefCounted

## Sector values clockwise from the top.
const SECTORS := [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]
## Ring radii in metres on a regulation board.
const BULL := 0.00635
const OUTER_BULL := 0.016
const TRIPLE_IN := 0.099
const TRIPLE_OUT := 0.107
const DOUBLE_IN := 0.162
const DOUBLE_OUT := 0.170
const START := 501

var remaining := START
var turn := 0
var darts := 0
var _turn_from := START
var _bust := false


## Points for a dart `offset` metres from the centre (x right, y up).
static func score(offset: Vector2) -> int:
	var r := offset.length()
	if r <= BULL:
		return 50
	if r <= OUTER_BULL:
		return 25
	if r > DOUBLE_OUT:
		return 0
	var clockwise := fposmod(atan2(offset.x, offset.y), TAU)
	var value: int = SECTORS[int(fposmod(clockwise + TAU / 40.0, TAU) / (TAU / 20.0)) % 20]
	if r >= TRIPLE_IN and r <= TRIPLE_OUT:
		return value * 3
	if r >= DOUBLE_IN:
		return value * 2
	return value


## Count one dart. Going below zero busts: the whole turn is undone.
func add(points: int) -> void:
	if darts == 0 or darts >= 3:
		darts = 0
		turn = 0
		_bust = false
		if remaining == 0:
			remaining = START
		_turn_from = remaining
	darts += 1
	turn += points
	if _bust or remaining == 0:
		return
	if points > remaining:
		_bust = true
		remaining = _turn_from
	else:
		remaining -= points


func is_bust() -> bool:
	return _bust


func reset() -> void:
	remaining = START
	turn = 0
	darts = 0
	_bust = false
