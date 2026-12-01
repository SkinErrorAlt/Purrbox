extends Node

const OUT := "user://sheet"


func _ready() -> void:
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute(OUT)
	_run.call_deferred()


func _run() -> void:
	for i in 20:
		await get_tree().process_frame
	for style_id: String in Look.style_ids():
		Look.set_style(style_id)
		for i in 4:
			await get_tree().process_frame
		var root := _sheet()
		add_child(root)
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, style_id])
		remove_child(root)
		root.queue_free()
	print("")
	print("%d sheets at %s" % [Look.style_ids().size(), DisplayServer.window_get_size()])
	print("written to ", ProjectSettings.globalize_path(OUT))
	get_tree().quit(0)


func _sheet() -> Control:
	var back := ColorRect.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.color = Look.color("surface")
	back.theme = Look.godot_theme()

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for e: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + e, 24)
	back.add_child(pad)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 18)
	pad.add_child(grid)

	grid.add_child(_row("Button", [_btn("Normal", false), _btn("Disabled", true)]))
	grid.add_child(_row("Toggle", [_toggle("Off", false), _toggle("On", true)]))

	var edit := LineEdit.new()
	edit.text = "A sunken well"
	edit.custom_minimum_size.x = 220
	grid.add_child(_row("LineEdit", [edit]))

	var check := CheckBox.new()
	check.text = "A check"
	check.button_pressed = true
	grid.add_child(_row("CheckBox", [check]))

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(220, 18)
	bar.value = 62.0
	bar.show_percentage = false
	grid.add_child(_row("ProgressBar", [bar]))

	var slide := HSlider.new()
	slide.custom_minimum_size = Vector2(220, 20)
	slide.value = 40.0
	grid.add_child(_row("HSlider", [slide]))

	var scroller := ScrollContainer.new()
	scroller.custom_minimum_size = Vector2(220, 74)
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var tall := VBoxContainer.new()
	for i in 8:
		var l := Label.new()
		l.text = "Row %d" % (i + 1)
		tall.add_child(l)
	scroller.add_child(tall)
	grid.add_child(_row("Scrollbar", [scroller]))

	var pane := PanelContainer.new()
	pane.theme_type_variation = "PurrPane"
	pane.custom_minimum_size = Vector2(220, 60)
	var head := PanelContainer.new()
	head.theme_type_variation = "PurrPaneHead"
	var hl := Label.new()
	hl.text = "  Task pane heading"
	hl.add_theme_color_override("font_color", Look.color("title_text"))
	head.add_child(hl)
	var pcol := VBoxContainer.new()
	pcol.add_child(head)
	var pl := Label.new()
	pl.text = "  a link in the pane"
	pcol.add_child(pl)
	pane.add_child(pcol)
	grid.add_child(_row("Task pane", [pane]))

	return back


func _row(title: String, controls: Array) -> Control:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", Look.color("text_dim"))
	l.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	c.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for x: Variant in controls:
		row.add_child(x)
	c.add_child(row)
	return c


func _btn(text: String, off: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = off
	b.custom_minimum_size = Vector2(104, 0)
	return b


func _toggle(text: String, on: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_pressed = on
	b.custom_minimum_size = Vector2(104, 0)
	return b
