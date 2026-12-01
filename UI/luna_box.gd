extends StyleBox

@export var radius := 3
@export var edge := Color(0.0, 0.235, 0.455)
@export var stops: Array = []
@export var rings: Array = []


func _draw(to: RID, rect: Rect2) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	_shape(to, rect, edge, -1)
	_shape(to, rect.grow(-1.0), Color(0, 0, 0, 0), 0)
	for i in rings.size():
		var pair: Array = rings[i]
		if pair.size() < 2:
			continue
		_ring(to, rect.grow(-1.0 - float(i)), pair[0], pair[1])


func _inset(row: float, height: float) -> float:
	var r := float(radius)
	var d := minf(row, height - 1.0 - row)
	if d >= r:
		return 0.0
	var y := r - d - 0.5
	return maxf(0.0, r - sqrt(maxf(0.0, r * r - y * y)))


func _middle(rows: int) -> Vector2i:
	var r := radius
	return Vector2i(mini(r, rows), maxi(r, rows - r))


func _shape(to: RID, r: Rect2, solid: Color, mode: int) -> void:
	var rows := int(r.size.y)
	if rows <= 0:
		return
	var mid := _middle(rows)
	for i in rows:
		if i == mid.x and mid.y > mid.x:
			_span(to, r, rows, mid, solid, mode)
		if i >= mid.x and i < mid.y:
			continue
		var inset := roundf(_inset(float(i), r.size.y))
		var w := r.size.x - inset * 2.0
		if w <= 0.0:
			continue
		var col := solid if mode == -1 else _at(float(i) / maxf(1.0, float(rows - 1)))
		if col.a <= 0.0:
			continue
		RenderingServer.canvas_item_add_rect(to, Rect2(r.position.x + inset, r.position.y + float(i), w, 1.0), col)


func _span(to: RID, r: Rect2, rows: int, mid: Vector2i, solid: Color, mode: int) -> void:
	var top := r.position.y + float(mid.x)
	var bottom := r.position.y + float(mid.y)
	if mode == -1:
		if solid.a > 0.0:
			RenderingServer.canvas_item_add_rect(to, Rect2(r.position.x, top, r.size.x, bottom - top), solid)
		return
	var scale := maxf(1.0, float(rows - 1))
	var cuts: Array[float] = [top, bottom]
	for stop: Array in stops:
		var y := r.position.y + float(stop[0]) * scale + 0.5
		if y > top and y < bottom:
			cuts.append(y)
	cuts.sort()
	for k in range(cuts.size() - 1):
		var y0: float = cuts[k]
		var y1: float = cuts[k + 1]
		if y1 - y0 <= 0.0:
			continue
		var c0 := _at((y0 - r.position.y - 0.5) / scale)
		var c1 := _at((y1 - r.position.y - 0.5) / scale)
		RenderingServer.canvas_item_add_polygon(to, PackedVector2Array([
			Vector2(r.position.x, y0), Vector2(r.position.x + r.size.x, y0),
			Vector2(r.position.x + r.size.x, y1), Vector2(r.position.x, y1)]),
			PackedColorArray([c0, c0, c1, c1]))


func _ring(to: RID, r: Rect2, tl: Color, br: Color) -> void:
	if r.size.x <= 2.0 or r.size.y <= 2.0:
		return
	var rows := int(r.size.y)
	var mid := _middle(rows)
	var lo := maxi(mid.x, 1)
	var hi := mini(mid.y, rows - 1)
	if hi > lo:
		var y := r.position.y + float(lo)
		var h := float(hi - lo)
		RenderingServer.canvas_item_add_rect(to, Rect2(r.position.x, y, 1.0, h), tl)
		RenderingServer.canvas_item_add_rect(to, Rect2(r.position.x + r.size.x - 1.0, y, 1.0, h), br)
	for i in rows:
		if i >= lo and i < hi:
			continue
		var inset := roundf(_inset(float(i), r.size.y))
		var x := r.position.x + inset
		var w := r.size.x - inset * 2.0
		if w <= 0.0:
			continue
		var y := r.position.y + float(i)
		if i == 0:
			RenderingServer.canvas_item_add_rect(to, Rect2(x, y, w, 1.0), tl)
		elif i == rows - 1:
			RenderingServer.canvas_item_add_rect(to, Rect2(x, y, w, 1.0), br)
		else:
			RenderingServer.canvas_item_add_rect(to, Rect2(x, y, 1.0, 1.0), tl)
			RenderingServer.canvas_item_add_rect(to, Rect2(x + w - 1.0, y, 1.0, 1.0), br)


func _at(t: float) -> Color:
	if stops.is_empty():
		return Color(0.925, 0.914, 0.847)
	var prev: Array = stops[0]
	if t <= float(prev[0]):
		return prev[1]
	for i in range(1, stops.size()):
		var cur: Array = stops[i]
		var a := float(prev[0])
		var b := float(cur[0])
		if t <= b:
			var span := maxf(0.0001, b - a)
			return (prev[1] as Color).lerp(cur[1] as Color, (t - a) / span)
		prev = cur
	return prev[1]
