extends "res://Tests/test_case.gd"

const Wire := preload("res://Core/Wire/wire.gd")
const Invite := preload("res://Core/Wire/invite.gd")
const Flow := preload("res://Core/Wire/flow.gd")

const ROOT := "user://test_rtc"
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
	eq(w.open(base.path_join("keys"), who.capitalize(), base.path_join("inbox")), "", "opens")
	w.auto_accept = w.inbox
	eq(w.start_mesh([]), "", "the connection add-on is there")
	_open.append(w)
	return w


func _source(who: String, size: int) -> String:
	var path := _base(who).path_join("outbox")
	DirAccess.make_dir_recursive_absolute(path)
	var file := path.path_join("clip%d.bin" % size)
	var f := FileAccess.open(file, FileAccess.WRITE)
	var left := size
	while left > 0:
		var n := mini(left, 1048576)
		f.store_buffer(Crypto.new().generate_random_bytes(n))
		left -= n
	f.close()
	return file


func _pair(a: Wire, b: Wire) -> bool:
	var made := a.make_code()
	await wait_ms(made.finished, WAIT)
	if not ok(made.ok(), "a code is made  " + made.why()):
		return false
	var code := str(made.result().code)
	ok(code.begins_with("PURR:"), "and it looks like a Purrbox code")
	var joined := b.use_code(code)
	await wait_ms(func() -> bool: return joined.extra().has("reply") or joined.finished(), WAIT)
	if not ok(joined.extra().has("reply"), "the friend gets a reply code to send back  " + joined.why()):
		return false
	var done := a.use_code(str(joined.extra().reply))
	await wait_ms(func() -> bool: return done.finished() and joined.finished(), WAIT)
	ok(done.ok(), "pasting the reply connects  " + done.why())
	ok(joined.ok(), "and the friend's side finishes too  " + joined.why())
	return done.ok() and joined.ok()


func teardown() -> void:
	for w: Wire in _open:
		w.close()
	_open.clear()


func test_codes_survive_the_trip_and_catch_damage() -> void:
	var d := {"k": "o", "lid": "0123abcd", "fp": "00112233445566778899aabbccddeeff",
		"tk": "0011223344556677", "d": {"t": "offer", "s": "v=0"}, "c": [["0", 0, "candidate:x"]]}
	var code := Invite.encode_rtc(d)
	eq(Invite.decode_rtc(code).get("lid"), "0123abcd", "a code comes back as it went")
	eq(Invite.decode_rtc("  " + code + "\n").get("lid"), "0123abcd", "spaces and line breaks from a chat do not matter")
	has(Invite.decode_rtc(code.left(-6)), "why", "a code cut short is caught")
	has(Invite.decode_rtc("PURR-ABCD-EFGH"), "why", "an old style code says so")
	has(Invite.decode_rtc("hello"), "why", "and so does something that is not a code")


func test_friends_connect_directly_and_send_both_ways() -> void:
	var a := _make("ava")
	var b := _make("friend")
	if not await _pair(a, b):
		return
	ok(a.online(b.id), "the code maker sees the friend connected")
	ok(b.online(a.id), "and the friend sees them")
	var big := _source("friend", Flow.BLOCK + 5000)
	var up := b.push(a.id, big)
	await wait_ms(up.finished, WAIT)
	ok(up.ok(), "the friend sends a file  " + up.why())
	eq(FileAccess.get_sha256(a.inbox.path_join(str(up.result().get("saved", "")))),
		FileAccess.get_sha256(big), "and it arrives exact")
	var small := _source("ava", 70000)
	var down := a.push(b.id, small)
	await wait_ms(down.finished, WAIT)
	ok(down.ok(), "the code maker sends one back over the same connection  " + down.why())
	eq(FileAccess.get_sha256(b.inbox.path_join(str(down.result().get("saved", "")))),
		FileAccess.get_sha256(small), "also exact")
	var sid := a.share(_source("ava", 3000), [b.id])
	var got := b.pull(a.id, sid)
	await wait_ms(got.finished, WAIT)
	ok(got.ok(), "fetching a shared file works too  " + got.why())


func test_your_own_code_is_refused() -> void:
	var a := _make("ava")
	var made := a.make_code()
	await wait_ms(made.finished, WAIT)
	var t := a.use_code(str(made.result().get("code", "")))
	await wait_ms(t.finished, WAIT)
	no(t.ok(), "pasting your own code does nothing")
	has(t.why(), "your own code", "and says why")


func test_a_reply_for_an_unknown_code_is_refused() -> void:
	var a := _make("ava")
	var b := _make("friend")
	var c := _make("stranger")
	var made := a.make_code()
	await wait_ms(made.finished, WAIT)
	var joined := b.use_code(str(made.result().code))
	await wait_ms(func() -> bool: return joined.extra().has("reply") or joined.finished(), WAIT)
	var wrong := c.use_code(str(joined.extra().get("reply", "")))
	await wait_ms(wrong.finished, WAIT)
	no(wrong.ok(), "a reply pasted into the wrong Purrbox goes nowhere")
	has(wrong.why(), "no longer has", "and says to make a new code")
	joined.stop()


func test_not_connected_says_so() -> void:
	var a := _make("ava")
	var b := _make("friend")
	if not await _pair(a, b):
		return
	b.mesh.close_link(b.mesh.link_for(a.id))
	await wait_ms(func() -> bool: return not b.online(a.id), 5000)
	var t := b.push(a.id, _source("friend", 100))
	await wait_ms(t.finished, WAIT)
	no(t.ok(), "with the connection gone a send cannot start")
	has(t.why(), "swap it with them to reconnect", "and it says how to fix it")
