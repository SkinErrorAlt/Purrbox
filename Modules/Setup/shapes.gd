extends RefCounted

const TitleBar := preload("res://UI/title_bar.gd")
const StepList := preload("res://UI/step_list.gd")
const Steps := preload("res://Modules/Setup/steps.gd")

const KNOWN := ["rail", "wizard", "column"]
const FALLBACK := "rail"


static func spec() -> Dictionary:
	var d: Variant = Look.theme_data().get("setup", {})
	return d if d is Dictionary else {}


static func shape() -> String:
	var want := str(spec().get("shape", FALLBACK))
	return want if KNOWN.has(want) else FALLBACK


static func build(host: Control, phone: bool) -> Dictionary:
	match shape():
		"wizard":
			return _wizard(host, phone)
		"column":
			return _column(host, phone)
		_:
			return _rail(host, phone)


static func _pane() -> MarginContainer:
	var pane := MarginContainer.new()
	pane.name = "Pane"
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pane.clip_contents = true
	return pane


static func _pad(c: Control, x: int, y: int) -> void:
	c.add_theme_constant_override("margin_left", x)
	c.add_theme_constant_override("margin_right", x)
	c.add_theme_constant_override("margin_top", y)
	c.add_theme_constant_override("margin_bottom", y)


static func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size.y = float(Look.metric("touch_target", 44)) \
		if _touch() else float(Look.metric("control_height", 32))
	b.custom_minimum_size.x = 96.0
	if primary:
		b.theme_type_variation = "PurrPrimaryButton"
	return b


static func _touch() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


static func _count_label() -> Label:
	var l := Label.new()
	l.name = "Count"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", Look.color("text_faint"))
	l.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	return l


static func _frame(host: Control) -> Control:
	if not bool(spec().get("frame", false)):
		var plain := PanelContainer.new()
		plain.theme_type_variation = "PurrCard"
		host.add_child(plain)
		return plain
	var outer := PanelContainer.new()
	outer.theme_type_variation = "PurrFrame"
	host.add_child(outer)
	var inner := MarginContainer.new()
	_pad(inner, 3, 3)
	outer.add_child(inner)
	return inner


static func _card_size() -> Vector2:
	var c: Variant = spec().get("card", [900, 500])
	if c is Array and (c as Array).size() == 2:
		return Vector2(float((c as Array)[0]), float((c as Array)[1]))
	return Vector2(900, 500)


static func _centre(host: Control, phone: bool) -> Control:
	if phone:
		var full := MarginContainer.new()
		full.set_anchors_preset(Control.PRESET_FULL_RECT)
		host.add_child(full)
		return full
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(mid)
	var holder := Control.new()
	holder.custom_minimum_size = _card_size()
	mid.add_child(holder)
	var fill := MarginContainer.new()
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(fill)
	return fill


