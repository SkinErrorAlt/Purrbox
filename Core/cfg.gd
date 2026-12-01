extends Node

const PATH := "user://purrbox.cfg"

var _data: Dictionary = {}
var _dirty := false
var _save_queued := false


func _ready() -> void:
	_load()


func _load() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_warning("Cfg could not open " + PATH)
		return
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		push_warning("Cfg file is not valid JSON, starting empty: " + json.get_error_message())
		return
	if json.data is Dictionary:
		_data = json.data
	else:
		push_warning("Cfg file was not an object, starting empty")


func get_value(key: String, fallback: Variant = null) -> Variant:
	return _data.get(key, fallback)


func set_value(key: String, value: Variant) -> void:
	if _data.get(key) == value:
		return
	_data[key] = value
	_dirty = true
	_queue_save()
	Bus.setting_changed.emit(key, value)


func erase(key: String) -> void:
	if not _data.has(key):
		return
	_data.erase(key)
	_dirty = true
	_queue_save()
	Bus.setting_changed.emit(key, null)


func has(key: String) -> bool:
	return _data.has(key)


func keys_under(prefix: String) -> PackedStringArray:
	var out := PackedStringArray()
	for k: String in _data.keys():
		if k.begins_with(prefix):
			out.append(k)
	return out


func _queue_save() -> void:
	if _save_queued:
		return
	_save_queued = true
	_write_soon.call_deferred()


func _write_soon() -> void:
	_save_queued = false
	if not _dirty:
		return
	_dirty = false
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Cfg could not write " + PATH)
		return
	f.store_string(JSON.stringify(_data, "  ", true))
	f.close()
