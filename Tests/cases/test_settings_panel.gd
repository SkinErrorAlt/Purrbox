extends "res://Tests/test_case.gd"

const SettingsPanel := preload("res://UI/settings_panel.gd")

var _panel: VBoxContainer


func setup() -> void:
	_panel = SettingsPanel.new()
	tree.root.add_child(_panel)


func teardown() -> void:
	Cfg.erase("module.alpha.set.greeting")
	if is_instance_valid(_panel):
		tree.root.remove_child(_panel)
		_panel.queue_free()
	_panel = null


func test_builds_a_row_per_setting() -> void:
	_panel.build_for("alpha")
	var m := Modules.manifest("alpha")
	eq(_panel.get_child_count(), m.settings.size(), "one card per declared setting")
	eq(_panel.rows().size(), m.settings.size(), "and each has its answers")


func test_a_button_per_answer() -> void:
	_panel.build_for("alpha")
	var m := Modules.manifest("alpha")
	for key: String in m.settings.keys():
		var answers: Array = m.settings[key]["answers"]
		eq(_panel.rows()[key].size(), answers.size(), key + " has one button per answer")


func test_the_current_answer_is_marked() -> void:
	Modules.set_setting("alpha", "greeting", "Hello")
	_panel.build_for("alpha")
	var on := 0
	for b: Button in _panel.rows()["greeting"]:
		if b.button_pressed:
			on += 1
			eq(b.text, "Hello", "the marked button is the saved answer")
	eq(on, 1, "exactly one answer is marked")


func test_every_setting_has_a_preview() -> void:
	_panel.build_for("alpha")
	for key: String in _panel.rows().keys():
		var stage: Control = _panel.preview_of(key)
		ok(stage != null, key + " has a preview stage")
		gt(float(stage.get_child_count()), 0.0, key + " has something in it")


func test_the_preview_shows_the_current_answer() -> void:
	Modules.set_setting("alpha", "greeting", "Still here")
	_panel.build_for("alpha")
	var stage: Control = _panel.preview_of("greeting")
	has(_text_in(stage), "Still here", "the preview shows what is chosen right now")


func test_hovering_an_answer_previews_it() -> void:
	Modules.set_setting("alpha", "greeting", "Alpha")
	_panel.build_for("alpha")
	var buttons: Array = _panel.rows()["greeting"]
	var other: Button = null
	for b: Button in buttons:
		if b.text != "Alpha":
			other = b
			break
	ok(other != null, "there is another answer to hover")
	other.mouse_entered.emit()
	has(_text_in(_panel.preview_of("greeting")), other.text,
		"hovering shows what you would get, before you commit to it")
	eq(Modules.setting("alpha", "greeting"), "Alpha", "and hovering did not change anything")


func test_leaving_restores_the_current_answer() -> void:
	Modules.set_setting("alpha", "greeting", "Alpha")
	_panel.build_for("alpha")
	var buttons: Array = _panel.rows()["greeting"]
	var other: Button = buttons[1] if buttons[0].text == "Alpha" else buttons[0]
	other.mouse_entered.emit()
	other.mouse_exited.emit()
	has(_text_in(_panel.preview_of("greeting")), "Alpha",
		"moving the mouse away puts the preview back to what is actually set")


func test_picking_an_answer_saves_it() -> void:
	Modules.set_setting("alpha", "greeting", "Alpha")
	_panel.build_for("alpha")
	var got := []
	_panel.changed.connect(func(mid: String, key: String, v: Variant) -> void:
		got.append([mid, key, v]))
	var buttons: Array = _panel.rows()["greeting"]
	var other: Button = buttons[1] if buttons[0].text == "Alpha" else buttons[0]
	other.pressed.emit()
	eq(Modules.setting("alpha", "greeting"), other.text, "the answer was saved")
	eq(got.size(), 1, "and it was announced once")


func test_picking_moves_the_mark() -> void:
	Modules.set_setting("alpha", "greeting", "Alpha")
	_panel.build_for("alpha")
	var buttons: Array = _panel.rows()["greeting"]
	var other: Button = buttons[1] if buttons[0].text == "Alpha" else buttons[0]
	other.pressed.emit()
	var on := 0
	for b: Button in buttons:
		if b.button_pressed:
			on += 1
			eq(b.text, other.text, "the mark moved to what was picked")
	eq(on, 1, "and only one thing is marked")


func test_a_module_with_no_settings_says_so() -> void:
	_panel.build_for("beta")
	ok(_panel.get_child_count() > 0, "something is shown")


func test_an_unknown_module_says_so_rather_than_crashing() -> void:
	_panel.build_for("not_a_module")
	eq(_panel.rows().size(), 0, "no rows")
	has(_text_in(_panel), "not_a_module", "and it names what it could not find")


func test_rebuilding_does_not_stack_rows() -> void:
	_panel.build_for("alpha")
	var first := _panel.get_child_count()
	_panel.build_for("alpha")
	eq(_panel.get_child_count(), first, "building twice leaves the same number of cards")


func test_the_settings_module_previews_its_own_numbers() -> void:
	_panel.build_for("settings")
	var stage: Control = _panel.preview_of("precision")
	ok(stage != null, "precision has a preview")
	if stage != null:
		var text := _text_in(stage)
		has(text, "8", "and it shows a real number being formatted")


func _text_in(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + " "
	for c: Node in n.get_children():
		out += _text_in(c)
	return out
