extends "res://Tests/test_case.gd"

const SpecsScript := preload("res://Core/specs.gd")


func test_dict_has_what_a_report_needs() -> void:
	var d: Dictionary = SpecsScript.dict()
	for key: String in ["os", "cpu", "cores", "ram_total_gb", "ram_free_gb", "gpu",
			"gpu_vendor", "gpu_api", "godot", "debug", "refresh_hz", "vsync",
			"max_fps", "viewport"]:
		has(d, key, "specs carry " + key)


func test_numbers_are_sane() -> void:
	var d: Dictionary = SpecsScript.dict()
	gt(float(d["cores"]), 0.0, "at least one core")
	gt(float(d["ram_total_gb"]), 0.0, "some RAM exists")
	lte(float(d["ram_free_gb"]), float(d["ram_total_gb"]) + 0.1,
		"free RAM is never more than total RAM")
	ok(not str(d["os"]).is_empty(), "OS named")
	ok(not str(d["gpu"]).is_empty(), "GPU named")


func test_refresh_rate_is_never_nan() -> void:
	var d: Dictionary = SpecsScript.dict()
	var hz := float(d["refresh_hz"])
	no(is_nan(hz), "refresh rate is a number, not nan")
	ok(hz >= 0.0, "and not negative")


func test_vsync_name_is_a_word() -> void:
	var d: Dictionary = SpecsScript.dict()
	has(["off", "on", "adaptive", "mailbox", "unknown"], d["vsync"], "vsync mode has a name")


func test_text_is_readable() -> void:
	var t: String = SpecsScript.text()
	gt(float(t.length()), 40.0, "text says something")
	has(t, "CPU", "mentions the CPU")
	has(t, "GPU", "mentions the GPU")


func test_markdown_is_a_table() -> void:
	var m: String = SpecsScript.markdown()
	has(m, "|---|---|", "markdown is a table")
	has(m, "| CPU |", "with a CPU row")


func test_busy_reports_processes() -> void:
	var b: Dictionary = SpecsScript.busy(3)
	has(b, "count", "process count present")
	has(b, "top", "heaviest list present")
	gt(float(b["count"]), 0.0, "at least one process is running, this one")
	lte(float(b["top"].size()), 3.0, "asked for three, got at most three")


func test_vsync_warning_only_when_on() -> void:
	var w: String = SpecsScript.vsync_warning()
	if DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED:
		eq(w, "", "no warning when vsync is off")
	else:
		gt(float(w.length()), 0.0, "a warning when vsync is on")
