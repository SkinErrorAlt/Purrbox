extends "res://Tests/test_case.gd"

const P := "test.cfg."


func teardown() -> void:
	for k: String in Cfg.keys_under(P):
		Cfg.erase(k)


func test_set_and_get() -> void:
	Cfg.set_value(P + "a", 42)
	eq(Cfg.get_value(P + "a"), 42, "value comes back")


func test_missing_returns_fallback() -> void:
	eq(Cfg.get_value(P + "nope", "fallback"), "fallback", "fallback used")
	eq(Cfg.get_value(P + "nope"), null, "null when no fallback given")


func test_has_and_erase() -> void:
	Cfg.set_value(P + "b", true)
	ok(Cfg.has(P + "b"), "has after set")
	Cfg.erase(P + "b")
	no(Cfg.has(P + "b"), "gone after erase")


func test_keys_under() -> void:
	Cfg.set_value(P + "x.1", 1)
	Cfg.set_value(P + "x.2", 2)
	Cfg.set_value("other.thing", 3)
	var keys := Cfg.keys_under(P + "x.")
	eq(keys.size(), 2, "only the prefixed keys")
	has(keys, P + "x.1", "first key present")
	has(keys, P + "x.2", "second key present")
	Cfg.erase("other.thing")


func test_change_emits_once() -> void:
	var seen: Array = []
	var cb := func(k: String, v: Variant) -> void:
		if k.begins_with(P):
			seen.append([k, v])
	Bus.setting_changed.connect(cb)
	Cfg.set_value(P + "c", 1)
	Cfg.set_value(P + "c", 1)
	Cfg.set_value(P + "c", 2)
	Bus.setting_changed.disconnect(cb)
	eq(seen.size(), 2, "same value twice does not emit twice")
	eq(seen[1][1], 2, "last emit carries the new value")


func test_erase_emits_null() -> void:
	Cfg.set_value(P + "d", 9)
	var got: Array = []
	var cb := func(k: String, v: Variant) -> void:
		if k == P + "d":
			got.append(v)
	Bus.setting_changed.connect(cb)
	Cfg.erase(P + "d")
	Cfg.erase(P + "d")
	Bus.setting_changed.disconnect(cb)
	eq(got.size(), 1, "erasing a missing key does not emit")
	eq(got[0], null, "erase emits null")


func test_types_survive() -> void:
	Cfg.set_value(P + "s", "text")
	Cfg.set_value(P + "i", 7)
	Cfg.set_value(P + "f", 1.5)
	Cfg.set_value(P + "bo", false)
	Cfg.set_value(P + "arr", [1, 2, 3])
	Cfg.set_value(P + "dic", {"k": "v"})
	eq(Cfg.get_value(P + "s"), "text", "string")
	eq(Cfg.get_value(P + "i"), 7, "int")
	eq(Cfg.get_value(P + "f"), 1.5, "float")
	eq(Cfg.get_value(P + "bo"), false, "bool")
	eq(Cfg.get_value(P + "arr"), [1, 2, 3], "array")
	eq(Cfg.get_value(P + "dic"), {"k": "v"}, "dictionary")
