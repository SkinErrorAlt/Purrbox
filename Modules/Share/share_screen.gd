extends MarginContainer

const Task := preload("res://Core/Wire/task.gd")
const Flow := preload("res://Core/Wire/flow.gd")

const TICK := 0.25

var mod

var _code: LineEdit
var _copy: Button
var _fresh: Button
var _reach: Label
var _router: Button
var _paste: LineEdit
var _connect: Button
var _join_note: Label
var _friends: VBoxContainer
var _incoming: VBoxContainer
var _moving: VBoxContainer
var _shared: VBoxContainer
var _limit: OptionButton

var _sig: Dictionary = {}
var _rows: Dictionary = {}
var _rates: Dictionary = {}
var _offer_notes: Dictionary = {}
var _counted: Dictionary = {}
var _tick := 0.0
var _copied_until := 0
var _join_seen: Task
var _copy_when_ready := false


func _init(owner: Variant) -> void:
	mod = owner
	name = "ShareScreen"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Bus.look_changed.connect(_build)
	_build()


func _exit_tree() -> void:
	if Bus.look_changed.is_connected(_build):
		Bus.look_changed.disconnect(_build)


func _build() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	_sig.clear()
	_rows.clear()
	var pad := int(Look.page("gutter_desktop", 40))
	for side: String in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, pad)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 16)
	scroll.add_child(col)

	_build_code(col)
	_build_join(col)
	_friends = _stack(_card(col, "Friends", "Send them a file, or see what they have shared with you."))
	var files := _card(col, "Files", "")
	_incoming = _stack(files)
	_moving = _stack(files)
	_shared = _stack(files)
	files.add_child(_limit_row())
	_refresh()


func _card(into: Control, title: String, sub: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = "PurrCard"
	into.add_child(card)
	var m := MarginContainer.new()
	for side: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 20)
	for side: String in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	card.add_child(m)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	m.add_child(body)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", Look.metric("font_size_head", 18))
	t.add_theme_color_override("font_color", Look.color("text"))
	body.add_child(t)
	if not sub.is_empty():
		body.add_child(_dim(sub))
	return body


