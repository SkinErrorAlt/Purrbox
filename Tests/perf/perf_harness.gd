extends Node

const Specs := preload("res://Core/specs.gd")

const OPEN_TARGET_MSEC := 100.0
const OPEN_FAIL_MSEC := 200.0
const FRAME_BUDGET_MSEC := 16.0
const DROPPED_FAIL_RATIO := 0.1
const SETTLE_FRAMES := 60
const SAMPLE_FRAMES := 30

var _shell: Control
var _results: Array[Dictionary] = []
var _failed := false


func _ready() -> void:
	var scene := load("res://UI/Shell.tscn") as PackedScene
	_shell = scene.instantiate()
	add_child(_shell)
	_run.call_deferred()


func _run() -> void:
	var vsync_was := DisplayServer.window_get_vsync_mode()
	var forced := false
	if vsync_was != DisplayServer.VSYNC_DISABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		forced = true

	for i in SETTLE_FRAMES:
		await get_tree().process_frame

	print("")
	print("Purrbox perf harness")
	print("")
	print(Specs.text())
	if forced:
		print("")
		print("vsync was on and the harness turned it off for this run, otherwise every")
		print("frame time would be a measurement of the monitor rather than of Purrbox.")
	print("")
	print("open target ", OPEN_TARGET_MSEC, " ms, hard fail over ", OPEN_FAIL_MSEC, " ms")
	print("frame budget ", FRAME_BUDGET_MSEC, " ms, hard fail over ",
		int(DROPPED_FAIL_RATIO * 100), " percent dropped")
	print("")

	var targets: Array[Array] = []
	for id: String in Modules.enabled_ids():
		var m := Modules.manifest(id)
		if m == null or m.tier == "sub":
			continue
		for screen: String in _screens_of(id):
			targets.append([id, screen])

	if targets.is_empty():
		print("no modules found, nothing to measure")
		_finish()
		return

	for t: Array in targets:
		await _measure(t[0], t[1])

	_report()
	_finish()


func _screens_of(id: String) -> PackedStringArray:
	var mod := Modules.get_module(id)
	if mod == null:
		return PackedStringArray(["main"])
	return mod.screens()


func _settle() -> void:
	var deadline := Time.get_ticks_msec() + 4000
	while bool(_shell.call("transition_playing")):
		if Time.get_ticks_msec() > deadline:
			push_warning("a transition did not finish within four seconds")
			return
		await get_tree().process_frame
	await get_tree().process_frame


func _open_timed(id: String, screen: String) -> float:
	_shell.call("open", "__none__", "main")
	await _settle()
	await get_tree().process_frame
	var start := Time.get_ticks_usec()
	_shell.call("open", id, screen)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return (Time.get_ticks_usec() - start) / 1000.0


func _measure(id: String, screen: String) -> void:
	var cold: float = await _open_timed(id, screen)
	await _settle()

	var warm := 0.0
	for i in 3:
		warm = await _open_timed(id, screen)
		await _settle()

	_shell.call("open", "__none__", "main")
	await _settle()
	await get_tree().process_frame
	_shell.call("open", id, screen)
	var move_worst := 0.0
	var move_total := 0.0
	var move_frames := 0
	var move_deadline := Time.get_ticks_msec() + 4000
	while bool(_shell.call("transition_playing")):
		if Time.get_ticks_msec() > move_deadline:
			break
		var mt := Time.get_ticks_usec()
		await get_tree().process_frame
		var mms := (Time.get_ticks_usec() - mt) / 1000.0
		move_worst = maxf(move_worst, mms)
		move_total += mms
		move_frames += 1

	for i in 10:
		await get_tree().process_frame

	var worst := 0.0
	var total := 0.0
	var dropped := 0
	for i in SAMPLE_FRAMES:
		var f0 := Time.get_ticks_usec()
		await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - f0) / 1000.0
		worst = maxf(worst, ms)
		total += ms
		if ms > FRAME_BUDGET_MSEC:
			dropped += 1

	var row := {
		"module": id,
		"screen": screen,
		"cold_msec": cold,
		"warm_msec": warm,
		"worst_frame_msec": worst,
		"mean_frame_msec": total / SAMPLE_FRAMES,
		"dropped": dropped,
		"move_frames": move_frames,
		"move_worst_msec": move_worst,
		"move_mean_msec": move_total / maxi(1, move_frames),
		"pass": warm <= OPEN_FAIL_MSEC
			and (_software_renderer()
				or float(dropped) <= SAMPLE_FRAMES * DROPPED_FAIL_RATIO),
	}
	_results.append(row)
	if not row["pass"]:
		_failed = true


