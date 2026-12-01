extends "res://Tests/test_case.gd"

const Kinds := preload("res://Core/kinds.gd")


func setup() -> void:
	Index.quiet = true
	Index.clear()


func teardown() -> void:
	Index.clear()
	Index.quiet = false


func _fill() -> void:
	Index.add("/media/Shows/Walten/s01e01.mp4", 1000, 111)
	Index.add("/media/Shows/Walten/s01e02.mkv", 3000, 222)
	Index.add("/media/Music/cassidy.flac", 2000, 333)
	Index.add("/media/Pics/cover.png", 500, 444)
	Index.add("/media/Notes/readme.md", 100, 555)


func test_starts_empty() -> void:
	eq(Index.count(), 0, "cleared index is empty")


func test_add_and_read_back() -> void:
	var id := Index.add("/media/a.mp4", 123, 456)
	gt(float(id), 0.0, "an id was handed out")
	eq(Index.count(), 1, "one row")
	var i := Index.pos_of_id(id)
	eq(Index.path_at(i), "/media/a.mp4", "path stored")
	eq(Index.name_at(i), "a.mp4", "name derived")
	eq(Index.size_at(i), 123, "size stored")
	eq(Index.mtime_at(i), 456, "mtime stored")
	eq(Index.kind_at(i), Kinds.Kind.VIDEO, "kind from the extension")


func test_ids_are_unique() -> void:
	var seen := {}
	for i in 200:
		var id := Index.add("/media/f%d.mp4" % i)
		no(seen.has(id), "id %d handed out twice" % id)
		seen[id] = true


func test_same_path_does_not_duplicate() -> void:
	var a := Index.add("/media/a.mp4", 1, 1)
	var b := Index.add("/media/a.mp4", 2, 2)
	eq(a, b, "the same path returns the same id")
	eq(Index.count(), 1, "and does not add a second row")
	eq(Index.size_at(Index.pos_of_id(a)), 2, "but does update the stat")


func test_kinds_by_extension() -> void:
	eq(Kinds.of_path("a.mp4"), Kinds.Kind.VIDEO, "mp4 is video")
	eq(Kinds.of_path("a.MKV"), Kinds.Kind.VIDEO, "extension case does not matter")
	eq(Kinds.of_path("a.flac"), Kinds.Kind.AUDIO, "flac is audio")
	eq(Kinds.of_path("a.png"), Kinds.Kind.IMAGE, "png is image")
	eq(Kinds.of_path("a.pdf"), Kinds.Kind.DOCUMENT, "pdf is document")
	eq(Kinds.of_path("a.zip"), Kinds.Kind.ARCHIVE, "zip is archive")
	eq(Kinds.of_path("a.wibble"), Kinds.Kind.OTHER, "unknown is other")
	eq(Kinds.of_path("noextension"), Kinds.Kind.OTHER, "no extension is other")


func test_remove_keeps_the_rest_findable() -> void:
	_fill()
	var ids := []
	for i in Index.count():
		ids.append(Index.id_at(i))
	ok(Index.remove_id(ids[1]), "removed")
	eq(Index.count(), 4, "one fewer row")
	eq(Index.pos_of_id(ids[1]), -1, "the removed id is gone")
	for id: int in ids:
		if id == ids[1]:
			continue
		var p := Index.pos_of_id(id)
		gt(float(p), -1.0, "id %d still findable after a removal" % id)
		eq(Index.id_at(p), id, "and points at itself")


func test_remove_keeps_path_lookup_correct() -> void:
	_fill()
	var gone := Index.id_at(0)
	var gone_path := Index.path_at(0)
	Index.remove_id(gone)
	eq(Index.pos_of_path(gone_path), -1, "the removed path is gone")
	no(Index.has_path(gone_path), "has_path agrees")
	for i in Index.count():
		eq(Index.pos_of_path(Index.path_at(i)), i, "every remaining path maps to its own row")


