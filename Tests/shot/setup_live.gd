extends Node

const OUT := "user://setup_live"

var _screen: Control


func _ready() -> void:
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute(OUT)
	_run.call_deferred()


func _run() -> void:
	for i in 20:
		await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	var phone := args.has("--phone")
	var pairs: Array = [["purrbox", "purrbox"], ["xp", "xp"], ["quiet", "quiet"],
		["quiet_light", "purrbox"], ["xp", "quiet"], ["purrbox", "xp"]]
	if phone:
		pairs = [["purrbox", "purrbox"], ["xp", "xp"], ["quiet_light", "quiet"]]
	var made := 0
	for pair: Array in pairs:
		Look.set_style(str(pair[0]))
		Look.set_theme(str(pair[1]))
		for i in 6:
			await get_tree().process_frame
		for step in range(1, 7):
			await _fresh()
			_screen.set("_state", _sample())
			_screen.call("_goto", step) if step > 1 else null
			_screen.call("_rebuild")
			_screen.set("_step", step)
			_screen.set("_reached", 6)
			_screen.call("_rebuild")
			for i in 8:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s--%s-%s%d.png" % [OUT, pair[0], pair[1],
				"phone" if phone else "", step])
			made += 1
	print("")
	print("%d live shots at %s" % [made, DisplayServer.window_get_size()])
	print("written to ", ProjectSettings.globalize_path(OUT))
	get_tree().quit(0)


func _sample() -> Dictionary:
	return {
		"role": "master", "name": "Ava's " + Naming.of("app.name", "Purrbox"),
		"roots": ["C:/Users/lwil5/Videos", "D:/Media"], "owner": "Ava", "pin": true,
		"style": Look.style_id(), "theme": Look.theme_id(),
		"naming": Naming.convention_id(),
	}


func _fresh() -> void:
	if _screen != null and is_instance_valid(_screen):
		remove_child(_screen)
		_screen.queue_free()
	var mod := Modules.get_module("setup")
	_screen = mod.build_screen("main")
	add_child(_screen)
	await get_tree().process_frame
