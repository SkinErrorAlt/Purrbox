extends Node

const KEY := "identity"
const ANY := "*"

signal profiles_changed()
signal devices_changed()
signal permission_changed()
signal profile_removed(id: String)
signal device_removed(id: String)

var _data := {}


func _ready() -> void:
	_load()
	if profiles().is_empty():
		var id := add_profile("You", "owner")
		set_current(id)
	if _data.get("this_device", "") == "":
		_data["this_device"] = _new_id("d")
		_save()
	if not devices().has(this_device()):
		_put_device(this_device(), {
			"nickname": "This machine",
			"purrbox": str(Cfg.get_value("purrbox.name", "My Purrbox")),
			"first_seen": _now(),
			"last_seen": _now(),
			"blocked": false,
			"local": true,
		})


func _load() -> void:
	var raw: Variant = Cfg.get_value(KEY, {})
	_data = raw if raw is Dictionary else {}
	for k: String in ["profiles", "devices", "grid", "links"]:
		if not (_data.get(k) is Dictionary):
			_data[k] = {}


func _save() -> void:
	Cfg.set_value(KEY, _data)


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _new_id(prefix: String) -> String:
	return prefix + "_" + str(_now()) + "_" + str(randi() % 100000)


func profiles() -> PackedStringArray:
	var out := PackedStringArray((_data["profiles"] as Dictionary).keys())
	out.sort()
	return out


func profile(id: String) -> Dictionary:
	var p: Variant = (_data["profiles"] as Dictionary).get(id)
	if not (p is Dictionary):
		return {}
	var d: Dictionary = (p as Dictionary).duplicate()
	d["id"] = id
	return d


func has_profile(id: String) -> bool:
	return (_data["profiles"] as Dictionary).has(id)


func add_profile(name: String, kind: String = "owner", home: String = "") -> String:
	if name.strip_edges() == "":
		return ""
	if kind != "owner" and kind != "guest":
		kind = "guest"
	var id := _new_id("p")
	(_data["profiles"] as Dictionary)[id] = {
		"name": name.strip_edges(),
		"kind": kind,
		"home": home,
		"created": _now(),
	}
	_save()
	profiles_changed.emit()
	return id


func rename_profile(id: String, name: String) -> bool:
	if not has_profile(id) or name.strip_edges() == "":
		return false
	((_data["profiles"] as Dictionary)[id] as Dictionary)["name"] = name.strip_edges()
	_save()
	profiles_changed.emit()
	return true


func remove_profile(id: String) -> bool:
	if not has_profile(id):
		return false
	if profiles().size() <= 1:
		return false
	(_data["profiles"] as Dictionary).erase(id)
	for pair: String in (_data["grid"] as Dictionary).keys().duplicate():
		if pair.ends_with("|" + id):
			(_data["grid"] as Dictionary).erase(pair)
	for a: String in (_data["links"] as Dictionary).keys().duplicate():
		if str((_data["links"] as Dictionary)[a]) == id:
			(_data["links"] as Dictionary).erase(a)
	if current() == id:
		Cfg.set_value("identity.current", profiles()[0])
	_save()
	for mid: String in Modules.enabled_ids():
		var mod := Modules.get_module(mid)
		if mod != null:
			mod.forget_profile(id)
	profile_removed.emit(id)
	profiles_changed.emit()
	return true


func is_guest(id: String) -> bool:
	return str(profile(id).get("kind", "")) == "guest"


func current() -> String:
	var want := str(Cfg.get_value("identity.current", ""))
	if has_profile(want):
		return want
	var all := profiles()
	return all[0] if not all.is_empty() else ""


func set_current(id: String) -> bool:
	if not has_profile(id):
		return false
	Cfg.set_value("identity.current", id)
	profiles_changed.emit()
	return true


func devices() -> PackedStringArray:
	var out := PackedStringArray((_data["devices"] as Dictionary).keys())
	out.sort()
	return out


func device(id: String) -> Dictionary:
	var d: Variant = (_data["devices"] as Dictionary).get(id)
	if not (d is Dictionary):
		return {}
	var out: Dictionary = (d as Dictionary).duplicate()
	out["id"] = id
	return out


func has_device(id: String) -> bool:
	return (_data["devices"] as Dictionary).has(id)


func this_device() -> String:
	return str(_data.get("this_device", ""))


func is_local(id: String) -> bool:
	return id == this_device()


func _put_device(id: String, d: Dictionary) -> void:
	(_data["devices"] as Dictionary)[id] = d
	_save()
	devices_changed.emit()


func add_device(id: String, nickname: String, purrbox_name: String) -> bool:
	if id == "" or has_device(id):
		return false
	_put_device(id, {
		"nickname": nickname.strip_edges() if nickname.strip_edges() != "" else id,
		"purrbox": purrbox_name.strip_edges(),
		"first_seen": _now(),
		"last_seen": _now(),
		"blocked": false,
		"local": false,
	})
	return true


func rename_device(id: String, nickname: String) -> bool:
	if not has_device(id) or nickname.strip_edges() == "":
		return false
	((_data["devices"] as Dictionary)[id] as Dictionary)["nickname"] = nickname.strip_edges()
	_save()
	devices_changed.emit()
	return true


func set_blocked(id: String, blocked: bool) -> bool:
	if not has_device(id) or is_local(id):
		return false
	((_data["devices"] as Dictionary)[id] as Dictionary)["blocked"] = blocked
	_save()
	devices_changed.emit()
	permission_changed.emit()
	return true


