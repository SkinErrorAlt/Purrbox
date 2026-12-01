class_name PurrModule
extends RefCounted

var manifest: Manifest


func build_screen(_screen_id: String) -> Control:
	push_error("module did not implement build_screen")
	return Control.new()


func screens() -> PackedStringArray:
	return PackedStringArray(["main"])


func wrapped_summary(_profile: String) -> Dictionary:
	return {}


func setting_preview(_key: String, value: Variant) -> Control:
	var lab := Label.new()
	lab.text = str(value)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return lab


func forget_profile(_profile: String) -> void:
	pass


func export_profile(_profile: String) -> Dictionary:
	return {}


func import_profile(_profile: String, _rows: Dictionary) -> void:
	pass


func background() -> void:
	pass


func closing() -> void:
	pass
