extends RefCounted

const Keys := preload("res://Core/Wire/keys.gd")
const Invite := preload("res://Core/Wire/invite.gd")
const Link := preload("res://Core/Wire/link.gd")
const Pipe := preload("res://Core/Wire/pipe.gd")
const Flow := preload("res://Core/Wire/flow.gd")
const Task := preload("res://Core/Wire/task.gd")
const Host := preload("res://Core/Wire/host.gd")
const Archive := preload("res://Core/Wire/archive.gd")
const Rtc := preload("res://Core/Wire/mesh.gd")

const DEFAULT_PORT := 47820
const INVITE_HOURS := 72
const DIAL_MS := 15000

var dir := ""
var name := "Purrbox"
var inbox := ""
var id := ""
var key: CryptoKey
var cert: X509Certificate
var cert_pem := ""
var pub_pem := ""
var host: Host
var mesh: Rtc
var max_bytes := 0
var auto_accept := ""

var _m := Mutex.new()
var _peers: Dictionary = {}
var _tokens: Dictionary = {}
var _shares: Dictionary = {}
var _tasks: Array = []
var _router: Dictionary = {}
var _offers: Dictionary = {}
var _landing: Dictionary = {}
var _next_offer := 1


func open(folder: String, display_name: String, inbox_dir: String) -> String:
	dir = folder
	name = display_name.strip_edges().left(64)
	if name.is_empty():
		name = "Purrbox"
	inbox = inbox_dir
	DirAccess.make_dir_recursive_absolute(dir)
	if not DirAccess.dir_exists_absolute(dir):
		return "The folder for this Purrbox's keys could not be made."
	var why := _load_identity()
	if not why.is_empty():
		return why
	_peers = _read("peers.json")
	_tokens = _read("tokens.json")
	_shares = _read("shares.json")
	_landing = _read("landing.json")
	host = Host.new(self)
	host.begin()
	return ""


func start_mesh(stun: Array = Rtc.STUN) -> String:
	if mesh != null:
		return ""
	var m := Rtc.new()
	m.stun = stun.duplicate()
	m.on_stream = func(lid: String, tube: Variant) -> void:
		if host != null:
			host.adopt(tube, lid)
	var why := m.start()
	if why.is_empty():
		mesh = m
	return why


func fp16() -> String:
	return Link.binding(cert_pem)


func bound(lid: String, peer_id: String) -> void:
	if mesh == null:
		return
	mesh.set_info(lid, "peer", peer_id)
	var fp := str(mesh.info(lid).get("their_fp", ""))
	if not fp.is_empty():
		_remember(peer_id, {"fp16": fp})


func online(peer_id: String) -> bool:
	return mesh != null and not mesh.link_for(peer_id).is_empty()


func _load_identity() -> String:
	var key_path := dir.path_join("device.key")
	var cert_path := dir.path_join("device.crt")
	key = CryptoKey.new()
	cert = X509Certificate.new()
	if FileAccess.file_exists(key_path) and FileAccess.file_exists(cert_path):
		if key.load(key_path) != OK or cert.load(cert_path) != OK:
			return ("This Purrbox's key is damaged. It has not been replaced automatically, because "
				+ "replacing it means every friend has to be invited again.")
	else:
		key = Keys.make_key()
		cert = Keys.make_cert(key)
		if key.save(key_path) != OK or cert.save(cert_path) != OK:
			return "This Purrbox's key could not be saved."
	var raw := FileAccess.get_file_as_bytes(cert_path)
	var ascii := PackedByteArray()
	for b: int in raw:
		if b == 10 or (b >= 32 and b < 127):
			ascii.append(b)
	cert_pem = Keys.clean_pem(ascii.get_string_from_ascii())
	pub_pem = Keys.public_pem(key)
	id = Keys.device_id(pub_pem)
	return ""


func _read(file: String) -> Dictionary:
	var path := dir.path_join(file)
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}


func _write(file: String, data: Dictionary) -> void:
	var path := dir.path_join(file)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)


