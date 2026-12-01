extends VBoxContainer

const Fmt := preload("res://Core/fmt.gd")

signal changed(module_id: String, key: String, value: Variant)

var _module_id := ""
var _previews := {}
var _rows := {}


func build_for(module_id: String) -> void:
	_module_id = module_id
	_previews.clear()
	_rows.clear()
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()

	add_theme_constant_override("separation", 14)

	var m := Modules.manifest(module_id)
	if m == null:
		_note("There is no module called " + module_id + ".")
		return

	var keys := PackedStringArray(m.settings.keys())
	keys.sort()
	if keys.is_empty():
		_note(m.label + " has no settings of its own.")
		return

	for key: String in keys:
		add_child(_row(module_id, key, m.settings[key]))


func rows() -> Dictionary:
	return _rows.duplicate()


func preview_of(key: String) -> Control:
	return _previews.get(key)


func _note(text: String) -> void:
	var lab := Label.new()
	lab.text = text
	lab.add_theme_color_override("font_color", Look.color("text_faint"))
	add_child(lab)


func _row(module_id: String, key: String, spec: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = "PurrCard"
	card.name = key

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)

	var title := Label.new()
	title.text = str(spec.get("label", key))
	title.add_theme_font_size_override("font_size", Look.metric("font_size_head", 19))
	title.add_theme_color_override("font_color", Look.color("text"))
	col.add_child(title)

	var why := str(spec.get("why", ""))
	if why != "":
		var w := Label.new()
		w.text = why
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.custom_minimum_size.x = 1
		w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w.add_theme_color_override("font_color", Look.color("text_dim"))
		col.add_child(w)

	var stage := PanelContainer.new()
	stage.theme_type_variation = "PurrWell"
	stage.custom_minimum_size.y = 96
	stage.clip_contents = true
	col.add_child(stage)
	_previews[key] = stage

	var answers: Array = spec.get("answers", [])
	var current: Variant = Modules.setting(module_id, key)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	col.add_child(buttons)

	var made: Array[Button] = []
	for a: Variant in answers:
		var b := Button.new()
		b.text = str(a)
		b.toggle_mode = true
		b.button_pressed = a == current
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_entered.connect(_show.bind(key, a))
		b.mouse_exited.connect(_show_current.bind(key))
		b.pressed.connect(_pick.bind(module_id, key, a, made))
		buttons.add_child(b)
		made.append(b)
	_rows[key] = made

	_show_current(key)
	return card


func _pick(module_id: String, key: String, value: Variant, group: Array[Button]) -> void:
	Modules.set_setting(module_id, key, value)
	for b: Button in group:
		if is_instance_valid(b):
			b.button_pressed = b.text == str(value)
	_show(key, value)
	changed.emit(module_id, key, value)


func _show_current(key: String) -> void:
	_show(key, Modules.setting(_module_id, key))


func _show(key: String, value: Variant) -> void:
	var stage: PanelContainer = _previews.get(key)
	if stage == null or not is_instance_valid(stage):
		return
	for c: Node in stage.get_children():
		stage.remove_child(c)
		c.queue_free()

	var mod := Modules.get_module(_module_id)
	var made: Control = null
	if mod != null:
		made = mod.setting_preview(key, value)
	if made == null:
		made = Label.new()
		(made as Label).text = str(value)
	stage.add_child(made)
