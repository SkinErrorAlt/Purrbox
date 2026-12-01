extends Node

const Specs := preload("res://Core/specs.gd")
const Kinds := preload("res://Core/kinds.gd")

const N := 200000
const LOAD_FAIL_MSEC := 2000.0
const QUERY_FAIL_MSEC := 250.0

var _rows: Array[Dictionary] = []
var _failed := false


func _ready() -> void:
	_run.call_deferred()


func _time(label: String, limit: float, work: Callable) -> float:
	var t := Time.get_ticks_usec()
	work.call()
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	var mark := "ok  "
	if ms > limit:
		mark = "FAIL"
		_failed = true
	print("%s %s %9.1f ms   limit %.0f" % [mark, label.rpad(34), ms, limit])
	return ms


func _run() -> void:
	var forced := false
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		forced = true
	for i in 20:
		await get_tree().process_frame

	print("")
	print("Purrbox index bench, ", N, " rows")
	print("")
	print(Specs.text())
	if forced:
		print("")
		print("vsync was on and the bench turned it off, so the frame figures are real.")
	print("")

	var exts := ["mp4", "mkv", "flac", "mp3", "png", "jpg", "pdf", "md", "zip", "bin"]
	var shows := ["Walten", "Bunny", "Cassidy", "Nightwatch", "ColdOpen", "LongWay"]
	_time("build %d synthetic rows" % N, 20000.0, func() -> void:
		_rows.resize(N)
		for i in N:
			var ext: String = exts[i % exts.size()]
			var show: String = shows[i % shows.size()]
			_rows[i] = {
				"path": "/media/%s/s%02d/part_%06d.%s" % [show, i % 40, i, ext],
				"size": (i * 7919) % 4000000000,
				"mtime": 1700000000 + i,
			}
	)

	Index.clear()
	_time("add all rows", 20000.0, func() -> void: Index.add_many(_rows))
	print("     rows in index: ", Index.count())
	print("")

	_time("save to disk", 5000.0, func() -> void: Index.save())
	var bytes := 0
	var f := FileAccess.open(Index.FILE, FileAccess.READ)
	if f != null:
		bytes = f.get_length()
		f.close()
	print("     file size: %.1f MB, %.0f bytes a row" % [bytes / 1048576.0, float(bytes) / N])
	print("")

	Index.clear()
	_time("load from disk", LOAD_FAIL_MSEC, func() -> void: Index.load_now())
	print("     rows after load: ", Index.count())
	print("")

	var hits := [0]
	_time("query by kind", QUERY_FAIL_MSEC,
		func() -> void: hits[0] = Index.query({"kind": Kinds.Kind.VIDEO}).size())
	print("     matched: ", hits[0])
	if hits[0] == 0:
		_failed = true
		print("     FAIL: a kind query on 200k rows matched nothing")

	_time("query under a folder", QUERY_FAIL_MSEC,
		func() -> void: hits[0] = Index.query({"under": "/media/Walten"}).size())
	print("     matched: ", hits[0])
	if hits[0] == 0:
		_failed = true
		print("     FAIL: a folder query matched nothing")

	_time("query by name substring", QUERY_FAIL_MSEC,
		func() -> void: hits[0] = Index.query({"contains": "part_0001"}).size())
	print("     matched: ", hits[0])
	if hits[0] == 0:
		_failed = true
		print("     FAIL: a name query matched nothing")

	_time("query kind plus folder plus name", QUERY_FAIL_MSEC, func() -> void:
		hits[0] = Index.query({"kind": Kinds.Kind.VIDEO, "under": "/media/Walten",
			"contains": "part_00"}).size())
	print("     matched: ", hits[0])
	if hits[0] == 0:
		_failed = true
		print("     FAIL: a combined query matched nothing")
	print("")

	_time("sort everything by size", 3000.0,
		func() -> void: Index.query({"order": "size"}))
	_time("sort everything by name", 6000.0,
		func() -> void: Index.query({"order": "name"}))
	_time("first page of 60, sorted by mtime", 3000.0,
		func() -> void: Index.query({"order": "mtime", "limit": 60}))
	_time("counts by kind", QUERY_FAIL_MSEC, func() -> void: Index.counts_by_kind())
	print("")

	_time("100k random lookups by id", 2000.0, func() -> void:
		for i in 100000:
			Index.pos_of_id((i * 7919) % N + 1))
	_time("100k random lookups by path", 2000.0, func() -> void:
		for i in 100000:
			Index.pos_of_path(_rows[(i * 7919) % N]["path"]))
	print("")

	var worst := 0.0
	var dropped := 0
	for i in 60:
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		worst = maxf(worst, ms)
		if ms > 16.0:
			dropped += 1
	print("idle frames with %d rows loaded: worst %.2f ms, %d of 60 over budget"
		% [Index.count(), worst, dropped])
	if dropped > 6 and not _software_renderer():
		_failed = true
		print("FAIL: holding the index costs frames on its own")
	print("")

	await _scroll_bench()

	var full := OS.get_static_memory_usage()
	print("memory with %d rows: %.1f MB, %.0f bytes a row"
		% [Index.count(), full / 1048576.0, float(full) / maxi(1, Index.count())])
	_rows.clear()
	await get_tree().process_frame
	var after_rows := OS.get_static_memory_usage()
	print("  the bench's own copy of the rows was %.1f MB of that"
		% ((full - after_rows) / 1048576.0))
	print("  so the index itself is about %.1f MB, %.0f bytes a row"
		% [after_rows / 1048576.0, float(after_rows) / maxi(1, Index.count())])
	print("")

	Index.clear()
	Index.save()

	if _failed:
		print("BENCH FAILED")
		get_tree().quit(1)
	else:
		print("BENCH PASSED")
		get_tree().quit(0)


