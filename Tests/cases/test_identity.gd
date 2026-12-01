extends "res://Tests/test_case.gd"

var _made_profiles: Array[String] = []
var _made_devices: Array[String] = []


func teardown() -> void:
	for d: String in _made_devices:
		Identity.remove_device(d)
	for p: String in _made_profiles:
		Identity.remove_profile(p)
	_made_profiles.clear()
	_made_devices.clear()


func _profile(name: String, kind: String = "owner") -> String:
	var id := Identity.add_profile(name, kind)
	_made_profiles.append(id)
	return id


func _device(nick: String) -> String:
	var id := "test_dev_" + str(randi() % 1000000)
	Identity.add_device(id, nick, "Their Purrbox")
	_made_devices.append(id)
	return id


func test_there_is_always_a_profile() -> void:
	gt(float(Identity.profiles().size()), 0.0, "a fresh Purrbox has somebody in it")
	ok(Identity.has_profile(Identity.current()), "and the current profile exists")


func test_this_machine_is_a_device() -> void:
	ne(Identity.this_device(), "", "this machine has an id")
	ok(Identity.has_device(Identity.this_device()), "and it is in the device list")
	ok(Identity.is_local(Identity.this_device()), "and it knows it is local")


func test_add_and_rename_a_profile() -> void:
	var id := _profile("Sam")
	ne(id, "", "an id was handed out")
	eq(Identity.profile(id)["name"], "Sam", "the name stuck")
	ok(Identity.rename_profile(id, "Samantha"), "renamed")
	eq(Identity.profile(id)["name"], "Samantha", "the new name stuck")


func test_a_blank_name_is_refused() -> void:
	eq(Identity.add_profile("   "), "", "a profile needs a name")
	var id := _profile("Kit")
	no(Identity.rename_profile(id, "  "), "and cannot be renamed to nothing")


func test_guest_and_owner_are_different() -> void:
	var owner := _profile("Me", "owner")
	var guest := _profile("Visitor", "guest")
	no(Identity.is_guest(owner), "an owner is not a guest")
	ok(Identity.is_guest(guest), "a guest is")


func test_an_unknown_kind_becomes_a_guest() -> void:
	var id := _profile("Odd", "wizard")
	ok(Identity.is_guest(id), "a kind nobody defined is treated as a guest, the safer of the two")


func test_the_last_profile_cannot_be_removed() -> void:
	while Identity.profiles().size() > 1:
		Identity.remove_profile(Identity.profiles()[0])
	no(Identity.remove_profile(Identity.profiles()[0]),
		"removing the only profile would leave nobody, so it is refused")


func test_removing_a_profile_tells_the_modules() -> void:
	var id := _profile("Temporary")
	var told := []
	var cb := func(gone: String) -> void: told.append(gone)
	Identity.profile_removed.connect(cb)
	Identity.remove_profile(id)
	Identity.profile_removed.disconnect(cb)
	_made_profiles.erase(id)
	eq(told.size(), 1, "one announcement")
	eq(told[0], id, "naming the profile that went")
	no(Identity.has_profile(id), "and it is gone")


func test_removing_the_current_profile_moves_you() -> void:
	var id := _profile("Passing through")
	Identity.set_current(id)
	eq(Identity.current(), id, "switched to it")
	Identity.remove_profile(id)
	_made_profiles.erase(id)
	ne(Identity.current(), id, "removing the profile you are on moves you off it")
	ok(Identity.has_profile(Identity.current()), "and onto one that exists")


func test_add_and_rename_a_device() -> void:
	var d := _device("Phone")
	ok(Identity.has_device(d), "the device was added")
	eq(Identity.device(d)["nickname"], "Phone", "with the nickname you gave it")
	eq(Identity.device(d)["purrbox"], "Their Purrbox", "and the name of the Purrbox it came from")
	ok(Identity.rename_device(d, "Ava's pocket"), "renamed")
	eq(Identity.device(d)["nickname"], "Ava's pocket", "the new nickname stuck")