func close() -> void:
	_m.lock()
	var tasks := _tasks.duplicate()
	_m.unlock()
	for t: Task in tasks:
		t.stop()
	if mesh != null:
		mesh.stop()
		mesh.on_stream = Callable()
		mesh = null
	stop_hosting()
	if host != null:
		host.stop()
		host = null
	for t: Task in tasks:
		if t.thread != null:
			t.thread.wait_to_finish()
			t.thread = null
	_m.lock()
	_tasks.clear()
	_m.unlock()


func poll() -> void:
	_m.lock()
	var keep: Array = []
	for t: Task in _tasks:
		if not t.reap():
			keep.append(t)
	_tasks = keep
	_m.unlock()


func peers() -> Array:
	_m.lock()
	var out: Array = []
	for pid: String in _peers:
		var p: Dictionary = _peers[pid]
		out.append({"id": pid, "name": p.get("name", ""), "host": p.get("host", ""),
			"port": int(p.get("port", 0)), "can_dial": p.has("cert")})
	_m.unlock()
	for p: Dictionary in out:
		p.online = online(p.id)
		p.can_dial = p.can_dial or p.online
	return out


func find_peer(text: String) -> String:
	var t := text.strip_edges().to_lower()
	for p: Dictionary in peers():
		if p.id == t or str(p.name).to_lower() == t or (t.length() >= 6 and str(p.id).begins_with(t)):
			return p.id
	return ""


func forget(peer_id: String) -> void:
	_m.lock()
	_peers.erase(peer_id)
	_write("peers.json", _peers)
	_m.unlock()


func set_may_send(peer_id: String, allowed: bool) -> void:
	_m.lock()
	if _peers.has(peer_id):
		_peers[peer_id]["may_send"] = allowed
		_write("peers.json", _peers)
	_m.unlock()


func may_send(peer_id: String) -> bool:
	_m.lock()
	var p: Dictionary = _peers.get(peer_id, {})
	_m.unlock()
	return not p.is_empty() and bool(p.get("may_send", true))


func _remember(peer_id: String, fields: Dictionary) -> void:
	_m.lock()
	var p: Dictionary = _peers.get(peer_id, {"added": Time.get_datetime_string_from_system()})
	p.merge(fields, true)
	_peers[peer_id] = p
	_write("peers.json", _peers)
	_m.unlock()


func invite(at_host: String, at_port: int, hours: int = INVITE_HOURS) -> String:
	var token := Crypto.new().generate_random_bytes(Invite.TOKEN_BYTES)
	var code := Invite.encode(at_host, at_port, Keys.cert_fingerprint(cert_pem), token)
	if code.is_empty():
		return ""
	_m.lock()
	_tokens[Keys.sha256(token).hex_encode()] = int(Time.get_unix_time_from_system()) + hours * 3600
	_write("tokens.json", _tokens)
	_m.unlock()
	return code


func admit(cid: String, their_pub: String, their_name: String, token_hex: String) -> String:
	if cid == id:
		return "That is this Purrbox. It cannot connect to itself."
	_m.lock()
	var known := _peers.has(cid)
	var consumed := false
	if not known and token_hex.length() == Invite.TOKEN_BYTES * 2:
		var now := int(Time.get_unix_time_from_system())
		var h := Keys.sha256(token_hex.hex_decode()).hex_encode()
		for k: String in _tokens.keys():
			if int(_tokens[k]) < now:
				_tokens.erase(k)
		if _tokens.has(h):
			_tokens.erase(h)
			consumed = true
		_write("tokens.json", _tokens)
	_m.unlock()
	if known:
		_remember(cid, {"pub": their_pub, "their_name": their_name})
		return ""
	if consumed:
		_remember(cid, {"pub": their_pub, "name": their_name, "their_name": their_name})
		return ""
	if not token_hex.is_empty():
		return "That invite has already been used or has run out. Ask for a new one."
	return "This Purrbox does not know you yet. Ask its owner for an invite."


func share(path: String, to_peers: Array = []) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var sid := Keys.random_hex(6)
	_m.lock()
	_shares[sid] = {"path": path, "to": to_peers}
	_write("shares.json", _shares)
	_m.unlock()
	return sid


