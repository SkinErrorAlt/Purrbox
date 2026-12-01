extends "res://Tests/test_case.gd"

var _shell: Control


func setup() -> void:
	var scene := load("res://UI/Shell.tscn") as PackedScene
	_shell = scene.instantiate()
	tree.root.add_child(_shell)


func teardown() -> void:
	if is_instance_valid(_shell):
		tree.root.remove_child(_shell)
		_shell.queue_free()
	_shell = null


func _content() -> Control:
	return _shell.get("_content")


func _settle() -> void:
	var deadline := Time.get_ticks_msec() + 4000
	while bool(_shell.call("transition_playing")):
		if Time.get_ticks_msec() > deadline:
			fail("a transition did not finish within four seconds")
			return
		await tree.process_frame
	await frames(3)


func _showing() -> Control:
	var c := _content()
	if c.get_child_count() == 0:
		return null
	return c.get_child(c.get_child_count() - 1) as Control


func _rail() -> Node:
	return _shell.get("_rail")


func test_shell_builds() -> void:
	await frames(2)
	ok(_shell != null, "the shell instantiated")
	ok(_content() != null, "it has a content area")
	ok(_rail() != null, "it has a rail")


func test_rail_has_one_button_per_module() -> void:
	await frames(2)
	var want := 0
	for id: String in Modules.enabled_ids():
		var m := Modules.manifest(id)
		if m == null or m.tier == "sub":
			continue
		if id == "setup" and bool(Cfg.get_value("setup.done", false)):
			continue
		want += 1
	eq(_rail().get_child_count(), want, "one rail button per enabled non sub module")


func test_rail_labels_come_from_manifests() -> void:
	await frames(2)
	var labels := PackedStringArray()
	for b: Node in _rail().get_children():
		if b is Button:
			labels.append((b as Button).text)
	has(labels, "Alpha", "Alpha is on the rail")
	has(labels, "Beta", "Beta is on the rail")


func test_opens_a_module() -> void:
	await frames(2)
	_shell.call("open", "alpha", "main")
	await _settle()
	eq(_shell.call("current"), "alpha", "shell knows what is open")
	gt(float(_content().get_child_count()), 0.0, "something was drawn")


func test_swapping_replaces_the_screen() -> void:
	await frames(2)
	_shell.call("open", "alpha", "main")
	await _settle()
	var first := _showing()
	_shell.call("open", "beta", "main")
	await _settle()
	eq(_content().get_child_count(), 1, "exactly one screen once the move has finished")
	no(is_instance_valid(first), "the old screen was freed, not left behind")
	eq(_shell.call("current"), "beta", "and the shell agrees")


func test_reopening_the_same_screen_is_a_no_op() -> void:
	await frames(2)
	_shell.call("open", "alpha", "main")
	await _settle()
	var first := _showing()
	_shell.call("open", "alpha", "main")
	await _settle()
	eq(_showing(), first, "opening what is already open changes nothing")


func test_unknown_module_shows_a_message_not_a_crash() -> void:
	await frames(2)
	_shell.call("open", "does_not_exist", "main")
	await _settle()
	eq(_content().get_child_count(), 1, "something was drawn")
	var c := _showing()
	ok(c is Label, "and it is a plain message")
	if c is Label:
		has((c as Label).text, "does_not_exist", "the message names the module")


func test_a_failed_open_does_not_get_stuck() -> void:
	await frames(2)
	_shell.call("open", "alpha", "main")
	await _settle()
	_shell.call("open", "does_not_exist", "main")
	await _settle()
	ok(_showing() is Label, "the failure showed")
	_shell.call("open", "alpha", "main")
	await _settle()
	no(_showing() is Label,
		"reopening the module that was open before the failure works, it is not a no op")
	eq(_shell.call("current"), "alpha", "and the shell is on it")


func test_disabled_module_will_not_open() -> void:
	await frames(2)
	Modules.set_enabled("beta", false)
	_shell.call("open", "beta", "main")
	await _settle()
	ok(_showing() is Label, "a disabled module shows the message instead of opening")
	Modules.set_enabled("beta", true)
	await _settle()


func test_rail_rebuilds_when_a_module_is_disabled() -> void:
	await frames(2)
	var before := _rail().get_child_count()
	Modules.set_enabled("beta", false)
	await frames(3)
	eq(_rail().get_child_count(), before - 1, "the rail lost a button")
	Modules.set_enabled("beta", true)
	await frames(3)
	eq(_rail().get_child_count(), before, "and got it back")


