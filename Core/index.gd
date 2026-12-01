extends Node

const Kinds := preload("res://Core/kinds.gd")

const FILE := "user://index.dat"
const MAGIC := 0x58494250
const VERSION := 1
const NO_SIZE := -1

signal loaded(count: int)
signal changed()
signal rows_added(first: int, n: int)

var _ids := PackedInt64Array()
var _paths := PackedStringArray()
var _name_at := PackedInt32Array()
var _kinds := PackedByteArray()
var _sizes := PackedInt64Array()
var _mtimes := PackedInt64Array()
var _next_id := 1
var _pos_by_id := PackedInt32Array()
var _pos_by_hash := {}
var _pos_collided := {}
var _tags := {}
var _tag_names := PackedStringArray()
var _dirty := false
var _ready_to_use := false
var quiet := false
var last_error := ""


func _ready() -> void:
	load_async()


func is_ready() -> bool:
	return _ready_to_use


func count() -> int:
	return _ids.size()


func id_at(i: int) -> int:
	return _ids[i] if i >= 0 and i < _ids.size() else 0


func path_at(i: int) -> String:
	return _paths[i] if i >= 0 and i < _paths.size() else ""


func name_at(i: int) -> String:
	if i < 0 or i >= _paths.size():
		return ""
	return _paths[i].substr(_name_at[i])


func kind_at(i: int) -> int:
	return _kinds[i] if i >= 0 and i < _kinds.size() else Kinds.Kind.OTHER


func size_at(i: int) -> int:
	return _sizes[i] if i >= 0 and i < _sizes.size() else NO_SIZE


func mtime_at(i: int) -> int:
	return _mtimes[i] if i >= 0 and i < _mtimes.size() else 0


func row_at(i: int) -> Dictionary:
	if i < 0 or i >= _ids.size():
		return {}
	return {
		"id": _ids[i], "path": _paths[i], "name": name_at(i),
		"kind": _kinds[i], "size": _sizes[i], "mtime": _mtimes[i],
		"tags": tags_of(_ids[i]),
	}


func pos_of_id(id: int) -> int:
	var slot := id - 1
	if slot < 0 or slot >= _pos_by_id.size():
		return -1
	return _pos_by_id[slot]


func pos_of_path(path: String) -> int:
	if not _pos_collided.is_empty():
		var c := int(_pos_collided.get(path, -1))
		if c >= 0:
			return c
	var p := int(_pos_by_hash.get(path.hash(), -1))
	if p >= 0 and p < _paths.size() and _paths[p] == path:
		return p
	return -1


func has_path(path: String) -> bool:
	return pos_of_path(path) >= 0


func _name_start(path: String) -> int:
	var slash := maxi(path.rfind("/"), path.rfind("\\"))
	return slash + 1


func _map_id(id: int, pos: int) -> void:
	var slot := id - 1
	if slot < 0:
		return
	if slot >= _pos_by_id.size():
		_pos_by_id.resize(slot + 1)
	_pos_by_id[slot] = pos


func _map_path(path: String, pos: int) -> void:
	var h := path.hash()
	var taken := int(_pos_by_hash.get(h, -1))
	if taken < 0 or taken >= _paths.size() or _paths[taken] == path:
		_pos_by_hash[h] = pos
		_pos_collided.erase(path)
		return
	_pos_collided[path] = pos


func _unmap_path(path: String, pos: int) -> void:
	if _pos_collided.get(path, -1) == pos:
		_pos_collided.erase(path)
		return
	var h := path.hash()
	if int(_pos_by_hash.get(h, -1)) == pos:
		_pos_by_hash.erase(h)


func add(path: String, size: int = NO_SIZE, mtime: int = 0, kind: int = -1) -> int:
	if path == "":
		return 0
	var known := pos_of_path(path)
	if known >= 0:
		if size != NO_SIZE:
			_sizes[known] = size
		if mtime != 0:
			_mtimes[known] = mtime
		_dirty = true
		return _ids[known]

	var id := _next_id
	_next_id += 1
	var i := _ids.size()
	_ids.push_back(id)
	_paths.push_back(path)
	_name_at.push_back(_name_start(path))
	_kinds.push_back(kind if kind >= 0 else Kinds.of_path(path))
	_sizes.push_back(size)
	_mtimes.push_back(mtime)
	_map_id(id, i)
	_map_path(path, i)
	_dirty = true
	return id


