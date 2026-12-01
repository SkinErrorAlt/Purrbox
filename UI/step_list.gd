extends Control

signal picked(step: int)

const Steps := preload("res://Modules/Setup/steps.gd")

enum Kind { RAIL, BANNER, STRIP }

var kind := Kind.RAIL
var current := 1
var reached := 1

var _font: Font
var _hot := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pull()
	Bus.look_changed.connect(_pull)


func set_state(now: int, furthest: int) -> void:
	current = now
	reached = furthest
	queue_redraw()


func _pull() -> void:
	var t := Look.godot_theme()
	_font = t.get_font("body_font", "Purr") if t.has_font("body_font", "Purr") \
		else get_theme_default_font()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var was := _hot
		_hot = _at((event as InputEventMouseMotion).position)
		if was != _hot:
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var n := _at(mb.position)
			if n > 0 and n <= reached:
				picked.emit(n)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hot != -1:
		_hot = -1
		queue_redraw()


func _at(p: Vector2) -> int:
	for i in Steps.COUNT:
		if _row(i + 1).has_point(p):
			return i + 1
	return -1


func _row(n: int) -> Rect2:
	var i := float(n - 1)
	var target := float(Look.metric("mouse_target", 24))
	if kind == Kind.STRIP:
		var cell := size.x / float(Steps.COUNT)
		return Rect2(cell * i, 0.0, cell, size.y)
	var h := maxf(target + 9.0, size.y / float(Steps.COUNT + 2))
	return Rect2(0.0, 18.0 + h * i, size.x, h)


func _draw() -> void:
	if _font == null:
		return
	if kind == Kind.BANNER:
		_paint_banner()
	elif kind == Kind.RAIL:
		draw_rect(Rect2(Vector2.ZERO, size), Look.color("pane_body"))
		draw_rect(Rect2(size.x - 1.0, 0.0, 1.0, size.y), Look.color("pane_edge"))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Look.color("pane_body"))
		draw_rect(Rect2(0.0, size.y - 1.0, size.x, 1.0), Look.color("pane_edge"))

	var fs := Look.metric("font_size", 14)
	for i in Steps.COUNT:
		var n := i + 1
		_paint_row(n, _row(n), fs)


func _paint_banner() -> void:
	var a := Look.color("title_b")
	var b := Look.color("title_a")
	for i in int(size.y):
		draw_rect(Rect2(0.0, float(i), size.x, 1.0),
			a.lerp(b, float(i) / maxf(1.0, size.y - 1.0)))
	draw_rect(Rect2(size.x - 1.0, 0.0, 1.0, size.y), Look.color("shadow"))


func _paint_row(n: int, r: Rect2, fs: int) -> void:
	var done := n < current
	var now := n == current
	var banner := kind == Kind.BANNER
	var box_size := 20.0 if kind != Kind.STRIP else 22.0
	var box := Rect2(r.position.x + 16.0, r.position.y + (r.size.y - box_size) * 0.5,
		box_size, box_size)
	if kind == Kind.STRIP:
		box.position = Vector2(r.position.x + (r.size.x - box_size) * 0.5, r.position.y + 9.0)

	var ink := Look.color("text_faint")
	if done:
		ink = Look.color("text_dim")
	if now:
		ink = Look.color("text")
	if banner:
		ink = Color(1, 1, 1, 0.62)
		if done:
			ink = Color(1, 1, 1, 0.86)
		if now:
			ink = Color(1, 1, 1)

	if n == _hot and n <= reached and not now:
		draw_rect(r, Look.color("text").lerp(Look.color("surface"), 0.86))

	if now:
		var chip := Color(1, 1, 1) if banner else Look.color("accent")
		draw_rect(box, chip)
		_glyph(box, str(n), Look.color("title_b") if banner else Look.color("on_accent"),
			fs - 3)
	else:
		var edge := Color(1, 1, 1, 0.24) if banner else Look.color("border")
		draw_rect(box, edge, false, 1.0)
		if done:
			_tick(box, ink)
		else:
			_glyph(box, str(n), ink, fs - 3)

	if kind == Kind.STRIP:
		draw_string(_font, Vector2(r.position.x, r.position.y + 46.0), Steps.title(n),
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 10, ink)
	else:
		draw_string(_font, Vector2(box.position.x + box_size + 10.0,
			r.position.y + r.size.y * 0.5 + fs * 0.36), Steps.title(n),
			HORIZONTAL_ALIGNMENT_LEFT, r.size.x - box_size - 26.0, fs, ink)


func _glyph(r: Rect2, s: String, ink: Color, fs: int) -> void:
	draw_string(_font, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.38), s,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, ink)


func _tick(r: Rect2, ink: Color) -> void:
	var o := r.position + r.size * 0.5
	draw_polyline(PackedVector2Array([o + Vector2(-5, 0), o + Vector2(-1.5, 3.5),
		o + Vector2(5, -4)]), ink, 2.0, true)
