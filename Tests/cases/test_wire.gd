extends "res://Tests/test_case.gd"

const Wire := preload("res://Core/Wire/wire.gd")
const Invite := preload("res://Core/Wire/invite.gd")
const Flow := preload("res://Core/Wire/flow.gd")
const Keys := preload("res://Core/Wire/keys.gd")
const Archive := preload("res://Core/Wire/archive.gd")

const ROOT := "user://test_wire"
const WAIT := 60000

var _open: Array = []


func _base(who: String) -> String:
	return ProjectSettings.globalize_path(ROOT).path_join(who)


func _wipe(path: String, keep_keys: bool) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.include_hidden = true
	for sub: String in d.get_directories():
		_wipe(path.path_join(sub), false)
		DirAccess.remove_absolute(path.path_join(sub))
	for f: String in d.get_files():
		if keep_keys and (f == "device.key" or f == "device.crt"):
			continue
		DirAccess.remove_absolute(path.path_join(f))


func _make(who: String) -> Wire:
	var base := _base(who)
	_wipe(base.path_join("keys"), true)
	_wipe(base.path_join("inbox"), false)
	var w := Wire.new()
	var why := w.open(base.path_join("keys"), who.capitalize(), base.path_join("inbox"))
	eq(why, "", "a fresh Purrbox opens")
	w.auto_accept = w.inbox
	_open.append(w)
	return w


func _source(who: String, size: int) -> String:
	var path := _base(who).path_join("outbox")
	DirAccess.make_dir_recursive_absolute(path)
	var file := path.path_join("clip.bin")
	var f := FileAccess.open(file, FileAccess.WRITE)
	var left := size
	var crypto := Crypto.new()
	while left > 0:
		var n := mini(left, 1048576)
		f.store_buffer(crypto.generate_random_bytes(n))
		left -= n
	f.close()
	return file


func _pair(a: Wire, b: Wire) -> String:
	eq(a.host_on(0, "127.0.0.1"), "", "the host listens")
	var code := a.invite("127.0.0.1", a.host.port)
	var t := b.join(code)
	await wait_ms(t.finished, WAIT)
	ok(t.ok(), "joining with a fresh invite works  " + t.why())
	return str(t.result().get("peer", ""))


func teardown() -> void:
	for w: Wire in _open:
		w.close()
	_open.clear()


func test_an_invite_survives_the_round_trip() -> void:
	var fp := Keys.sha256("cert".to_utf8_buffer())
	var token := Crypto.new().generate_random_bytes(8)
	var code := Invite.encode("203.0.113.7", 47820, fp, token)
	ok(code.begins_with("PURR-"), "an invite starts with PURR")
	var back := Invite.decode(code.to_lower())
	eq(back.get("host"), "203.0.113.7", "the address comes back")
	eq(back.get("port"), 47820, "the port comes back")
	eq(back.get("fp"), fp.slice(0, 16), "the fingerprint comes back")
	eq(back.get("token"), token, "the token comes back")
	var named := Invite.decode(Invite.encode("box.example.net", 9, fp, token))
	eq(named.get("host"), "box.example.net", "a name works as well as a number")


func test_a_mistyped_invite_is_caught() -> void:
	var code := Invite.encode("10.0.0.2", 47820, Keys.sha256("x".to_utf8_buffer()), PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8]))
	var at := code.length() / 2
	var swap := "A" if code[at] != "A" else "B"
	var typo := code.left(at) + swap + code.substr(at + 1)
	has(Invite.decode(typo), "why", "one wrong letter is caught by the check")
	has(Invite.decode("hello"), "why", "something that is not an invite says so")


func test_names_from_outside_cannot_escape_the_folder() -> void:
	eq(Flow.safe_name("../../Windows/evil.exe"), "evil.exe", "a path is cut down to its name")
	eq(Flow.safe_name("C:\\Users\\me\\notes.txt"), "notes.txt", "a Windows path too")
	eq(Flow.safe_name("CON.txt"), "_CON.txt", "a reserved device name is defused")
	eq(Flow.safe_name("a<b>:c?.txt"), "a_b__c_.txt", "characters Windows refuses are replaced")
	eq(Flow.safe_name("trailing. . "), "trailing", "trailing dots and spaces go")
	eq(Flow.safe_name(".."), "file", "nothing left means a plain name, not the parent folder")


