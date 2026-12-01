extends RefCounted

signal finished()

const KINDS := ["none", "fade", "slide", "slide_back", "fade_scale"]

var _tween: Tween
var _host: Variant = null
var _old: Variant = null
var _new: Variant = null
var _playing := false


func is_playing() -> bool:
	return _playing


func play(host: Variant, old_screen: Variant, new_screen: Variant, spec: Dictionary) -> void:
	skip()

	_host = host if _alive(host) else null
	_old = old_screen if _alive(old_screen) else null
	_new = new_screen if _alive(new_screen) else null

	var kind := str(spec.get("kind", "fade"))
	var msec := maxi(0, int(spec.get("msec", 160)))
	if not KINDS.has(kind):
		kind = "fade"

	if _alive(_old):
		(_old as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

	if msec == 0 or kind == "none" or not _alive(_new) or not _alive(_host):
		_land()
		return

	var secs := float(msec) / 1000.0
	var w: float = (_host as Control).size.x

	_reset(_new)
	_playing = true
	_tween = (_host as Control).create_tween()
	_tween.set_parallel(true)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)

	match kind:
		"fade":
			_new.modulate.a = 0.0
			_tween.tween_property(_new, "modulate:a", 1.0, secs)
			if _alive(_old):
				_tween.tween_property(_old, "modulate:a", 0.0, secs * 0.75)
		"slide":
			_new.position.x = w * 0.06
			_new.modulate.a = 0.0
			_tween.tween_property(_new, "position:x", 0.0, secs)
			_tween.tween_property(_new, "modulate:a", 1.0, secs * 0.8)
			if _alive(_old):
				_tween.tween_property(_old, "position:x", -w * 0.04, secs)
				_tween.tween_property(_old, "modulate:a", 0.0, secs * 0.6)
		"slide_back":
			_new.position.x = -w * 0.06
			_new.modulate.a = 0.0
			_tween.tween_property(_new, "position:x", 0.0, secs)
			_tween.tween_property(_new, "modulate:a", 1.0, secs * 0.8)
			if _alive(_old):
				_tween.tween_property(_old, "position:x", w * 0.04, secs)
				_tween.tween_property(_old, "modulate:a", 0.0, secs * 0.6)
		"fade_scale":
			_new.pivot_offset = _new.size * 0.5
			_new.scale = Vector2(0.985, 0.985)
			_new.modulate.a = 0.0
			_tween.tween_property(_new, "scale", Vector2.ONE, secs)
			_tween.tween_property(_new, "modulate:a", 1.0, secs * 0.8)
			if _alive(_old):
				_tween.tween_property(_old, "modulate:a", 0.0, secs * 0.6)

	_tween.chain().tween_callback(_land)


func skip() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _playing:
		_land()


func _land() -> void:
	_playing = false
	_tween = null
	if _alive(_new):
		_reset(_new)
	if _alive(_old):
		var leaving: Control = _old
		var parent := leaving.get_parent()
		if parent != null:
			parent.remove_child(leaving)
		leaving.queue_free()
	_old = null
	_new = null
	_host = null
	finished.emit()


func _reset(c: Variant) -> void:
	if not _alive(c):
		return
	var ctl: Control = c
	ctl.modulate.a = 1.0
	ctl.position = Vector2.ZERO
	ctl.scale = Vector2.ONE


func _alive(c: Variant) -> bool:
	return c != null and is_instance_valid(c) and c is Control
