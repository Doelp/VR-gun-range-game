extends GutTest

var data: WeaponData
var state: WeaponState


func before_each() -> void:
	data = WeaponData.new()
	data.magazine_capacity = 3
	data.fire_interval = 0.1
	data.slide_locks_on_empty = true
	state = WeaponState.new(data)


func _loaded(rounds := 3) -> void:
	state.insert_magazine(rounds)
	state.rack()


func test_starts_empty() -> void:
	assert_false(state.has_magazine())
	assert_false(state.chambered)
	assert_eq(state.total_rounds(), 0)


func test_dry_fires_without_round() -> void:
	assert_false(state.pull_trigger())


func test_inserting_magazine_does_not_chamber() -> void:
	assert_true(state.insert_magazine(3))
	assert_false(state.chambered)
	assert_false(state.pull_trigger())


func test_cannot_insert_second_magazine() -> void:
	state.insert_magazine(3)
	assert_false(state.insert_magazine(3))


func test_insert_clamps_to_capacity() -> void:
	state.insert_magazine(99)
	assert_eq(state.magazine_rounds, 3)


func test_rack_chambers_from_magazine() -> void:
	_loaded()
	assert_true(state.chambered)
	assert_eq(state.magazine_rounds, 2)
	assert_eq(state.total_rounds(), 3)


func test_fires_when_chambered() -> void:
	_loaded()
	assert_true(state.pull_trigger())
	assert_true(state.chambered, "fired round is replaced from magazine")
	assert_eq(state.total_rounds(), 2)


func test_fire_rate_limit() -> void:
	_loaded()
	assert_true(state.pull_trigger())
	assert_false(state.pull_trigger(), "too soon")
	state.tick(0.1)
	assert_true(state.pull_trigger())


func test_slide_locks_after_last_round() -> void:
	_loaded(1)
	assert_true(state.pull_trigger())
	assert_true(state.slide_locked)
	assert_false(state.chambered)


func test_slide_does_not_lock_when_disabled() -> void:
	data.slide_locks_on_empty = false
	_loaded(1)
	state.pull_trigger()
	assert_false(state.slide_locked)


func test_release_slide_chambers_from_new_magazine() -> void:
	_loaded(1)
	state.pull_trigger()
	state.eject_magazine()
	state.insert_magazine(3)
	state.release_slide()
	assert_false(state.slide_locked)
	assert_true(state.chambered)
	assert_eq(state.magazine_rounds, 2)


func test_release_slide_does_nothing_when_not_locked() -> void:
	state.insert_magazine(3)
	state.release_slide()
	assert_false(state.chambered)


func test_eject_keeps_chambered_round() -> void:
	_loaded()
	assert_eq(state.eject_magazine(), 2)
	assert_true(state.chambered)
	assert_true(state.pull_trigger(), "round in the chamber still fires")
	assert_false(state.pull_trigger())


func test_eject_without_magazine() -> void:
	assert_eq(state.eject_magazine(), WeaponState.NO_MAGAZINE)


func test_rack_with_round_chambered_ejects_it() -> void:
	_loaded()
	assert_true(state.rack(), "live round ejected")
	assert_eq(state.total_rounds(), 2)


# --- fire modes and actions ---

func test_auto_keeps_firing_while_held() -> void:
	data.fire_mode = WeaponData.FireMode.AUTO
	data.magazine_capacity = 30
	_loaded(30)
	assert_true(state.press_trigger())
	var shots := 1
	for i in 10:
		shots += state.tick(0.1)
	assert_eq(shots, 11)
	state.release_trigger()
	assert_eq(state.tick(0.1), 0, "stops when released")


func test_semi_does_not_repeat_while_held() -> void:
	_loaded()
	state.press_trigger()
	assert_eq(state.tick(0.5), 0)


func test_burst_fires_burst_count_then_stops() -> void:
	data.fire_mode = WeaponData.FireMode.BURST
	data.burst_count = 3
	data.magazine_capacity = 10
	_loaded(10)
	state.press_trigger()
	state.release_trigger() # a burst completes even after release
	var shots := 1
	for i in 10:
		shots += state.tick(0.1)
	assert_eq(shots, 3)


func test_burst_stops_when_empty() -> void:
	data.fire_mode = WeaponData.FireMode.BURST
	data.burst_count = 5
	_loaded(2)
	state.press_trigger()
	var shots := 1
	for i in 10:
		shots += state.tick(0.1)
	assert_eq(shots, 2)


func test_manual_action_needs_rack_between_shots() -> void:
	data.manual_action = true
	_loaded(3)
	assert_true(state.pull_trigger())
	state.tick(1.0)
	assert_false(state.pull_trigger(), "bolt not cycled")
	assert_false(state.slide_locked)
	assert_eq(state.magazine_rounds, 2, "next round still in the magazine")
	state.rack()
	assert_true(state.pull_trigger())
