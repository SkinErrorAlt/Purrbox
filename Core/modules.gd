extends Node

const ROOT := "res://Modules"

var _manifests: Dictionary = {}
var _loaded: Dictionary = {}
var _order: PackedStringArray = PackedStringArray()
var _broken: Dictionary = {}


func _ready() -> void:
	scan()
	_wake.call_deferred()


func _wake() -> void:
	for id: String in _order:
		var m: Manifest = _manifests[id]
		if m.background and is_enabled(id):
			var mod := get_module(id)
			if mod != null:
				mod.background()


func scan() -> void:
	_manifests.clear()
	_order.clear()
	_broken.clear()
	var dir := DirAccess.open(ROOT)
	if dir == null:
		push_warning("Modules folder not found at " + ROOT)
		return
	for name: String in dir.get_directories():
		var path := ROOT.path_join(name).path_join("module.json")
		if not FileAccess.file_exists(path):
			continue
		var m := Manifest.from_file(path)
		if not m.ok():
			_broken[name] = m.errors
			push_warning("module " + name + " rejected: " + ", ".join(m.errors))
			continue
		if _manifests.has(m.id):
			_broken[name] = PackedStringArray(["duplicate id " + m.id])
			push_warning("module " + name + " rejected: duplicate id " + m.id)
			continue
		_manifests[m.id] = m
		_order.append(m.id)
		Bus.module_registered.emit(m.id)


func ids() -> PackedStringArray:
	return _order.duplicate()


func enabled_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in _order:
		if is_enabled(id):
			out.append(id)
	return out


func broken() -> Dictionary:
	return _broken.duplicate()


func manifest(id: String) -> Manifest:
	return _manifests.get(id)


func has(id: String) -> bool:
	return _manifests.has(id)


func is_enabled(id: String) -> bool:
	if not _manifests.has(id):
		return false
	return bool(Cfg.get_value("module." + id + ".enabled", true))


func set_enabled(id: String, on: bool) -> void:
	if not _manifests.has(id):
		return
	if is_enabled(id) == on:
		return
	Cfg.set_value("module." + id + ".enabled", on)
	if on:
		Bus.module_enabled.emit(id)
	else:
		_unload(id)
		Bus.module_disabled.emit(id)


func get_module(id: String) -> PurrModule:
	if _loaded.has(id):
		return _loaded[id]
	var m: Manifest = _manifests.get(id)
	if m == null:
		return null
	if not is_enabled(id):
		return null
	var script := load(m.folder.path_join(m.entry)) as GDScript
	if script == null:
		push_error("module " + id + " entry failed to load: " + m.entry)
		return null
	var inst: Variant = script.new()
	if not (inst is PurrModule):
		push_error("module " + id + " entry does not extend PurrModule")
		return null
	var mod: PurrModule = inst
	mod.manifest = m
	_loaded[id] = mod
	return mod


func is_loaded(id: String) -> bool:
	return _loaded.has(id)


func _exit_tree() -> void:
	for id: String in _loaded.keys():
		_unload(id)


func _unload(id: String) -> void:
	var mod: PurrModule = _loaded.get(id)
	if mod == null:
		return
	mod.closing()
	_loaded.erase(id)


func setting(module_id: String, key: String) -> Variant:
	var m: Manifest = _manifests.get(module_id)
	if m == null:
		return null
	var fallback: Variant = m.setting_default(key)
	var saved: Variant = Cfg.get_value("module." + module_id + ".set." + key, null)
	if saved == null:
		return fallback
	var s: Variant = m.settings.get(key)
	if s is Dictionary:
		var answers: Variant = (s as Dictionary).get("answers", [])
		if answers is Array and not (answers as Array).has(saved):
			return fallback
	return saved


func set_setting(module_id: String, key: String, value: Variant) -> void:
	var m: Manifest = _manifests.get(module_id)
	if m == null or not m.settings.has(key):
		return
	Cfg.set_value("module." + module_id + ".set." + key, value)


func subs_of(host_id: String) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in _order:
		var m: Manifest = _manifests[id]
		if m.tier == "sub" and m.host == host_id and is_enabled(id):
			out.append(id)
	return out
