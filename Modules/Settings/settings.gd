extends PurrModule

const Fmt := preload("res://Core/fmt.gd")
const SettingsPanel := preload("res://UI/settings_panel.gd")

const SAMPLE := 8.2571


func screens() -> PackedStringArray:
	return PackedStringArray(["main"])


func build_screen(_screen_id: String) -> Control:
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)

	var side := _side()
	root.add_child(side)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gutter := int(Look.page("gutter_desktop", 40))
	for edge: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + edge, gutter)
	scroll.add_child(pad)

	var body := VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	pad.add_child(body)

	_fill(body, _chosen())

	for b: Node in side.get_children():
		if b is Button:
			(b as Button).pressed.connect(_choose.bind(str(b.get_meta("id")), body, side))

	return root


func _side() -> Control:
	var holder := PanelContainer.new()
	holder.custom_minimum_size.x = 190
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	holder.add_child(col)

	var head := Label.new()
	head.text = "Settings"
	head.add_theme_font_size_override("font_size", Look.metric("font_size_head", 19))
	col.add_child(head)

	for id: String in _sections():
		var b := Button.new()
		b.text = _title_of(id)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_pressed = id == _chosen()
		b.set_meta("id", id)
		col.add_child(b)
	return holder


func _sections() -> PackedStringArray:
	var out := PackedStringArray(["look"])
	for id: String in Modules.enabled_ids():
		var m := Modules.manifest(id)
		if m == null or m.settings.is_empty():
			continue
		out.append(id)
	return out


func _title_of(id: String) -> String:
	if id == "look":
		return "Look"
	var m := Modules.manifest(id)
	return m.label if m != null else id


func _chosen() -> String:
	var want := str(Cfg.get_value("settings.section", "look"))
	return want if want in _sections() else "look"


func _choose(id: String, body: VBoxContainer, side: Control) -> void:
	Cfg.set_value("settings.section", id)
	for b: Node in side.get_children():
		if b is Button and b.has_meta("id"):
			(b as Button).button_pressed = str(b.get_meta("id")) == id
	_fill(body, id)


func _fill(body: VBoxContainer, section: String) -> void:
	for c: Node in body.get_children():
		body.remove_child(c)
		c.queue_free()
	if section == "look":
		_fill_look(body)
		return
	var p: VBoxContainer = SettingsPanel.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(p)
	p.build_for(section)


func _fill_look(body: VBoxContainer) -> void:
	body.add_child(_choice_card("Theme",
		"Where things go and what is on the screen: the frame, the rail, the top bar, how much "
		+ "room a page gets, and anything the theme adds.",
		Look.theme_ids(), Look.theme_id(),
		func(v: String) -> void: Look.set_theme(v),
		func(v: String) -> String: return Look.label_of_theme(v)))

	body.add_child(_choice_card("Style",
		"How everything is drawn: buttons, text, fields, colours, corners. Any style works "
		+ "with any theme, and some pairs of the two do something extra together.",
		Look.style_ids(), Look.style_id(),
		func(v: String) -> void: Look.set_style(v),
		func(v: String) -> String: return Look.label_of_style(v)))

	body.add_child(_choice_card("Names",
		"What everything is called. Modules, screens and the app itself. Swap the whole set at "
		+ "once, or drop your own into the naming folder.",
		Naming.convention_ids(), Naming.convention_id(),
		func(v: String) -> void: Naming.set_convention(v),
		func(v: String) -> String: return Naming.label_of(v)))

	if Look.has_pairing():
		var pair: Dictionary = Look.pairing()
		body.add_child(_choice_card("Together",
			str(pair.get("says", "This theme and this style do something extra together.")),
			PackedStringArray([Look.style_id()]), Look.style_id(),
			func(_v: String) -> void: pass,
			func(_v: String) -> String: return str(pair.get("label", "On"))))

	var pm := Modules.manifest("settings")
	if pm != null:
		var p: VBoxContainer = SettingsPanel.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(p)
		p.build_for("settings")


func _choice_card(title: String, why: String, options: PackedStringArray, current: String,
		on_pick: Callable, label_of: Callable) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = "PurrCard"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)

	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", Look.metric("font_size_head", 19))
	col.add_child(t)

	var w := Label.new()
	w.text = why
	w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w.custom_minimum_size.x = 1
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w.add_theme_color_override("font_color", Look.color("text_dim"))
	col.add_child(w)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for o: String in options:
		var b := Button.new()
		b.text = str(label_of.call(o))
		b.toggle_mode = true
		b.button_pressed = o == current
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: on_pick.call(o))
		row.add_child(b)
	return card


func setting_preview(key: String, value: Variant) -> Control:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)

	var precision := Fmt.current_precision()
	var rounding := Fmt.current_rounding()
	if key == "precision":
		precision = str(value)
	elif key == "rounding":
		rounding = str(value)

	var big := Label.new()
	big.text = Fmt.with_style(SAMPLE, precision, rounding)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_font_size_override("font_size", 34)
	big.add_theme_color_override("font_color", Look.color("accent"))
	col.add_child(big)

	var note := Label.new()
	note.text = "%s shown as %s, %s" % [
		String.num(SAMPLE, 4), Fmt.precision_label(precision), Fmt.rounding_label(rounding)]
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override("font_color", Look.color("text_faint"))
	col.add_child(note)
	return col


func wrapped_summary(_profile: String) -> Dictionary:
	return {"changes": int(Cfg.get_value("settings.changes", 0))}