func _stack(into: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	into.add_child(v)
	return v


func _dim(text: String, key: String = "text_dim") -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 1.0
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", Look.color(key))
	l.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
	return l


func _button(text: String, icon: String, primary: bool, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	if primary:
		b.theme_type_variation = "PurrPrimaryButton"
	if not icon.is_empty():
		Icons.on_button(b, icon, 16)
	b.custom_minimum_size.y = float(Look.metric("touch_target", 44))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


func _flow(into: Control) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	into.add_child(f)
	return f


func _well(into: Control) -> VBoxContainer:
	var w := PanelContainer.new()
	w.theme_type_variation = "PurrWell"
	into.add_child(w)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_bottom", 10)
	w.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)
	return v


func _line(into: Control, icon: String, text: String, tail: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	into.add_child(h)
	if not icon.is_empty():
		var mark := TextureRect.new()
		mark.texture = Icons.tex(icon, 18, Icons.colour_for(icon, Look.color("window")))
		mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		mark.custom_minimum_size = Vector2(18, 18)
		h.add_child(mark)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.tooltip_text = text
	l.add_theme_color_override("font_color", Look.color("text"))
	h.add_child(l)
	if not tail.is_empty():
		var t := Label.new()
		t.text = tail
		t.add_theme_color_override("font_color", Look.color("text_faint"))
		t.add_theme_font_size_override("font_size", Look.metric("font_size_small", 12))
		h.add_child(t)
	return h


func _build_code(col: Control) -> void:
	var body := _card(col, "Let a friend connect to you",
		"Copy this code and send it to one friend. Each code works once.")
	_code = LineEdit.new()
	_code.editable = false
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code.custom_minimum_size.y = float(Look.metric("touch_target", 44))
	_code.placeholder_text = "Your code appears here"
	body.add_child(_code)
	var row := _flow(body)
	_copy = _button("Copy code", "check", true, _on_copy)
	row.add_child(_copy)
	_fresh = _button("Make a new code", "refresh", false, func() -> void:
		_code.text = mod.new_invite())
	_fresh.tooltip_text = "The old code stops working. Use this if you sent it to the wrong person."
	row.add_child(_fresh)
	_reach = _dim("")
	body.add_child(_reach)
	_router = _button("Let friends outside my network connect", "wifi", false, func() -> void:
		mod.open_router())
	_router.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(_router)


func _build_join(col: Control) -> void:
	var body := _card(col, "Connect to a friend", "Paste the code your friend sent you.")
	_paste = LineEdit.new()
	_paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paste.custom_minimum_size.y = float(Look.metric("touch_target", 44))
	_paste.placeholder_text = "PURR-..."
	_paste.text_submitted.connect(func(_t: String) -> void: _on_connect())
	body.add_child(_paste)
	var row := _flow(body)
	_connect = _button("Connect", "plus", true, _on_connect)
	row.add_child(_connect)
	_join_note = _dim("")
	body.add_child(_join_note)


func _limit_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = "Biggest file you will accept"
	l.add_theme_color_override("font_color", Look.color("text_dim"))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 1.0
	row.add_child(l)
	_limit = OptionButton.new()
	_limit.custom_minimum_size.y = float(Look.metric("touch_target", 44))
	_limit.tooltip_text = "Anything bigger is turned away before a single byte arrives."
	var answers: Array = mod.limit_answers()
	for a: String in answers:
		_limit.add_item(a)
	_limit.select(maxi(0, answers.find(mod.limit_label())))
	_limit.item_selected.connect(func(i: int) -> void:
		Modules.set_setting("share", "limit", answers[i]))
	row.add_child(_limit)
	return row


func _on_copy() -> void:
	if not mod.hosting():
		mod.begin_hosting()
		_copy_when_ready = true
		return
	if _code.text.is_empty():
		return
	DisplayServer.clipboard_set(_code.text)
	_copy.text = "Copied"
	_copied_until = Time.get_ticks_msec() + 2000


func _on_connect() -> void:
	var code := _paste.text.strip_edges()
	if code.is_empty():
		_join_note.text = "Paste a code first."
		return
	mod.join(code)
	_join_note.text = "Connecting..."


func _process(delta: float) -> void:
	_tick += delta
	if _tick < TICK:
		return
	_tick = 0.0
	mod.poll()
	_refresh()


func _refresh() -> void:
	if _code == null:
		return
	_refresh_code()
	_refresh_join()
	_rebuild_if("friends", _friends_sig(), _fill_friends)
	_rebuild_if("incoming", _incoming_sig(), _fill_incoming)
	_rebuild_if("moving", _moving_sig(), _fill_moving)
	_rebuild_if("shared", _shared_sig(), _fill_shared)
	_update_progress()


func _rebuild_if(key: String, sig: String, fill: Callable) -> void:
	if _sig.get(key, null) == sig:
		return
	_sig[key] = sig
	fill.call()


func _clear(box: Control) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _refresh_code() -> void:
	if not mod.trouble.is_empty():
		_code.text = ""
		_reach.text = mod.trouble
		_reach.add_theme_color_override("font_color", Look.color("danger"))
		_copy.disabled = true
		_fresh.disabled = true
		_router.visible = false
		return
	if not mod.hosting():
		_code.text = ""
		_fresh.visible = false
		_router.visible = false
		var starting: bool = mod.want_host and mod.host_trouble.is_empty()
		_copy.text = "Getting ready..." if starting else "Make my code"
		_copy.disabled = starting
		_code.placeholder_text = "Press Make my code, then send it to a friend"
		_reach.text = mod.host_trouble if not mod.host_trouble.is_empty() 			else "Nobody can connect to you until you make a code."
		return
	_fresh.visible = true
	var code: String = mod.invite()
	if _code.text != code:
		_code.text = code
	_copy.disabled = code.is_empty()
	_fresh.disabled = code.is_empty()
	if _copy_when_ready and not code.is_empty():
		_copy_when_ready = false
		_on_copy()
	elif Time.get_ticks_msec() > _copied_until and _copy.text != "Copy code":
		_copy.text = "Copy code"
	_reach.text = mod.reach_note()
	_router.visible = mod.hosting() and mod.outside.is_empty() and mod.router_task == null
	if mod.hosting():
		_router.tooltip_text = ("Asks your router to send port %d to this computer, so a friend "
			+ "who is not on your Wi-Fi can reach you.") % mod.wire.host.port


func _refresh_join() -> void:
	var t: Task = mod.join_task
	_connect.disabled = t != null and not t.finished()
	if t == null or not t.finished() or t == _join_seen:
		return
	_join_seen = t
	if t.ok():
		_join_note.text = "Connected to %s." % str(t.result().get("name", "your friend"))
		_paste.text = ""
	else:
		_join_note.text = t.why()


func _friends_sig() -> String:
	if mod.wire == null:
		return "none"
	var parts := PackedStringArray()
	for p: Dictionary in mod.wire.peers():
		parts.append("%s:%s:%s" % [p.id, p.name, p.can_dial])
		var l: Dictionary = mod.lists.get(p.id, {})
		if not l.is_empty():
			parts.append("%s:%d:%s" % [l.task != null, (l.files as Array).size(), l.why])
	parts.append(mod.limit_label())
	return "|".join(parts)


func _fill_friends() -> void:
	_clear(_friends)
	if mod.wire == null and mod.trouble.is_empty():
		_friends.add_child(_dim("Getting ready..."))
		return
	if mod.wire == null or mod.wire.peers().is_empty():
		_friends.add_child(_dim("No friends yet. Send them your code, or paste theirs above."))
		return
	for p: Dictionary in mod.wire.peers():
		var v := _well(_friends)
		_line(v, "user", str(p.name), "")
		var pid: String = p.id
		if not p.can_dial:
			v.add_child(_dim("They connected to you. A file you send them waits under See their files on their side."))
			var only := _flow(v)
			only.add_child(_button("Send a file", "upload", true, func() -> void:
				_pick_file("Pick a file for " + str(p.name), func(path: String) -> void:
					mod.wire.share(path, [pid]))))
			continue
		var row := _flow(v)
		row.add_child(_button("Send a file", "upload", true, func() -> void:
			_pick_file("Pick a file to send to " + str(p.name), func(path: String) -> void:
				mod.send(pid, path))))
		row.add_child(_button("See their files", "list", false, func() -> void: mod.look(pid)))
		_their_files(v, pid)


func _their_files(v: Control, pid: String) -> void:
	var l: Dictionary = mod.lists.get(pid, {})
	if l.is_empty():
		return
	if l.task != null:
		v.add_child(_dim("Looking..."))
		return
	if not str(l.why).is_empty():
		v.add_child(_dim(str(l.why), "danger"))
		return
	var files: Array = l.files
	if files.is_empty():
		v.add_child(_dim("They have not shared anything with you yet."))
		return
	for f: Dictionary in files:
		var size := int(f.size)
		var h := _line(v, "download", str(f.name), String.humanize_size(size))
		var get_it := _button("Get", "", false, func() -> void:
			_pick_folder("Where should %s go?" % str(f.name), func(dir: String) -> void:
				var room := Flow.room_for(dir, size)
				if room.is_empty():
					mod.fetch(pid, str(f.sid), str(f.name), dir)
				else:
					l.why = room))
		var over: int = mod.limit_bytes()
		if over > 0 and size > over:
			get_it.disabled = true
			get_it.tooltip_text = "Bigger than the %s limit below." % mod.limit_label()
		h.add_child(get_it)


func _incoming_sig() -> String:
	if mod.wire == null:
		return ""
	var parts := PackedStringArray()
	for o: Dictionary in mod.wire.offers():
		parts.append("%d:%s" % [o.oid, _offer_notes.get(int(o.oid), "")])
	return "|".join(parts)


func _fill_incoming() -> void:
	_clear(_incoming)
	if mod.wire == null:
		return
	for o: Dictionary in mod.wire.offers():
		var v := _well(_incoming)
		var size := int(o.size)
		var oid := int(o.oid)
		_line(v, "download", "%s wants to send you %s" % [o.peer_name, o.name], String.humanize_size(size))
		var where := _default_folder()
		v.add_child(_dim("It is %s. You have %s free in %s." % [
			String.humanize_size(size), _free_in(where), where.get_file()]))
		if _offer_notes.has(oid):
			v.add_child(_dim(str(_offer_notes[oid]), "danger"))
		var row := _flow(v)
		row.add_child(_button("Save it...", "check", true, func() -> void:
			_pick_folder("Where should %s go?" % str(o.name), func(dir: String) -> void:
				var room := Flow.room_for(dir, size)
				if not room.is_empty():
					_offer_notes[oid] = room
					return
				_offer_notes.erase(oid)
				mod.wire.answer(oid, dir))))
		row.add_child(_button("No thanks", "close", false, func() -> void: mod.wire.decline(oid)))


func _moving_sig() -> String:
	var parts := PackedStringArray()
	for x: Dictionary in mod.transfers():
		var t: Task = x.task
		parts.append("%d:%s" % [t.get_instance_id(), t.state()])
	return "|".join(parts)


func _fill_moving() -> void:
	_clear(_moving)
	_rows.clear()
	var list: Array = mod.transfers()
	list.reverse()
	for x: Dictionary in list:
		_transfer_row(x)


func _transfer_row(x: Dictionary) -> void:
	var t: Task = x.task
	var incoming: bool = x.in
	var who := str(t.get_meta("peer", "a friend"))
	var file := str(t.get_meta("file", ""))
	var v := _well(_moving)
	var heading := ("%s from %s" % [file, who]) if incoming else ("%s to %s" % [file, who])
	if not x.mine and not incoming:
		heading = "%s is getting %s" % [who, file]
	_line(v, "download" if incoming else "upload", heading, "")
	var state := t.state()
	if state == "running" or state == "waiting" or state == "asking":
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size.y = 10
		bar.max_value = 1.0
		v.add_child(bar)
		var note := _dim("")
		v.add_child(note)
		_rows[t.get_instance_id()] = {"bar": bar, "note": note, "task": t, "who": who}
		if x.mine:
			var row := _flow(v)
			row.add_child(_button("Stop", "pause", false, func() -> void: t.stop()))
		return
	if state == "done":
		_done_row(v, t, incoming)
		return
	var why := t.why()
	if state == "stopped":
		why = "Stopped. Do it again and it picks up where it left off."
	v.add_child(_dim(why, "danger"))


func _done_row(v: Control, t: Task, incoming: bool) -> void:
	var r := t.result()
	if not incoming:
		v.add_child(_dim("Sent."))
		return
	var key := t.get_instance_id()
	if not _counted.has(key):
		_counted[key] = true
		Cfg.set_value("module.share.files", int(Cfg.get_value("module.share.files", 0)) + 1)
	var path := str(r.get("folder", "")).path_join(str(r.get("saved", "")))
	v.add_child(_dim("Saved in " + path.get_base_dir()))
	var check: Dictionary = r.get("archive", {})
	var verdict := str(check.get("verdict", "ok"))
	if verdict == "bomb":
		v.add_child(_dim("Do not open this. " + str(check.get("why", "")), "danger"))
	elif verdict == "warn":
		v.add_child(_dim(str(check.get("why", "")), "warning"))
	var row := _flow(v)
	row.add_child(_button("Show in folder", "folder", false, func() -> void:
		OS.shell_show_in_file_manager(path)))
	if verdict == "bomb":
		row.add_child(_button("Delete it", "trash", false, func() -> void:
			DirAccess.remove_absolute(path)
			v.get_parent().get_parent().queue_free()))


func _update_progress() -> void:
	var now := Time.get_ticks_msec()
	for id: int in _rows:
		var row: Dictionary = _rows[id]
		var t: Task = row.task
		var p := t.progress()
		var total := int(p.total)
		var done := int(p.done)
		var bar: ProgressBar = row.bar
		var note: Label = row.note
		if str(p.state) == "asking":
			bar.value = 0.0
			note.text = "Waiting for %s to say yes." % row.who
			continue
		if total <= 0:
			note.text = "Connecting..."
			continue
		bar.value = float(done) / float(total)
		var last: Array = _rates.get(id, [done, now, 0.0])
		var dt := float(now - int(last[1]))
		var rate := float(last[2])
		if dt >= 500.0:
			var fresh := float(done - int(last[0])) * 1000.0 / dt
			rate = fresh if rate <= 0.0 else rate * 0.7 + fresh * 0.3
			_rates[id] = [done, now, rate]
		elif not _rates.has(id):
			_rates[id] = last
		var text := "%d%%   %s of %s" % [int(100.0 * done / total), String.humanize_size(done),
			String.humanize_size(total)]
		if rate > 0.0:
			text += "   %s/s   %s" % [String.humanize_size(int(rate)), _left(float(total - done) / rate)]
		note.text = text


func _left(seconds: float) -> String:
	var s := int(seconds)
	if s < 60:
		return "under a minute left"
	if s < 3600:
		return "about %d min left" % (s / 60)
	return "about %d h %d min left" % [s / 3600, (s % 3600) / 60]


func _shared_sig() -> String:
	if mod.wire == null:
		return ""
	var parts := PackedStringArray()
	for s: Dictionary in mod.wire.shares():
		parts.append(str(s.sid))
	return "|".join(parts)


func _fill_shared() -> void:
	_clear(_shared)
	if mod.wire == null:
		return
	var t := Label.new()
	t.text = "Shared by you"
	t.add_theme_color_override("font_color", Look.color("text"))
	_shared.add_child(t)
	var list: Array = mod.wire.shares()
	if list.is_empty():
		_shared.add_child(_dim("Nothing yet. A file you share can be fetched by any friend while this is open."))
	for s: Dictionary in list:
		var path := str(s.path)
		var size := -1
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			size = f.get_length()
		var h := _line(_shared, "film" if path.get_extension().to_lower() in ["mp4", "mkv", "mov", "avi", "webm"] else "folder",
			path.get_file(), String.humanize_size(size) if size >= 0 else "missing")
		var sid := str(s.sid)
		var stop := _button("Stop sharing", "", false, func() -> void: mod.wire.unshare(sid))
		stop.custom_minimum_size.y = float(Look.metric("mouse_target", 24))
		h.add_child(stop)
	var row := _flow(_shared)
	row.add_child(_button("Share a file", "plus", false, func() -> void:
		_pick_file("Pick a file your friends can fetch", func(path: String) -> void:
			mod.share_file(path))))


func _default_folder() -> String:
	var last := str(Cfg.get_value("share.last_folder", ""))
	if not last.is_empty() and DirAccess.dir_exists_absolute(last):
		return last
	return OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)


func _free_in(dir: String) -> String:
	var d := DirAccess.open(dir)
	if d == null:
		return "unknown space"
	return String.humanize_size(d.get_space_left())


func _pick_file(title: String, on_file: Callable) -> void:
	var d := FileDialog.new()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.use_native_dialog = true
	d.title = title
	add_child(d)
	d.file_selected.connect(func(path: String) -> void:
		on_file.call(path)
		d.queue_free())
	d.canceled.connect(d.queue_free)
	d.popup_centered_ratio(0.7)


func _pick_folder(title: String, on_dir: Callable) -> void:
	var d := FileDialog.new()
	d.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.use_native_dialog = true
	d.title = title
	d.current_dir = _default_folder()
	add_child(d)
	d.dir_selected.connect(func(dir: String) -> void:
		Cfg.set_value("share.last_folder", dir)
		on_dir.call(dir)
		d.queue_free())
	d.canceled.connect(d.queue_free)
	d.popup_centered_ratio(0.7)