func test_remove_unknown_is_false() -> void:
	no(Index.remove_id(999999), "removing something that is not there returns false")


func test_move_path() -> void:
	var id := Index.add("/media/old.mp4", 1, 1)
	ok(Index.move_path(id, "/media/new/other.mkv"), "moved")
	var i := Index.pos_of_id(id)
	eq(Index.path_at(i), "/media/new/other.mkv", "new path")
	eq(Index.name_at(i), "other.mkv", "name follows")
	no(Index.has_path("/media/old.mp4"), "old path forgotten")
	ok(Index.has_path("/media/new/other.mkv"), "new path known")


func test_query_by_kind() -> void:
	_fill()
	eq(Index.query({"kind": Kinds.Kind.VIDEO}).size(), 2, "two videos")
	eq(Index.query({"kind": Kinds.Kind.AUDIO}).size(), 1, "one audio")
	eq(Index.query({"kind": Kinds.Kind.IMAGE}).size(), 1, "one image")
	eq(Index.query({}).size(), 5, "no filter returns everything")


func test_query_under_a_folder() -> void:
	_fill()
	eq(Index.query({"under": "/media/Shows"}).size(), 2, "two under Shows")
	eq(Index.query({"under": "/media"}).size(), 5, "all under media")
	eq(Index.query({"under": "/nothing"}).size(), 0, "none under a folder with nothing in it")


func test_query_contains_is_case_insensitive() -> void:
	_fill()
	eq(Index.query({"contains": "CASSIDY"}).size(), 1, "upper case finds it")
	eq(Index.query({"contains": "s01"}).size(), 2, "two episodes match")
	eq(Index.query({"contains": "zzz"}).size(), 0, "no match is empty, not everything")


func test_query_combines_filters() -> void:
	_fill()
	var r := Index.query({"kind": Kinds.Kind.VIDEO, "under": "/media/Shows", "contains": "e02"})
	eq(r.size(), 1, "three filters narrow to one")


func test_query_order_by_size() -> void:
	_fill()
	var r := Index.query({"order": "size"})
	var last := -1
	for i: int in r:
		ok(Index.size_at(i) >= last, "sizes are ascending")
		last = Index.size_at(i)


func test_query_order_desc() -> void:
	_fill()
	var r := Index.query({"order": "size", "desc": true})
	eq(Index.size_at(r[0]), 3000, "biggest first when descending")


func test_query_order_by_name_is_natural() -> void:
	Index.add("/x/file2.mp4")
	Index.add("/x/file10.mp4")
	Index.add("/x/file1.mp4")
	var r := Index.query({"order": "name"})
	eq(Index.name_at(r[0]), "file1.mp4", "file1 first")
	eq(Index.name_at(r[1]), "file2.mp4", "file2 before file10, natural order")
	eq(Index.name_at(r[2]), "file10.mp4", "file10 last")


func test_query_limit_and_offset() -> void:
	for i in 20:
		Index.add("/x/f%02d.mp4" % i, i, i)
	eq(Index.query({"order": "size", "limit": 5}).size(), 5, "limit respected")
	var page := Index.query({"order": "size", "offset": 5, "limit": 5})
	eq(page.size(), 5, "second page is a full page")
	eq(Index.size_at(page[0]), 5, "and starts where the first page ended")
	eq(Index.query({"order": "size", "offset": 100}).size(), 0, "past the end is empty")


func test_counts_by_kind() -> void:
	_fill()
	var c := Index.counts_by_kind()
	eq(c[Kinds.Kind.VIDEO], 2, "two videos counted")
	eq(c[Kinds.Kind.AUDIO], 1, "one audio counted")
	eq(c[Kinds.Kind.OTHER], 0, "nothing uncategorised")


func test_tags() -> void:
	var id := Index.add("/x/a.mp4")
	Index.tag(id, "horror")
	Index.tag(id, "arg")
	Index.tag(id, "horror")
	var t := Index.tags_of(id)
	eq(t.size(), 2, "tagging twice does not duplicate")
	has(t, "horror", "first tag kept")
	has(t, "arg", "second tag kept")
	Index.untag(id, "horror")
	eq(Index.tags_of(id).size(), 1, "untag removed one")
	lacks(Index.tags_of(id), "horror", "and the right one")


