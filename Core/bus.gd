extends Node

signal setting_changed(key: String, value: Variant)

signal module_registered(id: String)
signal module_enabled(id: String)
signal module_disabled(id: String)

signal screen_opening(module_id: String, screen_id: String)
signal screen_opened(module_id: String, screen_id: String, msec: int)

signal look_changed()

signal job_finished(id: int, result: Variant)