func is_blocked(id: String) -> bool:
	return bool(device(id).get("blocked", false))


func seen(id: String) -> void:
	if not has_device(id):
		return
	((_data["devices"] as Dictionary)[id] as Dictionary)["last_seen"] = _now()
	_save()


func remove_device(id: String) -> bool:
	if not has_device(id) or is_local(id):
		return false
	(_data["devices"] as Dictionary).erase(id)
	for pair: String in (_data["grid"] as Dictionary).keys().duplicate():
		if pair.begins_with(id + "|"):
			(_data["grid"] as Dictionary).erase(pair)
	(_data["links"] as Dictionary).erase(id)
	_save()
	device_removed.emit(id)
	devices_changed.emit()
	permission_changed.emit()
	return true


func link_device(device_id: String, profile_id: String) -> bool:
	if not has_device(device_id) or not has_profile(profile_id):
		return false
	(_data["links"] as Dictionary)[device_id] = profile_id
	_save()
	permission_changed.emit()
	return true


func unlink_device(device_id: String) -> bool:
	if not (_data["links"] as Dictionary).has(device_id):
		return false
	(_data["links"] as Dictionary).erase(device_id)
	_save()
	permission_changed.emit()
	return true


func linked_profile(device_id: String) -> String:
	return str((_data["links"] as Dictionary).get(device_id, ""))


func same_person(a: String, b: String) -> bool:
	if a == b:
		return true
	var la := linked_profile(a)
	return la != "" and la == linked_profile(b)


func _pair(device_id: String, profile_id: String) -> String:
	return device_id + "|" + profile_id


func allow(device_id: String, profile_id: String, scope: String) -> bool:
	if not has_device(device_id) or not has_profile(profile_id) or scope == "":
		return false
	var key := _pair(device_id, profile_id)
	var list: Variant = (_data["grid"] as Dictionary).get(key, [])
	var scopes := PackedStringArray(list if list is Array else [])
	if not scopes.has(scope):
		scopes.append(scope)
	(_data["grid"] as Dictionary)[key] = Array(scopes)
	_save()
	permission_changed.emit()
	return true


func deny(device_id: String, profile_id: String, scope: String) -> bool:
	var key := _pair(device_id, profile_id)
	var list: Variant = (_data["grid"] as Dictionary).get(key)
	if not (list is Array):
		return false
	var scopes := PackedStringArray(list)
	var at := scopes.find(scope)
	if at < 0:
		return false
	scopes.remove_at(at)
	if scopes.is_empty():
		(_data["grid"] as Dictionary).erase(key)
	else:
		(_data["grid"] as Dictionary)[key] = Array(scopes)
	_save()
	permission_changed.emit()
	return true


func revoke_device(device_id: String) -> void:
	for pair: String in (_data["grid"] as Dictionary).keys().duplicate():
		if pair.begins_with(device_id + "|"):
			(_data["grid"] as Dictionary).erase(pair)
	_save()
	permission_changed.emit()


func scopes_for(device_id: String, profile_id: String) -> PackedStringArray:
	var list: Variant = (_data["grid"] as Dictionary).get(_pair(device_id, profile_id), [])
	var out := PackedStringArray(list if list is Array else [])
	out.sort()
	return out


func may(device_id: String, profile_id: String, scope: String) -> bool:
	if not has_device(device_id) or not has_profile(profile_id):
		return false
	if is_blocked(device_id):
		return false
	if is_local(device_id) and not is_guest(profile_id):
		return true
	var scopes := scopes_for(device_id, profile_id)
	return scopes.has(scope) or scopes.has(ANY)


func who_can_see(scope: String) -> Array:
	var out: Array = []
	for d: String in devices():
		for p: String in profiles():
			if may(d, p, scope):
				out.append([d, p])
	return out


func what_can_it_see(device_id: String, profile_id: String) -> PackedStringArray:
	if is_blocked(device_id):
		return PackedStringArray()
	if is_local(device_id) and not is_guest(profile_id):
		return PackedStringArray([ANY])
	return scopes_for(device_id, profile_id)


func export_profile(id: String) -> Dictionary:
	if not has_profile(id):
		return {}
	var out := {"profile": profile(id), "modules": {}, "exported": _now()}
	for mid: String in Modules.enabled_ids():
		var mod := Modules.get_module(mid)
		if mod == null:
			continue
		var rows := mod.export_profile(id)
		if not rows.is_empty():
			(out["modules"] as Dictionary)[mid] = rows
	return out


func import_profile(bundle: Dictionary) -> String:
	var p: Variant = bundle.get("profile")
	if not (p is Dictionary):
		return ""
	var d: Dictionary = p
	var id := add_profile(str(d.get("name", "Imported")), str(d.get("kind", "guest")),
		str(d.get("home", "")))
	if id == "":
		return ""
	var mods: Variant = bundle.get("modules", {})
	if mods is Dictionary:
		for mid: String in (mods as Dictionary).keys():
			var mod := Modules.get_module(mid)
			if mod != null:
				mod.import_profile(id, (mods as Dictionary)[mid])
	return id


func purrbox_name() -> String:
	return str(Cfg.get_value("purrbox.name", "My Purrbox"))


func set_purrbox_name(name: String) -> bool:
	if name.strip_edges() == "":
		return false
	Cfg.set_value("purrbox.name", name.strip_edges())
	var me := this_device()
	if has_device(me):
		((_data["devices"] as Dictionary)[me] as Dictionary)["purrbox"] = name.strip_edges()
		_save()
	devices_changed.emit()
	return true
