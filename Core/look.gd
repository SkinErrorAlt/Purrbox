extends Node

const ThemeBuilder := preload("res://UI/theme_builder.gd")

const STYLE_DIR := "res://UI/styles"
const THEME_DIR := "res://UI/themes"
const USER_STYLE_DIR := "user://styles"
const USER_THEME_DIR := "user://themes"

const FALLBACK_TRANSITION := {"kind": "fade", "msec": 160}
const KNOWN_MOVES := ["page", "tab", "section", "module"]

const COLOR_FALLBACK := {
	"face_hi": "surface_alt", "face_light": "surface_alt", "shadow": "border",
	"dark_shadow": "bg_deep", "window": "surface_alt",
	"title_a": "surface", "title_b": "title_a", "title_c": "title_b",
	"title_gloss": "border", "title_text": "text",
	"frame": "border", "frame_inner": "border",
	"taskbar_a": "surface", "taskbar_b": "surface", "taskbar_edge": "border",
	"pane_header_a": "surface_alt", "pane_header_b": "surface_alt",
	"pane_body": "bg_deep", "pane_edge": "border",
	"progress": "accent", "progress_bg": "surface_alt", "glow": "accent",
	"tip_face": "surface_alt", "tip_edge": "border", "tip_ink": "text",
	"start_a": "accent", "start_b": "accent_deep",
}

signal changed()

var _styles := {}
var _themes := {}
var _skins := {}
var _style_id := ""
var _theme_id := ""
var _built: Theme = null
var _broken := {}


func _ready() -> void:
	reload()


func reload() -> void:
	_styles.clear()
	_themes.clear()
	_broken.clear()
	_read_dir(STYLE_DIR, _styles, "style")
	_read_dir(THEME_DIR, _themes, "theme")
	_read_dir(USER_STYLE_DIR, _styles, "style")
	_read_dir(USER_THEME_DIR, _themes, "theme")

	_style_id = str(Cfg.get_value("look.style", "purrbox"))
	if not _styles.has(_style_id):
		_style_id = _first(_styles)
	_theme_id = str(Cfg.get_value("look.theme", "purrbox"))
	if not _themes.has(_theme_id):
		_theme_id = _first(_themes)

	_built = null
	changed.emit()
	Bus.look_changed.emit()


func _first(d: Dictionary) -> String:
	var keys := d.keys()
	keys.sort()
	return str(keys[0]) if not keys.is_empty() else ""