func test_both_sides_are_named() -> void:
	var d := _device("Laptop")
	var me := Identity.device(Identity.this_device())
	ne(str(me["purrbox"]), "", "this Purrbox has a name of its own")
	ne(str(Identity.device(d)["purrbox"]), "", "and so does theirs")
	ne(str(Identity.device(d)["nickname"]), "", "and you have a name for their machine")


func test_the_local_device_cannot_be_removed_or_blocked() -> void:
	no(Identity.remove_device(Identity.this_device()), "you cannot remove your own machine")
	no(Identity.set_blocked(Identity.this_device(), true), "or block it")


func test_this_machine_and_an_owner_may_do_anything() -> void:
	var owner := _profile("Owner", "owner")
	ok(Identity.may(Identity.this_device(), owner, "video"),
		"your own machine on your own profile does not need to be granted anything")
	ok(Identity.may(Identity.this_device(), owner, "anything_at_all"), "for any scope")


func test_a_new_device_may_do_nothing() -> void:
	var owner := _profile("Owner")
	var d := _device("Stranger")
	no(Identity.may(d, owner, "video"), "a device that just connected is allowed nothing")
	eq(Identity.what_can_it_see(d, owner).size(), 0, "and its list is empty")


func test_a_guest_on_this_machine_still_needs_granting() -> void:
	var guest := _profile("Visitor", "guest")
	no(Identity.may(Identity.this_device(), guest, "video"),
		"being on your machine is not the same as being you")


func test_granting_one_scope_grants_only_that() -> void:
	var owner := _profile("Owner")
	var d := _device("Phone")
	Identity.allow(d, owner, "photos")
	ok(Identity.may(d, owner, "photos"), "photos allowed")
	no(Identity.may(d, owner, "video"), "video is not")


func test_the_wildcard_grants_everything() -> void:
	var owner := _profile("Owner")
	var d := _device("Trusted")
	Identity.allow(d, owner, Identity.ANY)
	ok(Identity.may(d, owner, "video"), "everything means everything")
	ok(Identity.may(d, owner, "a_module_written_next_year"), "including things not invented yet")


func test_denying_takes_it_back() -> void:
	var owner := _profile("Owner")
	var d := _device("Phone")
	Identity.allow(d, owner, "photos")
	ok(Identity.deny(d, owner, "photos"), "denied")
	no(Identity.may(d, owner, "photos"), "and it is gone")
	no(Identity.deny(d, owner, "photos"), "denying twice is not an error, it is just false")


func test_the_grid_has_three_axes() -> void:
	var a := _profile("A")
	var b := _profile("B")
	var phone := _device("Phone")
	var tv := _device("TV")
	Identity.allow(phone, a, "photos")
	Identity.allow(tv, b, "video")
	ok(Identity.may(phone, a, "photos"), "the phone on A can see photos")
	no(Identity.may(phone, b, "photos"), "but the phone on B cannot")
	no(Identity.may(tv, a, "photos"), "and the TV on A cannot")
	ok(Identity.may(tv, b, "video"), "while the TV on B can see video")


func test_blocking_a_device_overrides_everything() -> void:
	var owner := _profile("Owner")
	var d := _device("Phone")
	Identity.allow(d, owner, Identity.ANY)
	ok(Identity.may(d, owner, "video"), "allowed first")
	Identity.set_blocked(d, true)
	no(Identity.may(d, owner, "video"), "blocking beats any grant")
	Identity.set_blocked(d, false)
	ok(Identity.may(d, owner, "video"), "unblocking gives it back")


func test_revoking_a_device_leaves_the_profile_alone() -> void:
	var owner := _profile("Owner")
	var d := _device("Phone")
	Identity.allow(d, owner, "photos")
	Identity.revoke_device(d)
	no(Identity.may(d, owner, "photos"), "the device lost its access")
	ok(Identity.has_profile(owner), "and the profile is untouched")
	ok(Identity.has_device(d), "and so is the device itself")


func test_removing_a_profile_clears_its_row_of_the_grid() -> void:
	var p := _profile("Going")
	var d := _device("Phone")
	Identity.allow(d, p, "photos")
	Identity.remove_profile(p)
	_made_profiles.erase(p)
	eq(Identity.scopes_for(d, p).size(), 0, "the grid row went with the profile")


