extends RefCounted

const Tube := preload("res://Core/Wire/tube.gd")
const Keys := preload("res://Core/Wire/keys.gd")

const STUN := ["stun:stun.l.google.com:19302", "stun:stun.cloudflare.com:3478"]
const GATHER_MS := 8000
const PENDING_MS := 900000
const DROPPED_MS := 20000
const FORGET_MS := 600000
const IN_FLIGHT := 4194304
const ADDON := "res://Addons/webrtc_native/webrtc_native.gdextension"
const LIB_CLASS := "WebRTCLibPeerConnection"

var stun: Array = STUN.duplicate()
var on_stream: Callable = Callable()

var _m := Mutex.new()
var _cmds: Array = []
var _links: Dictionary = {}
var _thread: Thread
var _run := false
var _available := true


static func _ensure_lib() -> bool:
	if ClassDB.class_exists(LIB_CLASS):
		return true
	if FileAccess.file_exists(ADDON) and not GDExtensionManager.is_extension_loaded(ADDON):
		GDExtensionManager.load_extension(ADDON)
	return ClassDB.class_exists(LIB_CLASS)


static func _make_pc() -> WebRTCPeerConnection:
	return ClassDB.instantiate(LIB_CLASS) as WebRTCPeerConnection


func start() -> String:
	var probe: WebRTCPeerConnection = _make_pc() if _ensure_lib() else null
	if probe == null or probe.initialize({}) != OK:
		_available = false
		return ("Purrbox's connection add-on is missing, so it cannot reach friends. Run Update.bat, "
			+ "which puts it back.")
	probe.close()
	_m.lock()
	_run = true
	_m.unlock()
	_thread = Thread.new()
	_thread.start(_loop)
	return ""


func available() -> bool:
	return _available and _thread != null


func stop() -> void:
	_m.lock()
	_run = false
	_m.unlock()
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


func _running() -> bool:
	_m.lock()
	var r := _run
	_m.unlock()
	return r


func offer() -> String:
	var lid := _reserve("offer")
	_push(["offer", lid])
	return lid


func answer(desc: Dictionary, cands: Array) -> String:
	var lid := _reserve("answer")
	_push(["answer", lid, desc, cands])
	return lid


func _reserve(role: String) -> String:
	var lid := Keys.random_hex(4)
	_m.lock()
	_links[lid] = {"lid": lid, "role": role, "state": "starting", "desc": {}, "cands": [],
		"gathered": false, "peer": "", "their_fp": "", "made": Time.get_ticks_msec(),
		"streams": [], "why": "", "dropped": 0, "pc": null}
	_m.unlock()
	return lid


func complete(lid: String, desc: Dictionary, cands: Array) -> void:
	_push(["complete", lid, desc, cands])


func open_stream(lid: String) -> Tube:
	var t := Tube.new()
	_push(["open", lid, t])
	return t


func close_link(lid: String) -> void:
	_push(["close", lid])


func info(lid: String) -> Dictionary:
	_m.lock()
	var rec: Dictionary = _links.get(lid, {})
	var out := {}
	for k: String in ["lid", "role", "state", "desc", "cands", "gathered", "peer", "their_fp", "made", "why"]:
		if rec.has(k):
			out[k] = rec[k] if not (rec[k] is Array or rec[k] is Dictionary) else rec[k].duplicate(true)
	_m.unlock()
	return out


func set_info(lid: String, key: String, value: Variant) -> void:
	_m.lock()
	if _links.has(lid):
		_links[lid][key] = value
	_m.unlock()


func link_for(peer_id: String) -> String:
	_m.lock()
	var found := ""
	for lid: String in _links:
		var rec: Dictionary = _links[lid]
		if rec.get("peer", "") == peer_id and rec.get("state", "") == "connected":
			found = lid
			break
	_m.unlock()
	return found


