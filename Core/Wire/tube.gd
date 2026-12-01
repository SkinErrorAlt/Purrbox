extends RefCounted

const MAX_OUT := 4194304
const MAX_IN := 8388608
const PACKET := 65536

var _m := Mutex.new()
var _in: Array[PackedByteArray] = []
var _in_off := 0
var _in_size := 0
var _out: Array[PackedByteArray] = []
var _out_size := 0
var _open := false
var _closed := false
var _closing := false


func put_partial_data(data: PackedByteArray) -> Array:
	_m.lock()
	if _closed or _closing:
		_m.unlock()
		return [ERR_CONNECTION_ERROR, 0]
	var room := MAX_OUT - _out_size
	if room <= 0 or data.is_empty():
		_m.unlock()
		return [OK, 0]
	var n := mini(room, data.size())
	_out.append(data if n == data.size() else data.slice(0, n))
	_out_size += n
	_m.unlock()
	return [OK, n]


func get_partial_data(want: int) -> Array:
	_m.lock()
	if _in_size == 0:
		var closed := _closed
		_m.unlock()
		return [ERR_CONNECTION_ERROR if closed else OK, PackedByteArray()]
	var out := PackedByteArray()
	while out.size() < want and not _in.is_empty():
		var head: PackedByteArray = _in[0]
		var left := head.size() - _in_off
		var take := mini(left, want - out.size())
		out.append_array(head.slice(_in_off, _in_off + take))
		_in_off += take
		if _in_off >= head.size():
			_in.pop_front()
			_in_off = 0
	_in_size -= out.size()
	_m.unlock()
	return [OK, out]


func alive() -> bool:
	_m.lock()
	var a := not _closed
	_m.unlock()
	return a


func is_open() -> bool:
	_m.lock()
	var o := _open and not _closed
	_m.unlock()
	return o


func close() -> void:
	_m.lock()
	_closing = true
	_m.unlock()


func set_open() -> void:
	_m.lock()
	_open = true
	_m.unlock()


func mark_closed() -> void:
	_m.lock()
	_closed = true
	_m.unlock()


func closing() -> bool:
	_m.lock()
	var c := _closing
	_m.unlock()
	return c


func take_out() -> PackedByteArray:
	_m.lock()
	var out := PackedByteArray()
	while not _out.is_empty() and out.size() + _out[0].size() <= PACKET:
		out.append_array(_out.pop_front())
	if out.is_empty() and not _out.is_empty():
		var head: PackedByteArray = _out[0]
		out = head.slice(0, PACKET)
		_out[0] = head.slice(PACKET)
	_out_size -= out.size()
	_m.unlock()
	return out


func out_empty() -> bool:
	_m.lock()
	var e := _out_size == 0
	_m.unlock()
	return e


func push_in(bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	_m.lock()
	_in.append(bytes)
	_in_size += bytes.size()
	_m.unlock()


func in_full() -> bool:
	_m.lock()
	var f := _in_size >= MAX_IN
	_m.unlock()
	return f
