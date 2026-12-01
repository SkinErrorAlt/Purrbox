extends "res://Tests/test_case.gd"

var _style := ""


func setup() -> void:
	_style = Look.style_id()


func teardown() -> void:
	Look.set_style(_style)


func test_a_pack_ships_and_parses() -> void:
	has(Icons.pack_ids(), "core", "the core icon pack ships")
	eq(Icons.broken(), {}, "every icon pack parsed")
	gt(float(Icons.names().size()), 20.0, "and it holds a real set, not two glyphs")


func test_an_icon_rasterises_at_any_size() -> void:
	for px in [16, 18, 24, 48]:
		var t := Icons.tex("home", px, Color.WHITE)
		ok(t != null, "home draws at %d" % px)
		if t != null:
			eq(t.get_width(), px, "and it is %d wide" % px)
			eq(t.get_height(), px, "and %d tall" % px)


func test_the_same_ask_comes_back_cached() -> void:
	var a := Icons.tex("star", 20, Color.WHITE)
	var b := Icons.tex("star", 20, Color.WHITE)
	eq(a, b, "the same name, size and colour is the same texture")
	var c := Icons.tex("star", 20, Color.RED)
	ne(a, c, "a different colour is a different one")


func test_a_missing_icon_draws_something_and_says_so() -> void:
	var t := Icons.tex("no_such_icon_at_all", 20, Color.WHITE)
	ok(t != null, "a name nobody drew still comes back with a texture")
	has(Icons.missing(), "no_such_icon_at_all", "and it is listed as missing rather than hidden")


func test_aliases_resolve() -> void:
	eq(Icons.resolve("home"), "home", "a real name resolves to itself")
	ok(Icons.has("chevron_down"), "and the set covers the chevrons the UI needs")


func test_xp_paints_icons_and_the_others_do_not() -> void:
	Look.set_style("xp")
	var xp := Icons.colour_for("download", Look.color("surface"))
	gt(absf(xp.g - xp.r), 0.05, "under XP a download arrow is green, the way 2001 drew it")
	Look.set_style("quiet")
	var quiet := Icons.colour_for("download", Look.color("surface"))
	ok(absf(quiet.g - quiet.r) < 0.05, "under Quiet it carries no hue at all")
	ok(absf(quiet.b - quiet.r) < 0.05, "on any channel")


func test_every_icon_clears_the_contrast_rule() -> void:
	for style_id: String in Look.style_ids():
		Look.set_style(style_id)
		var face := Look.color("surface")
		for name: String in Icons.names():
			var ink := Icons.colour_for(name, face)
			gt(_contrast(ink, face), 2.4,
				"%s: %s reads on the surface" % [style_id, name])


func test_a_declared_colour_is_lifted_rather_than_dropped_when_it_fails() -> void:
	Look.set_style("xp")
	var dark := Color("#111111")
	var on_dark := Icons.readable(dark, Color("#141414"))
	gt(_contrast(on_dark, Color("#141414")), 2.4,
		"an ink that would vanish is moved until it reads")


func _contrast(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance()
	var lb := b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
