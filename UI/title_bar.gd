extends Control

signal closed()

const BUTTONS := ["minimise", "maximise", "close"]

var text := "":
	set(v):
		text = v
		queue_redraw()

var _font: Font
var _hot := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.y = float(maxi(24, Look.metric("titlebar_height", 30)))
	_pull()
	Bus.look_changed.connect(_pull)


func _pull() -> void:
	custom_minimum_size.y = float(maxi(24, Look.metric("titlebar_height", 30)))
	var t := Look.godot_theme()
	_font = t.get_font("head_font", "Purr") if t.has_font("head_font", "Purr") \
		else get_theme_default_font()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var was := _hot
		_hot = _button_at((event as InputEventMouseMotion).position)
		if was != _hot:
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _button_at(mb.position) == 2:
				closed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hot != -1:
		_hot = -1
		queue_redraw()


func _button_at(at: Vector2) -> int:
	for i in 3:
		if _button_rect(i).has_point(at):
			return i
	return -1


func _button_rect(i: int) -> Rect2:
	var bw := 22.0
	var bh := minf(20.0, size.y - 8.0)
	var y := (size.y - bh) * 0.5
	return Rect2(size.x - (3 - i) * (bw + 3.0) - 3.0, y, bw, bh)


func _draw() -> void:
	var a := Look.color("title_a")
	var b := Look.color("title_b")
	var c := Look.color("title_c")
	var gloss := Look.color("title_gloss")
	var rows := int(size.y)
	var stops: Array = [[0.00, a], [0.10, a.lerp(gloss, 0.45)], [0.22, gloss],
		[0.32, c], [0.46, b], [0.90, b], [1.00, a.lerp(b, 0.35)]]
	for i in rows:
		var t := float(i) / maxf(1.0, float(rows - 1))
		draw_rect(Rect2(0.0, float(i), size.x, 1.0), _ramp(stops, t))
	_round_top(3)

	var fs := Look.metric("font_size", 14)
	if _font != null:
		draw_string(_font, Vector2(10.0, size.y * 0.5 + fs * 0.36), text,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 90.0, fs, Look.color("title_text"))

	var glyphs := ["_", "[]", "X"]
	for i in 3:
		var r := _button_rect(i)
		var face := Look.color("danger") if i == 2 else Look.color("surface")
		if i == _hot:
			face = face.lightened(0.18)
		_face(r, face)
		var ink := Color.WHITE if i == 2 else Look.color("text")
		if _font != null:
			draw_string(_font, r.position + Vector2(0.0, r.size.y * 0.5 + 4.0), glyphs[i],
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 10, ink)


func _ramp(stops: Array, t: float) -> Color:
	var prev: Array = stops[0]
	if t <= float(prev[0]):
		return prev[1]
	for i in range(1, stops.size()):
		var cur: Array = stops[i]
		var lo := float(prev[0])
		var hi := float(cur[0])
		if t <= hi:
			return (prev[1] as Color).lerp(cur[1] as Color, (t - lo) / maxf(0.0001, hi - lo))
		prev = cur
	return prev[1]


func _round_top(r: int) -> void:
	var behind := Look.color("frame")
	for y in r:
		var cut := r - int(round(sqrt(maxf(0.0, float(r * r - (r - y - 1) * (r - y - 1))))))
		if cut <= 0:
			continue
		draw_rect(Rect2(0.0, float(y), float(cut), 1.0), behind)
		draw_rect(Rect2(size.x - float(cut), float(y), float(cut), 1.0), behind)


func _face(r: Rect2, fill: Color) -> void:
	draw_rect(r, fill)
	var hi := Look.color("face_hi")
	var lo := Look.color("dark_shadow")
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1.0), hi)
	draw_rect(Rect2(r.position.x, r.position.y, 1.0, r.size.y), hi)
	draw_rect(Rect2(r.position.x, r.position.y + r.size.y - 1.0, r.size.x, 1.0), lo)
	draw_rect(Rect2(r.position.x + r.size.x - 1.0, r.position.y, 1.0, r.size.y), lo)
