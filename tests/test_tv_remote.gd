## Voice control of the lounge TV.
extends GutTest


func _parsed(text: String) -> Array:
	var c := TvCommand.parse(text)
	return [c.action, c.query, c.number]


func test_parses_commands() -> void:
	assert_eq(_parsed("Turn off the TV."), ["tv_off", "", 0])
	assert_eq(_parsed("Pause."), ["play_pause", "", 0])
	assert_eq(_parsed("Volume up, please"), ["volume_up", "", 0])
	assert_eq(_parsed("Play number two."), ["choose", "", 2])
	assert_eq(_parsed("the third one"), ["choose", "", 3])
	assert_eq(_parsed("Search YouTube for Valve Index mods."), ["search", "Valve Index mods", 0])
	assert_eq(_parsed("search for lofi"), ["search", "lofi", 0])
	assert_eq(_parsed("Play jazz on YouTube"), ["search", "jazz", 0])
	assert_eq(_parsed("hello there"), ["", "", 0])


func test_query_is_made_safe() -> void:
	assert_false("\"" in TvRemote.clean_query("a \" --exec \"calc"))
	assert_eq(TvRemote.search_url("a b&c"), "https://www.youtube.com/results?search_query=a%20b%26c")


func test_parses_only_real_video_ids() -> void:
	var found := TvRemote.parse_results("dQw4w9WgXcQ A title\r\nWARNING: nope\nshort x\n")
	assert_eq(found.size(), 1)
	assert_eq(found[0].title, "A title")


func test_search_then_pick_opens_the_video() -> void:
	var tv: Television = add_child_autofree(Television.new())
	tv.stream.ffmpeg_path = "no-such-ffmpeg"
	var opened: Array[String] = []
	var remote := tv.remote
	remote.open_url = func(url: String): opened.append(url)
	remote.search = func(_query: String) -> Array[Dictionary]:
		return [{"id": "aaaaaaaaaaa", "title": "One"}, {"id": "bbbbbbbbbbb", "title": "Two"}] as Array[Dictionary]
	await remote.run("search youtube for cats")
	assert_eq(opened, [] as Array[String], "lists first")
	await remote.run("play number two")
	assert_eq(opened, ["https://www.youtube.com/watch?v=bbbbbbbbbbb"] as Array[String])


func test_without_results_opens_the_search_page() -> void:
	var tv: Television = add_child_autofree(Television.new())
	tv.stream.ffmpeg_path = "no-such-ffmpeg"
	var opened: Array[String] = []
	tv.remote.open_url = func(url: String): opened.append(url)
	tv.remote.search = func(_query: String) -> Array[Dictionary]: return [] as Array[Dictionary]
	await tv.remote.run("youtube cats")
	assert_eq(opened, [TvRemote.search_url("cats")] as Array[String])