func add_many(rows: Array) -> int:
	var first := _ids.size()
	var n := 0
	for r: Variant in rows:
		if not (r is Dictionary):
			continue
		var d: Dictionary = r
		var before := _ids.size()
		add(str(d.get("path", "")), int(d.get("size", NO_SIZE)), int(d.get("mtime", 0)))
		if _ids.size() > before:
			n += 1
	if n > 0:
		rows_added.emit(first, n)
		changed.emit()
	return n


func set_size(id: int, size: int) -> void:
	var i := pos_of_id(id)
	if i < 0:
		return
	_sizes[i] = size
	_dirty = true


func set_mtime(id: int, mtime: int) -> void:
	var i := pos_of_id(id)
	if i < 0:
		return
	_mtimes[i] = mtime
	_dirty = true


func set_stat(id: int, size: int, mtime: int) -> void:
	var i := pos_of_id(id)
	if i < 0:
		return
	_sizes[i] = size
	_mtimes[i] = mtime
	_dirty = true


func remove_id(id: int) -> bool:
	var i := pos_of_id(id)
	if i < 0:
		return false
	var last := _ids.size() - 1
	_map_id(id, -1)
	_unmap_path(_paths[i], i)
	_tags.erase(id)
	if i != last:
		_unmap_path(_paths[last], last)
		_ids[i] = _ids[last]
		_paths[i] = _paths[last]
		_name_at[i] = _name_at[last]
		_kinds[i] = _kinds[last]
		_sizes[i] = _sizes[last]
		_mtimes[i] = _mtimes[last]
		_map_id(_ids[i], i)
		_map_path(_paths[i], i)
	_ids.resize(last)
	_paths.resize(last)
	_name_at.resize(last)
	_kinds.resize(last)
	_sizes.resize(last)
	_mtimes.resize(last)
	_dirty = true
	changed.emit()
	return true


func move_path(id: int, new_path: String) -> bool:
	var i := pos_of_id(id)
	if i < 0 or new_path == "":
		return false
	_unmap_path(_paths[i], i)
	_paths[i] = new_path
	_name_at[i] = _name_start(new_path)
	_kinds[i] = Kinds.of_path(new_path)
	_map_path(new_path, i)
	_dirty = true
	return true


func clear() -> void:
	_ids.clear()
	_paths.clear()
	_name_at.clear()
	_kinds.clear()
	_sizes.clear()
	_mtimes.clear()
	_pos_by_id.clear()
	_pos_by_hash.clear()
	_pos_collided.clear()
	_tags.clear()
	_next_id = 1
	_dirty = true
	changed.emit()


func tags_of(id: int) -> PackedStringArray:
	var ids: Variant = _tags.get(id)
	if not (ids is PackedInt32Array):
		return PackedStringArray()
	var out := PackedStringArray()
	for t: int in ids:
		if t >= 0 and t < _tag_names.size():
			out.append(_tag_names[t])
	return out


func tag(id: int, name: String) -> void:
	if pos_of_id(id) < 0 or name == "":
		return
	var t := _tag_names.find(name)
	if t < 0:
		t = _tag_names.size()
		_tag_names.append(name)
	var ids: PackedInt32Array = _tags.get(id, PackedInt32Array())
	if t in ids:
		return
	ids.append(t)
	_tags[id] = ids
	_dirty = true


func untag(id: int, name: String) -> void:
	var t := _tag_names.find(name)
	if t < 0 or not _tags.has(id):
		return
	var ids: PackedInt32Array = _tags[id]
	var at := ids.find(t)
	if at < 0:
		return
	ids.remove_at(at)
	if ids.is_empty():
		_tags.erase(id)
	else:
		_tags[id] = ids
	_dirty = true


func all_tags() -> PackedStringArray:
	return _tag_names.duplicate()


func query(opts: Dictionary = {}) -> PackedInt32Array:
	var kind := int(opts.get("kind", -1))
	var under := str(opts.get("under", ""))
	var contains := str(opts.get("contains", "")).to_lower()
	var tag_name := str(opts.get("tag", ""))
	var tag_id := _tag_names.find(tag_name) if tag_name != "" else -1

	var out := PackedInt32Array()
	var n := _ids.size()
	for i in n:
		if kind >= 0 and _kinds[i] != kind:
			continue
		if under != "" and not _paths[i].begins_with(under):
			continue
		if contains != "" and _paths[i].findn(contains, _name_at[i]) < 0:
			continue
		if tag_name != "":
			if tag_id < 0:
				return PackedInt32Array()
			var ids: Variant = _tags.get(_ids[i])
			if not (ids is PackedInt32Array) or not (tag_id in ids):
				continue
		out.append(i)

	var order := str(opts.get("order", ""))
	if order != "":
		var desc := bool(opts.get("desc", false))
		out = _sorted(out, order, desc)

	var offset := int(opts.get("offset", 0))
	var limit := int(opts.get("limit", -1))
	if offset > 0 or limit >= 0:
		var from := clampi(offset, 0, out.size())
		var to := out.size() if limit < 0 else clampi(from + limit, from, out.size())
		out = out.slice(from, to)
	return out


