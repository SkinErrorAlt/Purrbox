extends Control

const STEPS := ["Welcome", "Name", "Folders", "You", "Look", "Done"]
const QUESTIONS := [
	"Is this the machine that keeps your files?",
	"What is this @APP@ called?",
	"Where are your files?",
	"Who are you?",
	"Pick a look",
	"That is it.",
]
const SUBS := [
	"There is one @APP@ per set of files, and this is where it lives.",
	"A name, so people know which one they are looking at.",
	"Point @APP@ at the folders it is allowed to see.",
	"One profile to start with. Yours.",
	"Last, on purpose. The five steps before this look the same for everybody.",
	"Everything below can be changed later, from Settings.",
]
const NOTES := [
	"Whichever you pick, only the machine holding the files can change profiles,\nroles and passwords. Not a second computer, and not a phone.",
	"You can change this whenever you want. It does not rename anything on disk.",
	"@APP@ only ever looks inside the folders you add here. Nothing else on the\nmachine is visible to it, or to anybody you let in. Add more later, any time.",
	"This is the owner profile, and it can never be locked out of its own @APP@.\nEveryone else gets added later, with a role that says what they can reach.",
	"This changes how @APP@ looks and nothing about how it works. The steps,\ntheir order and their names stay exactly where they are, in every theme.",
	"Reading your folders, 8,102 of 12,480. You do not have to wait for this.",
]
const CARD := Vector2(900, 476)
const PHONE := Vector2(390, 720)
const RAIL_W := 210.0
const FOOT_H := 64.0
const FOOT_H_PHONE := 76.0

var step := 3
var phone := false
var bevel := false
var sh := {}
var shape := "rail"
var body_font: Font
var head_font: Font
var c := {}
var m := {}


func question(i: int) -> String:
	return str(QUESTIONS[i]).replace("@APP@", Naming.of("app.name", "Purrbox"))


func sub(i: int) -> String:
	return str(SUBS[i]).replace("@APP@", Naming.of("app.name", "Purrbox"))


func note(i: int) -> String:
	return str(NOTES[i]).replace("@APP@", Naming.of("app.name", "Purrbox")).replace("\n", " ")


func wrapped(f: Font, top_left: Vector2, text: String, w: float, size: int,
		ink: Color) -> float:
	var at := top_left + Vector2(0, f.get_ascent(size))
	draw_multiline_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, w, size, -1, ink)
	return f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, size).y


func setup(step_index: int, as_phone := false) -> void:
	step = step_index
	phone = as_phone
	_pull()
	queue_redraw()


func _pull() -> void:
	sh = Look.theme_data().get("setup", {})
	shape = str(sh.get("shape", "rail"))
	var td := Look.style_data()
	c = td.get("colors", {})
	m = td.get("metrics", {})
	bevel = str(td.get("construction", "flat")) == "bevel"
	var t := Look.godot_theme()
	body_font = t.get_font("body_font", "Purr") if t.has_font("body_font", "Purr") else get_theme_default_font()
	head_font = t.get_font("head_font", "Purr") if t.has_font("head_font", "Purr") else body_font


func col(key: String, _unused := "") -> Color:
	return Look.color(key)


func met(key: String, fallback := 0) -> int:
	return int(m.get(key, fallback))


func tall(base: float) -> float:
	if not phone:
		return maxf(base, float(met("mouse_target", 24)))
	return maxf(base, float(met("touch_target", 44)))


func _draw() -> void:
	if c.is_empty():
		_pull()
	draw_rect(Rect2(Vector2.ZERO, size),
		col("surface") if shape == "column" and not phone else col("bg"))
	var want := PHONE
	if not phone:
		var c: Array = sh.get("card", [900, 476])
		want = Vector2(float(c[0]), float(c[1]))
	if shape == "column":
		want.x = minf(want.x, size.x - 60.0)
		want.y = minf(want.y, size.y - 40.0)
	var pos := ((size - want) * 0.5).floor()
	_card(Rect2(pos, want))


func _card(r: Rect2) -> void:
	if phone:
		_card_rail(r)
		return
	match shape:
		"wizard":
			_card_wizard(r)
		"column":
			_card_column(r)
		_:
			_card_rail(r)


