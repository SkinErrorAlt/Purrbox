extends RefCounted


static func dict() -> Dictionary:
	var mem := OS.get_memory_info()
	var vsync := DisplayServer.window_get_vsync_mode()
	var screen := DisplayServer.window_get_current_screen()
	return {
		"os": OS.get_name() + " " + OS.get_version(),
		"cpu": OS.get_processor_name(),
		"cores": OS.get_processor_count(),
		"ram_total_gb": _gb(mem.get("physical", 0)),
		"ram_free_gb": _gb(mem.get("free", 0)),
		"gpu": RenderingServer.get_video_adapter_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"gpu_api": RenderingServer.get_video_adapter_api_version(),
		"driver": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")),
		"godot": Engine.get_version_info().get("string", ""),
		"debug": OS.is_debug_build(),
		"refresh_hz": _hz(DisplayServer.screen_get_refresh_rate(screen)),
		"vsync": _vsync_name(vsync),
		"max_fps": Engine.max_fps,
		"viewport": str(DisplayServer.window_get_size()),
	}


static func _hz(v: float) -> float:
	if is_nan(v) or v <= 0.0:
		return 0.0
	return v


static func _hz_text(v: float) -> String:
	if v <= 0.0:
		return "unknown Hz"
	return "%.0f Hz" % v


static func _gb(bytes: int) -> float:
	if bytes <= 0:
		return 0.0
	return snappedf(float(bytes) / 1073741824.0, 0.1)


static func _vsync_name(mode: int) -> String:
	match mode:
		DisplayServer.VSYNC_DISABLED:
			return "off"
		DisplayServer.VSYNC_ENABLED:
			return "on"
		DisplayServer.VSYNC_ADAPTIVE:
			return "adaptive"
		DisplayServer.VSYNC_MAILBOX:
			return "mailbox"
	return "unknown"


static func vsync_warning() -> String:
	if DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED:
		return ""
	var hz := _hz(DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()))
	if hz <= 0.0:
		hz = 60.0
	return ("vsync is on at %.0f Hz, so no frame can measure faster than %.1f ms."
		% [hz, 1000.0 / hz])


static func busy(top: int = 5) -> Dictionary:
	var out := {"count": 0, "top": PackedStringArray()}
	var res := []
	var windows := OS.get_name() == "Windows"
	if windows:
		OS.execute("cmd.exe", ["/c", "tasklist /fo csv /nh"], res, false)
	else:
		OS.execute("sh", ["-c", "ps -eo comm=,rss= --sort=-rss"], res, false)
	if res.is_empty():
		return out

	var lines := str(res[0]).split("\n", false)
	var rows: Array[Array] = []
	for raw: String in lines:
		var line := raw.strip_edges()
		if line == "":
			continue
		var name := ""
		var kb := 0
		if windows:
			if not line.begins_with("\""):
				continue
			var fields := line.substr(1, line.length() - 2).split("\",\"")
			if fields.size() < 5:
				continue
			name = fields[0]
			kb = int(_digits(fields[4]))
		else:
			var parts := line.split(" ", false)
			if parts.size() < 2:
				continue
			name = parts[0]
			kb = int(parts[parts.size() - 1])
		if name == "" or kb <= 0:
			continue
		rows.append([name, kb])

	out["count"] = rows.size()
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))

	var seen := {}
	var picked := PackedStringArray()
	for r: Array in rows:
		var n: String = r[0]
		if seen.has(n):
			continue
		seen[n] = true
		picked.append("%s %s" % [n, _mem_text(int(r[1]))])
		if picked.size() >= top:
			break
	out["top"] = picked
	return out


static func _digits(s: String) -> String:
	var out := ""
	for c: String in s:
		if c >= "0" and c <= "9":
			out += c
	return out


static func _mem_text(kb: int) -> String:
	if kb >= 1048576:
		return "%.1f GB" % (float(kb) / 1048576.0)
	return "%d MB" % int(round(float(kb) / 1024.0))


static func text() -> String:
	var d := dict()
	var lines: Array[String] = []
	lines.append("OS        " + str(d["os"]))
	lines.append("CPU       %s, %d cores" % [d["cpu"], d["cores"]])
	lines.append("RAM       %.1f GB total, %.1f GB free" % [d["ram_total_gb"], d["ram_free_gb"]])
	lines.append("GPU       %s (%s), %s" % [d["gpu"], d["gpu_vendor"], d["gpu_api"]])
	lines.append("Display   %s at %s, vsync %s, max_fps %d"
		% [d["viewport"], _hz_text(d["refresh_hz"]), d["vsync"], d["max_fps"]])
	lines.append("Godot     %s, %s build" % [d["godot"], "debug" if d["debug"] else "release"])
	var b := busy()
	if int(b["count"]) > 0:
		lines.append("Running   %d processes" % b["count"])
		lines.append("Heaviest  " + ", ".join(b["top"]))
	var warn := vsync_warning()
	if warn != "":
		lines.append("")
		lines.append("NOTE  " + warn)
	return "\n".join(lines)


static func markdown() -> String:
	var d := dict()
	var lines: Array[String] = []
	lines.append("| | |")
	lines.append("|---|---|")
	lines.append("| OS | " + str(d["os"]) + " |")
	lines.append("| CPU | %s, %d cores |" % [d["cpu"], d["cores"]])
	lines.append("| RAM | %.1f GB total, %.1f GB free at run |"
		% [d["ram_total_gb"], d["ram_free_gb"]])
	lines.append("| GPU | %s (%s) |" % [d["gpu"], d["gpu_vendor"]])
	lines.append("| Graphics API | " + str(d["gpu_api"]) + " |")
	lines.append("| Display | %s at %s |" % [d["viewport"], _hz_text(d["refresh_hz"])])
	lines.append("| VSync | %s, max_fps %d |" % [d["vsync"], d["max_fps"]])
	lines.append("| Godot | %s, %s build |" % [d["godot"], "debug" if d["debug"] else "release"])
	var b := busy()
	if int(b["count"]) > 0:
		lines.append("| Running | %d processes |" % b["count"])
		lines.append("| Heaviest | " + ", ".join(b["top"]) + " |")
	return "\n".join(lines)
