extends "res://Tests/test_case.gd"

const ListScript := preload("res://UI/virtual_list.gd")

var _list: Control
var _made := 0
var _fills: Array[int] = []


func setup() -> void:
	_made = 0
	_fills.clear()
	_list = ListScript.new()
	_list.size = Vector2(400, 400)
	_list.row_height = 40.0
	tree.root.add_child(_list)


func teardown() -> void:
	if is_instance_valid(_list):
		tree.root.remove_child(_list)
		_list.queue_free()
	_list = null


func _source(n: int) -> void:
	_list.set_source(n,
		func() -> Control:
			_made += 1
			var c := Label.new()
			return c,
		func(c: Control, i: int) -> void:
			_fills.append(i)
			(c as Label).text = "row " + str(i))
	_list.size = Vector2(400, 400)
	_list._relayout()


func test_empty_source_draws_nothing() -> void:
	_source(0)
	eq(_list.count(), 0, "no items")
	eq(_list.stats()["live"], 0, "nothing live")
	eq(_list.max_offset(), 0.0, "nothing to scroll")


func test_only_visible_rows_are_built() -> void:
	_source(200000)
	var live: int = _list.stats()["live"]
	gt(float(live), 0.0, "some rows are live")
	lte(float(live), 24.0, "a 400 tall list of 40 tall rows builds about ten, not 200000")
	lte(float(_made), 24.0, "and made about ten controls")


func test_content_height_is_right() -> void:
	_source(100)
	eq(_list.content_height(), 100.0 * 40.0, "one hundred rows of forty")
	eq(_list.max_offset(), 100.0 * 40.0 - 400.0, "scrollable by the overflow")


func test_scrolling_recycles_rather_than_building() -> void:
	_source(200000)
	var made_at_first: int = _made
	for i in 40:
		_list.scroll_by(200.0, false)
	var made_after: int = _made
	lte(float(made_after - made_at_first), 8.0,
		"scrolling 8000 pixels built almost no new controls")
	gt(float(_list.stats()["filled"]), 20.0, "but it did refill them")


func test_scroll_is_clamped() -> void:
	_source(100)
	_list.scroll_to_offset(-9999.0, false)
	eq(_list.offset(), 0.0, "cannot scroll above the top")
	_list.scroll_to_offset(9999999.0, false)
	eq(_list.offset(), _list.max_offset(), "cannot scroll past the end")


func test_scroll_to_item_brings_it_into_view() -> void:
	_source(1000)
	_list.scroll_to_item(500, false)
	var span: Vector2i = _list.visible_range()
	ok(span.x <= 500 and 500 <= span.y, "item 500 is in the visible range")


func test_scroll_to_item_already_visible_does_not_move() -> void:
	_source(1000)
	_list.scroll_to_offset(0.0, false)
	_list.scroll_to_item(2, false)
	eq(_list.offset(), 0.0, "an item already on screen does not scroll the list")


func test_item_at_finds_the_right_row() -> void:
	_source(1000)
	eq(_list.item_at(Vector2(10, 0)), 0, "top of the list is item 0")
	eq(_list.item_at(Vector2(10, 45)), 1, "forty five pixels down is item 1")
	eq(_list.item_at(Vector2(10, 399)), 9, "bottom of a 400 tall view is item 9")
	eq(_list.item_at(Vector2(10, -5)), -1, "above the list is nothing")


func test_item_at_follows_scrolling() -> void:
	_source(1000)
	_list.scroll_to_offset(400.0, false)
	eq(_list.item_at(Vector2(10, 0)), 10, "after scrolling one screen, the top row is item 10")


func test_columns_make_a_grid() -> void:
	_list.columns = 4
	_source(100)
	eq(_list.rows(), 25, "one hundred items in four columns is twenty five rows")
	eq(_list.content_height(), 25.0 * 40.0, "height follows the row count, not the item count")
	eq(_list.item_at(Vector2(10, 10)), 0, "top left is item 0")
	eq(_list.item_at(Vector2(310, 10)), 3, "top right is item 3")
	eq(_list.item_at(Vector2(10, 50)), 4, "second row starts at item 4")


func test_grid_builds_only_what_is_seen() -> void:
	_list.columns = 5
	_source(200000)
	lte(float(_list.stats()["live"]), 80.0, "a grid still only builds what fits plus a margin")


func test_set_count_keeps_the_view_valid() -> void:
	_source(1000)
	_list.scroll_to_offset(_list.max_offset(), false)
	_list.set_count(10)
	lte(float(_list.offset()), _list.max_offset(),
		"shrinking the source pulls the view back into range")
	eq(_list.count(), 10, "count updated")