func _card_rail(r: Rect2) -> void:
	var head := str(sh.get("head", "bar"))
	var framed := bool(sh.get("frame", false))
	if head == "titlebar":
		var th := float(met("titlebar_height", 30))
		var inner := r
		if framed:
			draw_rect(r, col("frame"))
			inner = r.grow(-3.0)
		_title_bar(Rect2(inner.position, Vector2(inner.size.x, th)))
		var client := Rect2(inner.position + Vector2(0, th), inner.size - Vector2(0, th))
		draw_rect(client, col("surface"))
		_body(client)
		return

	var hh := 56.0
	_plate(r, col("surface"), met("card_radius", 14))
	draw_rect(Rect2(r.position + Vector2(1, hh), Vector2(r.size.x - 2, 1)), col("border"))
	_head_flat(Rect2(r.position, Vector2(r.size.x, hh)))
	_body(Rect2(r.position + Vector2(0, hh), r.size - Vector2(0, hh)))


func _card_wizard(r: Rect2) -> void:
	var th := float(met("titlebar_height", 30))
	var inner := r
	if bool(sh.get("frame", true)):
		draw_rect(r, col("frame"))
		inner = r.grow(-3.0)
	else:
		_plate(r, col("surface"), met("card_radius", 14))
		inner = r.grow(-1.0)
	_title_bar(Rect2(inner.position, Vector2(inner.size.x, th)))
	var client := Rect2(inner.position + Vector2(0, th), inner.size - Vector2(0, th))
	draw_rect(client, col("surface"))

	var band := Rect2(client.position, Vector2(client.size.x, 62))
	draw_rect(band, col("window", str(c.get("surface_alt", "#FFFFFF"))))
	draw_rect(Rect2(band.position.x, band.position.y + band.size.y - 1, band.size.x, 1),
		col("shadow", str(c.get("border", "#000000"))))
	var hs := met("font_size_head", 19)
	draw_string(head_font, band.position + Vector2(18, 26), question(step - 1),
		HORIZONTAL_ALIGNMENT_LEFT, band.size.x - 90, hs - 4, col("text"))
	draw_string(body_font, band.position + Vector2(30, 47), sub(step - 1),
		HORIZONTAL_ALIGNMENT_LEFT, band.size.x - 100, met("font_size_small", 11),
		col("text_dim"))
	var mark := Rect2(band.position.x + band.size.x - 52, band.position.y + 13, 36, 36)
	_bevel(mark, false, col("accent"))

	var fh := 54.0
	var foot := Rect2(client.position + Vector2(0, client.size.y - fh),
		Vector2(client.size.x, fh))
	var mid := Rect2(client.position + Vector2(0, band.size.y),
		client.size - Vector2(0, band.size.y + fh))

	var bw := float(sh.get("banner_width", 176))
	_banner(Rect2(mid.position, Vector2(bw, mid.size.y)))
	_wizard_pane(Rect2(mid.position + Vector2(bw, 0), mid.size - Vector2(bw, 0)))

	draw_rect(Rect2(foot.position.x + 10, foot.position.y, foot.size.x - 20, 1),
		col("shadow", str(c.get("border", "#000000"))))
	draw_rect(Rect2(foot.position.x + 10, foot.position.y + 1, foot.size.x - 20, 1),
		col("face_hi", str(c.get("surface_alt", "#FFFFFF"))))
	var h := float(met("control_height", 29)) + 2.0
	var y := foot.position.y + (fh - h) * 0.5
	var word := "Finish" if step == 6 else "Next >"
	var pw := 92.0
	var x := foot.position.x + foot.size.x - 16 - pw
	_wizard_button(Rect2(x, y, pw, h), word, true)
	x -= pw + 6
	_wizard_button(Rect2(x, y, pw, h), "< Back", false, step > 1)
	_wizard_button(Rect2(foot.position.x + 16, y, pw, h), "Cancel", false)
	draw_string(body_font, Vector2(foot.position.x, y + h * 0.5 + 4),
		"Step %d of 6" % step, HORIZONTAL_ALIGNMENT_CENTER, foot.size.x,
		met("font_size_small", 11), col("text_faint"))