func _sorted(rows: PackedInt32Array, order: String, desc: bool) -> PackedInt32Array:
	var arr: Array[int] = []
	arr.resize(rows.size())
	for i in rows.size():
		arr[i] = rows[i]
	match order:
		"name":
			var n := arr.size()
			var names := PackedStringArray()
			names.resize(n)
			for k in n:
				names[k] = name_at(arr[k])
			var slots: Array[int] = []
			slots.resize(n)
			for k in n:
				slots[k] = k
			slots.sort_custom(func(a: int, b: int) -> bool:
				return names[a].naturalnocasecmp_to(names[b]) < 0)
			var reordered: Array[int] = []
			reordered.resize(n)
			for k in n:
				reordered[k] = arr[slots[k]]
			arr = reordered
		"size":
			arr.sort_custom(func(a: int, b: int) -> bool: return _sizes[a] < _sizes[b])
		"mtime":
			arr.sort_custom(func(a: int, b: int) -> bool: return _mtimes[a] < _mtimes[b])
		"kind":
			arr.sort_custom(func(a: int, b: int) -> bool: return _kinds[a] < _kinds[b])
		"added":
			arr.sort_custom(func(a: int, b: int) -> bool: return _ids[a] < _ids[b])
		_:
			pass
	if desc:
		arr.reverse()
	var out := PackedInt32Array()
	out.resize(arr.size())
	for i in arr.size():
		out[i] = arr[i]
	return out


func counts_by_kind() -> Dictionary:
	var out := {}
	for k in Kinds.NAMES.size():
		out[k] = 0
	for i in _kinds.size():
		out[_kinds[i]] = int(out.get(_kinds[i], 0)) + 1
	return out


func roots() -> PackedStringArray:
	var raw: Variant = Cfg.get_value("index.roots", [])
	var out := PackedStringArray()
	if raw is Array:
		for r: Variant in raw:
			out.append(str(r))
	return out


func add_root(path: String) -> void:
	if path == "":
		return
	var r := roots()
	if path in r:
		return
	r.append(path)
	Cfg.set_value("index.roots", Array(r))


func remove_root(path: String) -> void:
	var r := roots()
	var i := r.find(path)
	if i < 0:
		return
	r.remove_at(i)
	Cfg.set_value("index.roots", Array(r))


func save() -> bool:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f == null:
		_warn("could not write " + FILE)
		return false
	f.store_buffer(_pack())
	f.close()
	_dirty = false
	return true


func save_async(on_done: Callable = Callable()) -> void:
	var blob := _pack()
	Jobs.submit("index.save", func() -> bool:
		var f := FileAccess.open(FILE, FileAccess.WRITE)
		if f == null:
			return false
		f.store_buffer(blob)
		f.close()
		return true,
		func(okay: Variant) -> void:
			if bool(okay):
				_dirty = false
			if on_done.is_valid():
				on_done.call(okay),
		Jobs.Priority.WHENEVER)


func load_now() -> bool:
	if not FileAccess.file_exists(FILE):
		_ready_to_use = true
		loaded.emit(0)
		return true
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f == null:
		_ready_to_use = true
		loaded.emit(0)
		return false
	var blob := f.get_buffer(f.get_length())
	f.close()
	var okay := _unpack(blob)
	_ready_to_use = true
	loaded.emit(_ids.size())
	changed.emit()
	return okay


func load_async() -> void:
	if not FileAccess.file_exists(FILE):
		_ready_to_use = true
		loaded.emit(0)
		return
	Jobs.submit("index.load", func() -> PackedByteArray:
		var f := FileAccess.open(FILE, FileAccess.READ)
		if f == null:
			return PackedByteArray()
		var b := f.get_buffer(f.get_length())
		f.close()
		return b,
		func(blob: Variant) -> void:
			if blob is PackedByteArray and (blob as PackedByteArray).size() > 0:
				_unpack(blob)
			_ready_to_use = true
			loaded.emit(_ids.size())
			changed.emit(),
		Jobs.Priority.LOOKING)


