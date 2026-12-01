extends "res://Tests/test_case.gd"

const ROOT := "user://test_scan"


func setup() -> void:
	Index.clear()
	_make_tree()


func teardown() -> void:
	Scanner.cancel()
	Index.clear()
	_wipe(ROOT)


func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f: String in d.get_files():
		d.remove(f)
	for s: String in d.get_directories():
		_wipe(dir.path_join(s))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))


func _touch(path: String, bytes: int) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	var b := PackedByteArray()
	b.resize(bytes)
	f.store_buffer(b)
	f.close()


func _make_tree() -> void:
	_wipe(ROOT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	_touch(ROOT + "/a.mp4", 10)
	_touch(ROOT + "/b.flac", 20)
	_touch(ROOT + "/notes.md", 30)
	_touch(ROOT + "/shows/s01/e01.mkv", 40)
	_touch(ROOT + "/shows/s01/e02.mkv", 50)
	_touch(ROOT + "/shows/s02/e01.mkv", 60)
	_touch(ROOT + "/pics/cover.png", 70)
	_touch(ROOT + "/.hidden/secret.mp4", 80)


func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p)


func _scan_and_wait() -> bool:
	var done := [false]
	var cb := func(_r: String, _n: int, _ms: int) -> void: done[0] = true
	Scanner.finished.connect(cb)
	Scanner.scan(_abs(ROOT))
	var okay := await wait_until(func() -> bool: return done[0], 900)
	Scanner.finished.disconnect(cb)
	return okay


func test_finds_every_file() -> void:
	var okay := await _scan_and_wait()
	ok(okay, "the scan finished")
	eq(Index.count(), 7, "seven files found, the hidden one skipped")


func test_walks_into_subfolders() -> void:
	await _scan_and_wait()
	eq(Index.query({"contains": "e01"}).size(), 2, "found e01 in both seasons")
	eq(Index.query({"under": _abs(ROOT) + "/shows"}).size(), 3, "three under shows")


func test_kinds_are_set() -> void:
	await _scan_and_wait()
	var Kinds := preload("res://Core/kinds.gd")
	eq(Index.query({"kind": Kinds.Kind.VIDEO}).size(), 4, "four videos")
	eq(Index.query({"kind": Kinds.Kind.AUDIO}).size(), 1, "one audio")
	eq(Index.query({"kind": Kinds.Kind.IMAGE}).size(), 1, "one image")
	eq(Index.query({"kind": Kinds.Kind.DOCUMENT}).size(), 1, "one document")


func test_hidden_folders_skipped_by_default() -> void:
	await _scan_and_wait()
	eq(Index.query({"contains": "secret"}).size(), 0, "a dot folder is not walked")


func test_sizes_arrive() -> void:
	await _scan_and_wait()
	var filled := await wait_until(func() -> bool:
		for i in Index.count():
			if Index.size_at(i) == Index.NO_SIZE:
				return false
		return Index.count() > 0, 900)
	ok(filled, "every row eventually has a size")
	var i := Index.pos_of_path(_abs(ROOT) + "/a.mp4")
	gt(float(i), -1.0, "a.mp4 is in the index")
	if i >= 0:
		eq(Index.size_at(i), 10, "and its size is right")


func test_mtimes_arrive() -> void:
	await _scan_and_wait()
	await wait_until(func() -> bool:
		var i := Index.pos_of_path(_abs(ROOT) + "/a.mp4")
		return i >= 0 and Index.mtime_at(i) > 0, 900)
	var i := Index.pos_of_path(_abs(ROOT) + "/a.mp4")
	gt(float(Index.mtime_at(i)), 0.0, "mtime was read")


func test_scanning_twice_does_not_duplicate() -> void:
	await _scan_and_wait()
	var first := Index.count()
	await _scan_and_wait()
	eq(Index.count(), first, "a second scan of the same folder adds nothing")


func test_progress_is_reported() -> void:
	var seen := []
	var cb := func(found: int, sized: int, total: int) -> void:
		seen.append([found, sized, total])
	Scanner.progress.connect(cb)
	await _scan_and_wait()
	Scanner.progress.disconnect(cb)
	gt(float(seen.size()), 0.0, "progress was reported at least once")
	if seen.size() > 0:
		eq(seen[0][0], 7, "the first report already knows how many were found")


func test_missing_folder_fails_cleanly() -> void:
	var why := []
	var cb := func(_r: String, reason: String) -> void: why.append(reason)
	Scanner.failed.connect(cb)
	var started := Scanner.scan("/definitely/not/a/real/folder/anywhere")
	Scanner.failed.disconnect(cb)
	no(started, "the scan refused to start")
	eq(why.size(), 1, "and said why")
	eq(Index.count(), 0, "nothing was added")


func test_empty_path_fails_cleanly() -> void:
	no(Scanner.scan(""), "an empty path refuses to start")


func test_not_running_when_idle() -> void:
	no(Scanner.is_running(), "the scanner is idle before anything starts")


func test_running_flag_clears() -> void:
	await _scan_and_wait()
	var cleared := await wait_until(func() -> bool: return not Scanner.is_running(), 900)
	ok(cleared, "the running flag clears when the scan is done")
