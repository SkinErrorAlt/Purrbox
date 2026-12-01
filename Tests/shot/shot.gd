extends Node

const OUT := "user://shots"

var _shell: Control
var _targets: Array[Array] = []


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var scene := load("res://UI/Shell.tscn") as PackedScene
	_shell = scene.instantiate()
	add_child(_shell)
	_run.call_deferred()


func _run() -> void:
	for id: String in Modules.enabled_ids():
		var m := Modules.manifest(id)
		if m == null or m.tier == "sub":
			continue
		var mod := Modules.get_module(id)
		if mod == null:
			continue
		for screen: String in mod.screens():
			_targets.append([id, screen])

	for i in 40:
		await get_tree().process_frame

	var shots := 0
	for style_id: String in Look.style_ids():
		for theme_id: String in Look.theme_ids():
			Look.set_style(style_id)
			Look.set_theme(theme_id)
			for i in 10:
				await get_tree().process_frame
			for t: Array in _targets:
				_shell.call("open", "__none__", "main")
				await get_tree().process_frame
				_shell.call("open", t[0], t[1])
				for i in 12:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				var path: String = "%s/%s-%s--%s-%s.png" % [
					OUT, style_id, theme_id, t[0], t[1]]
				img.save_png(path)
				shots += 1

	print("")
	print("%d shots at %s" % [shots, DisplayServer.window_get_size()])
	print("written to ", ProjectSettings.globalize_path(OUT))
	print("every screen in every style and every theme")
	get_tree().quit(0)
