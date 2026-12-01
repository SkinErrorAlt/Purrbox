extends "res://Tests/test_case.gd"

var _style := ""
var _theme := ""
var _saved := {}


func setup() -> void:
	_style = Look.style_id()
	_theme = Look.theme_id()
	for k: String in Cfg.keys_under("format"):
		_saved[k] = Cfg.get_value(k)


func teardown() -> void:
	for k: String in Cfg.keys_under("format"):
		Cfg.erase(k)
	for k: String in _saved.keys():
		Cfg.set_value(k, _saved[k])
	Look.set_style(_style)
	Look.set_theme(_theme)


func test_two_styles_ship() -> void:
	var ids := Look.style_ids()
	gt(float(ids.size()), 1.0, "at least two styles ship, or the style system is untested")
	has(ids, "purrbox", "the Purrbox style is there")
	has(ids, "xp", "Windows XP is there")


func test_themes_ship() -> void:
	var ids := Look.theme_ids()
	gt(float(ids.size()), 1.0, "at least two themes ship")
	has(ids, "purrbox", "the Purrbox theme is there")
	has(ids, "xp", "the XP theme is there")


func test_nothing_failed_to_parse() -> void:
	eq(Look.broken(), {}, "every style and theme file parsed")


func test_styles_are_far_apart() -> void:
	Look.set_style("purrbox")
	var a := Look.color("surface")
	Look.set_style("xp")
	var b := Look.color("surface")
	gt(absf(a.get_luminance() - b.get_luminance()), 0.4,
		"the two styles are genuinely different, not two shades of the same thing")
	ne(Look.style_data().get("construction"), "flat", "XP is built differently, not just recoloured")


func test_switching_style_emits() -> void:
	Look.set_style("purrbox")
	var seen := [0]
	var cb := func() -> void: seen[0] += 1
	Bus.look_changed.connect(cb)
	Look.set_style("xp")
	Look.set_style("xp")
	Bus.look_changed.disconnect(cb)
	eq(seen[0], 1, "setting the same style twice only emits once")


func test_unknown_style_is_refused() -> void:
	Look.set_style("purrbox")
	no(Look.set_style("does_not_exist"), "an unknown style is refused")
	eq(Look.style_id(), "purrbox", "and the current one is untouched")


func test_every_style_and_theme_pair_builds() -> void:
	for t: String in Look.style_ids():
		for l: String in Look.theme_ids():
			Look.set_style(t)
			Look.set_theme(l)
			var built := Look.godot_theme()
			ok(built != null, "%s with %s builds a style" % [t, l])
			if built == null:
				continue
			ok(built.get_stylebox("normal", "Button") != null,
				"%s with %s has a button style" % [t, l])
			ok(built.has_color("text", "Purr"), "%s with %s carries its colours" % [t, l])
			gt(float(built.get_constant("row_height", "Purr")), 0.0,
				"%s with %s carries its metrics" % [t, l])


const TEXT_INKS := ["text", "text_dim", "text_faint"]
const TEXT_FACES := ["surface", "surface_alt", "window", "pane_body"]


func test_every_ink_is_readable_on_every_face_it_lands_on() -> void:
	for t: String in Look.style_ids():
		Look.set_style(t)
		for ink: String in TEXT_INKS:
			for face: String in TEXT_FACES:
				var r := _contrast(Look.color(ink), Look.color(face))
				gt(r, 4.5, "%s: %s on %s is %.2f to 1, needs 4.5" % [t, ink, face, r])


func test_every_pair_has_readable_text() -> void:
	for t: String in Look.style_ids():
		Look.set_style(t)
		var on_accent := Look.color("on_accent")
		var accent := Look.color("accent")
		gt(_contrast(on_accent, accent), 4.5,
			"%s has readable text on its accent" % t)
		gt(_contrast(Look.color("title_text"), Look.color("title_b")), 4.5,
			"%s has readable text on its title bar" % t)
		gt(_contrast(accent, Look.color("surface")), 3.0,
			"%s accent reads as a mark on its surface" % t)


func test_no_style_has_a_missing_colour() -> void:
	for t: String in Look.style_ids():
		Look.set_style(t)
		for key: String in ["bg", "bg_deep", "surface", "surface_alt", "border", "text",
				"text_dim", "text_faint", "accent", "accent_deep", "on_accent",
				"success", "warning", "danger"]:
			ne(Look.color(key), Color.MAGENTA, "%s declares %s" % [t, key])


func test_a_style_that_declares_less_never_paints_magenta() -> void:
	for t: String in Look.style_ids():
		Look.set_style(t)
		for key: String in Look.COLOR_FALLBACK.keys():
			ne(Look.color(key), Color.MAGENTA,
				"%s answers for %s, declared or fallen back" % [t, key])
			ne(Look.color_source(key), "", "%s says where %s came from" % [t, key])


func test_a_declared_colour_beats_its_fallback() -> void:
	Look.set_style("purrbox")
	eq(Look.color_source("face_hi"), "face_hi", "purrbox declares its own bevel highlight")
	Look.set_style("quiet")
	eq(Look.color_source("face_hi"), "surface_alt",
		"quiet declares no bevel highlight and falls back rather than going magenta")


