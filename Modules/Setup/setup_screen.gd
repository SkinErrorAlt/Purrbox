extends Control

signal finished()

const Steps := preload("res://Modules/Setup/steps.gd")
const Shapes := preload("res://Modules/Setup/shapes.gd")
const Panes := preload("res://Modules/Setup/panes.gd")
const Move := preload("res://UI/transition.gd")

var _step := 1
var _reached := 1
var _state := {}
var _parts := {}
var _pane: Control
var _showing: Control
var _move: RefCounted
var _phone := false
var _scan_job := -1
var _counts := {}
var _blocked: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_move = Move.new()
	_state = {
		"role": "", "name": "", "roots": [], "owner": "", "pin": false,
		"style": Look.style_id(), "theme": Look.theme_id(),
		"naming": Naming.convention_id(),
	}
	_rebuild()
	Bus.look_changed.connect(_on_look)
	resized.connect(_on_resized)


func _on_resized() -> void:
	var want := _is_phone()
	if want != _phone:
		_rebuild()


func _on_look() -> void:
	_rebuild.call_deferred()


func _is_phone() -> bool:
	return minf(size.x, size.y) < 520.0


func step() -> int:
	return _step


func state() -> Dictionary:
	return _state.duplicate(true)


func transition_playing() -> bool:
	return _move != null and bool(_move.call("is_playing"))


func _rebuild() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	_phone = _is_phone()
	_blocked = null
	if _move != null and bool(_move.call("is_playing")):
		_move.call("skip")
	theme = Look.godot_theme()
	var ground := ColorRect.new()
	ground.name = "Ground"
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	ground.color = Look.color("bg")
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	_parts = Shapes.build(self, _phone)
	_pane = _parts.get("pane")
	_showing = null

	var steps := _part("steps")
	if steps != null:
		steps.call("set_state", _step, _reached)
		if not steps.is_connected("picked", _goto):
			steps.connect("picked", _goto)

	var bar := _part("title_bar")
	if bar != null and not bar.is_connected("closed", _quit):
		bar.connect("closed", _quit)

	var quit := _part("quit") as Button
	if quit != null:
		quit.pressed.connect(_quit)

	var back := _part("back") as Button
	if back != null:
		back.pressed.connect(func() -> void: _goto(_step - 1))
	var primary := _part("primary") as Button
	if primary != null:
		primary.pressed.connect(_forward)

	_show(_step, "")
	_sync()


func _heading_block() -> Control:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 6)
	var q := Label.new()
	q.text = Steps.question(_step)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.custom_minimum_size.x = 1.0
	q.add_theme_font_size_override("font_size", Look.metric("font_size_head", 19))
	c.add_child(q)
	var s := Label.new()
	s.text = Steps.sub(_step)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size.x = 1.0
	s.add_theme_color_override("font_color", Look.color("text_dim"))
	s.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	c.add_child(s)
	return c


func _build_pane(step: int) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if bool(_parts.get("heading", true)):
		col.add_child(_heading_block())

	var body := Panes.build(step, _state, _on_answer)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	col.set_meta("body", body)

	var note := Label.new()
	note.text = Steps.note(step)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 1.0
	note.add_theme_color_override("font_color", Look.color("text_faint"))
	note.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	col.add_child(note)

	_blocked = Label.new()
	_blocked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_blocked.custom_minimum_size.x = 1.0
	_blocked.add_theme_color_override("font_color", Look.color("text_dim"))
	_blocked.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	_blocked.visible = false
	col.add_child(_blocked)
	return col


func _show(step: int, move: String) -> void:
	if _pane == null:
		return
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var made := _build_pane(step)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(made)
	scroll.set_meta("body", made.get_meta("body", null))
	var old := _showing
	_pane.add_child(scroll)
	_showing = scroll
	if move != "" and old != null:
		_move.call("play", _pane, old, scroll, Look.transition(move))
	elif old != null:
		_pane.remove_child(old)
		old.queue_free()
	_refresh_counts()


func _goto(step: int) -> void:
	var want := clampi(step, 1, Steps.COUNT)
	if want == _step:
		return
	if want > _step and not Panes.ready_to_leave(_step, _state):
		_say_blocked()
		return
	if want > _reached and want > _step + 1:
		return
	_step = want
	_reached = maxi(_reached, _step)
	_show(_step, "section")
	_sync()


func _forward() -> void:
	if _step == Steps.COUNT:
		_finish()
		return
	_goto(_step + 1)


