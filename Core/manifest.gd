class_name Manifest
extends RefCounted

const TIERS := ["main", "huge", "medium", "small", "sub"]

var id := ""
var label := ""
var author := ""
var version := ""
var blurb := ""
var tier := "medium"
var host := ""
var entry := ""
var icon := ""
var min_width := 0
var background := false
var touches: PackedStringArray = PackedStringArray()
var sync_tables: PackedStringArray = PackedStringArray()
var roles: PackedStringArray = PackedStringArray()
var wrapped: Dictionary = {}
var settings: Dictionary = {}
var folder := ""
var errors: PackedStringArray = PackedStringArray()


static func from_file(path: String) -> Manifest:
	var m := Manifest.new()
	m.folder = path.get_base_dir()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		m.errors.append("cannot open " + path)
		return m
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		m.errors.append("line %d: %s" % [json.get_error_line(), json.get_error_message()])
		return m
	if not (json.data is Dictionary):
		m.errors.append("the file is valid JSON but not an object")
		return m
	m._read(json.data)
	return m


func _read(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	label = str(d.get("label", ""))
	author = str(d.get("author", ""))
	version = str(d.get("version", ""))
	blurb = str(d.get("blurb", ""))
	tier = str(d.get("tier", "medium"))
	host = str(d.get("host", ""))
	entry = str(d.get("entry", ""))
	icon = str(d.get("icon", ""))
	min_width = int(d.get("min_width", 0))
	background = bool(d.get("background", false))

	for t: Variant in d.get("touches", []):
		touches.append(str(t))
	for t: Variant in d.get("sync", []):
		sync_tables.append(str(t))
	for r: Variant in d.get("roles", []):
		roles.append(str(r))

	var w: Variant = d.get("wrapped", {})
	if w is Dictionary:
		wrapped = w
	var s: Variant = d.get("settings", {})
	if s is Dictionary:
		settings = s

	_validate()


func _validate() -> void:
	if id == "":
		errors.append("id is required")
	elif not id.is_valid_identifier():
		errors.append("id must be a plain identifier, got " + id)
	if label == "":
		errors.append("label is required")
	if entry == "":
		errors.append("entry is required")
	elif not FileAccess.file_exists(folder.path_join(entry)):
		errors.append("entry file not found: " + entry)
	if not TIERS.has(tier):
		errors.append("tier must be one of " + ", ".join(TIERS))
	if tier == "sub" and host == "":
		errors.append("a sub module must name its host")
	if tier != "sub" and host != "":
		errors.append("only a sub module may name a host")

	if wrapped.has("summary") != wrapped.has("layout"):
		errors.append("wrapped needs both summary and layout, or neither")

	for t: String in sync_tables:
		if t.begins_with("identity") or t.begins_with("roles") or t.begins_with("secret") \
				or t.begins_with("password") or t.begins_with("peers") \
				or t.begins_with("grant"):
			errors.append("a module may not sync " + t
				+ ", that is Purrbox's own data and it never leaves this machine")

	for key: String in settings.keys():
		_validate_setting(key, settings[key])


func _validate_setting(key: String, raw: Variant) -> void:
	if not (raw is Dictionary):
		errors.append("setting " + key + " is not an object")
		return
	var s: Dictionary = raw
	var answers: Variant = s.get("answers", [])
	if not (answers is Array) or (answers as Array).size() < 2:
		errors.append("setting " + key + " needs at least two answers")
	elif not (answers as Array).has(s.get("default")):
		errors.append("setting " + key + " default is not one of its answers")
	if str(s.get("label", "")) == "":
		errors.append("setting " + key + " needs a label")
	if str(s.get("preview", "")) == "":
		errors.append("setting " + key + " needs a preview, live or a clip")


func ok() -> bool:
	return errors.is_empty()


func setting_default(key: String) -> Variant:
	var s: Variant = settings.get(key)
	if s is Dictionary:
		return (s as Dictionary).get("default")
	return null