func _read_dir(path: String, into: Dictionary, what: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for f: String in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var full := path.path_join(f)
		var fh := FileAccess.open(full, FileAccess.READ)
		if fh == null:
			continue
		var text := fh.get_as_text()
		fh.close()
		var json := JSON.new()
		if json.parse(text) != OK:
			_broken[full] = "line %d: %s" % [json.get_error_line(), json.get_error_message()]
			push_warning("Look: %s %s is not valid JSON, %s" % [what, f, _broken[full]])
			continue
		if not (json.data is Dictionary):
			_broken[full] = "not an object"
			continue
		var d: Dictionary = json.data
		var id := str(d.get("id", f.trim_suffix(".json")))
		if id == "":
			_broken[full] = "no id"
			continue
		d["id"] = id
		into[id] = d


func style_ids() -> PackedStringArray:
	var k := PackedStringArray(_styles.keys())
	k.sort()
	return k


func theme_ids() -> PackedStringArray:
	var k := PackedStringArray(_themes.keys())
	k.sort()
	return k


func broken() -> Dictionary:
	return _broken.duplicate()


func style_id() -> String:
	return _style_id


func theme_id() -> String:
	return _theme_id


func style_data() -> Dictionary:
	return _styles.get(_style_id, {})


func theme_data() -> Dictionary:
	return _themes.get(_theme_id, {})


func label_of_style(id: String) -> String:
	return str((_styles.get(id, {}) as Dictionary).get("label", id))


func label_of_theme(id: String) -> String:
	return str((_themes.get(id, {}) as Dictionary).get("label", id))


func set_style(id: String) -> bool:
	if not _styles.has(id) or id == _style_id:
		return false
	_style_id = id
	Cfg.set_value("look.style", id)
	_built = null
	changed.emit()
	Bus.look_changed.emit()
	return true


func set_theme(id: String) -> bool:
	if not _themes.has(id) or id == _theme_id:
		return false
	_theme_id = id
	Cfg.set_value("look.theme", id)
	_built = null
	changed.emit()
	Bus.look_changed.emit()
	return true


func pairing() -> Dictionary:
	return pairing_for(_theme_id, _style_id)


func pairing_for(theme: String, style: String) -> Dictionary:
	var t: Dictionary = _themes.get(theme, {})
	var all: Dictionary = t.get("pairings", {})
	var got: Variant = all.get(style, {})
	return got if got is Dictionary else {}


func has_pairing() -> bool:
	return not pairing().is_empty()


func godot_theme() -> Theme:
	if _built == null:
		_built = ThemeBuilder.build(style_data(), theme_data())
	return _built


func color(key: String) -> Color:
	var c: Dictionary = style_data().get("colors", {})
	var seen := {}
	var at := key
	while at != "" and not seen.has(at):
		seen[at] = true
		var raw := str(c.get(at, ""))
		if raw != "":
			return Color.from_string(raw, Color.MAGENTA)
		at = str(COLOR_FALLBACK.get(at, ""))
	return Color.MAGENTA


func color_source(key: String) -> String:
	var c: Dictionary = style_data().get("colors", {})
	var seen := {}
	var at := key
	while at != "" and not seen.has(at):
		seen[at] = true
		if str(c.get(at, "")) != "":
			return at
		at = str(COLOR_FALLBACK.get(at, ""))
	return ""


func metric(key: String, fallback: int = 0) -> int:
	var m: Dictionary = style_data().get("metrics", {})
	return int(m.get(key, fallback))


func chrome(key: String, fallback: int = 0) -> int:
	var c: Dictionary = theme_data().get("chrome", {})
	return int(c.get(key, fallback))


func page(key: String, fallback: Variant = 0) -> Variant:
	var p: Dictionary = theme_data().get("page", {})
	return p.get(key, fallback)


func skin_for(module_id: String) -> Dictionary:
	var base: Dictionary = (style_data().get("colors", {}) as Dictionary).duplicate()
	var chosen := str(Cfg.get_value("skin:" + module_id, ""))
	if chosen == "":
		return base
	var over: Dictionary = _skins.get(chosen, {})
	for k: String in (over.get("colors", {}) as Dictionary).keys():
		base[k] = over["colors"][k]
	return base


func register_skin(id: String, data: Dictionary) -> void:
	_skins[id] = data


func set_skin(module_id: String, skin_id: String) -> void:
	Cfg.set_value("skin:" + module_id, skin_id)
	changed.emit()
	Bus.look_changed.emit()


func format_for(module_id: String, screen_id: String = "") -> String:
	if module_id != "" and screen_id != "":
		var most := str(Cfg.get_value("format:" + module_id + "/" + screen_id, ""))
		if most != "":
			return most
	if module_id != "":
		var mid := str(Cfg.get_value("format:" + module_id, ""))
		if mid != "":
			return mid
	return str(Cfg.get_value("format", "rail"))


func format_source(module_id: String, screen_id: String = "") -> String:
	if module_id != "" and screen_id != "" \
			and str(Cfg.get_value("format:" + module_id + "/" + screen_id, "")) != "":
		return "screen"
	if module_id != "" and str(Cfg.get_value("format:" + module_id, "")) != "":
		return "module"
	return "app"


func set_format(fmt: String, module_id: String = "", screen_id: String = "") -> void:
	var key := "format"
	if module_id != "":
		key += ":" + module_id
		if screen_id != "":
			key += "/" + screen_id
	if fmt == "":
		Cfg.erase(key)
	else:
		Cfg.set_value(key, fmt)
	changed.emit()
	Bus.look_changed.emit()


func transition(move: String) -> Dictionary:
	var sources: Array[Dictionary] = [
		pairing().get("transitions", {}),
		theme_data().get("transitions", {}),
		style_data().get("transitions", {}),
	]
	for t: Dictionary in sources:
		for key: String in [move, "base"]:
			var got: Variant = t.get(key)
			if got is Dictionary:
				return _clean(got)
	return FALLBACK_TRANSITION.duplicate()


func transition_source(move: String) -> String:
	var sources := {
		"pairing": pairing().get("transitions", {}),
		"theme": theme_data().get("transitions", {}),
		"style": style_data().get("transitions", {}),
	}
	for name: String in ["pairing", "theme", "style"]:
		var t: Dictionary = sources[name]
		for key: String in [move, "base"]:
			if t.get(key) is Dictionary:
				return name
	return "fallback"


func _clean(d: Dictionary) -> Dictionary:
	return {
		"kind": str(d.get("kind", "fade")),
		"msec": maxi(0, int(d.get("msec", 160))),
	}