func test_an_unknown_colour_is_still_magenta() -> void:
	Look.set_style("purrbox")
	eq(Look.color("no_such_colour"), Color.MAGENTA,
		"a key nothing declares and nothing falls back to stays loud")


func test_format_resolution_is_three_steps() -> void:
	Cfg.set_value("format", "rail")
	eq(Look.format_for("video", "library"), "rail", "falls back to the app format")
	eq(Look.format_source("video", "library"), "app", "and says the app chose it")

	Cfg.set_value("format:video", "wall")
	eq(Look.format_for("video", "library"), "wall", "the module format wins over the app")
	eq(Look.format_source("video", "library"), "module", "and says the module chose it")

	Cfg.set_value("format:video/library", "rack")
	eq(Look.format_for("video", "library"), "rack", "the screen format wins over the module")
	eq(Look.format_source("video", "library"), "screen", "and says the screen chose it")

	eq(Look.format_for("video", "home"), "wall", "another screen still gets the module format")
	eq(Look.format_for("audio", "home"), "rail", "another module still gets the app format")


func test_clearing_a_format_falls_back() -> void:
	Cfg.set_value("format", "rail")
	Look.set_format("rack", "video", "library")
	eq(Look.format_for("video", "library"), "rack", "set")
	Look.set_format("", "video", "library")
	eq(Look.format_for("video", "library"), "rail", "clearing it falls back to the app")


func test_transition_per_move_with_a_fallback() -> void:
	Look.set_style("purrbox")
	Look.set_theme("purrbox")
	var page: Dictionary = Look.transition("page")
	eq(page["kind"], "fade", "purrbox fades between pages")
	var tab: Dictionary = Look.transition("tab")
	eq(tab["kind"], "slide", "and slides between tabs")
	var made_up: Dictionary = Look.transition("a_move_no_theme_declares")
	eq(made_up["kind"], "fade", "an undeclared move falls back to the theme's base")
	gt(float(made_up["msec"]), -1.0, "and has a duration")


func test_a_theme_that_declares_less_still_works() -> void:
	Look.set_style("xp")
	Look.set_theme("xp")
	for move: String in Look.KNOWN_MOVES:
		var tr: Dictionary = Look.transition(move)
		ok(tr.has("kind"), "xp answers for the %s move" % move)
		ok(tr.has("msec"), "and gives it a duration")


func test_a_pairing_only_fires_for_its_own_pair() -> void:
	Look.set_theme("purrbox")
	Look.set_style("purrbox")
	eq(Look.pairing(), {}, "the Purrbox theme with the Purrbox style has no pairing")
	Look.set_style("xp")
	ok(not Look.pairing().is_empty(), "the Purrbox theme with the XP style does")
	has(str(Look.pairing().get("says", "")).to_lower(), "window",
		"and it says in words what it does")
	Look.set_style("quiet")
	eq(Look.pairing(), {}, "and it is gone again for a style it was not written for")


func test_a_pairing_can_win_a_transition_and_says_so() -> void:
	Look.set_theme("purrbox")
	Look.set_style("xp")
	eq(Look.transition("page")["kind"], "none", "the pairing decides the move")
	eq(Look.transition_source("page"), "pairing", "and the shell can say why")
	Look.set_style("purrbox")
	eq(Look.transition_source("page"), "theme", "without a pairing the theme decides")


func test_every_pairing_names_a_style_that_exists() -> void:
	var styles := Look.style_ids()
	for t: String in Look.theme_ids():
		var pairings: Dictionary = Look._themes.get(t, {}).get("pairings", {})
		for s: String in pairings.keys():
			has(styles, s, "the %s theme pairs with %s, which ships" % [t, s])
			var d: Dictionary = pairings[s]
			ok(str(d.get("says", "")).length() > 20,
				"the %s and %s pairing explains itself" % [t, s])


func test_a_missing_pairing_is_never_an_error() -> void:
	for t: String in Look.theme_ids():
		for s: String in Look.style_ids():
			Look.set_theme(t)
			Look.set_style(s)
			var p: Dictionary = Look.pairing()
			ok(p is Dictionary, "%s with %s answers with a dictionary either way" % [t, s])
			var tr: Dictionary = Look.transition("page")
			ok(tr.has("kind"), "and still has a page transition")
	eq(Look.transition("section")["kind"], "none",
		"a move xp does not declare falls back to its own base, not to another style's")


func test_metrics_and_chrome_read() -> void:
	Look.set_style("purrbox")
	Look.set_theme("purrbox")
	gt(float(Look.metric("row_height")), 0.0, "row height is a real number")
	eq(Look.chrome("rail_collapsed"), 76, "the purrbox theme has a 76 rail")
	Look.set_theme("xp")
	eq(Look.chrome("rail"), 0, "a non numeric chrome value reads as zero, not a crash")
	eq(str(Look.theme_data()["chrome"]["rail"]), "bottom", "and the raw value is still there")


func test_style_is_cached_until_it_changes() -> void:
	Look.set_style("purrbox")
	var a := Look.godot_theme()
	var b := Look.godot_theme()
	eq(a, b, "asking twice returns the same built style")
	Look.set_style("xp")
	ne(Look.godot_theme(), a, "changing the style rebuilds it")


func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	var hi := maxf(la, lb)
	var lo := minf(la, lb)
	return (hi + 0.05) / (lo + 0.05)


func _lum(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


func _lin(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