func _software_renderer() -> bool:
	var name := RenderingServer.get_video_adapter_name().to_lower()
	for hint: String in ["llvmpipe", "softpipe", "swiftshader", "software", "microsoft basic"]:
		if name.contains(hint):
			return true
	return false


func _scroll_bench() -> void:
	var ListScript := load("res://UI/virtual_list.gd") as GDScript
	var made := [0]
	var list: Control = ListScript.new()
	list.size = Vector2(1200, 800)
	list.row_height = 44.0
	add_child(list)
	await get_tree().process_frame

	var order := Index.query({})
	list.set_source(order.size(),
		func() -> Control:
			made[0] += 1
			var row := HBoxContainer.new()
			var nm := Label.new()
			nm.name = "nm"
			nm.custom_minimum_size.x = 600
			var sz := Label.new()
			sz.name = "sz"
			row.add_child(nm)
			row.add_child(sz)
			return row,
		func(c: Control, i: int) -> void:
			var at: int = order[i]
			(c.get_node("nm") as Label).text = Index.name_at(at)
			(c.get_node("sz") as Label).text = String.humanize_size(Index.size_at(at)))
	list.size = Vector2(1200, 800)
	await get_tree().process_frame

	print("scrolling a list of %d rows" % order.size())
	print("     controls built for the first screen: ", made[0])

	var worst := 0.0
	var total := 0.0
	var dropped := 0
	var frames := 240
	for i in frames:
		list.scroll_by(160.0, false)
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		worst = maxf(worst, ms)
		total += ms
		if ms > 16.0:
			dropped += 1

	var mean := total / frames
	var soft := _software_renderer()
	var mark := "ok  "
	if dropped > frames / 10:
		if soft:
			mark = "soft"
		else:
			mark = "FAIL"
			_failed = true
	elif mean > 8.0:
		mark = "slow"
	print("%s scrolled %d rows over %d frames" % [mark, order.size(), frames])
	print("     worst %.2f ms, mean %.2f ms, %d of %d over budget"
		% [worst, mean, dropped, frames])
	print("     the budget is 8 ms a frame with the line at 10 percent dropped, same as the")
	print("     perf harness. slow means over target but not failing.")
	if soft:
		print("     soft means this ran on a software renderer, where drawing dominates and")
		print("     frame times measure the renderer. Reported, not judged. The number that")
		print("     is judged everywhere is how many controls got built.")
	print("     controls built in total: %d, live %d, pooled %d"
		% [made[0], list.stats()["live"], list.stats()["pooled"]])
	if made[0] > 200:
		_failed = true
		print("     FAIL: the list is building controls instead of recycling them")
	print("")
	list.queue_free()