func wait_for(lid: String, states: Array, ms: int, halt: Callable) -> String:
	var deadline := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < deadline:
		var s := str(info(lid).get("state", "gone"))
		if s in states or s == "failed" or s == "closed" or s == "gone":
			return s
		if halt.is_valid() and bool(halt.call()):
			return "stopped"
		OS.delay_msec(20)
	return "timeout"


func _push(cmd: Array) -> void:
	_m.lock()
	_cmds.append(cmd)
	_m.unlock()


func _put(rec: Dictionary, key: String, value: Variant) -> void:
	_m.lock()
	rec[key] = value
	_m.unlock()


func _loop() -> void:
	while _running():
		_m.lock()
		var cmds := _cmds.duplicate()
		_cmds.clear()
		_m.unlock()
		for c: Array in cmds:
			_do(c)
		var busy := false
		for lid: String in _links.keys():
			busy = _tick(_links[lid]) or busy
		if not busy:
			OS.delay_usec(1000)
	for lid: String in _links.keys():
		_shut(_links[lid], "closed")


func _new_link(lid: String) -> Dictionary:
	_m.lock()
	var rec: Dictionary = _links.get(lid, {})
	_m.unlock()
	if rec.is_empty():
		return rec
	_put(rec, "state", "gathering")
	var pc := _make_pc()
	var servers: Array = []
	for url: String in stun:
		servers.append({"urls": [url]})
	if pc.initialize({"iceServers": servers}) != OK:
		rec.state = "failed"
		rec.why = "The connection could not be set up on this computer."
	rec.pc = pc
	pc.session_description_created.connect(func(t: String, s: String) -> void:
		var p: WebRTCPeerConnection = rec.get("pc")
		if p != null:
			p.set_local_description(t, s)
		_put(rec, "desc", {"t": t, "s": s}))
	pc.ice_candidate_created.connect(func(media: String, index: int, cand: String) -> void:
		_m.lock()
		(rec.cands as Array).append([media, index, cand])
		_m.unlock())
	pc.data_channel_received.connect(func(ch: WebRTCDataChannel) -> void: _incoming(rec, ch))
	return rec


func _do(c: Array) -> void:
	var what: String = c[0]
	var lid: String = c[1]
	if what == "offer":
		var rec := _new_link(lid)
		if not rec.is_empty() and rec.state != "failed":
			rec.keep = (rec.pc as WebRTCPeerConnection).create_data_channel("keep", {"ordered": true})
			(rec.pc as WebRTCPeerConnection).create_offer()
	elif what == "answer":
		var rec := _new_link(lid)
		if not rec.is_empty() and rec.state != "failed":
			var pc: WebRTCPeerConnection = rec.pc
			var desc: Dictionary = c[2]
			pc.set_remote_description(str(desc.get("t", "")), str(desc.get("s", "")))
			for cand: Array in c[3]:
				pc.add_ice_candidate(str(cand[0]), int(cand[1]), str(cand[2]))
	elif what == "complete":
		var rec: Dictionary = _links.get(lid, {})
		if rec.is_empty() or rec.get("pc") == null:
			return
		var pc: WebRTCPeerConnection = rec.pc
		var desc: Dictionary = c[2]
		pc.set_remote_description(str(desc.get("t", "")), str(desc.get("s", "")))
		for cand: Array in c[3]:
			pc.add_ice_candidate(str(cand[0]), int(cand[1]), str(cand[2]))
		_put(rec, "state", "connecting")
	elif what == "open":
		var tube: Tube = c[2]
		var rec: Dictionary = _links.get(lid, {})
		if rec.is_empty() or rec.get("state") != "connected":
			tube.mark_closed()
			return
		var ch := (rec.pc as WebRTCPeerConnection).create_data_channel("s", {"ordered": true})
		if ch == null:
			tube.mark_closed()
			return
		(rec.streams as Array).append([ch, tube])
	elif what == "close":
		var rec: Dictionary = _links.get(lid, {})
		if not rec.is_empty():
			_shut(rec, "closed")