func _banner(r: Rect2) -> void:
	var a := col("title_b", str(c.get("accent", "#0054E3")))
	var b := col("title_a", str(c.get("accent_deep", "#0A246A")))
	for i in int(r.size.y):
		draw_rect(Rect2(r.position.x, r.position.y + i, r.size.x, 1),
			a.lerp(b, float(i) / maxf(1.0, r.size.y - 1.0)))
	draw_rect(Rect2(r.position.x + r.size.x - 1, r.position.y, 1, r.size.y),
		col("shadow", "#ACA899"))
	var fs := met("font_size", 14)
	var y := r.position.y + 22.0
	for i in STEPS.size():
		var n := i + 1
		var done := n < step
		var now := n == step
		var box := Rect2(r.position.x + 16, y, 18, 18)
		var ink := Color(1, 1, 1, 0.62)
		if done:
			ink = Color(1, 1, 1, 0.85)
		if now:
			ink = Color(1, 1, 1)
		if now:
			_chip(box, Color(1, 1, 1))
			_glyph(box, str(n), col("title_b", "#0054E3"), fs - 3)
		elif done:
			_tick(box, Color(1, 1, 1, 0.85))
		else:
			draw_rect(box, Color(1, 1, 1, 0.22), false, 1.0)
			_glyph(box, str(n), Color(1, 1, 1, 0.55), fs - 3)
		draw_string(body_font, Vector2(box.position.x + 28, y + 14), STEPS[i],
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		y += 30.0


func _wizard_pane(r: Rect2) -> void:
	var pad := Vector2(24, 24)
	var w := r.size.x - pad.x * 2.0
	var y := _content(Rect2(r.position.x + pad.x, r.position.y + pad.y, w, 220))
	var sm := met("font_size_small", 11)
	wrapped(body_font, Vector2(r.position.x + pad.x, y + 12), note(step - 1), w, sm,
		col("text_faint"))


func _wizard_button(r: Rect2, label: String, primary: bool, live := true) -> void:
	if bevel:
		_bevel(r, false, col("surface"), true)
		if primary:
			draw_rect(r.grow(-1.0), col("accent_deep"), false, 1.0)
	else:
		_plate(r, col("accent") if primary else col("surface_alt"),
			met("radius", 8), col("border"))
	var ink := col("text") if bevel or not primary else col("on_accent")
	if not live:
		ink = col("text_faint")
	draw_string(body_font, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5),
		label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, met("font_size", 14), ink)


func _card_column(r: Rect2) -> void:
	var fs := met("font_size", 14)
	var sm := met("font_size_small", 12)
	var y := r.position.y
	var cell := r.size.x / 6.0
	for i in STEPS.size():
		var n := i + 1
		var done := n < step
		var now := n == step
		var x := r.position.x + cell * float(i)
		draw_rect(Rect2(x, y + 8, cell - 8, 2),
			col("accent") if (done or now) else col("border"))
		draw_string(body_font, Vector2(x, y + 30), STEPS[i], HORIZONTAL_ALIGNMENT_LEFT,
			cell - 8, sm, col("text") if now else
			(col("text_dim") if done else col("text_faint")))
	y += 58
	draw_string(body_font, Vector2(r.position.x, y), "STEP %d OF 6" % step,
		HORIZONTAL_ALIGNMENT_LEFT, -1, sm, col("text_faint"))
	y += 26
	var hs := met("font_size_head", 18) + 4
	y += wrapped(head_font, Vector2(r.position.x, y), question(step - 1), r.size.x, hs,
		col("text")) + 6
	y += wrapped(body_font, Vector2(r.position.x, y), sub(step - 1), r.size.x, sm,
		col("text_dim")) + 18
	y = _content(Rect2(r.position.x, y, r.size.x, 220))
	wrapped(body_font, Vector2(r.position.x, y + 14), note(step - 1), r.size.x, sm,
		col("text_faint"))
	var h := tall(float(met("control_height", 34)) + 2.0)
	var by := r.position.y + r.size.y - h
	if step > 1:
		var back := Rect2(r.position.x, by, 92, h)
		_plate(back, Color(0, 0, 0, 0), met("radius", 8), col("border"))
		draw_string(body_font, Vector2(back.position.x, by + h * 0.5 + 5), "Back",
			HORIZONTAL_ALIGNMENT_CENTER, back.size.x, fs, col("text_dim"))
	var word := ("Open " + Naming.of("app.name", "Purrbox")) if step == 6 else "Next"
	var pw := 150.0 if step == 6 else 110.0
	var next := Rect2(r.position.x + r.size.x - pw, by, pw, h)
	_plate(next, col("accent"), met("radius", 8))
	draw_string(body_font, Vector2(next.position.x, by + h * 0.5 + 5), word,
		HORIZONTAL_ALIGNMENT_CENTER, next.size.x, fs, col("on_accent"))


