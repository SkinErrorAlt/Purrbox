extends Node

const Specs := preload("res://Core/specs.gd")

var _host: Control


func _ready() -> void:
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_host = Control.new()
	_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_host)
	_run.call_deferred()


func _sample(label: String) -> float:
	for i in 20:
		await get_tree().process_frame
	var worst := 0.0
	var total := 0.0
	for i in 40:
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		worst = maxf(worst, ms)
		total += ms
	var mean := total / 40.0
	print("  %s mean %6.2f ms   worst %6.2f ms" % [label.rpad(42), mean, worst])
	return mean


func _clear() -> void:
	for c: Node in _host.get_children():
		_host.remove_child(c)
		c.queue_free()
	await get_tree().process_frame


func _run() -> void:
	print("")
	print("Purrbox frame cost breakdown")
	print("")
	print(Specs.text())
	print("")
	print("Each line is the cost of one frame drawing only what it names.")
	print("Subtract the first line to get what the thing itself costs.")
	print("")

	var base := await _sample("nothing, an empty Control")

	await _clear()
	var lab := Label.new()
	lab.text = "hello"
	_host.add_child(lab)
	await _sample("one Label")

	await _clear()
	var cr := ColorRect.new()
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.color = Look.color("bg")
	_host.add_child(cr)
	var fill := await _sample("one full screen ColorRect")

	await _clear()
	_host.theme = Look.godot_theme()
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_host.add_child(panel)
	await _sample("one full screen themed PanelContainer")

	await _clear()
	var mod := Modules.get_module("alpha")
	if mod != null:
		var scr := mod.build_screen("main")
		scr.set_anchors_preset(Control.PRESET_FULL_RECT)
		_host.add_child(scr)
		await _sample("the alpha screen, themed, without the shell")

	await _clear()
	_host.theme = null
	var scene := load("res://UI/Shell.tscn") as PackedScene
	var shell := scene.instantiate()
	_host.add_child(shell)
	for i in 60:
		await get_tree().process_frame
	await _sample("the whole shell with a module open")

	print("")
	print("  one full screen fill costs about %.1f ms here" % (fill - base))
	if fill - base > 4.0:
		print("")
		print("  That is a graphics cost, not a Purrbox cost. On hardware that can fill a")
		print("  screen it is close to free, and every number above collapses with it.")
	print("")
	get_tree().quit(0)