func unshare(sid: String) -> void:
	_m.lock()
	_shares.erase(sid)
	_write("shares.json", _shares)
	_m.unlock()


func shares() -> Array:
	_m.lock()
	var out: Array = []
	for sid: String in _shares:
		out.append({"sid": sid, "path": _shares[sid].path, "to": _shares[sid].get("to", [])})
	_m.unlock()
	return out


func share_path(peer_id: String, sid: String) -> String:
	_m.lock()
	var s: Dictionary = _shares.get(sid, {})
	var known := _peers.has(peer_id)
	_m.unlock()
	if s.is_empty() or not known:
		return ""
	var to: Array = s.get("to", [])
	if not to.is_empty() and not peer_id in to:
		return ""
	return str(s.path)


func shares_for(peer_id: String) -> Array:
	var out: Array = []
	for s: Dictionary in shares():
		var path := share_path(peer_id, s.sid)
		if path.is_empty() or not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		out.append({"sid": s.sid, "name": path.get_file(), "size": f.get_length()})
	return out


func revoke(code: String) -> void:
	var inv := Invite.decode(code)
	if inv.has("why"):
		return
	_m.lock()
	_tokens.erase(Keys.sha256(inv.token).hex_encode())
	_write("tokens.json", _tokens)
	_m.unlock()


func token_open(code: String) -> bool:
	var inv := Invite.decode(code)
	if inv.has("why"):
		return false
	_m.lock()
	var open := _tokens.has(Keys.sha256(inv.token).hex_encode())
	_m.unlock()
	return open


func offer(peer_id: String, peer_name: String, file_name: String, size: int) -> int:
	_m.lock()
	var oid := _next_offer
	_next_offer += 1
	_offers[oid] = {"oid": oid, "peer": peer_id, "peer_name": peer_name, "name": file_name,
		"size": size, "answer": ""}
	_m.unlock()
	return oid


func offers() -> Array:
	_m.lock()
	var out: Array = []
	for oid: int in _offers:
		if str(_offers[oid].answer).is_empty():
			out.append((_offers[oid] as Dictionary).duplicate())
	_m.unlock()
	return out


func answer(oid: int, folder: String) -> void:
	_m.lock()
	if _offers.has(oid):
		_offers[oid].answer = folder
	_m.unlock()


func decline(oid: int) -> void:
	answer(oid, "no")


func decision(oid: int) -> String:
	_m.lock()
	var d := str((_offers.get(oid, {"answer": "no"}) as Dictionary).answer)
	_m.unlock()
	return d


func withdraw(oid: int) -> void:
	_m.lock()
	_offers.erase(oid)
	_m.unlock()


func landing_for(peer_id: String, tid: String) -> String:
	_m.lock()
	var f := str(_landing.get(peer_id.left(16) + "/" + tid, ""))
	_m.unlock()
	return f


func set_landing(peer_id: String, tid: String, folder: String) -> void:
	_m.lock()
	if folder.is_empty():
		_landing.erase(peer_id.left(16) + "/" + tid)
	else:
		_landing[peer_id.left(16) + "/" + tid] = folder
	_write("landing.json", _landing)
	_m.unlock()


func too_big(size: int) -> String:
	if max_bytes > 0 and size > max_bytes:
		return "That file is %s, and the most this Purrbox accepts is %s. The limit is in Share." % [
			String.humanize_size(size), String.humanize_size(max_bytes)]
	return ""


func host_on(want_port: int = DEFAULT_PORT, bind: String = "*") -> String:
	if host.listening():
		return ""
	return host.start(want_port, bind)


func stop_hosting() -> void:
	if host != null and host.listening():
		host.stop_listening()
	if not _router.is_empty():
		var u: UPNP = _router.upnp
		u.delete_port_mapping(int(_router.port), "TCP")
		_router = {}


func local_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a: String in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or _is_172(a):
			out.append(a)
	return out


func _is_172(a: String) -> bool:
	if not a.begins_with("172."):
		return false
	var second := int(a.split(".")[1])
	return second >= 16 and second <= 31