func _incoming(rec: Dictionary, ch: WebRTCDataChannel) -> void:
	if ch.get_label() == "keep":
		rec.keep = ch
		return
	var tube := Tube.new()
	(rec.streams as Array).append([ch, tube])
	if on_stream.is_valid():
		on_stream.call(str(rec.lid), tube)
	else:
		tube.mark_closed()


func _tick(rec: Dictionary) -> bool:
	var pc: WebRTCPeerConnection = rec.get("pc")
	var now := Time.get_ticks_msec()
	if pc == null:
		if rec.state != "starting" and now - int(rec.made) > FORGET_MS:
			_m.lock()
			_links.erase(rec.lid)
			_m.unlock()
		return false
	pc.poll()
	var state: String = rec.state
	if state == "gathering" and not (rec.desc as Dictionary).is_empty():
		var done := pc.get_gathering_state() == WebRTCPeerConnection.GATHERING_STATE_COMPLETE
		if done or now - int(rec.made) > GATHER_MS:
			_m.lock()
			rec.gathered = true
			rec.state = "waiting" if rec.role == "offer" else "ready"
			_m.unlock()
	var conn := pc.get_connection_state()
	if conn == WebRTCPeerConnection.STATE_CONNECTED:
		if rec.state != "connected":
			_put(rec, "state", "connected")
		rec.dropped = 0
	elif conn == WebRTCPeerConnection.STATE_FAILED:
		_put(rec, "why", "Your two networks could not reach each other directly.")
		_shut(rec, "failed")
		return false
	elif conn == WebRTCPeerConnection.STATE_CLOSED and rec.state == "connected":
		_shut(rec, "closed")
		return false
	elif conn == WebRTCPeerConnection.STATE_DISCONNECTED and rec.state == "connected":
		if int(rec.dropped) == 0:
			rec.dropped = now
		elif now - int(rec.dropped) > DROPPED_MS:
			_shut(rec, "closed")
			return false
	if (rec.state == "waiting" or rec.state == "ready") and now - int(rec.made) > PENDING_MS:
		_put(rec, "why", "Nobody used that code in time.")
		_shut(rec, "closed")
		return false
	return _move(rec)


func _move(rec: Dictionary) -> bool:
	var busy := false
	var keep: Array = []
	for pair: Array in rec.streams:
		var ch: WebRTCDataChannel = pair[0]
		var tube: Tube = pair[1]
		ch.poll()
		var rs := ch.get_ready_state()
		if rs == WebRTCDataChannel.STATE_OPEN:
			tube.set_open()
			while ch.get_buffered_amount() < IN_FLIGHT:
				var pkt := tube.take_out()
				if pkt.is_empty():
					break
				ch.put_packet(pkt)
				busy = true
			while not tube.in_full() and ch.get_available_packet_count() > 0:
				tube.push_in(ch.get_packet())
				busy = true
			if tube.closing() and tube.out_empty() and ch.get_buffered_amount() == 0:
				ch.close()
				tube.mark_closed()
				continue
			keep.append(pair)
		elif rs == WebRTCDataChannel.STATE_CONNECTING:
			if tube.closing():
				ch.close()
				tube.mark_closed()
				continue
			keep.append(pair)
		else:
			while ch.get_available_packet_count() > 0:
				tube.push_in(ch.get_packet())
			tube.mark_closed()
	rec.streams = keep
	return busy


func _shut(rec: Dictionary, state: String) -> void:
	for pair: Array in rec.get("streams", []):
		(pair[1] as Tube).mark_closed()
		(pair[0] as WebRTCDataChannel).close()
	rec.streams = []
	var keep: WebRTCDataChannel = rec.get("keep")
	if keep != null:
		keep.close()
	rec.keep = null
	var pc: WebRTCPeerConnection = rec.get("pc")
	if pc != null:
		pc.close()
	_m.lock()
	rec.pc = null
	rec.state = state
	rec.made = Time.get_ticks_msec()
	_m.unlock()
