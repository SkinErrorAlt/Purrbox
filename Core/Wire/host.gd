extends RefCounted

const Link := preload("res://Core/Wire/link.gd")
const Pipe := preload("res://Core/Wire/pipe.gd")
const Flow := preload("res://Core/Wire/flow.gd")
const Task := preload("res://Core/Wire/task.gd")
const Archive := preload("res://Core/Wire/archive.gd")

const MAX_SESSIONS := 8
const GREETING_MS := 10000
const IDLE_MS := 120000
const ANSWER_MS := 900000

var wire
var port := 0

var _server := TCPServer.new()
var _thread: Thread
var _m := Mutex.new()
var _running := false
var _listening := false
var _sm := Mutex.new()
var _sessions: Array[Thread] = []
var _activity: Array = []


func _init(owner: Variant) -> void:
	wire = owner


func start(want_port: int, bind: String = "*") -> String:
	if _server.listen(want_port, bind) != OK:
		return ("Could not listen on port %d. Another program, or another Purrbox, may already be "
			+ "using it.") % want_port
	port = _server.get_local_port()
	_m.lock()
	_listening = true
	_m.unlock()
	begin()
	return ""


func begin() -> void:
	if _thread != null:
		return
	_m.lock()
	_running = true
	_m.unlock()
	_thread = Thread.new()
	_thread.start(_accept_loop)


func listening() -> bool:
	_m.lock()
	var l := _listening
	_m.unlock()
	return l


func stop_listening() -> void:
	_m.lock()
	_listening = false
	_m.unlock()
	_server.stop()
	port = 0


func adopt(tube: Variant, lid: String) -> void:
	if not running():
		tube.mark_closed()
		return
	var t := Thread.new()
	_sm.lock()
	if _sessions.size() >= MAX_SESSIONS * 4:
		_sm.unlock()
		tube.close()
		return
	_sessions.append(t)
	_sm.unlock()
	t.start(_stream_session.bind(tube, lid))


func running() -> bool:
	_m.lock()
	var r := _running
	_m.unlock()
	return r


func stopping() -> bool:
	return not running()


func stop() -> void:
	_m.lock()
	_running = false
	_m.unlock()
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	_server.stop()
	wire = null


func activity() -> Array:
	_m.lock()
	var out := _activity.duplicate()
	_m.unlock()
	return out


func _accept_loop() -> void:
	while running():
		_reap()
		if listening() and _server.is_connection_available():
			var tcp := _server.take_connection()
			_sm.lock()
			var full := _sessions.size() >= MAX_SESSIONS
			var t := Thread.new()
			if not full:
				_sessions.append(t)
			_sm.unlock()
			if full:
				tcp.disconnect_from_host()
				continue
			t.start(_session.bind(tcp))
			continue
		OS.delay_msec(10)
	_sm.lock()
	var left := _sessions.duplicate()
	_sessions.clear()
	_sm.unlock()
	for t: Thread in left:
		t.wait_to_finish()


func _reap() -> void:
	_sm.lock()
	var keep: Array[Thread] = []
	var done: Array[Thread] = []
	for t: Thread in _sessions:
		if t.is_alive() or not t.is_started():
			keep.append(t)
		else:
			done.append(t)
	_sessions = keep
	_sm.unlock()
	for t: Thread in done:
		t.wait_to_finish()


func _stream_session(tube: Variant, lid: String) -> void:
	var p := Pipe.new(null, tube)
	p.timeout_ms = GREETING_MS
	p.halt = stopping
	_serve_pipe(p, lid)


func _session(tcp: StreamPeerTCP) -> void:
	tcp.set_no_delay(true)
	var plain := Pipe.new(tcp)
	plain.timeout_ms = GREETING_MS
	plain.halt = stopping
	var hello := plain.take(5)
	if hello.size() < 5 or hello.slice(0, 4).get_string_from_ascii() != Link.MAGIC:
		tcp.disconnect_from_host()
		return
	var mode := hello.slice(4).get_string_from_ascii()
	if mode == Link.ASK_CERT:
		plain.send({"t": "cert", "pem": wire.cert_pem})
		plain.take(1)
		tcp.disconnect_from_host()
		return
	if mode != Link.ASK_TLS:
		tcp.disconnect_from_host()
		return
	var a := Link.accept(tcp, wire.key, wire.cert, stopping)
	if a.has("why"):
		tcp.disconnect_from_host()
		return
	var p: Pipe = a.pipe
	p.timeout_ms = GREETING_MS
	_serve_pipe(p, "")


