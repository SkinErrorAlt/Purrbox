extends Control

signal activated(item: int)
signal context(item: int, at: Vector2)
signal hovered(item: int)
signal scrolled(offset: float)

const CHASE := 14.0
const SNAP_BELOW := 0.5
const OVERSCAN := 2

@export var row_height := 40.0
@export var columns := 1
@export var gap_x := 0.0
@export var gap_y := 0.0
@export var pad := Vector2(0, 0)
@export var wheel_step := 120.0
@export var smooth := true

var _count := 0
var _make := Callable()
var _fill := Callable()
var _pool: Array[Control] = []
var _live := {}
var _offset := 0.0
var _target := 0.0
var _hover := -1
var _dragging := false
var _drag_from := 0.0
var _drag_at := 0.0
var _built := 0
var _filled := 0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	resized.connect(_relayout)
	set_process(false)


func set_source(count: int, make: Callable, fill: Callable) -> void:
	_release_all()
	_count = maxi(0, count)
	_make = make
	_fill = fill
	_offset = 0.0
	_target = 0.0
	_relayout()


func set_count(count: int) -> void:
	_count = maxi(0, count)
	_target = clampf(_target, 0.0, max_offset())
	_offset = clampf(_offset, 0.0, max_offset())
	_relayout()


func count() -> int:
	return _count


func refresh() -> void:
	for i: int in _live.keys():
		if _fill.is_valid():
			_fill.call(_live[i], i)
			_filled += 1


func rebuild() -> void:
	_release_all()
	_relayout()


func stats() -> Dictionary:
	return {"built": _built, "filled": _filled, "live": _live.size(), "pooled": _pool.size()}


func rows() -> int:
	return int(ceil(float(_count) / float(maxi(1, columns))))


func step_y() -> float:
	return row_height + gap_y


func content_height() -> float:
	if _count <= 0:
		return 0.0
	return rows() * step_y() - gap_y + pad.y * 2.0


func max_offset() -> float:
	return maxf(0.0, content_height() - size.y)


func offset() -> float:
	return _offset


func first_visible() -> int:
	if _count <= 0:
		return -1
	return clampi(int(floor((_offset - pad.y) / step_y())) * columns, 0, _count - 1)


func visible_range() -> Vector2i:
	if _count <= 0 or size.y <= 0.0:
		return Vector2i(0, -1)
	var first_row := maxi(0, int(floor((_offset - pad.y) / step_y())) - OVERSCAN)
	var last_row := mini(rows() - 1,
		int(ceil((_offset - pad.y + size.y) / step_y())) + OVERSCAN)
	if last_row < first_row:
		return Vector2i(0, -1)
	return Vector2i(first_row * columns, mini(_count - 1, (last_row + 1) * columns - 1))


func scroll_to_offset(v: float, animate := true) -> void:
	_target = clampf(v, 0.0, max_offset())
	if animate and smooth:
		set_process(true)
	else:
		_offset = _target
		_relayout()
		scrolled.emit(_offset)


func scroll_by(dy: float, animate := true) -> void:
	scroll_to_offset(_target + dy, animate)


func scroll_to_item(i: int, animate := true) -> void:
	if _count <= 0:
		return
	var row := int(floor(float(clampi(i, 0, _count - 1)) / float(maxi(1, columns))))
	var top := pad.y + row * step_y()
	var bottom := top + row_height
	if top < _target:
		scroll_to_offset(top - pad.y, animate)
	elif bottom > _target + size.y:
		scroll_to_offset(bottom - size.y + pad.y, animate)


func item_rect(i: int) -> Rect2:
	var col := i % maxi(1, columns)
	var row := int(floor(float(i) / float(maxi(1, columns))))
	var w := _column_width()
	return Rect2(pad.x + col * (w + gap_x), pad.y + row * step_y() - _offset, w, row_height)


