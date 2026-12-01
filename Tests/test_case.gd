extends RefCounted

var name := ""
var tree: SceneTree
var failures: PackedStringArray = PackedStringArray()
var checks := 0
var _current := ""


func setup() -> void:
	pass


func teardown() -> void:
	pass


func begin(method: String) -> void:
	_current = method


func _bad(msg: String) -> void:
	failures.append(_current + ": " + msg)


func ok(cond: bool, msg: String) -> bool:
	checks += 1
	if not cond:
		_bad(msg)
	return cond


func no(cond: bool, msg: String) -> bool:
	return ok(not cond, msg)


func eq(a: Variant, b: Variant, msg: String) -> bool:
	checks += 1
	if a != b:
		_bad(msg + "  expected " + str(b) + ", got " + str(a))
		return false
	return true


func ne(a: Variant, b: Variant, msg: String) -> bool:
	checks += 1
	if a == b:
		_bad(msg + "  did not expect " + str(b))
		return false
	return true


func gt(a: float, b: float, msg: String) -> bool:
	checks += 1
	if a <= b:
		_bad(msg + "  expected more than " + str(b) + ", got " + str(a))
		return false
	return true


func lte(a: float, b: float, msg: String) -> bool:
	checks += 1
	if a > b:
		_bad(msg + "  expected at most " + str(b) + ", got " + str(a))
		return false
	return true


func has(where: Variant, what: Variant, msg: String) -> bool:
	checks += 1
	var found := false
	if where is Dictionary:
		found = (where as Dictionary).has(what)
	elif where is Array or where is PackedStringArray:
		found = what in where
	elif where is String:
		found = (where as String).contains(str(what))
	if not found:
		_bad(msg + "  " + str(what) + " not found in " + str(where))
	return found


func lacks(where: Variant, what: Variant, msg: String) -> bool:
	checks += 1
	var found := false
	if where is Dictionary:
		found = (where as Dictionary).has(what)
	elif where is Array or where is PackedStringArray:
		found = what in where
	elif where is String:
		found = (where as String).contains(str(what))
	if found:
		_bad(msg + "  " + str(what) + " should not be in " + str(where))
	return not found


func fail(msg: String) -> void:
	checks += 1
	_bad(msg)


func frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func wait_until(cond: Callable, max_frames: int = 300) -> bool:
	for i in max_frames:
		if bool(cond.call()):
			return true
		await tree.process_frame
	return false


func wait_ms(cond: Callable, max_ms: int) -> bool:
	var deadline := Time.get_ticks_msec() + max_ms
	while Time.get_ticks_msec() < deadline:
		if bool(cond.call()):
			return true
		await tree.process_frame
	return bool(cond.call())
