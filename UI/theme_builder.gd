extends RefCounted

const BevelBox := preload("res://UI/bevel_box.gd")
const LunaBox := preload("res://UI/luna_box.gd")


static func build(style_data: Dictionary, theme_data: Dictionary) -> Theme:
	var c: Dictionary = style_data.get("colors", {})
	var m: Dictionary = style_data.get("metrics", {})
	var con := str(style_data.get("construction", "flat"))
	var luna := con == "luna"
	var bevel := con == "bevel" or luna
	var btn: Dictionary = style_data.get("button", {})

	var t := Theme.new()
	t.default_font_size = int(m.get("font_size", 14))
	var f: Dictionary = style_data.get("fonts", {})
	var body := load_font(f.get("body", []), int(f.get("body_weight", 400)))
	var head := load_font(f.get("head", []), int(f.get("head_weight", 700)))
	if body != null:
		t.default_font = body
		t.set_font("font", "Label", body)
		t.set_font("font", "Button", body)
		t.set_font("font", "LineEdit", body)
	if head != null:
		t.set_font("head_font", "Purr", head)
	if body != null:
		t.set_font("body_font", "Purr", body)

	var text := _col(c, "text")
	var dim := _col(c, "text_dim")
	var faint := _col(c, "text_faint")
	var accent := _col(c, "accent")
	var on_accent := _col(c, "on_accent")

	var plate := _box(c, m, bevel, "surface", false)
	var well := _box(c, m, bevel, "surface_alt", true)
	var raised := _button_box(c, m, btn, luna, bevel, "surface", false, false)
	var hovered := _button_box(c, m, btn, luna, bevel, "surface", false, true)
	var pressed := _button_box(c, m, btn, luna, bevel, "surface", true, false)
	var off := _button_box(c, m, btn, luna, bevel, "surface", false, false, true)
	var focused := _button_box(c, m, btn, luna, bevel, "surface", false, false, false, true)
	var primary := _button_box(c, m, btn, luna, bevel, "accent", false, false, false, true)
	var primary_hot := _button_box(c, m, btn, luna, bevel, "accent", false, true)
	var primary_down := _button_box(c, m, btn, luna, bevel, "accent", true, false)
	var empty := StyleBoxEmpty.new()

	t.set_type_variation("Plate", "PanelContainer")
	t.set_stylebox("panel", "PanelContainer", plate)
	t.set_stylebox("panel", "Panel", plate)

	t.set_stylebox("normal", "Button", raised)
	t.set_stylebox("hover", "Button", hovered)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", off)
	t.set_stylebox("focus", "Button", focused if luna else _focus(c, m, bevel))
	t.set_color("font_color", "Button", text)
	t.set_color("font_hover_color", "Button", text)
	t.set_color("font_pressed_color", "Button", accent if not bevel else text)
	t.set_color("font_disabled_color", "Button", faint)
	t.set_constant("h_separation", "Button", 7)
	t.set_font_size("font_size", "Button", int(m.get("font_size", 14)))

	t.set_color("font_color", "Label", text)
	t.set_font_size("font_size", "Label", int(m.get("font_size", 14)))

	t.set_stylebox("normal", "LineEdit", well)
	t.set_stylebox("focus", "LineEdit", _focus(c, m, bevel))
	t.set_color("font_color", "LineEdit", text)
	t.set_color("font_placeholder_color", "LineEdit", faint)
	t.set_color("caret_color", "LineEdit", accent)

	t.set_stylebox("panel", "PopupPanel", plate)
	t.set_stylebox("panel", "TooltipPanel", plate)
	t.set_color("font_color", "TooltipLabel", text)

	t.set_stylebox("background", "ProgressBar", well)
	t.set_stylebox("fill", "ProgressBar", primary)

	t.set_stylebox("scroll", "HScrollBar", well)
	t.set_stylebox("scroll", "VScrollBar", well)
	t.set_stylebox("grabber", "HScrollBar", raised)
	t.set_stylebox("grabber", "VScrollBar", raised)
	t.set_stylebox("grabber_highlight", "HScrollBar", hovered)
	t.set_stylebox("grabber_highlight", "VScrollBar", hovered)

	t.set_stylebox("panel", "PurrCard", _box(c, m, bevel, "surface", false, 1.0, true))
	t.set_stylebox("panel", "PurrWell", well)
	t.set_stylebox("panel", "PurrPrimary", primary)
	t.set_stylebox("panel", "PurrPrimaryHot", primary_hot)
	t.set_stylebox("panel", "PurrNone", empty)
	t.set_stylebox("panel", "PurrFrame", _fill(_col(c, "frame"), 0))
	t.set_stylebox("panel", "PurrGround", _fill(_col(c, "surface"), 0))
	t.set_stylebox("panel", "PurrBar", _fill(_col(c, "surface"), 0))
	t.set_stylebox("panel", "PurrBand", _fill(_col(c, "window"), 0))
	t.set_stylebox("panel", "PurrGroove", _groove(c, bevel))

	t.set_type_variation("PurrPrimaryButton", "Button")
	t.set_stylebox("normal", "PurrPrimaryButton", primary)
	t.set_stylebox("hover", "PurrPrimaryButton", primary_hot)
	t.set_stylebox("pressed", "PurrPrimaryButton", primary_down)
	t.set_stylebox("disabled", "PurrPrimaryButton", off)
	t.set_stylebox("focus", "PurrPrimaryButton", primary if luna else _focus(c, m, bevel))
	var primary_ink := _col(c, "on_accent")
	if luna and (btn.get("accent_stops", []) as Array).size() > 0:
		primary_ink = _readable(_stop_mid(btn.get("accent_stops", [])), c)
	t.set_color("font_color", "PurrPrimaryButton", primary_ink)
	t.set_color("font_hover_color", "PurrPrimaryButton", primary_ink)
	t.set_color("font_pressed_color", "PurrPrimaryButton", primary_ink)
	t.set_color("font_disabled_color", "PurrPrimaryButton", faint)

	for key: String in c.keys():
		t.set_color(key, "Purr", _col(c, key))

	for key: String in m.keys():
		t.set_constant(key, "Purr", int(m[key]))

	if bevel and not luna:
		_build_xp(t, c, m)

	var chrome: Dictionary = theme_data.get("chrome", {})
	var page: Dictionary = theme_data.get("page", {})
	for key: String in chrome.keys():
		if chrome[key] is float or chrome[key] is int:
			t.set_constant(key, "PurrTheme", int(chrome[key]))
	for key: String in page.keys():
		if page[key] is float or page[key] is int:
			t.set_constant(key, "PurrTheme", int(page[key]))
		elif page[key] is bool:
			t.set_constant(key, "PurrTheme", 1 if page[key] else 0)

	return t


