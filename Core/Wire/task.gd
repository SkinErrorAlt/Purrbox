extends RefCounted

var kind := ""
var thread: Thread
var stop_at := -1

var _m := Mutex.new()
var _state := "waiting"
var _done := 0
var _total := 0
var _from := 0
var _why := ""
var _stop := false
var _result: Dictionary = {}
var _extra: Dictionary = {}


func _init(k: String = "") -> void:
	kind = k


func begin(total: int, from: int) -> void:
	_m.lock()
	_state = "running"
	_total = total
	_from = from
	_done = from
	_m.unlock()


func put_extra(key: String, value: Variant) -> void:
	_m.lock()
	_extra[key] = value
	_m.unlock()


func extra() -> Dictionary:
	_m.lock()
	var e := _extra.duplicate()
	_m.unlock()
	return e


func asking() -> void:
	_m.lock()
	if _state == "waiting":
		_state = "asking"
	_m.unlock()


func advance(done: int) -> void:
	_m.lock()
	_done = done
	if stop_at >= 0 and done >= stop_at:
		_stop = true
	_m.unlock()


func succeed(result: Dictionary = {}) -> void:
	_m.lock()
	_result = result
	_state = "done"
	_m.unlock()


func fail(why: String) -> void:
	_m.lock()
	_why = why
	_state = "stopped" if _stop else "failed"
	_m.unlock()


func stop() -> void:
	_m.lock()
	_stop = true
	_m.unlock()


func stopping() -> bool:
	_m.lock()
	var s := _stop
	_m.unlock()
	return s


func finished() -> bool:
	_m.lock()
	var s := _state
	_m.unlock()
	return s == "done" or s == "failed" or s == "stopped"


func ok() -> bool:
	return state() == "done"


func state() -> String:
	_m.lock()
	var s := _state
	_m.unlock()
	return s


func why() -> String:
	_m.lock()
	var s := _why
	_m.unlock()
	return s


func result() -> Dictionary:
	_m.lock()
	var r := _result.duplicate()
	_m.unlock()
	return r


func progress() -> Dictionary:
	_m.lock()
	var p := {"state": _state, "done": _done, "total": _total, "from": _from, "why": _why}
	_m.unlock()
	return p


func reap() -> bool:
	if thread != null and finished() and not thread.is_alive():
		thread.wait_to_finish()
		thread = null
	return thread == null
