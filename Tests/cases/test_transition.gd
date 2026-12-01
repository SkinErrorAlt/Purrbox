extends "res://Tests/test_case.gd"

const Move := preload("res://UI/transition.gd")

var _host: Control
var _move: RefCounted


func setup() -> void:
	_host = Control.new()
	_host.size = Vector2(800, 600)
	tree.root.add_child(_host)
	_move = Move.new()


func teardown() -> void:
	if _move != null:
		_move.skip()
	if is_instance_valid(_host):
		tree.root.remove_child(_host)
		_host.queue_free()
	_host = null
	_move = null


func _screen(named: String) -> Control:
	var c := ColorRect.new()
	c.name = named
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_host.add_child(c)
	return c


func test_none_lands_at_once() -> void:
	var a := _screen("a")
	var b := _screen("b")
	_move.play(_host, a, b, {"kind": "none", "msec": 0})
	no(_move.is_playing(), "nothing is animating")
	await frames(2)
	no(is_instance_valid(a), "the old screen was freed")
	eq(b.modulate.a, 1.0, "the new screen is fully visible")


func test_zero_duration_behaves_like_none() -> void:
	var a := _screen("a")
	var b := _screen("b")
	_move.play(_host, a, b, {"kind": "fade", "msec": 0})
	no(_move.is_playing(), "a zero length fade does not animate")
	await frames(2)
	no(is_instance_valid(a), "and still frees the old screen")


func test_fade_animates_then_lands() -> void:
	var a := _screen("a")
	var b := _screen("b")
	_move.play(_host, a, b, {"kind": "fade", "msec": 120})
	ok(_move.is_playing(), "it is animating")
	lte(b.modulate.a, 0.5, "the new screen starts mostly transparent")
	var done := await wait_until(func() -> bool: return not _move.is_playing(), 2000)
	ok(done, "the transition finished")
	eq(b.modulate.a, 1.0, "and the new screen ends fully visible")
	eq(b.position, Vector2.ZERO, "at rest")
	eq(b.scale, Vector2.ONE, "and unscaled")


func test_the_old_screen_is_freed_after() -> void:
	var a := _screen("a")
	var b := _screen("b")
	_move.play(_host, a, b, {"kind": "fade", "msec": 90})
	ok(is_instance_valid(a), "the old screen is still there during the move")
	await wait_until(func() -> bool: return not _move.is_playing(), 2000)
	await frames(3)
	no(is_instance_valid(a), "and gone after")
	eq(_host.get_child_count(), 1, "exactly one screen is left")


func test_the_old_screen_stops_eating_clicks() -> void:
	var a := _screen("a")
	a.mouse_filter = Control.MOUSE_FILTER_STOP
	var b := _screen("b")
	_move.play(_host, a, b, {"kind": "fade", "msec": 200})
	eq(a.mouse_filter, Control.MOUSE_FILTER_IGNORE,
		"the screen on its way out cannot swallow a click meant for the new one")


func test_finished_fires_once() -> void:
	var a := _screen("a")
	var b := _screen("b")
	var hits := [0]
	_move.finished.connect(func() -> void: hits[0] += 1)
	_move.play(_host, a, b, {"kind": "fade", "msec": 80})
	await wait_until(func() -> bool: return not _move.is_playing(), 2000)
	await frames(3)
	eq(hits[0], 1, "finished fired exactly once")


func test_interrupting_lands_correctly() -> void:
	var a := _screen("a")
	var b := _screen("b")
	_move.play(_host, a, b, {"kind": "fade", "msec": 400})
	await frames(2)
	var c := _screen("c")
	_move.play(_host, b, c, {"kind": "fade", "msec": 80})
	await wait_until(func() -> bool: return not _move.is_playing(), 2000)
	await frames(3)
	no(is_instance_valid(a), "the first old screen was freed")
	no(is_instance_valid(b), "the second old screen was freed")
	ok(is_instance_valid(c), "the newest screen survived")
	eq(c.modulate.a, 1.0, "and it is fully visible")
	eq(_host.get_child_count(), 1, "no screens leaked")


func test_many_interruptions_leak_nothing() -> void:
	var last: Control = _screen("s0")
	for i in range(1, 12):
		var next := _screen("s" + str(i))
		_move.play(_host, last, next, {"kind": "slide", "msec": 300})
		await frames(2)
		last = next
	_move.skip()
	await frames(4)
	eq(_host.get_child_count(), 1, "twelve rapid moves left exactly one screen")
	ok(is_instance_valid(last), "and it is the last one")


func test_skip_lands_immediately() -> void:
	var a := _screen("a")
	var b := _screen("b")
	_move.play(_host, a, b, {"kind": "fade", "msec": 3000})
	_move.skip()
	no(_move.is_playing(), "skipping stops it")
	await frames(3)
	no(is_instance_valid(a), "the old screen is gone")
	eq(b.modulate.a, 1.0, "and the new one is fully visible, not stuck part way")


func test_skip_when_nothing_is_playing_is_safe() -> void:
	_move.skip()
	_move.skip()
	ok(true, "skipping nothing does not crash")


func test_every_kind_lands() -> void:
	for kind: String in Move.KINDS:
		var a := _screen("a_" + kind)
		var b := _screen("b_" + kind)
		_move.play(_host, a, b, {"kind": kind, "msec": 60})
		await wait_until(func() -> bool: return not _move.is_playing(), 2000)
		await frames(3)
		eq(b.modulate.a, 1.0, kind + " ends fully visible")
		eq(b.position, Vector2.ZERO, kind + " ends at rest")
		eq(b.scale, Vector2.ONE, kind + " ends unscaled")
		no(is_instance_valid(a), kind + " freed the old screen")
		b.queue_free()
		await frames(2)


func test_an_unknown_kind_falls_back_to_fade() -> void:
	var a := _screen("a")
	var b := _screen("b")
	_move.play(_host, a, b, {"kind": "a_kind_nobody_wrote", "msec": 80})
	ok(_move.is_playing(), "an unknown kind still animates rather than doing nothing odd")
	await wait_until(func() -> bool: return not _move.is_playing(), 2000)
	eq(b.modulate.a, 1.0, "and lands correctly")


func test_a_null_old_screen_is_fine() -> void:
	var b := _screen("b")
	_move.play(_host, null, b, {"kind": "fade", "msec": 60})
	await wait_until(func() -> bool: return not _move.is_playing(), 2000)
	eq(b.modulate.a, 1.0, "the very first screen still fades in")


func test_playing_over_a_freed_screen_does_not_crash() -> void:
	var a := _screen("a")
	var b := _screen("b")
	_move.play(_host, a, b, {"kind": "fade", "msec": 400})
	await frames(1)
	b.free()
	var c := _screen("c")
	_move.play(_host, b, c, {"kind": "fade", "msec": 60})
	await wait_until(func() -> bool: return not _move.is_playing(), 3000)
	await frames(3)
	ok(is_instance_valid(c), "the newest screen survived a freed reference")
	eq(c.modulate.a, 1.0, "and landed")


func test_a_freed_new_screen_lands_without_crashing() -> void:
	var a := _screen("a")
	var b := _screen("b")
	b.free()
	_move.play(_host, a, b, {"kind": "fade", "msec": 80})
	await frames(3)
	no(_move.is_playing(), "a move with nothing to move to lands at once instead of animating")
	ok(true, "and did not crash")