func _say_blocked() -> void:
	if _blocked == null:
		return
	_blocked.text = Panes.blocked_because(_step)
	_blocked.visible = _blocked.text != ""


func _on_answer() -> void:
	_sync()
	if _step == Steps.FOLDERS:
		_start_scan()
		_show(_step, "")
	elif _step == Steps.NAME:
		_refresh_name()


func _refresh_name() -> void:
	if not is_instance_valid(_showing):
		return
	var body: Variant = _showing.get_meta("body", null)
	if body is Control and (body as Control).has_meta("seen"):
		var seen: Label = (body as Control).get_meta("seen")
		if is_instance_valid(seen):
			seen.text = str(_state.get("name", "")).strip_edges()
			if seen.text == "":
				seen.text = "Ava's " + Naming.of("app.name", "Purrbox")


func _part(key: String) -> Node:
	var got: Variant = _parts.get(key)
	if got is Node and is_instance_valid(got):
		return got
	return null


func _sync() -> void:
	var steps := _part("steps")
	if steps != null:
		steps.call("set_state", _step, _reached)
	var count := _part("count") as Label
	if count != null:
		count.text = "Step %d of %d" % [_step, Steps.COUNT]
	var back := _part("back") as Button
	if back != null:
		back.disabled = _step == 1
		back.tooltip_text = "" if _step > 1 else "You are on the first step."
	var primary := _part("primary") as Button
	if primary != null:
		primary.text = Steps.primary(_step)
		Icons.on_button(primary, "check" if _step == Steps.COUNT else "chevron_right")
		var ok := Panes.ready_to_leave(_step, _state)
		primary.disabled = not ok
		primary.tooltip_text = "" if ok else Panes.blocked_because(_step)
	if is_instance_valid(_blocked) and Panes.ready_to_leave(_step, _state):
		_blocked.visible = false
	var q := _part("band_question") as Label
	if q != null:
		q.text = Steps.question(_step)
	var s := _part("band_sub") as Label
	if s != null:
		s.text = Steps.sub(_step)


func _start_scan() -> void:
	var roots: Array = _state.get("roots", [])
	if roots.is_empty():
		return
	if _scan_job != -1:
		Jobs.cancel(_scan_job)
	var want: Array = roots.duplicate()
	_scan_job = Jobs.submit("setup.count", func() -> Dictionary:
		var out := {}
		for r: Variant in want:
			out[str(r)] = _count_one(str(r))
		return out,
		func(result: Variant) -> void:
			if result is Dictionary:
				_counts = result
				_refresh_counts(),
		Jobs.Priority.SOON, self)


func _count_one(root: String) -> int:
	var seen := 0
	var stack: Array[String] = [root]
	var guard := 0
	while not stack.is_empty() and guard < 4000:
		guard += 1
		var at: String = stack.pop_back()
		var dir := DirAccess.open(at)
		if dir == null:
			continue
		dir.list_dir_begin()
		var name := dir.get_next()
		while name != "":
			if name.begins_with("."):
				name = dir.get_next()
				continue
			if dir.current_is_dir():
				stack.append(at.path_join(name))
			else:
				seen += 1
			name = dir.get_next()
		dir.list_dir_end()
	return seen


func _refresh_counts() -> void:
	if not is_instance_valid(_showing):
		return
	var body: Variant = _showing.get_meta("body", null)
	if not (body is Control):
		return
	for row: Node in (body as Control).get_children():
		if not (row is Control) or not (row as Control).has_meta("path"):
			continue
		var lab := (row as Control).find_child("Count", true, false) as Label
		if lab == null:
			continue
		var path := str((row as Control).get_meta("path"))
		if _counts.has(path):
			lab.text = "%s files" % _grouped(int(_counts[path]))
			lab.add_theme_color_override("font_color", Look.color("text_dim"))
		else:
			lab.text = "counting"
			lab.add_theme_color_override("font_color", Look.color("text_faint"))


func _grouped(n: int) -> String:
	var s := str(n)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out


func _quit() -> void:
	finished.emit()


func _finish() -> void:
	Cfg.set_value("purrbox.name", str(_state.get("name", "")).strip_edges())
	Cfg.set_value("index.roots", _state.get("roots", []))
	Cfg.set_value("setup.role", str(_state.get("role", "master")))
	Cfg.set_value("setup.owner", str(_state.get("owner", "")).strip_edges())
	Cfg.set_value("setup.pin", bool(_state.get("pin", false)))
	Cfg.set_value("setup.done", true)
	finished.emit()