static func load_font(paths: Variant, weight: int = 400) -> Font:
	var list: Array = paths if paths is Array else [paths]
	for entry: Variant in list:
		var p := str(entry)
		if p == "":
			continue
		var base: FontFile = null
		if p.begins_with("res://") or p.begins_with("user://"):
			if ResourceLoader.exists(p):
				var r := load(p)
				if r is FontFile:
					base = r
		elif FileAccess.file_exists(p):
			var bytes := FileAccess.get_file_as_bytes(p)
			if not bytes.is_empty():
				base = FontFile.new()
				base.data = bytes
		if base == null:
			continue
		if weight == 400:
			return base
		var v := FontVariation.new()
		v.base_font = base
		v.variation_opentype = {"wght": weight}
		return v
	return null


static func _xp(kind: int, c: Dictionary, fill: Color, h: int = 0, v: int = 0) -> StyleBox:
	var b: StyleBox = BevelBox.new()
	b.set("kind", kind)
	b.set("face", fill)
	b.set("light", _col(c, "face_hi"))
	b.set("shade", _col(c, "shadow"))
	b.set("dark", _col(c, "dark_shadow"))
	b.content_margin_left = float(h)
	b.content_margin_right = float(h)
	b.content_margin_top = float(v)
	b.content_margin_bottom = float(v)
	return b


