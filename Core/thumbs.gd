extends Node

const DIR := "user://thumbs"
const SIZES := [96, 132, 180, 240, 320]
const MEMORY_CAP := 400

signal ready_for(item_id: int, width: int)

var _mem := {}
var _order: Array[String] = []
var _missing := {}
var _made := 0
var _from_disk := 0
var _from_memory := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


func nearest_size(want: int) -> int:
	var best: int = SIZES[0]
	for s: int in SIZES:
		if absi(s - want) < absi(best - want):
			best = s
	return best


func stats() -> Dictionary:
	return {
		"made": _made, "from_disk": _from_disk, "from_memory": _from_memory,
		"in_memory": _mem.size(), "missing": _missing.size(),
	}


func reset_stats() -> void:
	_made = 0
	_from_disk = 0
	_from_memory = 0


func _key(path: String, mtime: int, width: int) -> String:
	return str(path.hash()) + "_" + str(mtime) + "_" + str(width)


func _file_for(key: String) -> String:
	return DIR.path_join(key + ".png")


func cached(item_id: int, width: int) -> Texture2D:
	var pos := Index.pos_of_id(item_id)
	if pos < 0:
		return null
	var w := nearest_size(width)
	var key := _key(Index.path_at(pos), Index.mtime_at(pos), w)
	var tex: Variant = _mem.get(key)
	if tex is Texture2D:
		_from_memory += 1
		_touch(key)
		return tex
	return null


func known_missing(item_id: int, width: int) -> bool:
	var pos := Index.pos_of_id(item_id)
	if pos < 0:
		return true
	return _missing.has(_key(Index.path_at(pos), Index.mtime_at(pos), nearest_size(width)))


func request(item_id: int, width: int, on_ready: Callable = Callable(),
		owner: Object = null) -> void:
	var pos := Index.pos_of_id(item_id)
	if pos < 0:
		return
	var w := nearest_size(width)
	var path := Index.path_at(pos)
	var mtime := Index.mtime_at(pos)
	var key := _key(path, mtime, w)

	if _missing.has(key):
		return
	var have: Variant = _mem.get(key)
	if have is Texture2D:
		_from_memory += 1
		_touch(key)
		if on_ready.is_valid():
			on_ready.call(item_id, have)
		return

	var cache_file := _file_for(key)
	Jobs.submit("thumb." + key, func() -> Variant:
		if FileAccess.file_exists(cache_file):
			var got := Image.load_from_file(cache_file)
			if got != null:
				return {"image": got, "fresh": false}
		var src := Image.load_from_file(path)
		if src == null or src.is_empty():
			return {"image": null, "fresh": false}
		var ratio := float(src.get_height()) / maxf(1.0, float(src.get_width()))
		src.resize(w, maxi(1, int(round(w * ratio))), Image.INTERPOLATE_BILINEAR)
		src.save_png(cache_file)
		return {"image": src, "fresh": true},

		func(res: Variant) -> void:
			var known: Variant = _mem.get(key)
			if known is Texture2D:
				_touch(key)
				if on_ready.is_valid():
					on_ready.call(item_id, known)
				return
			if not (res is Dictionary):
				_missing[key] = true
				return
			var d: Dictionary = res
			var img: Variant = d.get("image")
			if not (img is Image):
				_missing[key] = true
				return
			if bool(d.get("fresh", false)):
				_made += 1
			else:
				_from_disk += 1
			var tex := ImageTexture.create_from_image(img)
			_remember(key, tex)
			if on_ready.is_valid():
				on_ready.call(item_id, tex)
			ready_for.emit(item_id, w),

		Jobs.Priority.LOOKING, owner)


func forget(item_id: int) -> void:
	var pos := Index.pos_of_id(item_id)
	if pos < 0:
		return
	var path := Index.path_at(pos)
	for key: String in _mem.keys().duplicate():
		if key.begins_with(str(path.hash()) + "_"):
			_drop(key)


func clear_memory() -> void:
	_mem.clear()
	_order.clear()
	_missing.clear()


func clear_disk() -> int:
	var d := DirAccess.open(DIR)
	if d == null:
		return 0
	var n := 0
	for f: String in d.get_files():
		if f.ends_with(".png"):
			d.remove(f)
			n += 1
	return n


func disk_count() -> int:
	var d := DirAccess.open(DIR)
	if d == null:
		return 0
	var n := 0
	for f: String in d.get_files():
		if f.ends_with(".png"):
			n += 1
	return n


func _remember(key: String, tex: Texture2D) -> void:
	_mem[key] = tex
	_touch(key)
	while _order.size() > MEMORY_CAP:
		var oldest: String = _order.pop_front()
		_mem.erase(oldest)


func _touch(key: String) -> void:
	var at := _order.find(key)
	if at >= 0:
		_order.remove_at(at)
	_order.push_back(key)


func _drop(key: String) -> void:
	_mem.erase(key)
	var at := _order.find(key)
	if at >= 0:
		_order.remove_at(at)
	_missing.erase(key)