func test_query_by_tag() -> void:
	_fill()
	var id := Index.id_at(0)
	Index.tag(id, "favourite")
	eq(Index.query({"tag": "favourite"}).size(), 1, "one favourite")
	eq(Index.query({"tag": "nothing_tagged_this"}).size(), 0, "an unknown tag matches nothing")


func test_tags_go_when_the_row_goes() -> void:
	var id := Index.add("/x/a.mp4")
	Index.tag(id, "keep")
	Index.remove_id(id)
	eq(Index.tags_of(id).size(), 0, "tags leave with the row")


func test_save_and_load_round_trip() -> void:
	_fill()
	var id := Index.id_at(0)
	Index.tag(id, "horror")
	Index.tag(id, "arg")
	var before := Index.count()
	var paths := PackedStringArray()
	for i in Index.count():
		paths.append(Index.path_at(i))
	ok(Index.save(), "saved")

	Index.clear()
	eq(Index.count(), 0, "cleared")
	ok(Index.load_now(), "loaded")
	eq(Index.count(), before, "same number of rows came back")
	for p: String in paths:
		ok(Index.has_path(p), "path came back: " + p)
	eq(Index.tags_of(Index.id_at(Index.pos_of_path(paths[0]))).size(), 2,
		"tags survived the round trip")


func test_load_survives_a_truncated_file() -> void:
	_fill()
	Index.save()
	var f := FileAccess.open(Index.FILE, FileAccess.READ)
	var blob := f.get_buffer(f.get_length())
	f.close()
	var w := FileAccess.open(Index.FILE, FileAccess.WRITE)
	w.store_buffer(blob.slice(0, blob.size() / 2))
	w.close()
	Index.clear()
	no(Index.load_now(), "a truncated file is refused")
	eq(Index.count(), 0, "and leaves the index empty rather than half read")
	gt(float(Index.last_error.length()), 0.0, "and says why")


func test_load_survives_junk() -> void:
	var w := FileAccess.open(Index.FILE, FileAccess.WRITE)
	w.store_string("this is not an index at all, not even close, but it is long enough to try")
	w.close()
	Index.clear()
	no(Index.load_now(), "junk is refused")
	eq(Index.count(), 0, "and nothing was read")
	has(Index.last_error, "marker", "and names the reason")


func test_roots() -> void:
	Cfg.erase("index.roots")
	eq(Index.roots().size(), 0, "no roots to begin with")
	Index.add_root("/media")
	Index.add_root("/media")
	eq(Index.roots().size(), 1, "adding the same root twice keeps one")
	Index.add_root("/other")
	eq(Index.roots().size(), 2, "a second root is kept")
	Index.remove_root("/media")
	eq(Index.roots().size(), 1, "removed")
	has(Index.roots(), "/other", "the right one stayed")
	Cfg.erase("index.roots")


func test_add_many_emits_once() -> void:
	var seen := [0]
	var cb := func(_first: int, _n: int) -> void: seen[0] += 1
	Index.rows_added.connect(cb)
	var rows: Array = []
	for i in 50:
		rows.append({"path": "/bulk/f%d.mp4" % i, "size": i, "mtime": i})
	var n := Index.add_many(rows)
	Index.rows_added.disconnect(cb)
	eq(n, 50, "fifty added")
	eq(seen[0], 1, "one signal for the whole batch, not fifty")


func test_out_of_range_reads_are_safe() -> void:
	eq(Index.path_at(-1), "", "negative index is empty")
	eq(Index.path_at(9999), "", "past the end is empty")
	eq(Index.row_at(9999), {}, "row past the end is an empty dictionary")
	eq(Index.id_at(9999), 0, "id past the end is zero")
