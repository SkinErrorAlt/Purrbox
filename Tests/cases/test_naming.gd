extends "res://Tests/test_case.gd"

var _was := ""


func setup() -> void:
	_was = Naming.convention_id()


func teardown() -> void:
	Naming.set_convention(_was)


func test_two_conventions_ship() -> void:
	var ids := Naming.convention_ids()
	gt(float(ids.size()), 1.0, "at least two naming conventions ship")
	has(ids, "purrbox", "the Purrbox names are there")
	has(ids, "plain", "and a plain set, so the system is actually exercised")


func test_nothing_failed_to_parse() -> void:
	eq(Naming.broken(), {}, "every naming file parsed")


func test_the_default_is_the_purrbox_names() -> void:
	Naming.set_convention("purrbox")
	eq(Naming.of("module.video"), "Purrflix", "video is Purrflix out of the box")
	eq(Naming.of("module.audio"), "Purrtify", "audio is Purrtify")
	eq(Naming.of("module.editor"), "Purrmiere", "the editor is Purrmiere")
	eq(Naming.of("app.name"), "Purrbox", "and the app is Purrbox")


func test_switching_renames_everything_at_once() -> void:
	Naming.set_convention("plain")
	eq(Naming.of("module.video"), "Video", "one switch renames the video module")
	eq(Naming.of("module.audio"), "Music", "and the audio module")
	eq(Naming.of("app.name"), "Media Box", "and the app itself")
	Naming.set_convention("purrbox")
	eq(Naming.of("module.video"), "Purrflix", "and switching back puts them all back")


func test_switching_emits_once() -> void:
	Naming.set_convention("purrbox")
	var seen := [0]
	var cb := func() -> void: seen[0] += 1
	Naming.changed.connect(cb)
	Naming.set_convention("plain")
	Naming.set_convention("plain")
	Naming.changed.disconnect(cb)
	eq(seen[0], 1, "setting the same convention twice only emits once")


func test_unknown_convention_is_refused() -> void:
	Naming.set_convention("purrbox")
	no(Naming.set_convention("does_not_exist"), "an unknown convention is refused")
	eq(Naming.convention_id(), "purrbox", "and the current one is untouched")


func test_a_convention_that_names_less_still_works() -> void:
	Naming.set_convention("plain")
	no(Naming.has("module.alpha"), "plain does not name the Alpha module")
	ne(Naming.of("module.alpha", "Alpha"), "", "asking still answers")
	eq(Naming.of("module.alpha", "Alpha"), "Alpha", "and falls back to what the caller knows")
	eq(Naming.source("module.alpha"), "", "and says the convention did not supply it")


func test_an_unnamed_key_never_comes_back_empty() -> void:
	for id: String in Naming.convention_ids():
		Naming.set_convention(id)
		var got := Naming.of("module.a_module_nobody_named")
		ok(got.length() > 0, "%s answers for a key it has never heard of" % id)


func test_a_module_falls_back_to_its_manifest_label() -> void:
	Naming.set_convention("plain")
	var m := Modules.manifest("alpha")
	if m == null:
		fail("the Alpha module is missing, so this cannot be checked")
		return
	eq(Naming.module("alpha"), m.label,
		"a module the convention does not name keeps the name its own manifest gave it")


func test_the_convention_is_not_sealed() -> void:
	ok(Sealed.may_write("naming.convention", "some-other-device"),
		"renaming things is a look choice, not master machine data")


func test_every_convention_names_the_app() -> void:
	for id: String in Naming.convention_ids():
		Naming.set_convention(id)
		ok(Naming.has("app.name"), "%s names the app itself" % id)
		gt(float(Naming.label_of(id).length()), 0.0, "%s has a label to show in settings" % id)
