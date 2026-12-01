extends PurrModule

const SetupScreen := preload("res://Modules/Setup/setup_screen.gd")


func screens() -> PackedStringArray:
	return PackedStringArray(["main"])


func build_screen(_screen_id: String) -> Control:
	var s: Control = SetupScreen.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	return s


static func needed() -> bool:
	return not bool(Cfg.get_value("setup.done", false))
