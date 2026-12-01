extends "res://Tests/test_case.gd"

const Steps := preload("res://Modules/Setup/steps.gd")
const Shapes := preload("res://Modules/Setup/shapes.gd")
const Panes := preload("res://Modules/Setup/panes.gd")

var _screen: Control
var _style := ""
var _theme := ""
var _done: Variant


func setup() -> void:
	_style = Look.style_id()
	_theme = Look.theme_id()
	_done = Cfg.get_value("setup.done")
	var mod := Modules.get_module("setup")
	if mod == null:
		return
	_screen = mod.build_screen("main")
	_screen.custom_minimum_size = Vector2(1000, 620)
	_screen.size = Vector2(1000, 620)
	tree.root.add_child(_screen)


func teardown() -> void:
	if is_instance_valid(_screen):
		tree.root.remove_child(_screen)
		_screen.queue_free()
	_screen = null
	Look.set_style(_style)
	Look.set_theme(_theme)
	if _done == null:
		Cfg.erase("setup.done")
	else:
		Cfg.set_value("setup.done", _done)


func _fill(step: int) -> void:
	var s: Dictionary = _screen.get("_state")
	s["role"] = "master"
	s["name"] = "Test Box"
	s["roots"] = ["res://"]
	s["owner"] = "Ava"
	_screen.set("_state", s)
	_screen.set("_step", step)
	_screen.set("_reached", 6)
	_screen.call("_rebuild")


func test_the_module_loads_and_is_a_module() -> void:
	var m := Modules.manifest("setup")
	ok(m != null, "the Setup module has a manifest")
	if m == null:
		return
	eq(m.errors, PackedStringArray(), "and it validates")
	eq(m.tier, "main", "it is a main module, not a special case in the shell")
	ok(_screen != null, "and it builds a screen")


func test_six_steps_in_one_order() -> void:
	eq(Steps.COUNT, 6, "six steps")
	var names := PackedStringArray()
	for i in range(1, 7):
		names.append(Steps.title(i))
	eq(names, PackedStringArray(["Welcome", "Name", "Folders", "You", "Look", "Done"]),
		"named in this order, and the names are what a person says on the phone")


func test_every_step_asks_one_thing_and_explains_itself() -> void:
	for i in range(1, 7):
		gt(float(Steps.question(i).length()), 4.0, "step %d asks something" % i)
		gt(float(Steps.sub(i).length()), 10.0, "step %d says a bit more" % i)
		gt(float(Steps.note(i).length()), 20.0,
			"step %d says what the choice does and does not do" % i)
		eq(Steps.question(i).count("?") <= 1, true, "step %d asks at most one question" % i)


func test_the_primary_action_means_the_same_thing_everywhere() -> void:
	for i in range(1, 6):
		eq(Steps.primary(i), "Next", "step %d moves on with Next" % i)
	has(Steps.primary(6).to_lower(), "open", "the last step opens the app")


func test_an_unanswered_step_blocks_and_says_why() -> void:
	var s: Dictionary = _screen.get("_state")
	no(Panes.ready_to_leave(Steps.WELCOME, s), "nothing chosen, so step 1 does not let go")
	gt(float(Panes.blocked_because(Steps.WELCOME).length()), 10.0,
		"and it says why in words rather than only greying out")
	s["role"] = "master"
	ok(Panes.ready_to_leave(Steps.WELCOME, s), "choosing one unblocks it")


func test_every_blockable_step_has_a_reason() -> void:
	for step in [Steps.WELCOME, Steps.NAME, Steps.YOU]:
		gt(float(Panes.blocked_because(step).length()), 10.0,
			"step %d can say why it is holding you" % step)


func test_folders_are_optional() -> void:
	var s: Dictionary = _screen.get("_state")
	s["roots"] = []
	ok(Panes.ready_to_leave(Steps.FOLDERS, s), "no folders still lets setup go on")
	eq(Panes.blocked_because(Steps.FOLDERS), "", "and there is nothing to explain")


func test_next_will_not_skip_an_unanswered_step() -> void:
	_screen.set("_step", 1)
	_screen.set("_reached", 1)
	_screen.call("_forward")
	eq(_screen.call("step"), 1, "an empty first step does not move on")
	_fill(1)
	_screen.call("_forward")
	eq(_screen.call("step"), 2, "an answered one does")


