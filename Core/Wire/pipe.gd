extends RefCounted

const CONTROL := 1
const DATA := 2
const MAX_CONTROL := 65536
const MAX_DATA := 1048576
const PIECE := 8192

var tcp: StreamPeerTCP
var io
var why := ""
var timeout_ms := 30000
var halt: Callable = Callable()


func _init(t: StreamPeerTCP, over: Variant = null) -> void:
	tcp = t
	io = over if over != null else t


func _fail(text: String) -> bool:
	if why.is_empty():
		why = text
	return false


func halted() -> bool:
	return halt.is_valid() and bool(halt.call())


func alive() -> bool:
	if tcp == null:
		return io.alive()
	tcp.poll()
	if tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	if io is StreamPeerTLS:
		return (io as StreamPeerTLS).get_status() == StreamPeerTLS.STATUS_CONNECTED
	return true


func put(bytes: PackedByteArray) -> bool:
	var off := 0
	var deadline := Time.get_ticks_msec() + timeout_ms
	while off < bytes.size():
		var piece := bytes.slice(off, mini(off + PIECE, bytes.size()))
		var r: Array = io.put_partial_data(piece)
		if int(r[0]) != OK:
			return _fail("The connection closed while sending.")
		var n: int = r[1]
		if n > 0:
			off += n
			deadline = Time.get_ticks_msec() + timeout_ms
			continue
		if halted():
			return _fail("Stopped.")
		if Time.get_ticks_msec() > deadline:
			return _fail("The other side stopped answering.")
		if not alive():
			return _fail("The connection closed while sending.")
		OS.delay_usec(500)
	return true


func take(n: int) -> PackedByteArray:
	var out := PackedByteArray()
	var deadline := Time.get_ticks_msec() + timeout_ms
	while out.size() < n:
		var r: Array = io.get_partial_data(n - out.size())
		if int(r[0]) != OK:
			_fail("The connection closed.")
			return PackedByteArray()
		var got: PackedByteArray = r[1]
		if got.size() > 0:
			out.append_array(got)
			deadline = Time.get_ticks_msec() + timeout_ms
			continue
		if halted():
			_fail("Stopped.")
			return PackedByteArray()
		if Time.get_ticks_msec() > deadline:
			_fail("The other side stopped answering.")
			return PackedByteArray()
		if not alive():
			_fail("The connection closed.")
			return PackedByteArray()
		OS.delay_usec(500)
	return out


func _frame(kind: int, body: PackedByteArray) -> bool:
	var head := PackedByteArray()
	head.resize(5)
	head[0] = kind
	head.encode_u32(1, body.size())
	if kind == CONTROL:
		head.append_array(body)
		return put(head)
	return put(head) and put(body)


func send(msg: Dictionary) -> bool:
	return _frame(CONTROL, JSON.stringify(msg).to_utf8_buffer())


func send_data(bytes: PackedByteArray) -> bool:
	return _frame(DATA, bytes)


func refuse(text: String) -> void:
	send({"t": "err", "why": text})


func next() -> Dictionary:
	var head := take(5)
	if head.size() < 5:
		return {}
	var kind: int = head[0]
	var n := head.decode_u32(1)
	if kind == CONTROL:
		if n > MAX_CONTROL:
			_fail("The other side sent a message far larger than any Purrbox sends.")
			return {}
		var body := take(n)
		if body.size() < n:
			return {}
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if not parsed is Dictionary:
			_fail("The other side sent something that is not a Purrbox message.")
			return {}
		return {"kind": CONTROL, "msg": parsed}
	if kind == DATA:
		if n == 0 or n > MAX_DATA:
			_fail("The other side sent a piece of file of an impossible size.")
			return {}
		var data := take(n)
		if data.size() < n:
			return {}
		return {"kind": DATA, "data": data}
	_fail("The other side sent something that is not a Purrbox message.")
	return {}


func expect(t: String) -> Dictionary:
	var f := next()
	if f.is_empty():
		return {}
	if int(f.kind) != CONTROL:
		_fail("The other side sent file data when a message was expected.")
		return {}
	var m: Dictionary = f.msg
	var got := str(m.get("t", ""))
	if got == "err":
		_fail(str(m.get("why", "The other side refused.")))
		return {}
	if not t.is_empty() and got != t:
		_fail("The other side answered out of order.")
		return {}
	return m


func close() -> void:
	if tcp == null:
		io.close()
		return
	if io is StreamPeerTLS:
		(io as StreamPeerTLS).disconnect_from_stream()
	tcp.disconnect_from_host()
