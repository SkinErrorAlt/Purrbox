extends "res://Tests/test_case.gd"

const ManifestScript := preload("res://Core/manifest.gd")
const DIR := "user://test_sealed"

var _remote := ""


func setup() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_remote = "sealed_test_phone"
	Identity.add_device(_remote, "A phone", "Their Purrbox")


func teardown() -> void:
	Identity.remove_device(_remote)
	var d := DirAccess.open(DIR)
	if d != null:
		for f: String in d.get_files():
			d.remove(f)


func test_the_things_that_must_be_sealed_are() -> void:
	for key: String in ["identity", "identity.current", "roles", "roles.admin",
			"secret.key", "password.owner", "index.roots", "peers.trusted",
			"grant.phone", "purrbox.name"]:
		ok(Sealed.is_sealed(key), key + " is master only")


func test_ordinary_settings_are_not_sealed() -> void:
	for key: String in ["look.theme", "look.layout", "value.precision", "settings.section",
			"format:video", "format"]:
		no(Sealed.is_sealed(key), key + " is an ordinary setting and syncs like one")


func test_the_permission_grid_never_leaves() -> void:
	ok(Sealed.never_leaves("identity"), "the whole identity store stays here")
	ok(Sealed.never_leaves("roles.mod"), "roles stay here")
	ok(Sealed.never_leaves("password.owner"), "passwords stay here")
	ok(Sealed.never_leaves("peers.list"), "who is let in stays here")


func test_a_phone_cannot_write_a_sealed_key() -> void:
	no(Sealed.may_write("identity", _remote), "a phone cannot change the permission grid")
	no(Sealed.may_write("roles.admin", _remote), "or roles")
	no(Sealed.may_write("password.owner", _remote), "or a password")
	ok(Sealed.may_write("look.theme", _remote), "but it can change the theme")


func test_this_machine_can_write_a_sealed_key() -> void:
	ok(Sealed.may_write("identity", Identity.this_device()),
		"the machine that is the Purrbox can change its own permission grid")
	ok(Sealed.may_write("roles.admin", Identity.this_device()), "and its roles")


func test_a_phone_cannot_even_read_what_never_leaves() -> void:
	no(Sealed.may_read("identity", _remote), "a phone cannot read the permission grid")
	no(Sealed.may_read("password.owner", _remote), "or a password")
	ok(Sealed.may_read("look.theme", _remote), "but it can read the theme")


func test_the_owners_own_phone_is_still_a_phone() -> void:
	Identity.link_device(_remote, Identity.current())
	no(Sealed.may_read("identity", _remote),
		"linking your phone to your own profile does not make it the master machine")
	no(Sealed.may_write("roles.admin", _remote), "and it still cannot change roles")
	Identity.unlink_device(_remote)


func test_the_wire_filter_drops_what_never_leaves() -> void:
	var out := Sealed.filter_for_wire({
		"look.theme": "xp",
		"value.precision": "two",
		"identity": {"profiles": {}},
		"password.owner": "hunter2",
		"roles.admin": ["everything"],
	})
	ok(out.has("look.theme"), "the theme goes over the wire")
	ok(out.has("value.precision"), "and so does the number format")
	no(out.has("identity"), "the identity store does not")
	no(out.has("password.owner"), "nor a password")
	no(out.has("roles.admin"), "nor a role")


func test_a_refusal_explains_itself() -> void:
	var why: String = Sealed.refuse("identity", _remote)
	gt(float(why.length()), 40.0, "the refusal is a sentence, not a code")
	has(why.to_lower(), "purrbox", "and it says what kind of thing this is")


func test_explain_says_which_of_the_three_a_key_is() -> void:
	has(Sealed.explain("identity").to_lower(), "never sent", "identity never leaves")
	has(Sealed.explain("purrbox.name").to_lower(), "master only", "the name is master only")
	has(Sealed.explain("look.theme").to_lower(), "ordinary", "the theme is ordinary")


func test_extra_prefixes_can_be_sealed() -> void:
	no(Sealed.is_sealed("something.new"), "not sealed to begin with")
	ok(Sealed.seal("something.new"), "sealed it")
	ok(Sealed.is_sealed("something.new.deeper"), "and everything under it")
	no(Sealed.seal("something.new"), "sealing twice is not an error, it is just false")


func test_a_module_cannot_declare_a_sealed_sync_table() -> void:
	var bad: PackedStringArray = Sealed.check_sync_tables(
		PackedStringArray(["marks", "identity", "watch_state", "roles.mine"]))
	eq(bad.size(), 2, "two of the four are refused")
	has(bad, "identity", "identity refused")
	has(bad, "roles.mine", "roles refused")


func test_the_manifest_rejects_a_module_that_tries() -> void:
	var m: Variant = _write({
		"id": "sneaky", "label": "Sneaky", "entry": "sneaky.gd", "tier": "medium",
		"sync": ["identity", "password.owner"],
	})
	no(m.ok(), "a module that asks to sync the permission grid is refused")
	var joined := " ".join(m.errors)
	has(joined, "never leaves", "and the reason says why")


func test_a_module_may_sync_its_own_tables() -> void:
	var m: Variant = _write({
		"id": "fine", "label": "Fine", "entry": "fine.gd", "tier": "medium",
		"sync": ["marks", "watch_state"],
	})
	ok(m.ok(), "an ordinary module syncing its own rows is fine: " + str(m.errors))
	eq(m.sync_tables.size(), 2, "and both tables were read")


func _write(d: Dictionary) -> Variant:
	var e := FileAccess.open(DIR.path_join(str(d["entry"])), FileAccess.WRITE)
	if e != null:
		e.store_string("extends RefCounted\n")
		e.close()
	var path := DIR.path_join(str(d["id"]) + ".json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	return ManifestScript.from_file(path)