func _serve_pipe(p: Pipe, lid: String) -> void:
	var who := Link.server_hello(p, wire.key, wire.pub_pem, wire.name, Link.binding(wire.cert_pem),
		Callable(wire, "admit"))
	if who.has("why"):
		p.close()
		return
	if not lid.is_empty():
		wire.bound(lid, who.id)
	p.timeout_ms = IDLE_MS
	while running():
		var m := p.expect("")
		if m.is_empty():
			break
		var t := str(m.get("t", ""))
		if t == "list":
			if not p.send({"t": "files", "files": wire.shares_for(who.id)}):
				break
		elif t == "get":
			if not _serve(p, who, str(m.get("sid", ""))):
				break
		elif t == "put":
			if not _take(p, who, m):
				break
		elif t == "bye":
			break
		else:
			p.refuse("This Purrbox does not know how to do that.")
			break
	p.close()


func _track(kind: String, who: Dictionary, name: String) -> RefCounted:
	var task := Task.new(kind)
	task.set_meta("peer", who.get("name", ""))
	task.set_meta("file", name)
	_m.lock()
	_activity.append(task)
	if _activity.size() > 50:
		_activity.pop_front()
	_m.unlock()
	return task


func _serve(p: Pipe, who: Dictionary, sid: String) -> bool:
	var path: String = wire.share_path(who.id, sid)
	if path.is_empty():
		p.refuse("That file is not shared with you, or it is no longer shared.")
		return true
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		p.refuse("That file has moved or been deleted on this Purrbox.")
		return true
	var size := f.get_length()
	f.close()
	var tid := Flow.transfer_id(wire.id, path, size)
	if not p.send({"t": "meta", "name": path.get_file(), "size": size, "tid": tid}):
		return false
	var from := p.expect("from")
	if from.is_empty():
		return false
	var task := _track("sending", who, path.get_file())
	if not Flow.send_file(p, path, size, int(from.get("at", -1)), task):
		task.fail(p.why)
		return false
	task.succeed({})
	return true


func _take(p: Pipe, who: Dictionary, m: Dictionary) -> bool:
	if not wire.may_send(who.id):
		p.refuse("This Purrbox is not accepting files from you.")
		return false
	var name := str(m.get("name", ""))
	var size := int(m.get("size", -1))
	var tid := str(m.get("tid", ""))
	if size < 0 or name.is_empty() or not Flow.valid_tid(tid):
		p.refuse("That file offer was not something a Purrbox sends.")
		return false
	var task := _track("receiving", who, name)
	task.set_meta("size", size)
	var big: String = wire.too_big(size)
	if not big.is_empty():
		p.refuse(big)
		task.fail("Turned away. " + big)
		return false
	var folder: String = wire.landing_for(who.id, tid)
	var at := 0
	if not folder.is_empty():
		at = Flow.resume_point(folder, who.id, tid, size)
		if at == 0:
			folder = ""
	if folder.is_empty() and not str(wire.auto_accept).is_empty():
		folder = wire.auto_accept
	if folder.is_empty():
		folder = _ask(p, who, name, size, task)
		if folder.is_empty():
			return false
		at = Flow.resume_point(folder, who.id, tid, size)
	DirAccess.make_dir_recursive_absolute(folder)
	var room := Flow.room_for(folder, size - at)
	if not room.is_empty():
		p.refuse(room)
		task.fail(room)
		return false
	wire.set_landing(who.id, tid, folder)
	task.set_meta("folder", folder)
	if not p.send({"t": "from", "at": at}):
		return false
	var r := Flow.receive_file(p, folder, who.id, tid, name, size, at, task)
	if r.has("why"):
		task.fail(str(r.why))
		return false
	wire.set_landing(who.id, tid, "")
	r["folder"] = folder
	r["archive"] = Archive.inspect(folder.path_join(str(r.saved)))
	task.succeed(r)
	return p.send({"t": "saved", "name": r.saved, "from": r.from})


func _ask(p: Pipe, who: Dictionary, name: String, size: int, task: RefCounted) -> String:
	var oid: int = wire.offer(who.id, str(who.get("name", "")), name, size)
	task.asking()
	var started := Time.get_ticks_msec()
	var pinged := 0
	while running():
		var d: String = wire.decision(oid)
		if d == "no":
			wire.withdraw(oid)
			p.refuse("%s said no to %s." % [wire.name, name])
			task.fail("You said no.")
			return ""
		if not d.is_empty():
			wire.withdraw(oid)
			return d
		var now := Time.get_ticks_msec()
		if now - started > ANSWER_MS:
			wire.withdraw(oid)
			p.refuse("Nobody answered on %s, so the file was not taken. Try again when they are there." % wire.name)
			task.fail("Nobody answered in time.")
			return ""
		if now - pinged > 5000:
			pinged = now
			if not p.send({"t": "wait"}):
				wire.withdraw(oid)
				task.fail("They gave up before you answered.")
				return ""
		OS.delay_msec(100)
	wire.withdraw(oid)
	return ""
