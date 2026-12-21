extends GutTest


func test_schema_requires_every_property_and_no_extras() -> void:
	var schema := GunSpec.json_schema()
	assert_eq(schema.additionalProperties, false)
	assert_eq_deep(Array(schema.required), Array(schema.properties.keys()))
	assert_true(schema.properties.size() >= 20)


func test_defaults_follow_archetype() -> void:
	var spec := GunSpec.from_dict({"archetype": "shotgun"})
	assert_eq(spec.action, "manual")
	assert_eq(spec.pellets, 8)
	assert_true(spec.spread_degrees > 0.0)


func test_unknown_values_fall_back() -> void:
	var spec := GunSpec.from_dict({"archetype": "railgun", "sight": "laser", "fire_mode": 7})
	assert_eq(spec.archetype, "pistol")
	assert_eq(spec.sight, "iron")
	assert_eq(spec.fire_mode, "semi")


func test_numbers_are_clamped() -> void:
	var spec := GunSpec.from_dict({
		"archetype": "rifle", "magazine_capacity": 5000, "fire_rate_rpm": 99999,
		"pellets": -3, "damage": "lots", "barrel_length_cm": "45.5",
	})
	assert_eq(spec.magazine_capacity, 100)
	assert_eq(spec.fire_rate_rpm, 1200.0)
	assert_eq(spec.pellets, 1)
	assert_eq(spec.damage, 1.0, "unparseable falls to the range minimum")
	assert_eq(spec.barrel_length_cm, 45.5)


func test_manual_action_forces_semi() -> void:
	var spec := GunSpec.from_dict({"archetype": "sniper", "action": "manual", "fire_mode": "auto"})
	assert_eq(spec.fire_mode, "semi")


func test_colors_parse_and_fall_back() -> void:
	var spec := GunSpec.from_dict({"body_color": "#b49a6e", "accent_color": "not a colour"})
	assert_almost_eq(spec.body_color.r, 0.706, 0.01)
	assert_eq(spec.accent_color, Color(0.3, 0.3, 0.32))


func test_round_trip_keeps_values_and_id() -> void:
	var a := GunSpec.from_dict({"archetype": "smg", "name": "Tester", "suppressor": true, "magazine_style": "drum"})
	var b := GunSpec.from_dict(a.to_dict())
	assert_eq(b.id, a.id)
	assert_eq_deep(b.to_dict(), a.to_dict())


func test_ids_are_unique_and_file_safe() -> void:
	var a := GunSpec.from_dict({"name": "My Gun / v2!"})
	var b := GunSpec.from_dict({"name": "My Gun / v2!"})
	assert_ne(a.id, b.id)
	assert_true(a.id.is_valid_filename())


func test_weapon_data_conversion() -> void:
	var spec := GunSpec.from_dict({"archetype": "rifle", "fire_mode": "burst", "fire_rate_rpm": 600, "recoil": "heavy"})
	var data := spec.to_weapon_data()
	assert_eq(data.fire_mode, WeaponData.FireMode.BURST)
	assert_almost_eq(data.fire_interval, 0.1, 0.0001)
	assert_false(data.slide_locks_on_empty, "only pistols lock open")
	assert_eq(data.recoil_angle, 0.25)