func test_refresh_refills_without_rebuilding() -> void:
	_source(1000)
	var made_before: int = _made
	_fills.clear()
	_list.refresh()
	eq(_made, made_before, "refresh builds nothing new")
	gt(float(_fills.size()), 0.0, "but it does refill what is on screen")


func test_activated_fires_on_a_click() -> void:
	_source(1000)
	var got: Array[int] = []
	_list.activated.connect(func(i: int) -> void: got.append(i))
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = Vector2(10, 45)
	_list._gui_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(10, 45)
	_list._gui_input(up)
	eq(got.size(), 1, "one activation")
	if got.size() > 0:
		eq(got[0], 1, "on the row that was clicked")


func test_a_drag_does_not_activate() -> void:
	_source(1000)
	var got: Array[int] = []
	_list.activated.connect(func(i: int) -> void: got.append(i))
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = Vector2(10, 45)
	_list._gui_input(down)
	var move := InputEventMouseMotion.new()
	move.position = Vector2(10, 200)
	_list._gui_input(move)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(10, 200)
	_list._gui_input(up)
	eq(got.size(), 0, "dragging to scroll is not a click")


func test_right_click_asks_for_a_menu() -> void:
	_source(1000)
	var got: Array[int] = []
	_list.context.connect(func(i: int, _at: Vector2) -> void: got.append(i))
	var rc := InputEventMouseButton.new()
	rc.button_index = MOUSE_BUTTON_RIGHT
	rc.pressed = true
	rc.position = Vector2(10, 85)
	_list._gui_input(rc)
	eq(got.size(), 1, "one context request")
	if got.size() > 0:
		eq(got[0], 2, "on the right row")


func test_hover_follows_the_mouse() -> void:
	_source(1000)
	var seen: Array[int] = []
	_list.hovered.connect(func(i: int) -> void: seen.append(i))
	var m := InputEventMouseMotion.new()
	m.position = Vector2(10, 45)
	_list._gui_input(m)
	eq(_list.hovered_item(), 1, "hovering row 1")
	m.position = Vector2(10, 125)
	_list._gui_input(m)
	eq(_list.hovered_item(), 3, "hovering row 3")
	eq(seen.size(), 2, "two hover changes reported")


func test_hover_does_not_repeat_on_the_same_row() -> void:
	_source(1000)
	var seen: Array[int] = []
	_list.hovered.connect(func(i: int) -> void: seen.append(i))
	for y in [45, 50, 60, 70]:
		var m := InputEventMouseMotion.new()
		m.position = Vector2(10, y)
		_list._gui_input(m)
	eq(seen.size(), 1, "moving within one row reports the hover once")


func test_wheel_scrolls() -> void:
	_source(1000)
	var before: float = _list.offset()
	var w := InputEventMouseButton.new()
	w.button_index = MOUSE_BUTTON_WHEEL_DOWN
	w.pressed = true
	w.position = Vector2(10, 10)
	_list._gui_input(w)
	var moved := await wait_until(func() -> bool: return _list.offset() > before, 600)
	ok(moved, "the wheel moved the list down")


func test_smooth_scroll_settles_exactly() -> void:
	_source(1000)
	_list.scroll_to_offset(1234.0, true)
	var settled := await wait_until(func() -> bool:
		return absf(_list.offset() - 1234.0) < 0.001, 3000)
	ok(settled, "a smooth scroll lands exactly on its target rather than near it")


func test_smooth_scroll_stops_processing_when_done() -> void:
	_source(1000)
	_list.scroll_to_offset(500.0, true)
	await wait_until(func() -> bool: return absf(_list.offset() - 500.0) < 0.001, 3000)
	await frames(3)
	no(_list.is_processing(), "the list stops running every frame once it has settled")


func test_end_and_home_keys() -> void:
	_source(1000)
	var bottom: float = _list.max_offset()
	var k := InputEventKey.new()
	k.keycode = KEY_END
	k.pressed = true
	_list._gui_input(k)
	var at_end := await wait_until(func() -> bool:
		return absf(_list.offset() - bottom) < 0.001, 3000)
	ok(at_end, "End goes to the bottom")
	var h := InputEventKey.new()
	h.keycode = KEY_HOME
	h.pressed = true
	_list._gui_input(h)
	var at_top := await wait_until(func() -> bool: return _list.offset() < 0.001, 3000)
	ok(at_top, "Home goes back to the top")


func test_resizing_relayouts() -> void:
	_source(1000)
	var live_before: int = _list.stats()["live"]
	_list.size = Vector2(400, 800)
	_list._relayout()
	gt(float(_list.stats()["live"]), float(live_before), "a taller list shows more rows")


func test_source_swap_releases_the_old_rows() -> void:
	_source(1000)
	_source(3)
	eq(_list.count(), 3, "the new source took")
	lte(float(_list.stats()["live"]), 3.0, "and only three rows are live")