func dirty() -> bool:
	return _dirty


func _warn(why: String) -> void:
	last_error = why
	if not quiet:
		push_warning("Index: " + why)


func _pack() -> PackedByteArray:
	var n := _ids.size()
	var head := PackedInt64Array([MAGIC, VERSION, n, _next_id])
	var path_blob := "\n".join(_paths).to_utf8_buffer()
	var tag_blob := "\n".join(_tag_names).to_utf8_buffer()

	var tag_ids := PackedInt64Array()
	var tag_vals := PackedInt32Array()
	for id: int in _tags.keys():
		var ids: PackedInt32Array = _tags[id]
		tag_ids.push_back(id)
		tag_ids.push_back(ids.size())
		tag_vals.append_array(ids)

	var lens := PackedInt64Array([
		path_blob.size(), tag_blob.size(), tag_ids.size(), tag_vals.size()])

	var out := PackedByteArray()
	out.append_array(head.to_byte_array())
	out.append_array(lens.to_byte_array())
	out.append_array(_ids.to_byte_array())
	out.append_array(_kinds)
	out.append_array(_sizes.to_byte_array())
	out.append_array(_mtimes.to_byte_array())
	out.append_array(path_blob)
	out.append_array(tag_blob)
	out.append_array(tag_ids.to_byte_array())
	out.append_array(tag_vals.to_byte_array())
	return out


func _unpack(blob: PackedByteArray) -> bool:
	if blob.size() < 64:
		_warn("the file is too small to be an index")
		return false
	var head := blob.slice(0, 32).to_int64_array()
	if head[0] != MAGIC:
		_warn("the file does not start with the Purrbox index marker")
		return false
	if head[1] != VERSION:
		_warn("the file is version %d, this build reads %d" % [head[1], VERSION])
		return false
	var n := int(head[2])
	_next_id = int(head[3])

	var lens := blob.slice(32, 64).to_int64_array()
	var path_len := int(lens[0])
	var tag_len := int(lens[1])
	var tag_ids_n := int(lens[2])
	var tag_vals_n := int(lens[3])

	var at := 64
	var want := 64 + n * 8 + n + n * 8 + n * 8 + path_len + tag_len + tag_ids_n * 8 + tag_vals_n * 4
	if blob.size() < want:
		_warn("the file is shorter than its header says, refusing to read it")
		return false

	_ids = blob.slice(at, at + n * 8).to_int64_array()
	at += n * 8
	_kinds = blob.slice(at, at + n)
	at += n
	_sizes = blob.slice(at, at + n * 8).to_int64_array()
	at += n * 8
	_mtimes = blob.slice(at, at + n * 8).to_int64_array()
	at += n * 8

	_paths = blob.slice(at, at + path_len).get_string_from_utf8().split("\n") if path_len > 0 else PackedStringArray()
	at += path_len
	_tag_names = blob.slice(at, at + tag_len).get_string_from_utf8().split("\n") if tag_len > 0 else PackedStringArray()
	at += tag_len

	var tag_ids := blob.slice(at, at + tag_ids_n * 8).to_int64_array() if tag_ids_n > 0 else PackedInt64Array()
	at += tag_ids_n * 8
	var tag_vals := blob.slice(at, at + tag_vals_n * 4).to_int32_array() if tag_vals_n > 0 else PackedInt32Array()

	_tags.clear()
	var cursor := 0
	var tk := 0
	while tk + 1 < tag_ids.size():
		var id := int(tag_ids[tk])
		var howmany := int(tag_ids[tk + 1])
		tk += 2
		if cursor + howmany <= tag_vals.size():
			_tags[id] = tag_vals.slice(cursor, cursor + howmany)
		cursor += howmany

	if _paths.size() != n:
		_warn("the file has %d paths for %d rows, refusing to read it" % [_paths.size(), n])
		clear()
		return false

	_name_at.resize(n)
	for i in n:
		_name_at[i] = _name_start(_paths[i])

	_pos_by_id.clear()
	_pos_by_id.resize(maxi(0, _next_id - 1))
	for slot in _pos_by_id.size():
		_pos_by_id[slot] = -1
	_pos_by_hash.clear()
	_pos_collided.clear()
	for i in n:
		_map_id(_ids[i], i)
		_map_path(_paths[i], i)

	_dirty = false
	return true
