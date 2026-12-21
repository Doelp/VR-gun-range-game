## Fabricator flow with fake backends: fallback order, saving, printing.
extends GutTest


class FakeBackend:
	extends FabricatorBackend
	var result: Dictionary
	var available := true
	var calls := 0

	func _init(p_id: String, p_result: Dictionary, p_available := true) -> void:
		id = p_id
		display_name = p_id
		result = p_result
		available = p_available

	func is_available() -> bool:
		return available

	func unavailable_reason() -> String:
		return "off"

	func generate(host: Node, _description: String) -> Dictionary:
		calls += 1
		await host.get_tree().process_frame
		return result


var fab: Fabricator
var save_dir: String


func before_each() -> void:
	save_dir = "user://test_guns_%d" % randi()
	fab = Fabricator.new()
	fab.auto_configure = false
	fab.save_dir = save_dir
	var pad := Marker3D.new()
	pad.name = "Pad"
	fab.add_child(pad)
	fab.spawn_point = pad
	add_child_autofree(fab)


func after_each() -> void:
	var dir := DirAccess.open(save_dir)
	if dir:
		for f in dir.get_files():
			dir.remove(f)
		DirAccess.remove_absolute(save_dir)


func _use(api: FabricatorBackend, cli: FabricatorBackend, preset: FabricatorBackend) -> void:
	fab.api_backend = api
	fab.claude_code_backend = cli
	fab.preset_backend = preset


func test_first_working_backend_wins() -> void:
	var api := FakeBackend.new("api", FabricatorBackend.ok({"name": "From API", "archetype": "rifle"}))
	var cli := FakeBackend.new("claude_code", FabricatorBackend.ok({"name": "From CLI"}))
	_use(api, cli, PresetBackend.new())
	var spec: GunSpec = await fab.fabricate("a rifle")
	assert_eq(spec.name, "From API")
	assert_eq(spec.source, "api")
	assert_eq(cli.calls, 0)


func test_falls_back_past_failures_and_unavailable() -> void:
	var api := FakeBackend.new("api", {}, false)
	var cli := FakeBackend.new("claude_code", FabricatorBackend.fail("not logged in"))
	_use(api, cli, PresetBackend.new())
	var spec: GunSpec = await fab.fabricate("pump shotgun")
	assert_eq(spec.source, "preset")
	assert_eq(spec.archetype, "shotgun")
	assert_eq(cli.calls, 1)
	assert_string_contains(fab.status, "not logged in")


func test_single_mode_reports_failure() -> void:
	_use(FakeBackend.new("api", FabricatorBackend.fail("HTTP 401")), PresetBackend.new(), PresetBackend.new())
	fab.mode = Fabricator.Mode.API
	assert_null(await fab.fabricate("anything"))
	assert_string_contains(fab.status, "HTTP 401")


func test_prints_gun_and_magazines_and_saves() -> void:
	_use(FakeBackend.new("api", {}, false), FakeBackend.new("cli", {}, false), PresetBackend.new())
	watch_signals(fab)
	var spec: GunSpec = await fab.fabricate("tan smg")
	assert_signal_emitted(fab, "gun_fabricated")
	var guns := fab.get_children().filter(func(n): return n is Weapon)
	var mags := fab.get_children().filter(func(n): return n is Magazine)
	assert_eq(guns.size(), 1)
	assert_eq(mags.size(), 2)
	var saved := fab.saved_specs()
	assert_eq(saved.size(), 1)
	assert_eq(saved[0].id, spec.id)


func test_new_print_clears_unclaimed_old_print() -> void:
	_use(FakeBackend.new("api", {}, false), FakeBackend.new("cli", {}, false), PresetBackend.new())
	await fab.fabricate("pistol")
	await fab.fabricate("rifle")
	await wait_physics_frames(1)
	var guns := fab.get_children().filter(func(n): return n is Weapon and not n.is_queued_for_deletion())
	assert_eq(guns.size(), 1)
	assert_eq(fab.saved_specs().size(), 2)


func test_reprint_saved() -> void:
	_use(FakeBackend.new("api", {}, false), FakeBackend.new("cli", {}, false), PresetBackend.new())
	var spec: GunSpec = await fab.fabricate("sniper")
	var gun := fab.reprint(spec.id)
	assert_not_null(gun)
	assert_eq(gun.data.display_name, spec.name)


func test_rejects_empty_description() -> void:
	_use(PresetBackend.new(), PresetBackend.new(), PresetBackend.new())
	assert_null(await fab.fabricate("   "))
