extends "res://Tests/test_case.gd"

const ManifestScript := preload("res://Core/manifest.gd")
const DIR := "user://test_manifests"

var _n := 0


func setup() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


func teardown() -> void:
	var d := DirAccess.open(DIR)
	if d == null:
		return
	for f: String in d.get_files():
		d.remove(f)


func _write(d: Dictionary, with_entry := true) -> Variant:
	_n += 1
	var stem := "m" + str(_n)
	if with_entry and d.has("entry"):
		var e := FileAccess.open(DIR.path_join(str(d["entry"])), FileAccess.WRITE)
		if e != null:
			e.store_string("extends RefCounted\n")
			e.close()
	var path := DIR.path_join(stem + ".json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	return ManifestScript.from_file(path)


func _good() -> Dictionary:
	return {
		"id": "thing",
		"label": "Thing",
		"entry": "thing.gd",
		"tier": "medium",
		"settings": {
			"size": {
				"label": "Size",
				"answers": ["S", "M"],
				"default": "M",
				"why": "How big.",
				"preview": "live:size",
			}
		}
	}


func test_valid_manifest_passes() -> void:
	var m: Variant = _write(_good())
	ok(m.ok(), "a good manifest passes: " + str(m.errors))
	eq(m.id, "thing", "id read")
	eq(m.label, "Thing", "label read")
	eq(m.tier, "medium", "tier read")


func test_missing_id_rejected() -> void:
	var d := _good()
	d.erase("id")
	var m: Variant = _write(d)
	no(m.ok(), "no id is rejected")


func test_bad_id_rejected() -> void:
	var d := _good()
	d["id"] = "not a valid id"
	var m: Variant = _write(d)
	no(m.ok(), "an id with spaces is rejected")


func test_missing_label_rejected() -> void:
	var d := _good()
	d.erase("label")
	no(_write(d).ok(), "no label is rejected")


func test_missing_entry_file_rejected() -> void:
	var d := _good()
	d["entry"] = "does_not_exist.gd"
	var m: Variant = _write(d, false)
	no(m.ok(), "an entry file that is not there is rejected")


func test_unknown_tier_rejected() -> void:
	var d := _good()
	d["tier"] = "enormous"
	no(_write(d).ok(), "an unknown tier is rejected")


func test_sub_without_host_rejected() -> void:
	var d := _good()
	d["tier"] = "sub"
	no(_write(d).ok(), "a sub module with no host is rejected")


func test_host_on_non_sub_rejected() -> void:
	var d := _good()
	d["host"] = "purrflix"
	no(_write(d).ok(), "only a sub module may name a host")


func test_sub_with_host_passes() -> void:
	var d := _good()
	d["tier"] = "sub"
	d["host"] = "purrflix"
	var m: Variant = _write(d)
	ok(m.ok(), "a sub module with a host passes: " + str(m.errors))
	eq(m.host, "purrflix", "host read")


func test_half_declared_wrapped_rejected() -> void:
	var d := _good()
	d["wrapped"] = {"summary": "opens"}
	no(_write(d).ok(), "wrapped needs both summary and layout")


func test_whole_wrapped_passes() -> void:
	var d := _good()
	d["wrapped"] = {"summary": "opens", "layout": "stat_row"}
	ok(_write(d).ok(), "wrapped with both passes")


func test_setting_needs_two_answers() -> void:
	var d := _good()
	d["settings"]["size"]["answers"] = ["only"]
	no(_write(d).ok(), "a setting with one answer is not a setting")


func test_setting_default_must_be_an_answer() -> void:
	var d := _good()
	d["settings"]["size"]["default"] = "XL"
	no(_write(d).ok(), "a default that is not an answer is rejected")


func test_setting_needs_a_preview() -> void:
	var d := _good()
	d["settings"]["size"].erase("preview")
	no(_write(d).ok(), "no preview, no load")


func test_setting_needs_a_label() -> void:
	var d := _good()
	d["settings"]["size"].erase("label")
	no(_write(d).ok(), "a setting needs a label")


func test_touches_and_sync_read() -> void:
	var d := _good()
	d["touches"] = ["video", "tags"]
	d["sync"] = ["marks"]
	var m: Variant = _write(d)
	ok(m.ok(), "declarations do not break it")
	eq(m.touches.size(), 2, "two things touched")
	has(m.touches, "video", "video declared")
	eq(m.sync_tables.size(), 1, "one table syncs")


func test_setting_default_lookup() -> void:
	var m: Variant = _write(_good())
	eq(m.setting_default("size"), "M", "default read back")
	eq(m.setting_default("nothing"), null, "unknown setting has no default")


func test_missing_file_is_an_error_not_a_crash() -> void:
	var m: Variant = ManifestScript.from_file("user://definitely_not_here.json")
	no(m.ok(), "a missing file is rejected")
	gt(m.errors.size(), 0, "and says why")


func test_not_json_is_an_error_not_a_crash() -> void:
	var path := DIR.path_join("junk.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("this is not json at all {{{")
	f.close()
	var m: Variant = ManifestScript.from_file(path)
	no(m.ok(), "junk is rejected")


func test_json_array_is_an_error() -> void:
	var path := DIR.path_join("arr.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("[1,2,3]")
	f.close()
	no(ManifestScript.from_file(path).ok(), "a JSON array is not a manifest")