func test_friends_pair_and_send_both_ways() -> void:
	var a := _make("ava")
	var b := _make("friend")
	var a_id := await _pair(a, b)
	eq(a_id, a.id, "the friend now knows the host by its real identity")
	eq(a.find_peer("friend"), b.id, "and the host knows the friend by name")

	var size := Flow.BLOCK * 2 + 12345
	var src := _source("friend", size)
	var sent := b.push(a_id, src)
	await wait_ms(sent.finished, WAIT)
	ok(sent.ok(), "a file bigger than one block arrives  " + sent.why())
	var landed := a.inbox.path_join(str(sent.result().get("saved", "")))
	eq(FileAccess.get_sha256(landed), FileAccess.get_sha256(src), "and it is the same file, byte for byte")

	var mine := _source("ava", 4096)
	var sid := a.share(mine, [b.id])
	var listed := b.list(a_id)
	await wait_ms(listed.finished, WAIT)
	ok(listed.ok(), "the friend can see what is shared with them  " + listed.why())
	eq((listed.result().get("files", []) as Array).size(), 1, "exactly the one shared file")
	var got := b.pull(a_id, sid)
	await wait_ms(got.finished, WAIT)
	ok(got.ok(), "and fetch it  " + got.why())
	eq(FileAccess.get_sha256(b.inbox.path_join(str(got.result().get("saved", "")))),
		FileAccess.get_sha256(mine), "intact")

	var empty := _source("friend", 0)
	var none := b.push(a_id, empty)
	await wait_ms(none.finished, WAIT)
	ok(none.ok(), "an empty file is still a file  " + none.why())


func test_a_stopped_send_picks_up_where_it_left_off() -> void:
	var a := _make("ava")
	var b := _make("friend")
	var a_id := await _pair(a, b)
	var size := Flow.BLOCK * 3 + 99
	var src := _source("friend", size)
	var first := b.push(a_id, src)
	first.stop_at = Flow.BLOCK + Flow.CHUNK * 4
	await wait_ms(first.finished, WAIT)
	eq(first.state(), "stopped", "the first try stops part way")
	var second := b.push(a_id, src)
	await wait_ms(second.finished, WAIT)
	ok(second.ok(), "the second try finishes  " + second.why())
	eq(int(second.result().get("from", 0)), Flow.BLOCK, "starting after the last checked block, not from zero")
	eq(FileAccess.get_sha256(a.inbox.path_join(str(second.result().get("saved", "")))),
		FileAccess.get_sha256(src), "and the joined file is exact")


func test_an_invite_works_once() -> void:
	var a := _make("ava")
	var b := _make("friend")
	var c := _make("stranger")
	eq(a.host_on(0, "127.0.0.1"), "", "the host listens")
	var code := a.invite("127.0.0.1", a.host.port)
	var first := b.join(code)
	await wait_ms(first.finished, WAIT)
	ok(first.ok(), "the first use works  " + first.why())
	var second := c.join(code)
	await wait_ms(second.finished, WAIT)
	no(second.ok(), "a second device using the same invite is refused")
	has(second.why(), "already been used", "and is told why")
	eq(a.find_peer("stranger"), "", "and is not remembered")


func test_the_wrong_purrbox_is_never_trusted() -> void:
	var a := _make("ava")
	var b := _make("friend")
	eq(a.host_on(0, "127.0.0.1"), "", "the host listens")
	var inv := Invite.decode(a.invite("127.0.0.1", a.host.port))
	var forged := Invite.encode("127.0.0.1", a.host.port, Keys.sha256("someone else".to_utf8_buffer()), inv.token)
	var t := b.join(forged)
	await wait_ms(t.finished, WAIT)
	no(t.ok(), "an invite whose fingerprint does not match the answering box is refused")
	has(t.why(), "not the Purrbox the invite", "with a reason that names the danger")
	eq(b.peers().size(), 0, "and nothing is remembered")


func test_a_stranger_sees_nothing() -> void:
	var a := _make("ava")
	var b := _make("friend")
	var a_id := await _pair(a, b)
	a.share(_source("ava", 100))
	a.forget(b.id)
	var t := b.list(a_id)
	await wait_ms(t.finished, WAIT)
	no(t.ok(), "a forgotten friend cannot list anything")
	has(t.why(), "does not know you", "and is told to ask for an invite")


func test_a_file_shared_with_one_friend_is_hidden_from_another() -> void:
	var a := _make("ava")
	var b := _make("friend")
	var c := _make("stranger")
	var a_id := await _pair(a, b)
	var code := a.invite("127.0.0.1", a.host.port)
	var j := c.join(code)
	await wait_ms(j.finished, WAIT)
	ok(j.ok(), "a second friend joins  " + j.why())
	var sid := a.share(_source("ava", 100), [b.id])
	var listed := c.list(a_id)
	await wait_ms(listed.finished, WAIT)
	eq((listed.result().get("files", [1]) as Array).size(), 0, "the other friend sees no files")
	var got := c.pull(a_id, sid)
	await wait_ms(got.finished, WAIT)
	no(got.ok(), "and cannot fetch it by guessing the id")


