extends Node

const Preview := preload("res://Tests/shot/setup_preview.gd")
const OUT := "user://setup_shots"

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
	var only_phone := OS.get_cmdline_user_args().has("--phone")
	if OS.get_cmdline_user_args().has("--naming"):
		Look.set_style("purrbox")
		Look.set_theme("purrbox")
		var was := Naming.convention_id()
		for conv: String in ["purrbox", "plain"]:
			Naming.set_convention(conv)
			for step in [2, 6]:
				_view.call("setup", step, false)
				for i in 6:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var nimg := get_viewport().get_texture().get_image()
				nimg.save_png("%s/naming-%s-%d.png" % [OUT, conv, step])
		Naming.set_convention(was)
		print("")
		print("4 naming shots at %s" % [DisplayServer.window_get_size()])
		print("written to ", ProjectSettings.globalize_path(OUT))
		get_tree().quit(0)
		return
	var made := 0
	var pairs: Array = []
	if only_phone:
		for s: String in Look.style_ids():
			pairs.append([s, "purrbox"])
	else:
		for s: String in Look.style_ids():
			pairs.append([s, "purrbox"])
		pairs.append(["xp", "xp"])
		pairs.append(["purrbox", "xp"])
		pairs.append(["quiet", "quiet"])
		pairs.append(["quiet_light", "quiet"])
		pairs.append(["xp", "quiet"])
		pairs.append(["purrbox", "quiet"])
	for pair: Array in pairs:
		var style_id: String = pair[0]
		var theme_id: String = pair[1]
		Look.set_style(style_id)
		Look.set_theme(theme_id)
		for i in 4:
			await get_tree().process_frame
		for step in (range(0, 0) if only_phone else range(1, 7)):
			_view.call("setup", step, false)
			for i in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s-%d.png" % [OUT, style_id + "--" + theme_id, step])
			made += 1
		for step in ([1, 3, 5] if only_phone else []):
			_view.call("setup", step, true)
			for i in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var pimg := get_viewport().get_texture().get_image()
			pimg.save_png("%s/%s-phone%d.png" % [OUT, style_id + "--" + theme_id, step])
			made += 1
	print("")
	print("%d setup shots at %s" % [made, DisplayServer.window_get_size()])
	print("written to ", ProjectSettings.globalize_path(OUT))
	get_tree().quit(0)