func _title_bar(r: Rect2) -> void:
	var a := col("title_a")
	var b := col("title_b")
	var cc := col("title_c", str(c.get("title_b", "#3D91F0")))
	var rows := int(r.size.y)
	for i in rows:
		var t := float(i) / maxf(1.0, float(rows - 1))
		var shade := a.lerp(b, minf(1.0, t * 2.2)) if t < 0.45 else b.lerp(cc, (t - 0.45) / 0.55)
		draw_rect(Rect2(r.position.x, r.position.y + i, r.size.x, 1), shade)
	draw_rect(Rect2(r.position.x, r.position.y + 1, r.size.x, 1),
		col("title_gloss", "#A5C8F5"))
	var f := head_font
	var fs := met("font_size", 14) + 1
	draw_string(f, r.position + Vector2(10, r.size.y * 0.5 + fs * 0.36),
		Naming.of("app.setup", "Set up Purrbox"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		col("title_text"))
	var bw := 22.0
	var bh := 20.0
	var by := r.position.y + (r.size.y - bh) * 0.5
	var labels := ["_", "[]", "X"]
	for i in 3:
		var br := Rect2(r.position.x + r.size.x - (3 - i) * (bw + 2), by, bw, bh)
		var face := col("danger") if i == 2 else col("surface")
		_bevel(br, false, face)
		draw_string(body_font, br.position + Vector2(6, bh * 0.5 + 4), labels[i],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
			Color.WHITE if i == 2 else col("text"))


func _head_flat(r: Rect2) -> void:
	var fs := met("font_size_head", 19) - 4
	draw_string(head_font, r.position + Vector2(46, r.size.y * 0.5 + fs * 0.36),
		Naming.of("app.setup", "Set up Purrbox"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		col("text"))
	for i in 2:
		_plate(Rect2(r.position.x + 20 + i * 11, r.position.y + r.size.y * 0.5 - 3, 6, 6),
			col("accent"), met("radius", 8))
	var sm := met("font_size_small", 12)
	draw_string(body_font, r.position + Vector2(r.size.x - 56, r.size.y * 0.5 + sm * 0.36),
		"Quit", HORIZONTAL_ALIGNMENT_LEFT, -1, sm, col("text_faint"))


func _body(r: Rect2) -> void:
	var fh := FOOT_H_PHONE if phone else FOOT_H
	var foot := Rect2(r.position + Vector2(0, r.size.y - fh), Vector2(r.size.x, fh))
	var mid := Rect2(r.position, r.size - Vector2(0, fh))
	if phone:
		var strip := Rect2(mid.position, Vector2(mid.size.x, 62))
		_strip(strip)
		_pane(Rect2(mid.position + Vector2(0, 62), mid.size - Vector2(0, 62)))
		_foot(foot)
		return
	_rail(Rect2(mid.position, Vector2(RAIL_W, mid.size.y)))
	_pane(Rect2(mid.position + Vector2(RAIL_W, 0), mid.size - Vector2(RAIL_W, 0)))
	_foot(foot)


func _strip(r: Rect2) -> void:
	draw_rect(r, col("pane_body", str(c.get("bg_deep", "#000000"))))
	draw_rect(Rect2(r.position.x, r.position.y + r.size.y - 1, r.size.x, 1),
		col("pane_edge", str(c.get("border", "#000000"))))
	var cell := r.size.x / 6.0
	for i in STEPS.size():
		var n := i + 1
		var done := n < step
		var now := n == step
		var cx := r.position.x + cell * (float(i) + 0.5)
		var box := Rect2(cx - 11, r.position.y + 9, 22, 22)
		if now:
			_chip(box, col("accent"))
			_glyph(box, str(n), col("on_accent"), 11)
		else:
			_chip_outline(box, col("success") if done else col("border"))
			if done:
				_tick(box, col("text_dim"))
			else:
				_glyph(box, str(n), col("text_faint"), 11)
		var ink := col("text") if now else (col("text_dim") if done else col("text_faint"))
		draw_string(body_font, Vector2(r.position.x + cell * float(i), r.position.y + 47),
			STEPS[i], HORIZONTAL_ALIGNMENT_CENTER, cell, 10, ink)


func _rail(r: Rect2) -> void:
	draw_rect(r, col("pane_body", str(c.get("bg_deep", "#000000"))))
	draw_rect(Rect2(r.position.x + r.size.x - 1, r.position.y, 1, r.size.y),
		col("pane_edge", str(c.get("border", "#000000"))))
	var fs := met("font_size", 14)
	var y := r.position.y + 20.0
	for i in STEPS.size():
		var n := i + 1
		var done := n < step
		var now := n == step
		var box := Rect2(r.position.x + 18, y + 5, 23, 23)
		var ink := col("text_faint")
		if done:
			ink = col("text_dim")
		if now:
			ink = col("text")
		if now:
			_chip(box, col("accent"))
			_glyph(box, str(n), col("on_accent"), fs - 2)
		else:
			_chip_outline(box, col("border"))
			if done:
				_tick(box, col("text_dim"))
			else:
				_glyph(box, str(n), col("text_faint"), fs - 2)
		draw_string(body_font, Vector2(box.position.x + 34, y + 21), STEPS[i],
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		y += 33.0


func _pane(r: Rect2) -> void:
	var pad := Vector2(20, 22) if phone else Vector2(34, 30)
	var x := r.position.x + pad.x
	var y := r.position.y + pad.y
	var hs := met("font_size_head", 19)
	var w := r.size.x - pad.x * 2.0
	y += wrapped(head_font, Vector2(x, y), question(step - 1), w, hs, col("text")) + 6
	var sm := met("font_size_small", 12)
	y += wrapped(body_font, Vector2(x, y), sub(step - 1), w, sm, col("text_dim")) + 18
	y = _content(Rect2(x, y, w, 220))
	wrapped(body_font, Vector2(x, y + 14), note(step - 1), w, sm, col("text_faint"))


func _content(r: Rect2) -> float:
	var fs := met("font_size", 14)
	var sm := met("font_size_small", 12)
	match step:
		1:
			var gap := 14.0
			var cw := (r.size.x - gap) * 0.5
			if phone:
				cw = r.size.x
			var texts := [
				["Yes, this is my " + Naming.of("app.name", "Purrbox"),
				 "This machine holds the library and", "decides who gets in."],
				["No, connect me to one",
				 "Find a " + Naming.of("app.name", "Purrbox") + " already running", "somewhere else."],
			]
			for i in 2:
				var cr := Rect2(r.position.x, r.position.y + i * (106 + gap), cw, 106) \
					if phone else Rect2(r.position.x + i * (cw + gap), r.position.y, cw, 106)
				if i == 0:
					_well(cr, col("surface_alt"), col("accent"))
				else:
					_well(cr, col("surface_alt"), col("border"))
				draw_string(head_font, cr.position + Vector2(16, 30), str(texts[i][0]),
					HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col("text"))
				draw_string(body_font, cr.position + Vector2(16, 54), str(texts[i][1]),
					HORIZONTAL_ALIGNMENT_LEFT, -1, sm, col("text_dim"))
				draw_string(body_font, cr.position + Vector2(16, 54 + sm + 6), str(texts[i][2]),
					HORIZONTAL_ALIGNMENT_LEFT, -1, sm, col("text_dim"))
			return r.position.y + (106 * 2 + 14 if phone else 106)
		2:
			draw_string(body_font, r.position + Vector2(0, sm), "Name",
				HORIZONTAL_ALIGNMENT_LEFT, -1, sm, col("text_dim"))
			var fr := Rect2(r.position.x, r.position.y + sm + 8, 400, 38)
			_well(fr, col("window", str(c.get("surface_alt", "#000000"))), col("border"))
			draw_string(body_font, fr.position + Vector2(12, 25), "Ava's " + Naming.of("app.name", "Purrbox"),
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col("text"))
			draw_rect(Rect2(fr.position.x + 12 + 96, fr.position.y + 10, 1, 18), col("accent"))
			var py := fr.position.y + 58
			draw_string(body_font, Vector2(r.position.x, py), "What other people see when they find you",
				HORIZONTAL_ALIGNMENT_LEFT, -1, sm, col("text_faint"))
			var chip := Rect2(r.position.x, py + 12, 210, 34)
			_chip_box(chip, col("surface_alt"))
			_plate(Rect2(chip.position.x + 12, chip.position.y + 13, 8, 8), col("accent"),
		met("radius", 8))
			draw_string(body_font, chip.position + Vector2(28, 22), "Ava's " + Naming.of("app.name", "Purrbox"),
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col("text"))
			return chip.position.y + chip.size.y
		3:
			var rows := [
				["C:\\Users\\lwil5\\Videos", "12,480 files", col("text_dim")],
				["D:\\Media", "counting", col("text_faint")],
				["Add a folder", "", col("accent")],
			]
			var rh := tall(float(met("row_height", 40)))
			var inset := 0.0 if shape == "column" else 40.0
			var lr := Rect2(r.position.x, r.position.y, r.size.x - inset, rh * 3)
			_well(lr, col("window", str(c.get("surface_alt", "#000000"))), col("border"))
			for i in 3:
				var y := lr.position.y + i * rh
				if i > 0:
					draw_rect(Rect2(lr.position.x + 2, y, lr.size.x - 4, 1),
						col("shadow", str(c.get("border", "#000000"))))
				var label := str(rows[i][0])
				var ink: Color = rows[i][2]
				if i == 2:
					draw_rect(Rect2(lr.position.x + 2, y + 1, lr.size.x - 4, rh - 3),
						col("surface_alt") if not bevel else col("surface"))
				var lead := "+  " if i == 2 else ""
				draw_string(body_font, Vector2(lr.position.x + 14, y + rh * 0.5 + 5),
					lead + label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
					col("accent") if i == 2 else col("text"))
				if str(rows[i][1]) != "":
					draw_string(body_font, Vector2(lr.position.x, y + rh * 0.5 + 4),
						str(rows[i][1]), HORIZONTAL_ALIGNMENT_RIGHT, lr.size.x - 16,
						sm, ink)
			return lr.position.y + lr.size.y
		4:
			var av := Rect2(r.position.x, r.position.y, 84, 84)
			_chip_box(av, col("accent"))
			draw_string(head_font, av.position + Vector2(28, 56), "A",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 34, col("on_accent"))
			var fx := r.position.x + 102
			draw_string(body_font, Vector2(fx, r.position.y + sm), "Your name",
				HORIZONTAL_ALIGNMENT_LEFT, -1, sm, col("text_dim"))
			var fr2 := Rect2(fx, r.position.y + sm + 8, 300, 38)
			_well(fr2, col("window", str(c.get("surface_alt", "#000000"))), col("border"))
			draw_string(body_font, fr2.position + Vector2(12, 25), "Ava",
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col("text"))
			var sy := fr2.position.y + 56
			_switch(Rect2(fx, sy, 38, 21), true)
			draw_string(body_font, Vector2(fx + 50, sy + 15),
				"Ask for a PIN when this profile opens",
				HORIZONTAL_ALIGNMENT_LEFT, -1, sm, col("text_dim"))
			return maxf(av.position.y + av.size.y, sy + 21)
		5:
			var names := PackedStringArray()
			for sid2: String in Look.style_ids():
				names.append(Look.label_of_style(sid2))
			var ids := Look.style_ids()
			var gap2 := 11.0
			var per := 2 if phone else 4
			var pad2 := 0 if (phone or shape == "column") else 40
			var cw2 := (r.size.x - pad2 - gap2 * (per - 1)) / float(per)
			for i in 4:
				var sr := Rect2(r.position.x + (i % per) * (cw2 + gap2),
					r.position.y + (i / per) * 72, cw2, 62)
				var sid := str(ids[i]) if i < ids.size() else ""
				var on := sid == Look.style_id()
				_well(sr, col("surface_alt"), col("accent") if on else col("border"))
				for j in 3:
					var q := Rect2(sr.position.x + cw2 * 0.5 - 27 + j * 19,
						sr.position.y + 12, 16, 16)
					_chip(q, _swatch_col(sid, j))
				draw_string(body_font, Vector2(sr.position.x + 4, sr.position.y + 50),
					names[i] if i < names.size() else "", HORIZONTAL_ALIGNMENT_CENTER,
					cw2 - 8, sm if not phone else sm - 1, col("text"))
			var cy := r.position.y + (146 if phone else 74)
			var chips := ["Rail left", "Rail top", "Quiet"]
			var cx := r.position.x
			for i in 3:
				var wch := 88.0
				var chr := Rect2(cx, cy, wch, 30)
				if i == 0:
					_chip_box(chr, col("accent"))
				else:
					_chip_outline(chr, col("border"))
				draw_string(body_font, Vector2(chr.position.x, cy + 20), chips[i],
					HORIZONTAL_ALIGNMENT_CENTER, wch, sm,
					col("on_accent") if i == 0 else col("text_dim"))
				cx += wch + 9
			return cy + 30
		_:
			var pairs := [
				["This machine", "is the " + Naming.of("app.name", "Purrbox")], ["Called", "Ava's " + Naming.of("app.name", "Purrbox")],
				["Watching", "2 folders"], ["You are", "Ava, owner"],
				["Look", Look.label_of_style(Look.style_id()) + ", rail left"],
			]
			var rh2 := 30.0
			var inset2 := 0.0 if shape == "column" else 40.0
			var lr2 := Rect2(r.position.x, r.position.y, r.size.x - inset2, rh2 * 5)
			_well(lr2, col("window", str(c.get("surface_alt", "#000000"))), col("border"))
			for i in 5:
				var y2 := lr2.position.y + i * rh2
				if i > 0:
					draw_rect(Rect2(lr2.position.x + 2, y2, lr2.size.x - 4, 1),
						col("shadow", str(c.get("border", "#000000"))))
				draw_string(body_font, Vector2(lr2.position.x + 14, y2 + 20),
					str(pairs[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col("text"))
				draw_string(body_font, Vector2(lr2.position.x + lr2.size.x - 14, y2 + 19),
					str(pairs[i][1]), HORIZONTAL_ALIGNMENT_RIGHT, -1, sm, col("text_dim"))
			var br := Rect2(lr2.position.x, lr2.position.y + lr2.size.y + 18,
				lr2.size.x, 14)
			_progress(br, 0.64)
			return br.position.y + br.size.y


func _swatch_col(style_id: String, slot: int) -> Color:
	if style_id == "":
		return col("border")
	var was := Look.style_id()
	Look.set_style(style_id)
	var got := Look.color(["bg", "surface", "accent"][slot])
	Look.set_style(was)
	_pull()
	return got


func _foot(r: Rect2) -> void:
	draw_rect(r, col("surface"))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), col("border"))
	var fs := met("font_size", 14)
	var sm := met("font_size_small", 12)
	var h := tall(float(met("control_height", 34)) + 2.0)
	var y := r.position.y + (r.size.y - h) * 0.5
	if step > 1:
		var back := Rect2(r.position.x + 22, y, 86, h)
		_button(back, false)
		draw_string(body_font, Vector2(back.position.x, y + h * 0.5 + 5), "Back",
			HORIZONTAL_ALIGNMENT_CENTER, back.size.x, fs, col("text"))
	var word := ("Open " + Naming.of("app.name", "Purrbox")) if step == 6 else "Next"
	var pw := 110.0 if step < 6 else 150.0
	var next := Rect2(r.position.x + r.size.x - 22 - pw, y, pw, h)
	_button(next, true)
	draw_string(body_font, Vector2(next.position.x, y + h * 0.5 + 5), word,
		HORIZONTAL_ALIGNMENT_CENTER, next.size.x, fs,
		col("on_accent") if not bevel else col("text"))
	draw_string(body_font, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 4),
		"Step %d of 6" % step, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, sm,
		col("text_faint"))


func _button(r: Rect2, primary: bool) -> void:
	if bevel:
		_bevel(r, false, col("surface"), true)
		if primary:
			draw_rect(r.grow(-1.0), col("accent_deep"), false, 1.0)
		return
	if primary:
		_plate(r, col("accent"), met("radius", 8))
	else:
		_plate(r, col("surface_alt"), met("radius", 8), col("border"))


func _plate(r: Rect2, face: Color, radius: int, border := Color(0, 0, 0, 0)) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = face
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(1)
	sb.draw(get_canvas_item(), r)


func _bevel(r: Rect2, sunken: bool, face: Color, gradient := false) -> void:
	if gradient:
		var rows := int(r.size.y)
		var top := face.lightened(0.55)
		var bottom := face.darkened(0.07)
		for i in rows:
			var t := float(i) / maxf(1.0, float(rows - 1))
			var shade := top.lerp(face, minf(1.0, t / 0.42)) if t < 0.42 \
				else face.lerp(bottom, (t - 0.42) / 0.58)
			draw_rect(Rect2(r.position.x, r.position.y + i, r.size.x, 1), shade)
	else:
		draw_rect(r, face)
	var tl := col("dark_shadow") if sunken else col("face_hi")
	var br := col("face_hi") if sunken else col("dark_shadow")
	var tl2 := col("shadow") if sunken else face.lightened(0.35)
	var br2 := face.lightened(0.25) if sunken else col("shadow")
	_edges(r, tl, br)
	_edges(r.grow(-1.0), tl2, br2)


func _edges(r: Rect2, tl: Color, br: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), tl)
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), tl)
	draw_rect(Rect2(r.position.x, r.position.y + r.size.y - 1, r.size.x, 1), br)
	draw_rect(Rect2(r.position.x + r.size.x - 1, r.position.y, 1, r.size.y), br)


