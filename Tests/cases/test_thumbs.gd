extends "res://Tests/test_case.gd"

const ROOT := "user://test_thumbs"


func setup() -> void:
	Index.quiet = true
	Index.clear()
	Thumbs.clear_memory()
	Thumbs.clear_disk()
	Thumbs.reset_stats()
	DirAccess.make_dir_recursive_absolute(ROOT)


func teardown() -> void:
	Thumbs.clear_memory()
	Thumbs.clear_disk()
	Index.clear()
	Index.quiet = false
	var d := DirAccess.open(ROOT)
	if d != null:
		for f: String in d.get_files():
			d.remove(f)


func _picture(name: String, w: int, h: int, tint: Color) -> int:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(tint)
	var path := ROOT.path_join(name)
	img.save_png(path)
	var abs := ProjectSettings.globalize_path(path)
	return Index.add(abs, 0, int(FileAccess.get_modified_time(abs)))


func _wait_for(id: int, w: int) -> Texture2D:
	var got := [null]
	Thumbs.request(id, w, func(_i: int, tex: Texture2D) -> void: got[0] = tex)
	await wait_until(func() -> bool: return got[0] != null, 900)
	return got[0]


func test_nearest_size_snaps_to_a_shipped_size() -> void:
	for want: int in [10, 100, 150, 200, 900]:
		has(Thumbs.SIZES, Thumbs.nearest_size(want),
			"a request for %d lands on a size we actually cache" % want)
	eq(Thumbs.nearest_size(130), 132, "130 rounds to the 132 we ship")


func test_a_thumbnail_is_made() -> void:
	var id := _picture("a.png", 400, 600, Color.RED)
	var tex: Texture2D = await _wait_for(id, 180)
	ok(tex != null, "a thumbnail came back")
	if tex != null:
		eq(tex.get_width(), 180, "at the size that was asked for")
		eq(tex.get_height(), 270, "keeping the shape of the original")


func test_it_is_not_decoded_at_full_size_every_time() -> void:
	var id := _picture("b.png", 800, 800, Color.BLUE)
	await _wait_for(id, 180)
	eq(Thumbs.stats()["made"], 1, "made once")
	Thumbs.clear_memory()
	await _wait_for(id, 180)
	eq(Thumbs.stats()["made"], 1, "still once, the second one came off disk")
	eq(Thumbs.stats()["from_disk"], 1, "and it says so")


func test_the_second_ask_comes_from_memory() -> void:
	var id := _picture("c.png", 300, 300, Color.GREEN)
	await _wait_for(id, 180)
	var before := int(Thumbs.stats()["from_memory"])
	var tex := Thumbs.cached(id, 180)
	ok(tex != null, "it is in memory")
	gt(float(Thumbs.stats()["from_memory"]), float(before), "and reading it is counted")


func test_cached_returns_nothing_before_it_is_made() -> void:
	var id := _picture("d.png", 200, 200, Color.WHITE)
	eq(Thumbs.cached(id, 180), null,
		"asking for a thumbnail that does not exist yet gives nothing, not a stall")


func test_a_file_that_is_not_a_picture_is_remembered_as_missing() -> void:
	var path := ROOT.path_join("notapicture.png")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("this is not a png despite the name")
	f.close()
	var abs := ProjectSettings.globalize_path(path)
	var id := Index.add(abs, 0, int(FileAccess.get_modified_time(abs)))
	Thumbs.request(id, 180)
	await wait_until(func() -> bool: return Thumbs.known_missing(id, 180), 900)
	ok(Thumbs.known_missing(id, 180), "it is marked as having no thumbnail")
	var before := int(Thumbs.stats()["made"])
	Thumbs.request(id, 180)
	await frames(20)
	eq(Thumbs.stats()["made"], before, "and asking again does not try the whole decode again")


func test_a_missing_file_does_not_crash() -> void:
	var id := Index.add("/definitely/not/here.png", 0, 1)
	Thumbs.request(id, 180)
	await frames(20)
	ok(true, "requesting a thumbnail for a file that is not there is survivable")


func test_an_unknown_item_is_ignored() -> void:
	Thumbs.request(999999, 180)
	await frames(10)
	eq(Thumbs.cached(999999, 180), null, "an item not in the index has no thumbnail")
	ok(Thumbs.known_missing(999999, 180), "and is reported as missing rather than pending")


func test_different_sizes_are_cached_separately() -> void:
	var id := _picture("e.png", 400, 400, Color.YELLOW)
	var small: Texture2D = await _wait_for(id, 96)
	var big: Texture2D = await _wait_for(id, 320)
	ok(small != null and big != null, "both sizes came back")
	if small != null and big != null:
		eq(small.get_width(), 96, "the small one is small")
		eq(big.get_width(), 320, "the big one is big")
	eq(Thumbs.stats()["made"], 2, "two thumbnails were made, one per size")


func test_a_changed_file_gets_a_new_thumbnail() -> void:
	var id := _picture("f.png", 200, 200, Color.RED)
	await _wait_for(id, 180)
	eq(Thumbs.stats()["made"], 1, "one so far")
	Index.set_mtime(id, Index.mtime_at(Index.pos_of_id(id)) + 1000)
	await _wait_for(id, 180)
	eq(Thumbs.stats()["made"], 2, "a file with a newer time gets a fresh thumbnail")


func test_asking_twice_at_once_decodes_once() -> void:
	var id := _picture("g.png", 500, 500, Color.CYAN)
	var hits := [0]
	for i in 4:
		Thumbs.request(id, 180, func(_i: int, _t: Texture2D) -> void: hits[0] += 1)
	await wait_until(func() -> bool: return hits[0] >= 4, 900)
	eq(hits[0], 4, "all four callers were answered")
	eq(Thumbs.stats()["made"], 1, "from one decode, because the job was keyed")
	var first: Texture2D = Thumbs.cached(id, 180)
	var second: Texture2D = Thumbs.cached(id, 180)
	eq(first, second, "and one texture, not one per caller")


func test_forget_drops_every_size_of_one_item() -> void:
	var id := _picture("h.png", 300, 300, Color.MAGENTA)
	await _wait_for(id, 96)
	await _wait_for(id, 180)
	Thumbs.forget(id)
	eq(Thumbs.cached(id, 96), null, "the small one is gone from memory")
	eq(Thumbs.cached(id, 180), null, "and so is the large one")


func test_the_disk_cache_can_be_cleared() -> void:
	var id := _picture("i.png", 200, 200, Color.ORANGE)
	await _wait_for(id, 180)
	gt(float(Thumbs.disk_count()), 0.0, "something is on disk")
	var wiped := Thumbs.clear_disk()
	gt(float(wiped), 0.0, "clearing removed files")
	eq(Thumbs.disk_count(), 0, "and the folder is empty")


func test_memory_does_not_grow_without_end() -> void:
	Thumbs.clear_memory()
	for i in 12:
		var id := _picture("many%d.png" % i, 64, 64, Color(float(i) / 12.0, 0.4, 0.6))
		await _wait_for(id, 96)
	lte(float(Thumbs.stats()["in_memory"]), float(Thumbs.MEMORY_CAP),
		"the memory cache stays under its cap")
