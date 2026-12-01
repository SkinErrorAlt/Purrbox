extends Node

const CASES := "res://Tests/cases"

var _total := 0
var _checks := 0
var _failures: PackedStringArray = PackedStringArray()
var _files := 0
var _expected := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame

	print("")
	print("Purrbox tests")
	print("")

	var names := _find()
	if names.is_empty():
		print("no test files found in ", CASES)
		get_tree().quit(1)
		return

	_expected = names.size()
	for path: String in names:
		await _run_file(path)

	if _files != _expected:
		_failures.append("only %d of %d test files reported, so something died mid run"
			% [_files, _expected])

	print("")
	print("%d checks in %d tests across %d of %d files" % [_checks, _total, _files, _expected])
	if _failures.is_empty():
		print("")
		print("ALL TESTS PASSED")
		print("")
		get_tree().quit(0)
	else:
		print("")
		for f: String in _failures:
			print("  FAIL  ", f)
		print("")
		print("%d FAILED" % _failures.size())
		print("")
		get_tree().quit(1)


func _find() -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(CASES)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(CASES.path_join(f))
	out.sort()
	return out


func _run_file(path: String) -> void:
	var label := path.get_file().trim_suffix(".gd")
	_files += 1

	var script := load(path) as GDScript
	if script == null:
		print("  ", label.rpad(22), "  COULD NOT LOAD")
		_failures.append(label + ": the file could not be loaded, so none of its tests ran")
		return
	if not script.can_instantiate():
		print("  ", label.rpad(22), "  COULD NOT INSTANTIATE")
		_failures.append(label + ": the script failed to compile, so none of its tests ran")
		return

	var probe: Object = script.new()
	if probe == null:
		print("  ", label.rpad(22), "  COULD NOT INSTANTIATE")
		_failures.append(label + ": the script would not instantiate, so none of its tests ran")
		return

	var methods := PackedStringArray()
	for m: Dictionary in probe.get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_") and not methods.has(n):
			methods.append(n)
	methods.sort()

	if methods.is_empty():
		print("  ", label.rpad(22), "  NO TESTS")
		_failures.append(label + ": the file has no test methods, which is never on purpose")
		return

	var line := "  " + label.rpad(22)
	var bad := 0
	for m: String in methods:
		var t: Object = script.new()
		t.set("name", m)
		t.set("tree", get_tree())
		t.call("begin", m)
		@warning_ignore("redundant_await")
		await t.call("setup")
		@warning_ignore("redundant_await")
		await t.call(m)
		@warning_ignore("redundant_await")
		await t.call("teardown")
		_total += 1
		_checks += int(t.get("checks"))
		var f: PackedStringArray = t.get("failures")
		if f.is_empty():
			line += "."
		else:
			line += "x"
			bad += f.size()
			for msg: String in f:
				_failures.append(label + " " + msg)
	print(line, "  ", methods.size(), " tests", "  " + str(bad) + " failed" if bad > 0 else "")