func test_the_receiver_is_asked_and_picks_the_folder() -> void:
	var a := _make("ava")
	var b := _make("friend")
	var a_id := await _pair(a, b)
	a.auto_accept = ""
	var src := _source("friend", 5000)
	var sent := b.push(a_id, src)
	var asked := await wait_ms(func() -> bool: return a.offers().size() > 0, WAIT)
	ok(asked, "the receiver sees the offer before any byte moves")
	if not asked:
		return
	var o: Dictionary = a.offers()[0]
	eq(o.name, "clip.bin", "with the name")
	eq(int(o.size), 5000, "and the size, so it can be judged before saying yes")
	await wait_ms(func() -> bool: return sent.state() == "asking", 3000)
	eq(sent.state(), "asking", "the sender knows it is waiting on an answer")
	var chosen := _base("ava").path_join("inbox").path_join("picked")
	a.answer(int(o.oid), chosen)
	await wait_ms(sent.finished, WAIT)
	ok(sent.ok(), "saying yes lets it through  " + sent.why())
	ok(FileAccess.file_exists(chosen.path_join("clip.bin")), "into the folder the receiver picked")


func test_saying_no_is_heard_by_the_sender() -> void:
	var a := _make("ava")
	var b := _make("friend")
	var a_id := await _pair(a, b)
	a.auto_accept = ""
	var sent := b.push(a_id, _source("friend", 100))
	await wait_ms(func() -> bool: return a.offers().size() > 0, WAIT)
	if a.offers().is_empty():
		fail("the offer never arrived")
		return
	a.decline(int(a.offers()[0].oid))
	await wait_ms(sent.finished, WAIT)
	no(sent.ok(), "a refused file does not arrive")
	has(sent.why(), "said no", "and the sender is told in words")


func test_the_size_limit_turns_a_file_away_first() -> void:
	var a := _make("ava")
	var b := _make("friend")
	var a_id := await _pair(a, b)
	a.max_bytes = 1000
	var sent := b.push(a_id, _source("friend", 5000))
	await wait_ms(sent.finished, WAIT)
	no(sent.ok(), "a file over the limit is refused")
	has(sent.why(), "the most this Purrbox accepts", "with the limit named")
	eq(a.offers().size(), 0, "and the receiver is never even asked")
	b.max_bytes = 1000
	var sid := a.share(_source("ava", 5000), [b.id])
	var got := b.pull(a_id, sid)
	await wait_ms(got.finished, WAIT)
	no(got.ok(), "the limit holds for fetching too")


func _zip(name: String, files: Dictionary) -> String:
	var path := _base("ava").path_join(name)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var z := ZIPPacker.new()
	z.open(path)
	for f: String in files:
		z.start_file(f)
		z.write_file(files[f])
		z.close_file()
	z.close()
	return path


func test_an_ordinary_zip_passes() -> void:
	var path := _zip("ordinary.zip", {"a.txt": Crypto.new().generate_random_bytes(20000)})
	var r := Archive.inspect(path)
	eq(r.kind, "zip", "a zip is recognised by its bytes")
	eq(r.verdict, "ok", "and an ordinary one is fine  " + str(r.get("why", "")))
	eq(Archive.inspect(_source("ava", 100)).kind, "", "a file that is not an archive is left alone")


func test_a_zip_bomb_is_caught_without_unpacking_it() -> void:
	var zeros := PackedByteArray()
	zeros.resize(30 * 1048576)
	var path := _zip("bomb.zip", {"zeros.bin": zeros})
	var r := Archive.inspect(path)
	eq(r.verdict, "bomb", "thirty megabytes of nothing squeezed tiny is called what it is")
	has(str(r.get("why", "")), "zip bomb", "in words")


func test_an_archive_inside_an_archive_is_flagged() -> void:
	var path := _zip("nested.zip", {"inner.zip": Crypto.new().generate_random_bytes(4000)})
	eq(Archive.inspect(path).verdict, "warn", "a zip holding a zip gets a warning")


func test_entries_that_share_data_are_a_bomb() -> void:
	var path := _zip("overlap.zip", {
		"one.bin": Crypto.new().generate_random_bytes(3000),
		"two.bin": Crypto.new().generate_random_bytes(3000)})
	var bytes := FileAccess.get_file_as_bytes(path)
	var first := -1
	for i in range(bytes.size() - 4):
		if bytes.decode_u32(i) == 0x02014b50:
			if first < 0:
				first = i
			else:
				bytes.encode_u32(i + 42, bytes.decode_u32(first + 42))
				break
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	eq(Archive.inspect(path).verdict, "bomb", "two entries pointing at one piece of data is the overlap trick")
