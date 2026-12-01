extends RefCounted

const Steps := preload("res://Modules/Setup/steps.gd")


static func build(step: int, state: Dictionary, changed: Callable) -> Control:
	match step:
		Steps.WELCOME:
			return _welcome(state, changed)
		Steps.NAME:
			return _name(state, changed)
		Steps.FOLDERS:
			return _folders(state, changed)
		Steps.YOU:
			return _you(state, changed)
		Steps.LOOK:
			return _look(state, changed)
		_:
			return _done(state)


static func ready_to_leave(step: int, state: Dictionary) -> bool:
	match step:
		Steps.WELCOME:
			return str(state.get("role", "")) != ""
		Steps.NAME:
			return str(state.get("name", "")).strip_edges() != ""
		Steps.YOU:
			return str(state.get("owner", "")).strip_edges() != ""
		_:
			return true


static func blocked_because(step: int) -> String:
	match step:
		Steps.WELCOME:
			return "Pick one of the two before going on."
		Steps.NAME:
			return "Give it a name first. Anything you like."
		Steps.YOU:
			return "Put your name in first."
		_:
			return ""


static func _col(sep: int = 14) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", sep)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func _dim(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 1.0
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", Look.color("text_dim"))
	l.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	return l


static func _field(value: String, placeholder: String, on_text: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = placeholder
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.custom_minimum_size = Vector2(200, float(Look.metric("touch_target", 44)))
	e.text_changed.connect(func(v: String) -> void: on_text.call(v))
	return e


static func _labelled(title: String, control: Control) -> Control:
	var c := _col(6)
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", Look.color("text_dim"))
	l.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	c.add_child(l)
	c.add_child(control)
	return c


static func _welcome(state: Dictionary, changed: Callable) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var options := [
		["master", "Yes, this is my " + Naming.of("app.name", "Purrbox"),
			"This machine holds the library and decides who gets in."],
		["client", "No, connect me to one",
			"Find a " + Naming.of("app.name", "Purrbox") + " already running somewhere else."],
	]
	for o: Array in options:
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = str(state.get("role", "")) == str(o[0])
		b.custom_minimum_size = Vector2(300, 96)
		b.clip_text = false
		b.text = str(o[1]) + "\n" + str(o[2])
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = str(o[2])
		Icons.on_button(b, "home" if str(o[0]) == "master" else "cast", 22)
		b.pressed.connect(func() -> void:
			state["role"] = str(o[0])
			changed.call())
		row.add_child(b)
	return row


static func _name(state: Dictionary, changed: Callable) -> Control:
	var c := _col(18)
	var app := Naming.of("app.name", "Purrbox")
	c.add_child(_labelled("Name", _field(str(state.get("name", "")), "Ava's " + app,
		func(v: String) -> void:
			state["name"] = v
			changed.call())))

	var prev := _col(8)
	prev.add_child(_dim("What other people see when they find you"))
	var chip := PanelContainer.new()
	chip.theme_type_variation = "PurrWell"
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	chip.add_child(pad)
	var seen := Label.new()
	seen.name = "Seen"
	seen.text = _shown(state, app)
	pad.add_child(seen)
	prev.add_child(chip)
	c.add_child(prev)
	c.set_meta("seen", seen)
	return c


static func _shown(state: Dictionary, app: String) -> String:
	var n := str(state.get("name", "")).strip_edges()
	return n if n != "" else "Ava's " + app


static func _folders(state: Dictionary, changed: Callable) -> Control:
	var c := _col(12)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	c.add_child(list)

	var roots: Array = state.get("roots", [])
	for i in roots.size():
		list.add_child(_root_row(str(roots[i]), state, i, changed))

	var add := Button.new()
	add.text = "Add a folder"
	Icons.on_button(add, "plus")
	add.custom_minimum_size.y = float(Look.metric("touch_target", 44))
	add.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add.pressed.connect(func() -> void:
		var pick := FileDialog.new()
		pick.file_mode = FileDialog.FILE_MODE_OPEN_DIR
		pick.access = FileDialog.ACCESS_FILESYSTEM
		pick.use_native_dialog = true
		pick.title = "Pick a folder " + Naming.of("app.name", "Purrbox") + " may look in"
		add.add_child(pick)
		pick.dir_selected.connect(func(path: String) -> void:
			var have: Array = state.get("roots", [])
			if not have.has(path):
				have.append(path)
				state["roots"] = have
				changed.call()
			pick.queue_free())
		pick.canceled.connect(func() -> void: pick.queue_free())
		pick.popup_centered_ratio(0.7))
	c.add_child(add)
	return c


static func _root_row(path: String, state: Dictionary, index: int,
		changed: Callable) -> Control:
	var row := PanelContainer.new()
	row.theme_type_variation = "PurrWell"
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	row.add_child(pad)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	pad.add_child(line)

	var mark := TextureRect.new()
	mark.texture = Icons.tex("folder", 18, Icons.colour_for("folder", Look.color("window")))
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	mark.custom_minimum_size = Vector2(18, 18)
	line.add_child(mark)

	var l := Label.new()
	l.text = path
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.tooltip_text = path
	line.add_child(l)

	var count := Label.new()
	count.name = "Count"
	count.text = "counting"
	count.add_theme_color_override("font_color", Look.color("text_faint"))
	count.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	line.add_child(count)

	var drop := Button.new()
	drop.text = "Remove"
	Icons.on_button(drop, "minus", 14)
	drop.tooltip_text = "Stop looking in this folder. Nothing on disk is touched."
	drop.custom_minimum_size = Vector2(0, float(Look.metric("mouse_target", 24)))
	drop.pressed.connect(func() -> void:
		var have: Array = state.get("roots", [])
		if index < have.size():
			have.remove_at(index)
			state["roots"] = have
			changed.call())
	line.add_child(drop)
	row.set_meta("path", path)
	return row


static func _watching(n: int) -> String:
	if n == 0:
		return "No folders yet. Add them later from Settings"
	return "1 folder" if n == 1 else "%d folders" % n


static func _you(state: Dictionary, changed: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)

	var face := PanelContainer.new()
	face.theme_type_variation = "PurrPrimary"
	face.custom_minimum_size = Vector2(84, 84)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var initial := Label.new()
	initial.name = "Initial"
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initial.add_theme_font_size_override("font_size", 34)
	initial.add_theme_color_override("font_color", Look.color("on_accent"))
	initial.text = _initial(state)
	face.add_child(initial)
	row.add_child(face)

	var c := _col(16)
	c.add_child(_labelled("Your name", _field(str(state.get("owner", "")), "Ava",
		func(v: String) -> void:
			state["owner"] = v
			initial.text = _initial(state)
			changed.call())))

	var pin := CheckBox.new()
	pin.text = "Ask for a PIN when this profile opens"
	pin.button_pressed = bool(state.get("pin", false))
	pin.custom_minimum_size.y = float(Look.metric("touch_target", 44))
	pin.toggled.connect(func(on: bool) -> void:
		state["pin"] = on
		changed.call())
	c.add_child(pin)
	row.add_child(c)
	return row


static func _initial(state: Dictionary) -> String:
	var n := str(state.get("owner", "")).strip_edges()
	return n.substr(0, 1).to_upper() if n != "" else "?"


static func _look(state: Dictionary, changed: Callable) -> Control:
	var c := _col(16)
	c.add_child(_picker("Style", Look.style_ids(), Look.style_id(),
		func(v: String) -> void:
			Look.set_style(v)
			state["style"] = v
			changed.call(),
		func(v: String) -> String: return Look.label_of_style(v)))
	c.add_child(_picker("Theme", Look.theme_ids(), Look.theme_id(),
		func(v: String) -> void:
			Look.set_theme(v)
			state["theme"] = v
			changed.call(),
		func(v: String) -> String: return Look.label_of_theme(v)))
	c.add_child(_picker("Names", Naming.convention_ids(), Naming.convention_id(),
		func(v: String) -> void:
			Naming.set_convention(v)
			state["naming"] = v
			changed.call(),
		func(v: String) -> String: return Naming.label_of(v)))
	if Look.has_pairing():
		c.add_child(_dim(str(Look.pairing().get("says", ""))))
	return c


static func _picker(title: String, options: PackedStringArray, current: String,
		on_pick: Callable, label_of: Callable) -> Control:
	var c := _col(6)
	var l := Label.new()
	l.text = "%s: %s" % [title, str(label_of.call(current))]
	l.add_theme_color_override("font_color", Look.color("text_dim"))
	l.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	c.add_child(l)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for o: String in options:
		var b := Button.new()
		b.text = str(label_of.call(o))
		b.toggle_mode = true
		b.button_pressed = o == current
		b.custom_minimum_size = Vector2(120, float(Look.metric("touch_target", 44)))
		b.tooltip_text = ("Showing now" if o == current else "Switch to " + b.text)
		b.pressed.connect(func() -> void: on_pick.call(o))
		row.add_child(b)
	c.add_child(row)
	return c


static func _done(state: Dictionary) -> Control:
	var c := _col(14)
	var app := Naming.of("app.name", "Purrbox")
	var rows := [
		["This machine", ("is the " + app) if str(state.get("role", "")) == "master"
			else ("is connecting to a " + app)],
		["Called", _shown(state, app)],
		["Watching", _watching((state.get("roots", []) as Array).size())],
		["You are", str(state.get("owner", "you")) + ", owner"],
		["Look", Look.label_of_style(Look.style_id()) + ", "
			+ Look.label_of_theme(Look.theme_id())],
	]
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	for r: Array in rows:
		var panel := PanelContainer.new()
		panel.theme_type_variation = "PurrWell"
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 14)
		pad.add_theme_constant_override("margin_right", 14)
		pad.add_theme_constant_override("margin_top", 6)
		pad.add_theme_constant_override("margin_bottom", 6)
		panel.add_child(pad)
		var line := HBoxContainer.new()
		pad.add_child(line)
		var a := Label.new()
		a.text = str(r[0])
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(a)
		var b := Label.new()
		b.text = str(r[1])
		b.add_theme_color_override("font_color", Look.color("text_dim"))
		b.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
		line.add_child(b)
		list.add_child(panel)
	c.add_child(list)

	var bar := ProgressBar.new()
	bar.name = "Scan"
	bar.custom_minimum_size.y = 12.0
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 0.0
	c.add_child(bar)

	var say := _dim("")
	say.name = "ScanSays"
	c.add_child(say)
	c.set_meta("scan", bar)
	c.set_meta("scan_says", say)
	return c
