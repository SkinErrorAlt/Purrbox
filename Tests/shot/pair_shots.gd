extends Node

const Preview := preload("res://Tests/shot/pair_preview.gd")
const OUT := "user://pair_shots"

var _view: Control


func _ready() -> void:
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute(OUT)
	_view = Preview.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_view)
	_run.call_deferred()


func _run() -> void:
	for i in 20:
		await get_tree().process_frame
	var plan := [
		["purrbox", "purrbox", 0, "a"],
		["purrbox", "xp", 1, "b"],
		["purrbox", "xp", 2, "c"],
	]
	for row: Array in plan:
		Look.set_theme(str(row[0]))
		Look.set_style(str(row[1]))
		for i in 4:
			await get_tree().process_frame
		_view.call("show_mode", int(row[2]))
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/pair-%s.png" % [OUT, str(row[3])])
	print("")
	print("3 pair shots at %s" % [DisplayServer.window_get_size()])
	print("written to ", ProjectSettings.globalize_path(OUT))
	get_tree().quit(0)