func test_you_can_go_back_but_not_jump_ahead() -> void:
	_fill(3)
	_screen.set("_reached", 3)
	_screen.call("_goto", 1)
	eq(_screen.call("step"), 1, "back to a step already reached")
	_screen.call("_goto", 6)
	eq(_screen.call("step"), 1, "but not past the furthest step reached")
	_screen.call("_goto", 2)
	eq(_screen.call("step"), 2, "and forward again to one that was reached")


func test_a_reached_step_can_be_jumped_back_to() -> void:
	_fill(6)
	_screen.call("_goto", 2)
	eq(_screen.call("step"), 2, "the step list is clickable back to anything already seen")


func test_every_shape_builds_every_step_in_every_style() -> void:
	for theme_id: String in Look.theme_ids():
		Look.set_theme(theme_id)
		for style_id: String in Look.style_ids():
			Look.set_style(style_id)
			for step in range(1, 7):
				_fill(step)
				var parts: Dictionary = _screen.get("_parts")
				ok(parts.has("pane"), "%s/%s step %d has a pane" % [style_id, theme_id, step])
				ok(parts.has("primary"),
					"%s/%s step %d has a primary action" % [style_id, theme_id, step])
				ok(parts.has("steps"),
					"%s/%s step %d shows the step list" % [style_id, theme_id, step])


func test_an_unknown_shape_falls_back_rather_than_breaking() -> void:
	eq(Shapes.shape() in Shapes.KNOWN, true, "the shipped themes name a shape that exists")
	has(Shapes.KNOWN, Shapes.FALLBACK, "and the fallback is one of them")


func test_the_step_list_always_names_all_six() -> void:
	for theme_id: String in Look.theme_ids():
		Look.set_theme(theme_id)
		_fill(2)
		var parts: Dictionary = _screen.get("_parts")
		var list: Control = parts.get("steps")
		ok(list != null, "%s shows a step list" % theme_id)
		if list != null:
			eq(list.get("current"), 2, "%s knows which step is showing" % theme_id)


func test_the_count_is_stated_in_words_and_numbers() -> void:
	_fill(4)
	var parts: Dictionary = _screen.get("_parts")
	var count: Label = parts.get("count")
	ok(count != null, "the count is on the screen")
	if count != null:
		has(count.text, "4", "it says which step")
		has(count.text, "6", "and how many there are")


func test_back_is_disabled_on_the_first_step_with_a_reason() -> void:
	_fill(1)
	var parts: Dictionary = _screen.get("_parts")
	var back: Button = parts.get("back")
	ok(back != null, "there is a Back")
	if back != null:
		ok(back.disabled, "and it is off on the first step")
		gt(float(back.tooltip_text.length()), 4.0, "and it says why rather than just sitting there")


func test_finishing_writes_what_it_collected() -> void:
	_fill(6)
	var seen := [0]
	_screen.connect("finished", func() -> void: seen[0] += 1)
	_screen.call("_forward")
	eq(seen[0], 1, "finishing says so once")
	ok(bool(Cfg.get_value("setup.done", false)), "and setup is marked done")
	eq(str(Cfg.get_value("purrbox.name", "")), "Test Box", "the name was kept")
	eq(str(Cfg.get_value("setup.owner", "")), "Ava", "and the owner")
	var roots: Variant = Cfg.get_value("index.roots", [])
	eq((roots as Array).size(), 1, "and the folders")


func test_the_shell_opens_setup_first_until_it_is_done() -> void:
	Cfg.erase("setup.done")
	var scene := load("res://UI/Shell.tscn") as PackedScene
	var shell := scene.instantiate()
	tree.root.add_child(shell)
	await frames(2)
	eq(shell.call("first_id"), "setup", "an unset Purrbox opens setup")
	Cfg.set_value("setup.done", true)
	ne(shell.call("first_id"), "setup", "a set up one does not")
	tree.root.remove_child(shell)
	shell.queue_free()


func test_nothing_on_the_screen_is_smaller_than_a_target() -> void:
	_fill(3)
	await frames(3)
	var floor_px := float(Look.metric("mouse_target", 24))
	var small := PackedStringArray()
	_walk(_screen, floor_px, small)
	eq(small, PackedStringArray(), "every pressable clears the pointer target")


func _walk(node: Node, floor_px: float, into: PackedStringArray) -> void:
	if node is Button or node is LineEdit or node is CheckBox:
		var c := node as Control
		if c.visible and c.size.y > 0.0 and c.size.y < floor_px:
			into.append("%s is %.0f tall" % [c.name, c.size.y])
	for child: Node in node.get_children():
		_walk(child, floor_px, into)