func test_open_reports_a_time() -> void:
	await frames(2)
	var seen := []
	var cb := func(mid: String, sid: String, msec: int) -> void:
		seen.append([mid, sid, msec])
	Bus.screen_opened.connect(cb)
	_shell.call("open", "beta", "main")
	var done := await wait_until(func() -> bool: return seen.size() > 0)
	Bus.screen_opened.disconnect(cb)
	ok(done, "the shell reported the open")
	if done:
		eq(seen[0][0], "beta", "it named the module")
		ok(int(seen[0][2]) >= 0, "and gave a time")


func test_swap_cancels_the_old_screen_jobs() -> void:
	await frames(2)
	_shell.call("open", "alpha", "main")
	await _settle()
	var got := []
	for i in 6:
		Jobs.submit("t.shell." + str(i), func() -> int: return i,
			func(_r: Variant) -> void: got.append(1), Jobs.Priority.WHENEVER, _shell)
	_shell.call("open", "beta", "main")
	await frames(30)
	eq(got.size(), 0, "work owned by the shell was cancelled on the swap")


func test_opening_every_module_never_errors() -> void:
	await frames(2)
	for id: String in Modules.enabled_ids():
		var m := Modules.manifest(id)
		if m == null or m.tier == "sub":
			continue
		var mod := Modules.get_module(id)
		if mod == null:
			fail(id + " did not load")
			continue
		for screen: String in mod.screens():
			_shell.call("open", id, screen)
			await _settle()
			eq(_content().get_child_count(), 1, id + "/" + screen + " drew exactly one screen")


func test_a_move_animates_and_then_settles() -> void:
	Look.set_style("purrbox")
	Look.set_theme("purrbox")
	await _settle()
	_shell.call("open", "alpha", "main")
	await _settle()
	_shell.call("open", "beta", "main")
	await frames(1)
	ok(bool(_shell.call("transition_playing")),
		"changing module plays a transition rather than snapping")
	await _settle()
	no(bool(_shell.call("transition_playing")), "and it settles")
	eq(_content().get_child_count(), 1, "leaving one screen")


func test_a_pairing_that_asks_for_no_motion_gets_none() -> void:
	Look.set_theme("purrbox")
	Look.set_style("xp")
	await _settle()
	_shell.call("open", "alpha", "main")
	await _settle()
	_shell.call("open", "beta", "main")
	await frames(1)
	no(bool(_shell.call("transition_playing")),
		"the XP pairing asks for no motion and the shell snaps instead")
	await _settle()
	eq(_content().get_child_count(), 1, "and it still lands on exactly one screen")
	Look.set_style("purrbox")


func test_changing_the_look_does_not_leave_two_screens() -> void:
	await _settle()
	_shell.call("open", "alpha", "main")
	await _settle()
	var was := Look.theme_id()
	var ids := Look.theme_ids()
	Look.set_theme(ids[0] if ids[0] != was else ids[1])
	await _settle()
	eq(_content().get_child_count(), 1, "a theme change rebuilds to exactly one screen")
	Look.set_theme(was)
	await _settle()
	eq(_content().get_child_count(), 1, "and back again")


func test_swapping_mid_transition_is_clean() -> void:
	await _settle()
	_shell.call("open", "alpha", "main")
	await frames(1)
	_shell.call("open", "beta", "main")
	await frames(1)
	_shell.call("open", "alpha", "main")
	await frames(1)
	_shell.call("open", "beta", "main")
	await _settle()
	eq(_content().get_child_count(), 1,
		"four opens back to back, none of them waiting for the last, leave one screen")
	eq(_shell.call("current"), "beta", "and the shell is on the last one asked for")


func test_hammering_open_leaks_nothing() -> void:
	await _settle()
	for i in 20:
		_shell.call("open", "alpha" if i % 2 == 0 else "beta", "main")
		await tree.process_frame
	await _settle()
	eq(_content().get_child_count(), 1, "twenty opens in twenty frames leave exactly one screen")


func test_open_during_a_transition_still_reports() -> void:
	await _settle()
	var seen := []
	var cb := func(mid: String, _sid: String, _ms: int) -> void: seen.append(mid)
	Bus.screen_opened.connect(cb)
	_shell.call("open", "alpha", "main")
	await frames(1)
	_shell.call("open", "beta", "main")
	await _settle()
	Bus.screen_opened.disconnect(cb)
	gt(float(seen.size()), 0.0, "opens interrupted by other opens still report")
	eq(seen[seen.size() - 1], "beta", "and the last report is the last screen")
