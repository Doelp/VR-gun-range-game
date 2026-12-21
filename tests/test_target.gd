extends GutTest


func test_bullseye_scores_max() -> void:
	assert_eq(RangeTarget.score_for_offset(Vector2.ZERO, 0.25, 10), 10)


func test_outer_ring_scores_one() -> void:
	assert_eq(RangeTarget.score_for_offset(Vector2(0.24, 0), 0.25, 10), 1)


func test_ring_boundaries() -> void:
	# each ring is 0.025 m wide
	assert_eq(RangeTarget.score_for_offset(Vector2(0.024, 0), 0.25, 10), 10)
	assert_eq(RangeTarget.score_for_offset(Vector2(0.026, 0), 0.25, 10), 9)
	assert_eq(RangeTarget.score_for_offset(Vector2(0, -0.126), 0.25, 10), 5)


func test_miss_scores_zero() -> void:
	assert_eq(RangeTarget.score_for_offset(Vector2(0.25, 0), 0.25, 10), 0)
	assert_eq(RangeTarget.score_for_offset(Vector2(0.2, 0.2), 0.25, 10), 0)


func test_hit_accumulates_score() -> void:
	var target: RangeTarget = add_child_autofree(load("res://scenes/targets/target.tscn").instantiate())
	watch_signals(target)
	target.hit({"position": target.global_position})
	target.hit({"position": target.global_position + Vector3(0.1, 0, 0)})
	assert_eq(target.shots, 2)
	assert_eq(target.total_score, 10 + 6)
	assert_signal_emit_count(target, "scored", 2)
	target.reset()
	assert_eq(target.total_score, 0)