func _report() -> void:
	var w := 12
	for r: Dictionary in _results:
		w = maxi(w, (str(r["module"]) + "/" + str(r["screen"])).length())

	print("%s %s   cold     warm    worst   mean  dropped" % ["    ", "target".rpad(w)])
	for r: Dictionary in _results:
		var who: String = str(r["module"]) + "/" + str(r["screen"])
		var mark := "ok  "
		if not r["pass"]:
			mark = "FAIL"
		elif float(r["warm_msec"]) > OPEN_TARGET_MSEC:
			mark = "slow"
		print("%s %s  %6.1f  %6.1f  %6.2f %6.2f   %d of %d"
			% [mark, who.rpad(w), r["cold_msec"], r["warm_msec"],
			   r["worst_frame_msec"], r["mean_frame_msec"], r["dropped"], SAMPLE_FRAMES])

	print("")
	print("")
	print("during the transition")
	for r: Dictionary in _results:
		print("     %s  %d frames, worst %.2f ms, mean %.2f ms"
			% [(str(r["module"]) + "/" + str(r["screen"])).rpad(w),
			   r["move_frames"], r["move_worst_msec"], r["move_mean_msec"]])
	print("")
	print("cold is the first ever open, which pays for loading the module's script once.")
	print("warm is what opening it normally costs, and warm is what the budget applies to.")
	print("dropped counts frames over the budget once the screen has settled, which is what")
	print("the budget is about. One hitch is noise, a pattern is a stutter, so the line is")
	print("drawn at a share of frames rather than at a single worst one.")
	print("transition frames are reported separately because they are dominated by drawing,")
	print("not by Purrbox, and are the first thing a weak graphics card shows up in.")
	if _software_renderer():
		print("")
		print("This ran on a software renderer, where one full screen fill alone costs more")
		print("than the whole frame budget. Frame times here measure the renderer, not")
		print("Purrbox, so they are reported and not judged. Open times are still judged,")
		print("because those are work rather than drawing. Tools/diag.bat shows the split.")
	print("")
	if _failed:
		print("FAIL: something is over the hard line")
	else:
		print("PASS: everything within budget")
	print("")
	_write_notes()


func _write_notes() -> void:
	var stamp := Time.get_datetime_string_from_system(false, true)
	var day := stamp.substr(0, 10)
	var lines: Array[String] = []
	lines.append("# Perf run " + stamp)
	lines.append("")
	lines.append("## Machine")
	lines.append("")
	lines.append(Specs.markdown())
	lines.append("")
	var warn: String = Specs.vsync_warning()
	if warn != "":
		lines.append("**Note.** " + warn)
		lines.append("")
	lines.append("## Results")
	lines.append("")
	lines.append("| Module | Screen | Cold ms | Warm ms | Worst ms | Mean ms | Dropped | "
		+ "Move frames | Move mean ms | Pass |")
	lines.append("|---|---|---|---|---|---|---|---|---|---|")
	for r: Dictionary in _results:
		lines.append("| %s | %s | %.1f | %.1f | %.2f | %.2f | %d of %d | %d | %.2f | %s |"
			% [r["module"], r["screen"], r["cold_msec"], r["warm_msec"],
			   r["worst_frame_msec"], r["mean_frame_msec"], r["dropped"], SAMPLE_FRAMES,
			   r["move_frames"], r["move_mean_msec"],
			   "yes" if r["pass"] else "NO"])
	lines.append("")
	lines.append("Numbers move with the machine and with what else is running on it, so a run is "
		+ "only comparable to another run on the same machine in the same state.")

	var stem := "perf-" + day + "-" + str(Time.get_ticks_msec())
	var f := FileAccess.open("user://" + stem + ".md", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
		print("written to ", ProjectSettings.globalize_path("user://" + stem + ".md"))
		print("copy it into Docs/Notes/ if it is worth keeping")


func _software_renderer() -> bool:
	var name := RenderingServer.get_video_adapter_name().to_lower()
	for hint: String in ["llvmpipe", "softpipe", "swiftshader", "software", "microsoft basic"]:
		if name.contains(hint):
			return true
	return false


func _finish() -> void:
	if _failed:
		get_tree().quit(1)
	else:
		get_tree().quit(0)
