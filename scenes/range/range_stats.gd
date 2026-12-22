## Shots, hits, points and group size. A trigger pull counts once however many
## pellets it sends; it is a hit if any of them scores on a target.
class_name RangeStats
extends RefCounted

const GROUP_SHOTS := 10

var shots := 0
var shots_on_target := 0
var points := 0
var _scored_ids := {}
var _groups := {} # target id -> recent hit positions
var _last_target := 0


func reset() -> void:
	shots = 0
	shots_on_target = 0
	points = 0
	_scored_ids.clear()
	_groups.clear()
	_last_target = 0


func shot_fired(_shot_id: int) -> void:
	shots += 1


## A bullet hit something that keeps score (`target_id` identifies it).
func target_hit(shot_id: int, target_id: int, position: Vector3, p_points: int) -> void:
	points += p_points
	if p_points > 0 and not _scored_ids.has(shot_id):
		_scored_ids[shot_id] = true
		shots_on_target += 1
	var group: Array = _groups.get_or_add(target_id, [])
	group.append(position)
	while group.size() > GROUP_SHOTS:
		group.pop_front()
	_last_target = target_id


func accuracy() -> float:
	return 0.0 if shots == 0 else float(shots_on_target) / shots


## Widest distance (m) between recent hits on the last target hit.
func group_size() -> float:
	var group: Array = _groups.get(_last_target, [])
	var widest := 0.0
	for i in group.size():
		for j in range(i + 1, group.size()):
			widest = maxf(widest, group[i].distance_to(group[j]))
	return widest


func report() -> String:
	return "Shots %d\nOn target %d (%.0f%%)\nPoints %d\nGroup %.1f cm" \
		% [shots, shots_on_target, accuracy() * 100.0, points, group_size() * 100.0]
