extends PurrModule

const Wire := preload("res://Core/Wire/wire.gd")
const Task := preload("res://Core/Wire/task.gd")
const Screen := preload("res://Modules/Share/share_screen.gd")

const GB := 1073741824
const LIMITS := {"10 GB": 10, "50 GB": 50, "100 GB": 100, "500 GB": 500, "No limit": 0}
const KEEP_TASKS := 30

var wire: Wire
var trouble := ""
var host_trouble := ""
var outside := ""
var router_note := ""
var router_task: Task
var tasks: Array = []
var lists: Dictionary = {}
var join_task: Task
var want_host := false

var _invite := ""
var _opening: Thread
var _pending: Wire


func build_screen(_screen_id: String) -> Control:
	start()
	return Screen.new(self)


func background() -> void:
	if bool(Cfg.get_value("share.hosting", false)):
		begin_hosting()


func start() -> void:
	if wire != null or _opening != null or not trouble.is_empty():
		return
	_pending = Wire.new()
	var w := _pending
	var base := ProjectSettings.globalize_path("user://boxes/main/wire")
	var inbox := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join("Purrbox")
	var label := str(Cfg.get_value("purrbox.name", "Purrbox"))
	_opening = Thread.new()
	_opening.start(func() -> String: return w.open(base, label, inbox))
	_poll_loop()


func _poll_loop() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	while tree != null and (_opening != null or wire != null):
		poll()
		await tree.create_timer(0.25).timeout


func begin_hosting() -> void:
	want_host = true
	Cfg.set_value("share.hosting", true)
	if wire == null:
		start()
		return
	_host()


func _host() -> void:
	if wire.host != null:
		return
	for i in 6:
		host_trouble = wire.host_on(Wire.DEFAULT_PORT + i)
		if host_trouble.is_empty():
			break
	if hosting() and bool(Cfg.get_value("share.router", false)):
		open_router()


func closing() -> void:
	if _opening != null:
		_opening.wait_to_finish()
		_opening = null
	if wire != null:
		wire.close()
		wire = null


func hosting() -> bool:
	return wire != null and wire.host != null


func limit_bytes() -> int:
	return int(LIMITS.get(str(Modules.setting("share", "limit")), 100)) * GB


func limit_answers() -> Array:
	return LIMITS.keys()


func limit_label() -> String:
	return str(Modules.setting("share", "limit"))


func address() -> String:
	if not outside.is_empty():
		return outside
	var local := wire.local_addresses()
	return local[0] if not local.is_empty() else "127.0.0.1"


func invite() -> String:
	if not hosting():
		return ""
	if _invite.is_empty() or not wire.token_open(_invite):
		_invite = wire.invite(address(), wire.host.port)
	return _invite


func new_invite() -> String:
	if not _invite.is_empty() and wire != null:
		wire.revoke(_invite)
	_invite = ""
	return invite()


func reach_note() -> String:
	if not hosting():
		return host_trouble
	if router_task != null:
		return "Asking your router to let friends from outside in..."
	if not outside.is_empty():
		return "Friends anywhere can use this code."
	if not router_note.is_empty():
		return router_note
	return "Friends on your own network can use this code."


func open_router() -> void:
	if not hosting() or router_task != null:
		return
	Cfg.set_value("share.router", true)
	router_task = wire.open_router(wire.host.port)


func join(code: String) -> void:
	if wire == null:
		return
	join_task = wire.join(code)


func send(peer_id: String, path: String) -> void:
	var t := wire.push(peer_id, path)
	_keep(t, peer_id, path.get_file())


func fetch(peer_id: String, sid: String, name: String, folder: String) -> void:
	var t := wire.pull(peer_id, sid, folder)
	_keep(t, peer_id, name)


func look(peer_id: String) -> void:
	lists[peer_id] = {"task": wire.list(peer_id), "files": [], "why": ""}


func share_file(path: String) -> void:
	wire.share(path)


func _keep(t: Task, peer_id: String, file: String) -> void:
	t.set_meta("peer", _name_of(peer_id))
	t.set_meta("file", file)
	tasks.append(t)
	while tasks.size() > KEEP_TASKS:
		tasks.pop_front()


func _name_of(peer_id: String) -> String:
	for p: Dictionary in wire.peers():
		if p.id == peer_id:
			return str(p.name)
	return "a friend"


func poll() -> void:
	if _opening != null and not _opening.is_alive():
		var why: String = _opening.wait_to_finish()
		_opening = null
		if why.is_empty():
			wire = _pending
		else:
			trouble = why
		_pending = null
		if wire != null and want_host:
			_host()
	if wire == null:
		return
	wire.max_bytes = limit_bytes()
	wire.poll()
	if router_task != null and router_task.finished():
		if router_task.ok():
			outside = str(router_task.result().get("outside", ""))
			router_note = ""
			new_invite()
		else:
			router_note = router_task.why()
		router_task = null
	for pid: String in lists:
		var l: Dictionary = lists[pid]
		var t: Task = l.get("task")
		if t != null and t.finished():
			l.files = t.result().get("files", []) if t.ok() else []
			l.why = "" if t.ok() else t.why()
			l.task = null


func transfers() -> Array:
	var out: Array = []
	if wire == null:
		return out
	for t: Task in tasks:
		out.append({"task": t, "in": t.kind == "get", "mine": true})
	if wire.host != null:
		for t: Task in wire.host.activity():
			out.append({"task": t, "in": t.kind == "receiving", "mine": false})
	return out


func setting_preview(key: String, value: Variant) -> Control:
	var lab := Label.new()
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.add_theme_color_override("font_color", Look.color("text"))
	if key == "limit":
		lab.text = "Files up to any size are accepted" if str(value) == "No limit" \
			else "A friend's file over %s is turned away before it starts" % str(value)
	else:
		lab.text = str(value)
	return lab


func wrapped_summary(_profile: String) -> Dictionary:
	return {"files": int(Cfg.get_value("module.share.files", 0))}