static func _rail(host: Control, phone: bool) -> Dictionary:
	var slot := _centre(host, phone)
	var body := _frame(slot)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	body.add_child(col)

	var out := {}
	if str(spec().get("head", "bar")) == "titlebar":
		var bar: Control = TitleBar.new()
		bar.set("text", Naming.of("app.setup", "Set up Purrbox"))
		col.add_child(bar)
		out["title_bar"] = bar
	else:
		var head := PanelContainer.new()
		head.theme_type_variation = "PurrBar"
		var hb := MarginContainer.new()
		_pad(hb, 18, 14)
		head.add_child(hb)
		var hl := Label.new()
		hl.text = Naming.of("app.setup", "Set up Purrbox")
		hl.add_theme_font_size_override("font_size", Look.metric("font_size", 15))
		hb.add_child(hl)
		col.add_child(head)

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 0)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(mid)

	if not phone:
		var rail: Control = StepList.new()
		rail.set("kind", StepList.Kind.RAIL)
		rail.custom_minimum_size.x = float(spec().get("rail_width", 210))
		rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mid.add_child(rail)
		out["steps"] = rail

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 0)
	mid.add_child(right)

	if phone:
		var strip: Control = StepList.new()
		strip.set("kind", StepList.Kind.STRIP)
		strip.custom_minimum_size.y = 62.0
		right.add_child(strip)
		out["steps"] = strip

	var pane := _pane()
	_pad(pane, 20 if phone else 34, 22 if phone else 28)
	right.add_child(pane)
	out["pane"] = pane

	var line := Panel.new()
	line.theme_type_variation = "PurrGroove"
	line.custom_minimum_size.y = 2.0
	col.add_child(line)

	var foot := PanelContainer.new()
	foot.theme_type_variation = "PurrBar"
	col.add_child(foot)
	var fb := MarginContainer.new()
	_pad(fb, 16, 12)
	foot.add_child(fb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	fb.add_child(row)

	var back := _button("Back", false)
	Icons.on_button(back, "chevron_left")
	row.add_child(back)
	var count := _count_label()
	row.add_child(count)
	var primary := _button("Next", true)
	row.add_child(primary)

	out["back"] = back
	out["count"] = count
	out["primary"] = primary
	out["heading"] = true
	return out


static func _wizard(host: Control, phone: bool) -> Dictionary:
	var slot := _centre(host, phone)
	var body := _frame(slot)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	body.add_child(col)

	var out := {}
	var bar: Control = TitleBar.new()
	bar.set("text", Naming.of("app.setup", "Set up Purrbox"))
	col.add_child(bar)
	out["title_bar"] = bar

	var band := PanelContainer.new()
	band.theme_type_variation = "PurrBand"
	col.add_child(band)
	var bandpad := MarginContainer.new()
	_pad(bandpad, 18, 12)
	band.add_child(bandpad)
	var bandcol := VBoxContainer.new()
	bandcol.add_theme_constant_override("separation", 2)
	bandpad.add_child(bandcol)
	var q := Label.new()
	q.name = "BandQuestion"
	q.add_theme_font_size_override("font_size", Look.metric("font_size_head", 19) - 3)
	bandcol.add_child(q)
	var s := Label.new()
	s.name = "BandSub"
	s.add_theme_color_override("font_color", Look.color("text_dim"))
	s.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	bandcol.add_child(s)
	out["band_question"] = q
	out["band_sub"] = s

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 0)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(mid)

	var banner: Control = StepList.new()
	banner.set("kind", StepList.Kind.STRIP if phone else StepList.Kind.BANNER)
	if phone:
		banner.custom_minimum_size.y = 62.0
	else:
		banner.custom_minimum_size.x = float(spec().get("banner_width", 176))
		banner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if phone:
		col.add_child(banner)
		col.move_child(banner, 2)
	else:
		mid.add_child(banner)
	out["steps"] = banner

	var pane := _pane()
	_pad(pane, 20 if phone else 24, 20)
	mid.add_child(pane)
	out["pane"] = pane

	var groove := Panel.new()
	groove.theme_type_variation = "PurrGroove"
	groove.custom_minimum_size.y = 2.0
	col.add_child(groove)

	var fb := MarginContainer.new()
	_pad(fb, 16, 12)
	col.add_child(fb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	fb.add_child(row)

	var quit := _button("Cancel", false)
	Icons.on_button(quit, "close")
	row.add_child(quit)
	var count := _count_label()
	row.add_child(count)
	var back := _button("Back", false)
	Icons.on_button(back, "chevron_left")
	row.add_child(back)
	var primary := _button("Next", true)
	row.add_child(primary)

	out["quit"] = quit
	out["back"] = back
	out["count"] = count
	out["primary"] = primary
	out["heading"] = false
	return out


static func _column(host: Control, phone: bool) -> Dictionary:
	var ground := PanelContainer.new()
	ground.theme_type_variation = "PurrGround"
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(ground)

	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", 0)
	if phone:
		var full := MarginContainer.new()
		_pad(full, 20, 18)
		ground.add_child(full)
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		full.add_child(holder)
	else:
		var centre := CenterContainer.new()
		ground.add_child(centre)
		holder.custom_minimum_size.x = float(spec().get("column_width", 560))
		centre.add_child(holder)

	var out := {}
	var strip: Control = StepList.new()
	strip.set("kind", StepList.Kind.STRIP)
	strip.custom_minimum_size.y = 58.0
	holder.add_child(strip)
	out["steps"] = strip

	var pane := _pane()
	_pad(pane, 0, 20)
	pane.custom_minimum_size.y = 300.0
	holder.add_child(pane)
	out["pane"] = pane

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	holder.add_child(row)
	var back := _button("Back", false)
	Icons.on_button(back, "chevron_left")
	row.add_child(back)
	var count := _count_label()
	row.add_child(count)
	var primary := _button("Next", true)
	row.add_child(primary)

	out["back"] = back
	out["count"] = count
	out["primary"] = primary
	out["heading"] = true
	return out
