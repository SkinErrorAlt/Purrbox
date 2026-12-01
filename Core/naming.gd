extends Node

const DIR := "res://UI/naming"
const USER_DIR := "user://naming"
const DEFAULT_ID := "purrbox"

signal changed()

var _sets := {}
var _id := ""
var _broken := {}


func _ready() -> void:
	reload()


func reload() -> void:
	_sets.clear()
	_broken.clear()
	_read_dir(DIR)
	_read_dir(USER_DIR)
	_id = str(Cfg.get_value("naming.convention", DEFAULT_ID))
	if not _sets.has(_id):
		_id = DEFAULT_ID if _sets.has(DEFAULT_ID) else _first()
	changed.emit()


func _first() -> String:
	var keys := _sets.keys()
	keys.sort()
	return str(keys[0]) if not keys.is_empty() else ""


func _read_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for f: String in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var full := path.path_join(f)
		var text := FileAccess.get_file_as_string(full)
		var parser := JSON.new()
		if parser.parse(text) != OK:
			_broken[full] = "line %d: %s" % [parser.get_error_line(), parser.get_error_message()]
			continue
		var d: Variant = parser.data
		if not (d is Dictionary):
			_broken[full] = "the file is not an object"
			continue
		var id := str((d as Dictionary).get("id", f.get_basename()))
		if id == "":
			_broken[full] = "no id"
			continue
		var names: Variant = (d as Dictionary).get("names", {})
		if not (names is Dictionary):
			_broken[full] = "names is not an object"
			continue
		d["id"] = id
		_sets[id] = d


func convention_ids() -> PackedStringArray:
	var k := PackedStringArray(_sets.keys())
	k.sort()
	return k


func convention_id() -> String:
	return _id


func broken() -> Dictionary:
	return _broken.duplicate()


func label_of(id: String) -> String:
	return str((_sets.get(id, {}) as Dictionary).get("label", id))


func author_of(id: String) -> String:
	return str((_sets.get(id, {}) as Dictionary).get("author", ""))


func set_convention(id: String) -> bool:
	if not _sets.has(id) or id == _id:
		return false
	_id = id
	Cfg.set_value("naming.convention", id)
	changed.emit()
	Bus.look_changed.emit()
	return true


func has(key: String) -> bool:
	return _names().has(key)


func of(key: String, fallback: String = "") -> String:
	var got := str(_names().get(key, ""))
	if got != "":
		return got
	if fallback != "":
		return fallback
	return key.get_slice(".", key.get_slice_count(".") - 1).capitalize()


func module(id: String) -> String:
	var m := Modules.manifest(id)
	return of("module." + id, m.label if m != null else "")


func source(key: String) -> String:
	if _names().has(key):
		return _id
	return ""


func _names() -> Dictionary:
	return (_sets.get(_id, {}) as Dictionary).get("names", {})