func open_router(port: int) -> Task:
	return _spawn(Task.new("router"), func(task: Task) -> void:
		task.begin(0, 0)
		var u := UPNP.new()
		if u.discover(2000, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS \
				or u.get_device_count() == 0 or u.get_gateway() == null \
				or not u.get_gateway().is_valid_gateway():
			task.fail("The router did not answer. It may not allow programs to open a port, "
				+ "so the port has to be opened by hand, or your friend hosts instead.")
			return
		var outside := u.query_external_address()
		if u.add_port_mapping(port, port, "Purrbox", "TCP", 0) != UPNP.UPNP_RESULT_SUCCESS:
			task.fail("The router answered but refused to open port %d." % port)
			return
		_m.lock()
		_router = {"upnp": u, "port": port}
		_m.unlock()
		task.succeed({"outside": outside, "port": port}))


func _spawn(task: Task, work: Callable) -> Task:
	task.thread = Thread.new()
	_m.lock()
	_tasks.append(task)
	_m.unlock()
	task.thread.start(work.bind(task))
	return task


func _stream(task: Task, lid: String, who: String) -> Pipe:
	var tube := mesh.open_stream(lid)
	var deadline := Time.get_ticks_msec() + DIAL_MS
	while not tube.is_open():
		if not tube.alive() or Time.get_ticks_msec() > deadline or task.stopping():
			tube.close()
			task.fail("Could not open a connection to %s. They may have just closed Purrbox." % who)
			return null
		OS.delay_msec(5)
	var pipe := Pipe.new(null, tube)
	pipe.halt = task.stopping
	return pipe


func _open(task: Task, peer_id: String) -> Pipe:
	_m.lock()
	var p: Dictionary = _peers.get(peer_id, {}).duplicate()
	_m.unlock()
	if p.is_empty():
		task.fail("That friend is not paired with this Purrbox.")
		return null
	var who := str(p.get("name", "your friend"))
	var lid := mesh.link_for(peer_id) if mesh != null else ""
	if not lid.is_empty() and not str(p.get("fp16", "")).is_empty():
		var rtc := _stream(task, lid, who)
		if rtc == null:
			return null
		var hi := Link.client_hello(rtc, key, pub_pem, id, name, str(p.fp16), peer_id, "")
		if hi.has("why"):
			rtc.close()
			task.fail(str(hi.why))
			return null
		return rtc
	if not p.has("cert"):
		task.fail("You are not connected to %s right now. Make a code and swap it with them to reconnect." % who)
		return null
	var d := Link.dial(str(p.host), int(p.port), str(p.cert), task.stopping)
	if d.has("why"):
		task.fail(str(d.why))
		return null
	var pipe: Pipe = d.pipe
	var hello := Link.client_hello(pipe, key, pub_pem, id, name, Link.binding(str(p.cert)), peer_id, "")
	if hello.has("why"):
		pipe.close()
		task.fail(str(hello.why))
		return null
	return pipe


func join(code: String) -> Task:
	return _spawn(Task.new("join"), func(task: Task) -> void:
		task.begin(0, 0)
		var inv := Invite.decode(code)
		if inv.has("why"):
			task.fail(str(inv.why))
			return
		var c := Link.fetch_cert(inv.host, inv.port, inv.fp, task.stopping)
		if c.has("why"):
			task.fail(str(c.why))
			return
		var d := Link.dial(inv.host, inv.port, c.cert, task.stopping)
		if d.has("why"):
			task.fail(str(d.why))
			return
		var pipe: Pipe = d.pipe
		var hello := Link.client_hello(pipe, key, pub_pem, id, name, Link.binding(c.cert), "",
			(inv.token as PackedByteArray).hex_encode())
		if hello.has("why"):
			pipe.close()
			task.fail(str(hello.why))
			return
		pipe.send({"t": "bye"})
		pipe.close()
		_remember(hello.id, {"name": hello.name, "their_name": hello.name, "pub": hello.pub,
			"cert": c.cert, "host": inv.host, "port": inv.port})
		task.succeed({"peer": hello.id, "name": hello.name}))


func _new_token() -> String:
	var token := Crypto.new().generate_random_bytes(Invite.TOKEN_BYTES)
	_m.lock()
	_tokens[Keys.sha256(token).hex_encode()] = int(Time.get_unix_time_from_system()) + INVITE_HOURS * 3600
	_write("tokens.json", _tokens)
	_m.unlock()
	return token.hex_encode()


func _gathered(task: Task, lid: String) -> Dictionary:
	var s := mesh.wait_for(lid, ["waiting", "ready", "connected"], 20000, task.stopping)
	var info := mesh.info(lid)
	if s != "waiting" and s != "ready":
		task.fail(str(info.get("why", "")) if not str(info.get("why", "")).is_empty()
			else "Purrbox could not work out how to be reached from outside.")
		return {}
	return info


func make_code() -> Task:
	return _spawn(Task.new("code"), func(task: Task) -> void:
		task.begin(0, 0)
		if mesh == null:
			task.fail("Sharing is not ready yet.")
			return
		var lid := mesh.offer()
		var info := _gathered(task, lid)
		if info.is_empty():
			return
		var code := Invite.encode_rtc({"k": "o", "lid": lid, "fp": fp16(), "tk": _new_token(),
			"d": info.desc, "c": info.cands})
		task.succeed({"code": code, "lid": lid}))


func use_code(code: String) -> Task:
	return _spawn(Task.new("join"), func(task: Task) -> void:
		task.begin(0, 0)
		if mesh == null:
			task.fail("Sharing is not ready yet.")
			return
		var d := Invite.decode_rtc(code)
		if d.has("why"):
			task.fail(str(d.why))
			return
		if str(d.fp) == fp16():
			task.fail("That is your own code. Send it to your friend, and paste the code they send back.")
			return
		if d.k == "o":
			_answer_code(task, d)
		else:
			_finish_code(task, d))


func _answer_code(task: Task, d: Dictionary) -> void:
	var lid := mesh.answer(d.d, d.c)
	mesh.set_info(lid, "their_fp", str(d.fp))
	var info := _gathered(task, lid)
	if info.is_empty():
		return
	task.put_extra("reply", Invite.encode_rtc({"k": "a", "lid": str(d.lid), "fp": fp16(),
		"d": info.desc, "c": info.cands}))
	task.asking()
	var s := mesh.wait_for(lid, ["connected"], Rtc.PENDING_MS, task.stopping)
	if s != "connected":
		mesh.close_link(lid)
		task.fail("They did not paste your reply code in time, or your two networks could not "
			+ "reach each other. Make a new code and try again." if s != "stopped" else "Stopped.")
		return
	var pipe := _stream(task, lid, "your friend")
	if pipe == null:
		return
	var hello := Link.client_hello(pipe, key, pub_pem, id, name, str(d.fp), "", str(d.tk))
	if hello.has("why"):
		pipe.close()
		mesh.close_link(lid)
		task.fail(str(hello.why))
		return
	pipe.send({"t": "bye"})
	pipe.close()
	mesh.set_info(lid, "peer", hello.id)
	_remember(hello.id, {"name": hello.name, "their_name": hello.name, "pub": hello.pub, "fp16": str(d.fp)})
	task.succeed({"peer": hello.id, "name": hello.name})


func _finish_code(task: Task, d: Dictionary) -> void:
	var lid := str(d.lid)
	var info := mesh.info(lid)
	if info.get("role", "") != "offer" or info.get("state", "") != "waiting":
		task.fail("That reply is for a code this Purrbox no longer has, or one that was already "
			+ "used. Make a new code and swap again.")
		return
	mesh.set_info(lid, "their_fp", str(d.fp))
	mesh.complete(lid, d.d, d.c)
	var s := mesh.wait_for(lid, ["connected"], 60000, task.stopping)
	if s != "connected":
		task.fail(str(mesh.info(lid).get("why", "")) if not str(mesh.info(lid).get("why", "")).is_empty()
			else "Could not reach them. Your two networks may not allow a direct connection.")
		mesh.close_link(lid)
		return
	var deadline := Time.get_ticks_msec() + 30000
	while str(mesh.info(lid).get("peer", "")).is_empty():
		if Time.get_ticks_msec() > deadline or task.stopping():
			task.fail("Connected, but their Purrbox never introduced itself. Make a new code and try again.")
			mesh.close_link(lid)
			return
		OS.delay_msec(20)
	var pid := str(mesh.info(lid).peer)
	var who := ""
	for p: Dictionary in peers():
		if p.id == pid:
			who = str(p.name)
	task.succeed({"peer": pid, "name": who})


func list(peer_id: String) -> Task:
	return _spawn(Task.new("list"), func(task: Task) -> void:
		task.begin(0, 0)
		var pipe := _open(task, peer_id)
		if pipe == null:
			return
		var files := {}
		if pipe.send({"t": "list"}):
			files = pipe.expect("files")
		if files.is_empty():
			task.fail(pipe.why)
		else:
			pipe.send({"t": "bye"})
			task.succeed({"files": files.get("files", [])})
		pipe.close())


func push(peer_id: String, path: String) -> Task:
	var task := Task.new("send")
	task.set_meta("file", path.get_file())
	return _spawn(task, func(t: Task) -> void:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			t.fail("That file could not be opened.")
			return
		var size := f.get_length()
		f.close()
		var pipe := _open(t, peer_id)
		if pipe == null:
			return
		var tid := Flow.transfer_id(id, path, size)
		var from := {}
		if pipe.send({"t": "put", "name": path.get_file(), "size": size, "tid": tid}):
			while true:
				var m := pipe.expect("")
				if m.is_empty() or str(m.get("t", "")) == "from":
					from = m
					break
				if str(m.get("t", "")) != "wait":
					pipe.why = "The other side answered out of order."
					break
				t.asking()
		if from.is_empty() or not Flow.send_file(pipe, path, size, int(from.get("at", -1)), t):
			t.fail(pipe.why)
			pipe.close()
			return
		var saved := pipe.expect("saved")
		if saved.is_empty():
			t.fail(pipe.why)
		else:
			pipe.send({"t": "bye"})
			t.succeed({"saved": saved.get("name", ""), "from": int(saved.get("from", 0)), "size": size})
		pipe.close())


func pull(peer_id: String, sid: String, folder: String = "") -> Task:
	var into := folder if not folder.is_empty() else inbox
	return _spawn(Task.new("get"), func(task: Task) -> void:
		DirAccess.make_dir_recursive_absolute(into)
		var pipe := _open(task, peer_id)
		if pipe == null:
			return
		var meta := {}
		if pipe.send({"t": "get", "sid": sid}):
			meta = pipe.expect("meta")
		var size := int(meta.get("size", -1))
		var tid := str(meta.get("tid", ""))
		if meta.is_empty() or size < 0 or not Flow.valid_tid(tid):
			task.fail(pipe.why if not pipe.why.is_empty() else "The other side sent a file offer that made no sense.")
			pipe.close()
			return
		task.set_meta("file", str(meta.get("name", "")))
		task.set_meta("folder", into)
		var big := too_big(size)
		if not big.is_empty():
			pipe.refuse("The other side will not accept a file that big.")
			pipe.close()
			task.fail(big)
			return
		var at := Flow.resume_point(into, peer_id, tid, size)
		var room := Flow.room_for(into, size - at)
		if not room.is_empty():
			pipe.refuse("The other side has no room for this file.")
			pipe.close()
			task.fail(room)
			return
		if not pipe.send({"t": "from", "at": at}):
			task.fail(pipe.why)
			pipe.close()
			return
		var r := Flow.receive_file(pipe, into, peer_id, tid, str(meta.get("name", "")), size, at, task)
		if r.has("why"):
			task.fail(str(r.why))
		else:
			pipe.send({"t": "bye"})
			task.succeed({"saved": r.saved, "from": r.from, "size": size, "folder": into,
				"archive": Archive.inspect(into.path_join(str(r.saved)))})
		pipe.close())
