extends StyleBox

enum Kind { RAISED, SUNKEN, GROOVE, FLAT }

@export var kind: Kind = Kind.RAISED
@export var face := Color(0.925, 0.914, 0.847)
@export var light := Color(1, 1, 1)
@export var shade := Color(0.675, 0.659, 0.600)
@export var dark := Color(0.443, 0.435, 0.392)
@export var outline := Color(0, 0, 0, 0)
@export var glow := Color(0, 0, 0, 0)
@export var underline := Color(0, 0, 0, 0)
@export var top_line := Color(0, 0, 0, 0)
@export var thickness := 2
@export var gradient := false
@export var notch := false
@export var behind := Color(0, 0, 0, 0)
@export var sunken := false
@export var flat := false


func _draw(to: RID, rect: Rect2) -> void:
	var k := kind
	if flat:
		k = Kind.FLAT
	elif sunken:
		k = Kind.SUNKEN

	if gradient:
		_gradient(to, rect)
	else:
		RenderingServer.canvas_item_add_rect(to, rect, face)

	if k == Kind.FLAT:
		if outline.a > 0.0:
			_edge(to, rect, outline, outline)
		return

	match k:
		Kind.RAISED:
			_edge(to, rect, light, dark)
			if thickness > 1:
				_edge(to, rect.grow(-1.0), face.lightened(0.35), shade)
		Kind.SUNKEN:
			_edge(to, rect, shade, light)
			if thickness > 1:
				_edge(to, rect.grow(-1.0), dark, face.lightened(0.25))
		Kind.GROOVE:
			_edge(to, rect, shade, light)
			_edge(to, rect.grow(-1.0), light, shade)

	if outline.a > 0.0:
		_edge(to, rect, outline, outline)
	if glow.a > 0.0:
		_edge(to, rect.grow(-1.0), glow, glow)
	if underline.a > 0.0:
		RenderingServer.canvas_item_add_rect(to, Rect2(
			rect.position.x + 2.0, rect.position.y + rect.size.y - 4.0,
			maxf(rect.size.x - 4.0, 0.0), 2.0), underline)
	if top_line.a > 0.0:
		RenderingServer.canvas_item_add_rect(to, Rect2(
			rect.position.x + 1.0, rect.position.y + 1.0,
			maxf(rect.size.x - 2.0, 0.0), 2.0), top_line)
	if notch:
		_notch(to, rect)


func _gradient(to: RID, r: Rect2) -> void:
	var top := face.lightened(0.55)
	var bottom := face.darkened(0.07)
	var split := r.position.y + r.size.y * 0.42
	_quad(to, Rect2(r.position, Vector2(r.size.x, split - r.position.y)), top, face)
	_quad(to, Rect2(Vector2(r.position.x, split),
		Vector2(r.size.x, r.position.y + r.size.y - split)), face, bottom)


func _quad(to: RID, r: Rect2, c_top: Color, c_bottom: Color) -> void:
	if r.size.y <= 0.0 or r.size.x <= 0.0:
		return
	RenderingServer.canvas_item_add_polygon(to, PackedVector2Array([
		r.position,
		Vector2(r.position.x + r.size.x, r.position.y),
		Vector2(r.position.x + r.size.x, r.position.y + r.size.y),
		Vector2(r.position.x, r.position.y + r.size.y)]),
		PackedColorArray([c_top, c_top, c_bottom, c_bottom]))


func _notch(to: RID, r: Rect2) -> void:
	if behind.a <= 0.0:
		return
	for corner: Vector2 in [
			r.position,
			Vector2(r.position.x + r.size.x - 1.0, r.position.y),
			Vector2(r.position.x, r.position.y + r.size.y - 1.0),
			Vector2(r.position.x + r.size.x - 1.0, r.position.y + r.size.y - 1.0)]:
		RenderingServer.canvas_item_add_rect(to, Rect2(corner, Vector2(1, 1)), behind)


func _edge(to: RID, r: Rect2, tl: Color, br: Color) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	RenderingServer.canvas_item_add_rect(to, Rect2(r.position.x, r.position.y, r.size.x, 1), tl)
	RenderingServer.canvas_item_add_rect(to, Rect2(r.position.x, r.position.y, 1, r.size.y), tl)
	RenderingServer.canvas_item_add_rect(
		to, Rect2(r.position.x, r.position.y + r.size.y - 1, r.size.x, 1), br)
	RenderingServer.canvas_item_add_rect(
		to, Rect2(r.position.x + r.size.x - 1, r.position.y, 1, r.size.y), br)