func item_at(local: Vector2) -> int:
	if _count <= 0:
		return -1
	var y := local.y + _offset - pad.y
	if y < 0.0:
		return -1
	var row := int(floor(y / step_y()))
	if y - row * step_y() > row_height:
		return -1
	var w := _column_width()
	var x := local.x - pad.x
	if x < 0.0:
		return -1
	var col := int(floor(x / (w + gap_x)))
	if col < 0 or col >= columns:
		return -1
	if x - col * (w + gap_x) > w:
		return -1
	var i := row * columns + col
	return i if i >= 0 and i < _count else -1


func _column_width() -> float:
	var c := maxi(1, columns)
	return (size.x - pad.x * 2.0 - gap_x * (c - 1)) / float(c)


func _process(delta: float) -> void:
	var d := _target - _offset
	if absf(d) < SNAP_BELOW:
		_offset = _target
		set_process(false)
		_relayout()
		scrolled.emit(_offset)
		_refresh_hover()
		return
	_offset += d * (1.0 - exp(-CHASE * delta))
	_relayout()
	scrolled.emit(_offset)


func _relayout() -> void:
	if not _make.is_valid():
		return
	var span := visible_range()
	if span.y < span.x:
		_release_all()
		return

	for i: int in _live.keys():
		if i < span.x or i > span.y:
			_release(i)

	for i in range(span.x, span.y + 1):
		var c: Control = _live.get(i)
		if c == null:
			c = _acquire()
			_live[i] = c
			if _fill.is_valid():
				_fill.call(c, i)
				_filled += 1
		var r := item_rect(i)
		c.position = r.position
		c.size = r.size


func _acquire() -> Control:
	if not _pool.is_empty():
		var c: Control = _pool.pop_back()
		c.visible = true
		return c
	var made: Control = _make.call()
	if made == null:
		made = Control.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(made)
	_built += 1
	return made


func _release(i: int) -> void:
	var c: Control = _live.get(i)
	if c == null:
		return
	_live.erase(i)
	c.visible = false
	_pool.push_back(c)


func _release_all() -> void:
	for i: int in _live.keys():
		var c: Control = _live[i]
		c.visible = false
		_pool.push_back(c)
	_live.clear()


func _refresh_hover() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var local := get_local_mouse_position()
	if not Rect2(Vector2.ZERO, size).has_point(local):
		if _hover != -1:
			_hover = -1
			hovered.emit(-1)
		return
	var i := item_at(local)
	if i != _hover:
		_hover = i
		hovered.emit(i)


func hovered_item() -> int:
	return _hover


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					scroll_by(wheel_step * mb.factor if mb.factor > 0.0 else wheel_step)
					accept_event()
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					scroll_by(-(wheel_step * mb.factor if mb.factor > 0.0 else wheel_step))
					accept_event()
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					grab_focus()
					_dragging = true
					_drag_from = mb.position.y
					_drag_at = _target
				else:
					_dragging = false
					var i := item_at(mb.position)
					if i >= 0 and absf(mb.position.y - _drag_from) < 4.0:
						activated.emit(i)
					accept_event()
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					var i := item_at(mb.position)
					if i >= 0:
						context.emit(i, mb.position)
						accept_event()
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if _dragging and absf(mm.position.y - _drag_from) > 4.0:
			scroll_to_offset(_drag_at - (mm.position.y - _drag_from), false)
		var i := item_at(mm.position)
		if i != _hover:
			_hover = i
			hovered.emit(i)
	elif e is InputEventKey and (e as InputEventKey).pressed:
		var k := e as InputEventKey
		match k.keycode:
			KEY_PAGEDOWN:
				scroll_by(size.y)
				accept_event()
			KEY_PAGEUP:
				scroll_by(-size.y)
				accept_event()
			KEY_HOME:
				scroll_to_offset(0.0)
				accept_event()
			KEY_END:
				scroll_to_offset(max_offset())
				accept_event()
			KEY_DOWN:
				scroll_by(step_y())
				accept_event()
			KEY_UP:
				scroll_by(-step_y())
				accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		if _hover != -1:
			_hover = -1
			hovered.emit(-1)
