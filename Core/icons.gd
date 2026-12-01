extends Node

const DIR := "res://Assets/icons"
const USER_DIR := "user://icons"
const FALLBACK := "square"
const CONTRAST := 2.4
const CACHE_CAP := 400

signal changed()

var _packs := {}
var _icons := {}
var _aliases := {}
var _broken := {}
var _cache := {}
var _order: Array[String] = []
var _missing := {}


func _ready() -> void:
	reload()
	Bus.look_changed.connect(_on_look)


func _on_look() -> void:
	_cache.clear()
	_order.clear()
	changed.emit()


func reload() -> void:
	_packs.clear()
	_icons.clear()
	_aliases.clear()
	_broken.clear()
	_cache.clear()
	_order.clear()
	_missing.clear()
	_read_dir(DIR)
	_read_dir(USER_DIR)
	changed.emit()


func _read_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	var files := dir.get_files()
	files.sort()
	for f: String in files:
		if not f.ends_with(".json"):
			continue
		var full := path.path_join(f)
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(full)) != OK:
			_broken[full] = "line %d: %s" % [parser.get_error_line(), parser.get_error_message()]
			continue
		var d: Variant = parser.data
		if not (d is Dictionary):
			_broken[full] = "the file is not an object"
			continue
		var pack: Dictionary = d
		var id := str(pack.get("id", f.get_basename()))
		_packs[id] = pack
		var set: Variant = pack.get("icons", {})
		if set is Dictionary:
			for name: String in (set as Dictionary).keys():
				_icons[name] = {"d": str((set as Dictionary)[name]),
					"grid": float(pack.get("grid", 24)),
					"stroke": float(pack.get("stroke", 2))}
		var al: Variant = pack.get("aliases", {})
		if al is Dictionary:
			for name: String in (al as Dictionary).keys():
				_aliases[name] = str((al as Dictionary)[name])


func pack_ids() -> PackedStringArray:
	var k := PackedStringArray(_packs.keys())
	k.sort()
	return k


func names() -> PackedStringArray:
	var k := PackedStringArray(_icons.keys())
	k.sort()
	return k


func broken() -> Dictionary:
	return _broken.duplicate()


func missing() -> PackedStringArray:
	var k := PackedStringArray(_missing.keys())
	k.sort()
	return k


func resolve(name: String) -> String:
	var seen := {}
	var at := name
	while _aliases.has(at) and not seen.has(at):
		seen[at] = true
		at = str(_aliases[at])
	return at


func has(name: String) -> bool:
	return _icons.has(resolve(name))


func colour_for(name: String, on_face: Color, want: Color = Color(0, 0, 0, 0)) -> Color:
	var ink := want
	var per: Dictionary = Look.style_data().get("icon_colors", {})
	var key := resolve(name)
	if per.has(key):
		ink = Color.from_string(str(per[key]), Look.color("text"))
	elif ink.a <= 0.0:
		ink = Look.color("text")
	return readable(ink, on_face)


func readable(ink: Color, on_face: Color, need: float = CONTRAST) -> Color:
	if _ratio(ink, on_face) >= need:
		return ink
	var up := ink
	var down := ink
	for i in 40:
		up = up.lightened(0.05)
		down = down.darkened(0.05)
		if _ratio(up, on_face) >= need:
			return up
		if _ratio(down, on_face) >= need:
			return down
	return Look.color("text") if on_face.get_luminance() < 0.5 else Look.color("on_accent")


func _ratio(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance()
	var lb := b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func tex(name: String, px: int, ink: Color) -> Texture2D:
	var key := "%s|%d|%s" % [resolve(name), px, ink.to_html(false)]
	if _cache.has(key):
		return _cache[key]
	var made := _rasterise(resolve(name), px, ink)
	_cache[key] = made
	_order.append(key)
	while _order.size() > CACHE_CAP:
		var drop: String = _order.pop_front()
		_cache.erase(drop)
	return made


func _rasterise(name: String, px: int, ink: Color) -> Texture2D:
	var art: Dictionary = _icons.get(name, {})
	if art.is_empty():
		_missing[name] = true
		art = {"d": "M5 5h14v14H5z", "grid": 24.0, "stroke": 2.0}
	var grid := float(art.get("grid", 24.0))
	var stroke := float(art.get("stroke", 2.0))
	var svg := ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %s %s" fill="none" '
		+ 'stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round">'
		+ '<path d="%s"/></svg>') % [grid, grid, "#" + ink.to_html(false), stroke,
			str(art.get("d", ""))]
	var img := Image.new()
	if img.load_svg_from_string(svg, float(px) / grid) != OK:
		return PlaceholderTexture2D.new()
	if img.get_width() != px or img.get_height() != px:
		img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


func on_button(button: Button, name: String, px: int = 18,
		ink: Color = Color(0, 0, 0, 0)) -> void:
	var face := Look.color("accent") if button.theme_type_variation == "PurrPrimaryButton" \
		else Look.color("surface")
	button.icon = tex(name, px, colour_for(name, face, ink))
	button.add_theme_constant_override("h_separation", 8)
	button.expand_icon = false
