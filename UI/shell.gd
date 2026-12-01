extends Control

var _rail: BoxContainer
var _rail_holder: PanelContainer
var _topbar: PanelContainer
var _content: Control
var _page: ColorRect
var _crumb: Label
var _look_btn: Button
var _row: BoxContainer
var _col: VBoxContainer
var _current_id := ""
var _current_screen := ""
var _open_started_usec := 0
var _move := preload("res://UI/transition.gd").new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_chrome()
	_apply_look()
	_fill_rail()
	Bus.module_registered.connect(_on_modules_changed)
	Bus.module_enabled.connect(_on_modules_changed)
	Bus.module_disabled.connect(_on_modules_changed)
	Bus.look_changed.connect(_on_look_changed)
	open(first_id(), "main")


func first_id() -> String:
	var ids := Modules.enabled_ids()
	var want := str(Cfg.get_value("shell.first", ""))
	if want != "" and ids.has(want):
		return want
	if not bool(Cfg.get_value("setup.done", false)) and ids.has("setup"):
		return "setup"
	for id: String in ids:
		if id != "setup":
			return id
	return str(ids[0]) if not ids.is_empty() else ""


func _build_chrome() -> void:
	_row = BoxContainer.new()
	_row.vertical = false
	_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_row.add_theme_constant_override("separation", 0)
	add_child(_row)

	_rail_holder = PanelContainer.new()
	_rail_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_row.add_child(_rail_holder)

	_rail = BoxContainer.new()
	_rail.vertical = true
	_rail.add_theme_constant_override("separation", 6)
	_rail_holder.add_child(_rail)

	_col = VBoxContainer.new()
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_col.add_theme_constant_override("separation", 0)
	_row.add_child(_col)

	_topbar = PanelContainer.new()
	_col.add_child(_topbar)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	_topbar.add_child(bar)

	_crumb = Label.new()
	_crumb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(_crumb)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)

	_look_btn = Button.new()
	_look_btn.focus_mode = Control.FOCUS_NONE
	_look_btn.pressed.connect(_cycle_theme)
	bar.add_child(_look_btn)

	_page = ColorRect.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(_page)

	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.clip_contents = true
	_page.add_child(_content)


func _apply_look() -> void:
	theme = Look.godot_theme()
	var rail_w := float(Look.chrome("rail_collapsed", 76))
	_rail_holder.custom_minimum_size.x = rail_w
	_topbar.custom_minimum_size.y = float(Look.chrome("topbar_height", 64))
	_look_btn.text = Look.label_of_theme(Look.theme_id())
	_page.color = Look.color("bg")

	var side := str((Look.theme_data().get("chrome", {}) as Dictionary).get("rail", "left"))
	if side == "bottom":
		_row.vertical = true
		_row.move_child(_rail_holder, 1)
		_rail.vertical = false
		_rail_holder.custom_minimum_size = Vector2(0, rail_w)
		_rail_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rail_holder.size_flags_vertical = Control.SIZE_SHRINK_END
	else:
		_row.vertical = false
		_row.move_child(_rail_holder, 0)
		_rail.vertical = true
		_rail_holder.custom_minimum_size = Vector2(rail_w, 0)
		_rail_holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_rail_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _cycle_theme() -> void:
	var ids := Look.theme_ids()
	if ids.size() < 2:
		return
	var at := ids.find(Look.theme_id())
	Look.set_theme(ids[(at + 1) % ids.size()])


func transition_playing() -> bool:
	return _move.is_playing()


func _on_look_changed() -> void:
	_move.skip()
	_apply_look()
	_fill_rail()
	if _current_id != "":
		var was_id := _current_id
		var was_screen := _current_screen
		_current_id = ""
		_current_screen = ""
		open(was_id, was_screen)


func _fill_rail() -> void:
	for c: Node in _rail.get_children():
		_rail.remove_child(c)
		c.queue_free()
	var rail_w := float(Look.chrome("rail_collapsed", 76))
	for id: String in Modules.enabled_ids():
		var m := Modules.manifest(id)
		if m == null or m.tier == "sub":
			continue
		if id == "setup" and bool(Cfg.get_value("setup.done", false)):
			continue
		var b := Button.new()
		b.text = Naming.module(id)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = m.blurb
		if _rail.vertical:
			b.custom_minimum_size = Vector2(rail_w - 8, 46)
			b.size_flags_horizontal = Control.SIZE_FILL
			b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		else:
			b.custom_minimum_size = Vector2(110, rail_w - 6)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.size_flags_vertical = Control.SIZE_FILL
		b.pressed.connect(open.bind(id, "main"))
		_rail.add_child(b)


func _on_modules_changed(_id: String) -> void:
	_fill_rail.call_deferred()


func open(module_id: String, screen_id: String = "main") -> void:
	if module_id == _current_id and screen_id == _current_screen:
		return
	_open_started_usec = Time.get_ticks_usec()
	Bus.screen_opening.emit(module_id, screen_id)

	var mod := Modules.get_module(module_id)
	if mod == null:
		_show_missing(module_id, screen_id)
		return

	var screen := mod.build_screen(screen_id)
	if screen == null:
		_show_missing(module_id, screen_id)
		return
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)

	_swap(screen, "module" if module_id != _current_id else "page")
	_current_id = module_id
	_current_screen = screen_id
	_crumb.text = mod.manifest.label

	var opens := int(Cfg.get_value("module." + module_id + ".opens", 0))
	Cfg.set_value("module." + module_id + ".opens", opens + 1)

	_report.call_deferred(module_id, screen_id)


func _swap(screen: Control, move: String = "module") -> void:
	Jobs.cancel_owner(self)
	_move.skip()
	var old: Control = null
	for c: Node in _content.get_children():
		if old == null and c is Control:
			old = c
			continue
		_content.remove_child(c)
		c.queue_free()
	_content.add_child(screen)
	_move.play(_content, old, screen, Look.transition(move))


func _report(module_id: String, screen_id: String) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var msec := int((Time.get_ticks_usec() - _open_started_usec) / 1000.0)
	Bus.screen_opened.emit(module_id, screen_id, msec)


func _show_missing(module_id: String, screen_id: String = "main") -> void:
	var lab := Label.new()
	lab.text = module_id + " could not be opened."
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.set_anchors_preset(Control.PRESET_FULL_RECT)
	lab.add_theme_color_override("font_color", Look.color("text_dim"))
	_swap(lab, "page")
	_current_id = module_id
	_current_screen = screen_id
	_crumb.text = module_id


func current() -> String:
	return _current_id
