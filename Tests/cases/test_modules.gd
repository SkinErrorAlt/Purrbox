extends "res://Tests/test_case.gd"

const PurrModuleScript := preload("res://Core/purr_module.gd")

var _was_enabled := {}


func setup() -> void:
	for id: String in Modules.ids():
		_was_enabled[id] = Modules.is_enabled(id)


func teardown() -> void:
	for id: String in _was_enabled.keys():
		Modules.set_enabled(id, _was_enabled[id])


func test_alpha_and_beta_registered() -> void:
	has(Modules.ids(), "alpha", "alpha found by the registry")
	has(Modules.ids(), "beta", "beta found by the registry")


func test_nothing_broken() -> void:
	eq(Modules.broken(), {}, "no module was rejected")


func test_manifest_readable() -> void:
	var m := Modules.manifest("alpha")
	ok(m != null, "alpha has a manifest")
	if m != null:
		eq(m.label, "Alpha", "label right")
		eq(m.id, "alpha", "id right")


func test_unknown_module_is_null_not_a_crash() -> void:
	eq(Modules.manifest("nope"), null, "unknown manifest is null")
	eq(Modules.get_module("nope"), null, "unknown module is null")
	no(Modules.has("nope"), "has says no")
	no(Modules.is_enabled("nope"), "an unknown module is not enabled")


func test_get_module_returns_a_purr_module() -> void:
	var mod := Modules.get_module("alpha")
	ok(mod != null, "alpha loads")
	if mod != null:
		ok(mod is PurrModuleScript, "and it is a PurrModule")
		ok(mod.manifest != null, "its manifest was attached")


func test_module_is_cached() -> void:
	var a := Modules.get_module("alpha")
	var b := Modules.get_module("alpha")
	eq(a, b, "loading twice returns the same instance")
	ok(Modules.is_loaded("alpha"), "and it is marked loaded")


func test_disable_and_enable() -> void:
	Modules.set_enabled("beta", false)
	no(Modules.is_enabled("beta"), "beta is off")
	lacks(Modules.enabled_ids(), "beta", "beta is not in enabled_ids")
	eq(Modules.get_module("beta"), null, "a disabled module will not load")
	has(Modules.ids(), "beta", "but it is still registered")

	Modules.set_enabled("beta", true)
	ok(Modules.is_enabled("beta"), "beta is back on")
	has(Modules.enabled_ids(), "beta", "and back in enabled_ids")
	ok(Modules.get_module("beta") != null, "and loads again")


func test_disable_emits() -> void:
	var seen := []
	var off := func(id: String) -> void: seen.append(["off", id])
	var on := func(id: String) -> void: seen.append(["on", id])
	Bus.module_disabled.connect(off)
	Bus.module_enabled.connect(on)
	Modules.set_enabled("beta", false)
	Modules.set_enabled("beta", false)
	Modules.set_enabled("beta", true)
	Bus.module_disabled.disconnect(off)
	Bus.module_enabled.disconnect(on)
	eq(seen.size(), 2, "disabling twice only emits once")
	eq(seen[0][0], "off", "first was the disable")
	eq(seen[1][0], "on", "second was the enable")


func test_setting_falls_back_to_default() -> void:
	Cfg.erase("module.alpha.set.greeting")
	eq(Modules.setting("alpha", "greeting"), "Alpha", "default used when nothing saved")


func test_setting_saved_and_read() -> void:
	Modules.set_setting("alpha", "greeting", "Hello")
	eq(Modules.setting("alpha", "greeting"), "Hello", "saved answer read back")
	Cfg.erase("module.alpha.set.greeting")


func test_saved_answer_no_longer_offered_is_ignored() -> void:
	Cfg.set_value("module.alpha.set.greeting", "Something The Manifest Never Offered")
	eq(Modules.setting("alpha", "greeting"), "Alpha",
		"an answer the manifest does not offer falls back to the default")
	Cfg.erase("module.alpha.set.greeting")


func test_unknown_setting_is_not_written() -> void:
	Modules.set_setting("alpha", "no_such_setting", "x")
	no(Cfg.has("module.alpha.set.no_such_setting"), "a setting the manifest lacks is refused")


func test_setting_on_unknown_module_is_safe() -> void:
	eq(Modules.setting("nope", "greeting"), null, "no module, no setting")
	Modules.set_setting("nope", "greeting", "x")
	ok(true, "writing to an unknown module does not crash")


func test_subs_of() -> void:
	eq(Modules.subs_of("alpha").size(), 0, "alpha hosts nothing")
	eq(Modules.subs_of("nope").size(), 0, "an unknown host has no subs")


func test_module_screens() -> void:
	var mod := Modules.get_module("alpha")
	ok(mod != null, "alpha loads")
	if mod != null:
		has(mod.screens(), "main", "alpha has a main screen")


func test_build_screen_returns_a_control() -> void:
	var mod := Modules.get_module("alpha")
	if mod == null:
		fail("alpha did not load")
		return
	var c := mod.build_screen("main")
	ok(c != null, "a screen was built")
	ok(c is Control, "and it is a Control")
	if c != null:
		c.free()


func test_build_screen_needs_no_data() -> void:
	var mod := Modules.get_module("alpha")
	if mod == null:
		fail("alpha did not load")
		return
	var c := mod.build_screen("main")
	ok(c != null, "a screen builds with nothing loaded and no frames passed")
	if c != null:
		c.free()
