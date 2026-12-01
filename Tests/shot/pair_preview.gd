extends Control

const W := 300.0
const H := 168.0
const GAP := 36.0

var mode := 0
var c := {}
var m := {}
var bevel := false
var body_font: Font
var head_font: Font


func show_mode(which: int) -> void:
	mode = which
	_pull()
	queue_redraw()


func _pull() -> void:
	var sd := Look.style_data()
	c = sd.get("colors", {})
	m = sd.get("metrics", {})
	bevel = str(sd.get("construction", "flat")) == "bevel"
	var t := Look.godot_theme()
	body_font = t.get_font("body_font", "Purr") if t.has_font("body_font", "Purr") \
		else get_theme_default_font()
	head_font = t.get_font("head_font", "Purr") if t.has_font("head_font", "Purr") else body_font


func col(key: String, _unused := "") -> Color:
	return Look.color(key)


func met(key: String, fallback := 0) -> int:
	return int(m.get(key, fallback))


func _draw() -> void:
	if c.is_empty():
		_pull()
	draw_rect(Rect2(Vector2.ZERO, size), col("bg_deep", str(c.get("bg", "#000000"))))
	var r := Rect2(((size - Vector2(W, H)) * 0.5).floor(), Vector2(W, H))
	if mode == 2:
		_xp_window(r)
	else:
		_soft_panel(r)


func _soft_panel(r: Rect2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col("surface")
	var rad := met("card_radius", 12)
	sb.corner_radius_top_left = rad
	sb.corner_radius_top_right = rad
	sb.corner_radius_bottom_left = rad
	sb.corner_radius_bottom_right = rad
	sb.border_color = col("border")
	sb.set_border_width_all(met("border_width", 1))
	sb.draw(get_canvas_item(), r)
	var sm := met("font_size_small", 12)
	draw_string(body_font, r.position + Vector2(18, 30), "NOW PLAYING",
		HORIZONTAL_ALIGNMENT_LEFT, -1, sm, col("text_faint"))
	_contents(r, 46)


func _xp_window(r: Rect2) -> void:
	draw_rect(r, col("frame", "#0054E3"))
	var inner := r.grow(-3.0)
	var th := 30.0
	var a := col("title_a", "#0A246A")
	var b := col("title_b", "#0054E3")
	var cc := col("title_c", "#3D91F0")
	for i in int(th):
		var t := float(i) / (th - 1.0)
		var shade := a.lerp(b, minf(1.0, t * 2.2)) if t < 0.45 else b.lerp(cc, (t - 0.45) / 0.55)
		draw_rect(Rect2(inner.position.x, inner.position.y + i, inner.size.x, 1), shade)
	draw_rect(Rect2(inner.position.x, inner.position.y + 1, inner.size.x, 1),
		col("title_gloss", "#A5C8F5"))
	draw_string(head_font, inner.position + Vector2(9, 20), "Now Playing",
		HORIZONTAL_ALIGNMENT_LEFT, -1, met("font_size", 14), col("title_text", "#FFFFFF"))
	var by := inner.position.y + 5
	for i in 3:
		var br := Rect2(inner.position.x + inner.size.x - (3 - i) * 24 - 3, by, 22, 20)
		_bevel(br, false, col("danger") if i == 2 else col("surface"))
		draw_string(body_font, br.position + Vector2(6, 14), ["_", "[]", "X"][i],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE if i == 2 else col("text"))
	var client := Rect2(inner.position + Vector2(0, th), inner.size - Vector2(0, th))
	draw_rect(client, col("surface"))
	_contents(r, th + 22)


func _contents(r: Rect2, top: float) -> void:
	var fs := met("font_size", 14)
	var sm := met("font_size_small", 12)
	var art := Rect2(r.position + Vector2(18, top), Vector2(52, 52))
	if bevel:
		_bevel(art, true, col("window", str(c.get("surface_alt", "#FFFFFF"))))
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col("surface_alt")
		var rr := met("radius", 8)
		sb.corner_radius_top_left = rr
		sb.corner_radius_top_right = rr
		sb.corner_radius_bottom_left = rr
		sb.corner_radius_bottom_right = rr
		sb.draw(get_canvas_item(), art)
	draw_string(head_font, r.position + Vector2(82, top + 20), "Bunny Farm",
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col("text"))
	draw_string(body_font, r.position + Vector2(82, top + 40), "Ashley's Tape",
		HORIZONTAL_ALIGNMENT_LEFT, -1, sm, col("text_dim"))
	var bar := Rect2(r.position + Vector2(18, top + 68), Vector2(r.size.x - 36, 10))
	if bevel:
		_bevel(bar, true, col("progress_bg", "#D6D2C2"))
		var blocks := int((bar.size.x - 6) * 0.42 / 11.0)
		for i in blocks:
			draw_rect(Rect2(bar.position.x + 3 + i * 11, bar.position.y + 3, 9, 4),
				col("progress", str(c.get("accent", "#00B000"))))
	else:
		var t := StyleBoxFlat.new()
		t.bg_color = col("surface_alt")
		t.corner_radius_top_left = 999
		t.corner_radius_top_right = 999
		t.corner_radius_bottom_left = 999
		t.corner_radius_bottom_right = 999
		t.draw(get_canvas_item(), bar)
		var f := StyleBoxFlat.new()
		f.bg_color = col("accent")
		f.corner_radius_top_left = 999
		f.corner_radius_top_right = 999
		f.corner_radius_bottom_left = 999
		f.corner_radius_bottom_right = 999
		f.draw(get_canvas_item(), Rect2(bar.position, Vector2(bar.size.x * 0.42, bar.size.y)))


func _bevel(r: Rect2, sunken: bool, face: Color) -> void:
	draw_rect(r, face)
	var tl := col("dark_shadow", "#716F64") if sunken else col("face_hi", "#FFFFFF")
	var br := col("face_hi", "#FFFFFF") if sunken else col("dark_shadow", "#716F64")
	_edges(r, tl, br)
	_edges(r.grow(-1.0), col("shadow", "#ACA899") if sunken else face.lightened(0.35),
		face.lightened(0.25) if sunken else col("shadow", "#ACA899"))


func _edges(r: Rect2, tl: Color, br: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), tl)
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), tl)
	draw_rect(Rect2(r.position.x, r.position.y + r.size.y - 1, r.size.x, 1), br)
	draw_rect(Rect2(r.position.x + r.size.x - 1, r.position.y, 1, r.size.y), br)