static func _xp_button(c: Dictionary, m: Dictionary, down: bool, hot: bool,
		disabled: bool = false) -> StyleBox:
	var h := int(m.get("pad_x", 14))
	var v := int(m.get("pad_y", 5))
	var face := _col(c, "surface")
	if hot and not down:
		face = face.lightened(0.25)
	var b := _xp(1 if down else 0, c, face, h, v)
	if not disabled:
		b.set("gradient", true)
		b.set("notch", true)
		b.set("behind", _col(c, "surface"))
	if hot and not down:
		b.set("glow", _col(c, "glow"))
	if down:
		b.content_margin_left = float(h + 1)
		b.content_margin_top = float(v + 1)
		b.content_margin_right = float(h - 1)
		b.content_margin_bottom = float(v - 1)
	return b


static func _build_xp(t: Theme, c: Dictionary, m: Dictionary) -> void:
	var ink := _col(c, "text")
	var faint := _col(c, "text_faint")
	var window := _col(c, "window")
	var select := _col(c, "accent")
	var select_ink := _col(c, "on_accent")

	t.set_stylebox("normal", "Button", _xp_button(c, m, false, false))
	t.set_stylebox("hover", "Button", _xp_button(c, m, false, true))
	t.set_stylebox("pressed", "Button", _xp_button(c, m, true, false))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", _xp_button(c, m, false, false, true))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		t.set_color(state, "Button", ink)
	t.set_color("font_disabled_color", "Button", faint)

	var well := _xp(1, c, window, 6, 4)
	t.set_stylebox("normal", "LineEdit", well)
	t.set_stylebox("focus", "LineEdit", _xp(1, c, window, 6, 4))
	t.set_color("font_color", "LineEdit", ink)
	t.set_color("font_placeholder_color", "LineEdit", faint)
	t.set_color("caret_color", "LineEdit", ink)
	t.set_color("selection_color", "LineEdit", select)
	t.set_color("font_selected_color", "LineEdit", select_ink)

	t.set_stylebox("panel", "Panel", _xp(0, c, _col(c, "surface")))
	t.set_stylebox("panel", "PanelContainer", _xp(0, c, _col(c, "surface")))

	for axis: String in ["HScrollBar", "VScrollBar"]:
		var channel := _xp(3, c, _col(c, "face_light"))
		channel.set("outline", _col(c, "shadow"))
		t.set_stylebox("scroll", axis, channel)
		var slug := _xp(0, c, _col(c, "title_b"))
		slug.set("gradient", true)
		slug.set("light", _col(c, "title_gloss"))
		slug.set("shade", _col(c, "title_a"))
		slug.set("dark", _col(c, "title_a"))
		t.set_stylebox("grabber", axis, slug)
		var slug_hot := _xp(0, c, _col(c, "title_c"))
		slug_hot.set("gradient", true)
		slug_hot.set("light", _col(c, "title_gloss"))
		slug_hot.set("shade", _col(c, "title_a"))
		slug_hot.set("dark", _col(c, "title_a"))
		t.set_stylebox("grabber_highlight", axis, slug_hot)
		t.set_stylebox("grabber_pressed", axis, _xp(1, c, _col(c, "title_b")))

	var grab := _grabber(c, 11, 20)
	var grab_v := _grabber(c, 20, 11)
	for axis: String in ["HSlider", "VSlider"]:
		t.set_icon("grabber", axis, grab if axis == "HSlider" else grab_v)
		t.set_icon("grabber_highlight", axis, grab if axis == "HSlider" else grab_v)
		t.set_icon("grabber_disabled", axis, grab if axis == "HSlider" else grab_v)
		t.set_constant("center_grabber", axis, 1)
		var groove := _xp(1, c, _col(c, "progress_bg"))
		if axis == "HSlider":
			groove.content_margin_top = 3.0
			groove.content_margin_bottom = 3.0
		else:
			groove.content_margin_left = 3.0
			groove.content_margin_right = 3.0
		t.set_stylebox("slider", axis, groove)
		var fill := _xp(0, c, _col(c, "title_b"))
		t.set_stylebox("grabber_area", axis, fill)
		t.set_stylebox("grabber_area_highlight", axis, fill)

	var menu := _xp(3, c, window, 2, 2)
	menu.set("outline", _col(c, "shadow"))
	t.set_stylebox("panel", "PopupMenu", menu)
	t.set_stylebox("hover", "PopupMenu", _xp(3, c, select))
	t.set_color("font_color", "PopupMenu", ink)
	t.set_color("font_hover_color", "PopupMenu", select_ink)
	t.set_color("font_separator_color", "PopupMenu", faint)

	t.set_stylebox("background", "ProgressBar", _xp(1, c, _col(c, "progress_bg")))
	t.set_stylebox("fill", "ProgressBar", _xp(3, c, _col(c, "progress")))

	for cls: String in ["CheckBox", "CheckButton"]:
		t.set_color("font_color", cls, ink)
		t.set_color("font_hover_color", cls, ink)
		t.set_color("font_pressed_color", cls, ink)
		for st: String in ["normal", "hover", "pressed", "focus"]:
			var e := StyleBoxEmpty.new()
			e.content_margin_left = 4.0
			e.content_margin_right = 4.0
			e.content_margin_top = 4.0
			e.content_margin_bottom = 4.0
			t.set_stylebox(st, cls, e)

	var tip := _xp(3, c, _col(c, "tip_face"), 6, 3)
	tip.set("outline", _col(c, "tip_edge"))
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", _col(c, "tip_ink"))

	t.set_stylebox("panel", "PurrPane", _pane_style(c))
	t.set_stylebox("panel", "PurrPaneHead", _pane_head(c))
	t.set_stylebox("panel", "PurrTaskbar", _taskbar(c))


