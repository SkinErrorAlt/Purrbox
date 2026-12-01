extends Node

const Kinds := preload("res://Core/kinds.gd")

const MAX_DEPTH := 24
const CHUNK := 2000

signal started(root: String)
signal progress(found: int, sized: int, total: int)
signal finished(root: String, found: int, msec: int)
signal failed(root: String, why: String)

var _running := false
var _cancel := false
var _found := 0
var _sized := 0
var _started_msec := 0
var _root := ""
var _skip_hidden := true


func is_running() -> bool:
	return _running


func cancel() -> void:
	_cancel = true


func scan(root: String) -> bool:
	if _running:
		return false
	if root == "":
		failed.emit(root, "no folder given")
		return false
	if not DirAccess.dir_exists_absolute(root):
		failed.emit(root, "folder not found")
		return false

	_running = true
	_cancel = false
	_found = 0
	_sized = 0
	_root = root
	_started_msec = Time.get_ticks_msec()
	_skip_hidden = bool(Cfg.get_value("index.skip_hidden", true))
	started.emit(root)

	Jobs.submit("scan.walk." + root, _walk.bind(root), _on_walked, Jobs.Priority.SOON, self)
	return true


func _walk(root: String) -> PackedStringArray:
	var out := PackedStringArray()
	var stack := PackedStringArray([root])
	var depth := {root: 0}

	while not stack.is_empty():
		if _cancel:
			return out
		var here := stack[stack.size() - 1]
		stack.remove_at(stack.size() - 1)
		var d := int(depth.get(here, 0))
		var dir := DirAccess.open(here)
		if dir == null:
			continue
		dir.include_hidden = not _skip_hidden
		dir.include_navigational = false

		for f: String in dir.get_files():
			if _skip_hidden and f.begins_with("."):
				continue
			out.append(here.path_join(f))

		if d < MAX_DEPTH:
			for sub: String in dir.get_directories():
				if _skip_hidden and sub.begins_with("."):
					continue
				var next := here.path_join(sub)
				depth[next] = d + 1
				stack.push_back(next)

	return out


func _on_walked(result: Variant) -> void:
	if _cancel:
		_done()
		return
	var paths: PackedStringArray = result if result is PackedStringArray else PackedStringArray()
	_found = paths.size()

	var rows: Array = []
	rows.resize(paths.size())
	for i in paths.size():
		rows[i] = {"path": paths[i], "size": Index.NO_SIZE, "mtime": 0}
	Index.add_many(rows)

	progress.emit(_found, 0, _found)
	_stat_chunk(paths, 0)


func _stat_chunk(paths: PackedStringArray, from: int) -> void:
	if _cancel or from >= paths.size():
		_done()
		return
	var to := mini(from + CHUNK, paths.size())
	var slice := paths.slice(from, to)

	Jobs.submit("scan.stat." + str(from), func() -> Array:
		var out: Array = []
		out.resize(slice.size())
		for i in slice.size():
			var p: String = slice[i]
			var mtime := 0
			var size := Index.NO_SIZE
			if FileAccess.file_exists(p):
				mtime = int(FileAccess.get_modified_time(p))
				var fh := FileAccess.open(p, FileAccess.READ)
				if fh != null:
					size = fh.get_length()
					fh.close()
			out[i] = [p, size, mtime]
		return out,
		func(res: Variant) -> void:
			if res is Array:
				for r: Variant in res:
					var row: Array = r
					var pos: int = Index.pos_of_path(str(row[0]))
					if pos >= 0:
						Index.set_stat(Index.id_at(pos), int(row[1]), int(row[2]))
				_sized += (res as Array).size()
			progress.emit(_found, _sized, _found)
			_stat_chunk(paths, to),
		Jobs.Priority.WHENEVER, self)


func _done() -> void:
	_running = false
	var msec := Time.get_ticks_msec() - _started_msec
	Index.changed.emit()
	Index.save_async()
	finished.emit(_root, _found, msec)


func scan_roots() -> int:
	var r := Index.roots()
	if r.is_empty():
		return 0
	scan(r[0])
	return r.size()