func test_removing_a_device_clears_its_column() -> void:
	var p := _profile("Staying")
	var d := _device("Going")
	Identity.allow(d, p, "photos")
	Identity.remove_device(d)
	_made_devices.erase(d)
	eq(Identity.scopes_for(d, p).size(), 0, "the grid column went with the device")
	ok(Identity.has_profile(p), "and the profile stayed")


func test_two_devices_can_be_one_person() -> void:
	var me := _profile("Me")
	var phone := _device("Phone")
	var laptop := _device("Laptop")
	no(Identity.same_person(phone, laptop), "two devices are not the same person by default")
	Identity.link_device(phone, me)
	Identity.link_device(laptop, me)
	ok(Identity.same_person(phone, laptop), "linking both to one profile makes them one person")
	Identity.unlink_device(laptop)
	no(Identity.same_person(phone, laptop), "and unlinking separates them again")


func test_who_can_see_answers_from_the_file_side() -> void:
	var a := _profile("A")
	var d := _device("Phone")
	Identity.allow(d, a, "photos")
	var seers := Identity.who_can_see("photos")
	gt(float(seers.size()), 0.0, "somebody can see photos")
	var found := false
	for pair: Array in seers:
		if pair[0] == d and pair[1] == a:
			found = true
	ok(found, "and the phone on A is in the answer")


func test_what_can_it_see_answers_from_the_account_side() -> void:
	var a := _profile("A")
	var d := _device("Phone")
	Identity.allow(d, a, "photos")
	Identity.allow(d, a, "music")
	var scopes := Identity.what_can_it_see(d, a)
	eq(scopes.size(), 2, "two things")
	has(scopes, "photos", "photos among them")
	has(scopes, "music", "and music")


func test_a_blocked_device_can_see_nothing_from_either_side() -> void:
	var a := _profile("A")
	var d := _device("Phone")
	Identity.allow(d, a, "photos")
	var before := Identity.who_can_see("photos").size()
	Identity.set_blocked(d, true)
	eq(Identity.what_can_it_see(d, a).size(), 0, "the account side says nothing")
	var after := Identity.who_can_see("photos")
	for pair: Array in after:
		ne(pair[0], d, "the file side no longer lists the blocked device")
	eq(after.size(), before - 1, "and lists one fewer than before, not zero, because your own machine still can")


func test_purrbox_has_a_name_others_will_see() -> void:
	var was := Identity.purrbox_name()
	ok(Identity.set_purrbox_name("Ava's Purrbox"), "named")
	eq(Identity.purrbox_name(), "Ava's Purrbox", "and it took")
	eq(Identity.device(Identity.this_device())["purrbox"], "Ava's Purrbox",
		"and this machine presents itself under that name")
	no(Identity.set_purrbox_name("  "), "a blank name is refused")
	Identity.set_purrbox_name(was)


func test_export_and_import_a_profile() -> void:
	var id := _profile("Traveller")
	var bundle := Identity.export_profile(id)
	has(bundle, "profile", "the bundle carries the profile")
	eq((bundle["profile"] as Dictionary)["name"], "Traveller", "with its name")
	var landed := Identity.import_profile(bundle)
	_made_profiles.append(landed)
	ne(landed, "", "it imported")
	ne(landed, id, "as a new profile rather than overwriting the old one")
	eq(Identity.profile(landed)["name"], "Traveller", "with the same name")


func test_importing_junk_is_refused() -> void:
	eq(Identity.import_profile({}), "", "an empty bundle imports nothing")
	eq(Identity.import_profile({"profile": "not a dictionary"}), "", "and so does junk")


func test_unknown_ids_are_safe() -> void:
	eq(Identity.profile("nope"), {}, "an unknown profile is an empty dictionary")
	eq(Identity.device("nope"), {}, "and so is an unknown device")
	no(Identity.may("nope", "nope", "video"), "and nobody unknown may do anything")
	no(Identity.allow("nope", "nope", "video"), "granting to nobody is refused")
	no(Identity.rename_profile("nope", "x"), "renaming nobody is refused")