static func _grabber(c: Dictionary, w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var face := _col(c, "surface")
	var hi := _col(c, "face_hi")
	var lo := _col(c, "dark_shadow")
	var mid := _col(c, "shadow")
	img.fill(face)
	for x in w:
		img.set_pixel(x, 0, hi)
		img.set_pixel(x, h - 1, lo)
		if h > 3:
			img.set_pixel(x, 1, face.lightened(0.35))
			img.set_pixel(x, h - 2, mid)
	for y in h:
		img.set_pixel(0, y, hi)
		img.set_pixel(w - 1, y, lo)
		if w > 3:
			img.set_pixel(1, y, face.lightened(0.35))
			img.set_pixel(w - 2, y, mid)
	return ImageTexture.create_from_image(img)


static func _pane_style(c: Dictionary) -> StyleBox:
	var b := _xp(3, c, _col(c, "pane_body"))
	b.set("outline", _col(c, "pane_edge"))
	return b


static func _pane_head(c: Dictionary) -> StyleBox:
	var b := _xp(3, c, _col(c, "pane_header_a"))
	b.set("gradient", true)
	b.set("light", _col(c, "pane_header_a"))
	b.set("shade", _col(c, "pane_header_b"))
	return b


static func _taskbar(c: Dictionary) -> StyleBox:
	var b := _xp(3, c, _col(c, "taskbar_b"))
	b.set("gradient", true)
	b.set("light", _col(c, "taskbar_a"))
	b.set("shade", _col(c, "taskbar_b"))
	b.set("dark", _col(c, "taskbar_edge"))
	b.set("outline", _col(c, "taskbar_edge"))
	return b


static func _stop_mid(raw: Variant) -> Color:
	var list: Array = raw if raw is Array else []
	if list.is_empty():
		return Color.MAGENTA
	var mid: Array = list[list.size() / 2]
	return Color.from_string(str(mid[1]), Color.MAGENTA)


static func _readable(face: Color, c: Dictionary) -> Color:
	var light := _col(c, "title_text")
	var dark := _col(c, "on_accent")
	return light if face.get_luminance() < 0.55 else dark


static func _stops(raw: Variant) -> Array:
	var out: Array = []
	for entry: Variant in (raw if raw is Array else []):
		if entry is Array and (entry as Array).size() == 2:
			out.append([float((entry as Array)[0]),
				Color.from_string(str((entry as Array)[1]), Color.MAGENTA)])
	return out


static func _rings(raw: Variant) -> Array:
	var out: Array = []
	for pair: Variant in (raw if raw is Array else []):
		if pair is Array and (pair as Array).size() == 2:
			out.append([Color.from_string(str((pair as Array)[0]), Color.MAGENTA),
				Color.from_string(str((pair as Array)[1]), Color.MAGENTA)])
	return out


static func _luna_button(c: Dictionary, m: Dictionary, btn: Dictionary, fill: String,
		down: bool, hot: bool, disabled: bool, focus: bool) -> StyleBox:
	var b: StyleBox = LunaBox.new()
	b.set("radius", int(btn.get("radius", 3)))
	b.set("edge", Color.from_string(str(btn.get("edge", "#003C74")), Color.MAGENTA))
	var key := "stops"
	if fill == "accent":
		key = "accent_stops"
	if down:
		key = "down"
	var picked := _stops(btn.get(key, btn.get("stops", [])))
	if disabled:
		var flat: Array = []
		for st: Array in picked:
			flat.append([st[0], (st[1] as Color).lerp(_col(c, "surface"), 0.55)])
		picked = flat
	b.set("stops", picked)
	if hot:
		b.set("rings", _rings(btn.get("hover_ring", [])))
	elif focus:
		b.set("rings", _rings(btn.get("focus_ring", [])))
	var h := float(m.get("pad_x", 12))
	var v := float(m.get("pad_y", 5))
	b.content_margin_left = h + (1.0 if down else 0.0)
	b.content_margin_right = h - (1.0 if down else 0.0)
	b.content_margin_top = v + (1.0 if down else 0.0)
	b.content_margin_bottom = v - (1.0 if down else 0.0)
	return b


static func _button_box(c: Dictionary, m: Dictionary, btn: Dictionary, luna: bool,
		bevel: bool, fill: String, down: bool, hot: bool, disabled: bool = false,
		focus: bool = false) -> StyleBox:
	if luna:
		return _luna_button(c, m, btn, fill, down, hot, disabled, focus)
	var face := _col(c, fill)
	if disabled:
		face = _col(c, "surface_alt")
	if not bevel:
		var f := _box(c, m, bevel, "surface_alt" if disabled else fill, down, 1.08 if hot else 1.0)
		if fill == "accent" and not disabled:
			var flat := f as StyleBoxFlat
			if flat != null:
				flat.bg_color = _col(c, "accent").darkened(0.10) if down else \
					(_col(c, "accent").lightened(0.12) if hot else _col(c, "accent"))
		return f

	var b: StyleBox = BevelBox.new()
	b.set("face", face)
	b.set("kind", 1 if down else 0)
	b.set("gradient", not down and not disabled)
	b.set("light", _col(c, "face_hi"))
	b.set("shade", _col(c, "shadow"))
	b.set("dark", _col(c, "dark_shadow"))
	if hot:
		b.set("glow", _col(c, "glow"))
	b.set("notch", true)
	var h := float(m.get("pad_x", 12))
	var v := float(m.get("pad_y", 5))
	b.content_margin_left = h + (1.0 if down else 0.0)
	b.content_margin_right = h - (1.0 if down else 0.0)
	b.content_margin_top = v + (1.0 if down else 0.0)
	b.content_margin_bottom = v - (1.0 if down else 0.0)
	return b


static func _fill(colour: Color, radius: int) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = colour
	f.corner_radius_top_left = radius
	f.corner_radius_top_right = radius
	f.corner_radius_bottom_left = radius
	f.corner_radius_bottom_right = radius
	return f


static func _groove(c: Dictionary, bevel: bool) -> StyleBox:
	if bevel:
		var b: StyleBox = BevelBox.new()
		b.set("face", _col(c, "surface"))
		b.set("kind", 2)
		b.set("light", _col(c, "face_hi"))
		b.set("shade", _col(c, "shadow"))
		b.set("dark", _col(c, "dark_shadow"))
		return b
	return _fill(_col(c, "border"), 0)


static func _col(c: Dictionary, key: String) -> Color:
	var raw := str(c.get(key, ""))
	if raw == "":
		return Color.MAGENTA
	return Color.from_string(raw, Color.MAGENTA)


static func _box(c: Dictionary, m: Dictionary, bevel: bool, fill: String,
		sunken: bool, tint := 1.0, card := false) -> StyleBox:
	var face := _col(c, fill)
	if tint != 1.0:
		face = face.lightened((tint - 1.0) * 2.0) if face.get_luminance() < 0.5 \
			else face.darkened((tint - 1.0) * 0.6)

	if bevel:
		var b: StyleBox = BevelBox.new()
		b.set("face", face)
		b.set("sunken", sunken)
		b.set("light", _col(c, "face_hi"))
		b.set("shade", _col(c, "shadow"))
		b.set("dark", _col(c, "dark_shadow"))
		b.content_margin_left = float(m.get("pad_x", 12))
		b.content_margin_right = float(m.get("pad_x", 12))
		b.content_margin_top = float(m.get("pad_y", 5))
		b.content_margin_bottom = float(m.get("pad_y", 5))
		return b

	var f := StyleBoxFlat.new()
	f.bg_color = face
	var r := int(m.get("card_radius" if card else "radius", 8))
	f.corner_radius_top_left = r
	f.corner_radius_top_right = r
	f.corner_radius_bottom_left = r
	f.corner_radius_bottom_right = r
	var bw := int(m.get("border_width", 1))
	f.border_width_left = bw
	f.border_width_right = bw
	f.border_width_top = bw
	f.border_width_bottom = bw
	f.border_color = _col(c, "border")
	f.content_margin_left = float(m.get("pad_x", 14))
	f.content_margin_right = float(m.get("pad_x", 14))
	f.content_margin_top = float(m.get("pad_y", 8))
	f.content_margin_bottom = float(m.get("pad_y", 8))
	return f


static func _focus(c: Dictionary, m: Dictionary, bevel: bool) -> StyleBox:
	if bevel:
		var b: StyleBox = BevelBox.new()
		b.set("face", _col(c, "surface"))
		b.set("gradient", true)
		b.set("outline", _col(c, "accent_deep"))
		b.set("light", _col(c, "face_hi"))
		b.set("shade", _col(c, "shadow"))
		b.set("dark", _col(c, "dark_shadow"))
		b.content_margin_left = float(m.get("pad_x", 12))
		b.content_margin_right = float(m.get("pad_x", 12))
		b.content_margin_top = float(m.get("pad_y", 5))
		b.content_margin_bottom = float(m.get("pad_y", 5))
		return b
	var f := StyleBoxFlat.new()
	f.bg_color = _col(c, "surface_alt")
	var r := int(m.get("radius", 8))
	f.corner_radius_top_left = r
	f.corner_radius_top_right = r
	f.corner_radius_bottom_left = r
	f.corner_radius_bottom_right = r
	f.border_width_left = 2
	f.border_width_right = 2
	f.border_width_top = 2
	f.border_width_bottom = 2
	f.border_color = _col(c, "accent")
	f.content_margin_left = float(m.get("pad_x", 14))
	f.content_margin_right = float(m.get("pad_x", 14))
	f.content_margin_top = float(m.get("pad_y", 8))
	f.content_margin_bottom = float(m.get("pad_y", 8))
	return f
