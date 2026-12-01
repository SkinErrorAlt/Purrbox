extends PurrModule


func screens() -> PackedStringArray:
	return PackedStringArray(["main"])


func build_screen(_screen_id: String) -> Control:
	var root := MarginContainer.new()
	root.name = "AlphaScreen"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pad := int(Look.page("gutter_desktop", 40))
	for side: String in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, pad)

	var card := PanelContainer.new()
	card.theme_type_variation = "PurrCard"
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	root.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)

	var title := Label.new()
	title.text = str(Modules.setting(manifest.id, "greeting"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Look.color("text"))
	col.add_child(title)

	var note := Label.new()
	note.text = "Nothing here. That is the point."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override("font_color", Look.color("text_dim"))
	col.add_child(note)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for word: String in ["Do a thing", "Another", "A third"]:
		var b := Button.new()
		b.text = word
		row.add_child(b)

	var well := PanelContainer.new()
	well.theme_type_variation = "PurrWell"
	well.custom_minimum_size.y = 34
	col.add_child(well)
	var inner := Label.new()
	inner.text = "  a sunken well, which is what you read from"
	inner.add_theme_color_override("font_color", Look.color("text_faint"))
	well.add_child(inner)

	return root


func setting_preview(key: String, value: Variant) -> Control:
	if key != "greeting":
		return null
	var card := PanelContainer.new()
	card.theme_type_variation = "PurrCard"
	var lab := Label.new()
	lab.text = str(value)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.add_theme_font_size_override("font_size", 34)
	lab.add_theme_color_override("font_color", Look.color("text"))
	card.add_child(lab)
	return card


func wrapped_summary(_profile: String) -> Dictionary:
	return {"opens": int(Cfg.get_value("module.alpha.opens", 0))}