func _well(r: Rect2, face: Color, border: Color) -> void:
	if bevel:
		_bevel(r, true, face)
		return
	_plate(r, face, met("radius", 8), border)


func _chip(r: Rect2, face: Color) -> void:
	if bevel:
		_bevel(r, false, face)
		return
	_plate(r, face, met("chip_radius", 999))


func _chip_box(r: Rect2, face: Color) -> void:
	if bevel:
		_bevel(r, false, face)
		return
	_plate(r, face, met("chip_radius", 999))


func _chip_outline(r: Rect2, border: Color) -> void:
	if bevel:
		_bevel(r, false, col("surface"))
		return
	_plate(r, Color(0, 0, 0, 0), met("chip_radius", 999), border)


func _glyph(r: Rect2, s: String, ink: Color, fs: int) -> void:
	draw_string(body_font, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.38),
		s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, ink)


func _tick(r: Rect2, ink: Color) -> void:
	var o := r.position + r.size * 0.5
	var pts := PackedVector2Array([
		o + Vector2(-5, 0), o + Vector2(-1.5, 3.5), o + Vector2(5, -4)])
	draw_polyline(pts, ink, 2.0, true)


func _switch(r: Rect2, on: bool) -> void:
	if bevel:
		_bevel(r, true, col("window", "#FFFFFF"))
		var knob := Rect2(r.position.x + (r.size.x - 17 if on else 2), r.position.y + 2, 15, 17)
		_bevel(knob, false, col("surface"))
		return
	_plate(r, col("accent") if on else col("surface_alt"), met("radius", 8), col("border"))
	var knob := Rect2(r.position.x + (r.size.x - 17 if on else 2), r.position.y + 2, 15, 17)
	_plate(knob, col("on_accent") if on else col("text_faint"), met("radius", 8))


func _progress(r: Rect2, ratio: float) -> void:
	if bevel:
		_bevel(r, true, col("progress_bg", "#D6D2C2"))
		var inner := r.grow(-3.0)
		var blocks := int(inner.size.x * ratio / 11.0)
		for i in blocks:
			draw_rect(Rect2(inner.position.x + i * 11, inner.position.y, 9, inner.size.y),
				col("progress", str(c.get("accent", "#00B000"))))
		return
	_plate(r, col("surface_alt"), 999, col("border"))
	if ratio > 0.0:
		_plate(Rect2(r.position, Vector2(r.size.x * ratio, r.size.y)), col("accent"), 999)
