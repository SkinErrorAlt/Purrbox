extends RefCounted

const Keys := preload("res://Core/Wire/keys.gd")

const PREFIX := "PURR"
const VERSION := 1
const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const FP_BYTES := 16
const TOKEN_BYTES := 8
const RTC_PREFIX := "PURR:"
const RTC_VERSION := 2
const RTC_MAX := 65536
const B64URL := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"


static func encode(host: String, port: int, cert_fp: PackedByteArray, token: PackedByteArray) -> String:
	var b := PackedByteArray([VERSION])
	if host.is_valid_ip_address() and not host.contains(":"):
		b.append(4)
		for part: String in host.split("."):
			b.append(int(part))
	else:
		var raw := host.to_utf8_buffer()
		if raw.size() > 200:
			return ""
		b.append(0)
		b.append(raw.size())
		b.append_array(raw)
	b.append((port >> 8) & 0xFF)
	b.append(port & 0xFF)
	b.append_array(cert_fp.slice(0, FP_BYTES))
	b.append_array(token.slice(0, TOKEN_BYTES))
	b.append_array(Keys.sha256(b).slice(0, 2))
	var text := _to_base32(b)
	var groups := PackedStringArray([PREFIX])
	var i := 0
	while i < text.length():
		groups.append(text.substr(i, 4))
		i += 4
	return "-".join(groups)


static func decode(code: String) -> Dictionary:
	var clean := code.strip_edges().to_upper().replace(" ", "").replace("-", "")
	if not clean.begins_with(PREFIX):
		return {"why": "That is not a Purrbox invite. An invite starts with PURR."}
	var b := _from_base32(clean.substr(PREFIX.length()))
	if b.size() < 6:
		return {"why": "That invite is too short. It may have been cut off when it was copied."}
	var body := b.slice(0, b.size() - 2)
	if not Keys.same(Keys.sha256(body).slice(0, 2), b.slice(b.size() - 2)):
		return {"why": "That invite has a typo in it. Copy it again rather than typing it."}
	if body[0] != VERSION:
		return {"why": "That invite was made by a newer Purrbox than this one."}
	var at := 2
	var host := ""
	if body[1] == 4:
		if body.size() < at + 4:
			return {"why": "That invite is damaged."}
		host = "%d.%d.%d.%d" % [body[2], body[3], body[4], body[5]]
		at += 4
	elif body[1] == 0:
		var n: int = body[2]
		host = body.slice(3, 3 + n).get_string_from_utf8()
		at = 3 + n
	else:
		return {"why": "That invite is damaged."}
	if body.size() != at + 2 + FP_BYTES + TOKEN_BYTES:
		return {"why": "That invite is damaged."}
	var port := (int(body[at]) << 8) | int(body[at + 1])
	at += 2
	return {
		"host": host,
		"port": port,
		"fp": body.slice(at, at + FP_BYTES),
		"token": body.slice(at + FP_BYTES, at + FP_BYTES + TOKEN_BYTES),
	}


static func encode_rtc(d: Dictionary) -> String:
	var body := PackedByteArray([RTC_VERSION])
	body.append_array(JSON.stringify(d).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE))
	body.append_array(Keys.sha256(body).slice(0, 3))
	return RTC_PREFIX + Marshalls.raw_to_base64(body).replace("+", "-").replace("/", "_").replace("=", "")


static func decode_rtc(code: String) -> Dictionary:
	var clean := code.strip_edges().replace(" ", "").replace("\n", "").replace("\r", "").replace("\t", "")
	if clean.begins_with(PREFIX + "-"):
		return {"why": "That is an older kind of Purrbox code. Both of you need to run Update.bat, then make a new code."}
	if not clean.begins_with(RTC_PREFIX):
		return {"why": "That is not a Purrbox code. A code starts with PURR:"}
	var raw_text := clean.substr(RTC_PREFIX.length())
	for c: String in raw_text:
		if not B64URL.contains(c):
			return {"why": "That code has something in it that is not part of a code. Copy it again, all of it."}
	if raw_text.length() % 4 == 1:
		return {"why": "That code was not copied whole. Copy it again, all of it."}
	var text := raw_text.replace("-", "+").replace("_", "/")
	while text.length() % 4 != 0:
		text += "="
	var body := Marshalls.base64_to_raw(text)
	if body.size() < 6:
		return {"why": "That code is too short. It was probably cut off when it was copied."}
	var inner := body.slice(0, body.size() - 3)
	if not Keys.same(Keys.sha256(inner).slice(0, 3), body.slice(body.size() - 3)):
		return {"why": "That code was not copied whole. Copy it again, all of it."}
	if inner[0] != RTC_VERSION:
		return {"why": "That code was made by a different version of Purrbox. Both of you run Update.bat."}
	var raw := inner.slice(1).decompress_dynamic(RTC_MAX, FileAccess.COMPRESSION_DEFLATE)
	var d: Variant = JSON.parse_string(raw.get_string_from_utf8()) if not raw.is_empty() else null
	if not d is Dictionary or not _rtc_ok(d):
		return {"why": "That code is damaged."}
	return d


static func _hex(s: Variant, n: int) -> bool:
	if not s is String or (s as String).length() != n:
		return false
	for c: String in s:
		if not "0123456789abcdef".contains(c):
			return false
	return true


static func _rtc_ok(d: Dictionary) -> bool:
	var k := str(d.get("k", ""))
	if k != "o" and k != "a":
		return false
	if not _hex(d.get("lid"), 8) or not _hex(d.get("fp"), 32):
		return false
	if k == "o" and not _hex(d.get("tk"), TOKEN_BYTES * 2):
		return false
	var desc: Variant = d.get("d")
	if not desc is Dictionary or not (desc as Dictionary).get("t") is String \
			or not (desc as Dictionary).get("s") is String or str(desc.s).length() > 20000:
		return false
	var cands: Variant = d.get("c")
	if not cands is Array or (cands as Array).size() > 100:
		return false
	for c: Variant in cands:
		if not c is Array or (c as Array).size() != 3 or not c[0] is String or not c[2] is String:
			return false
	return true


static func _to_base32(b: PackedByteArray) -> String:
	var out := ""
	var buffer := 0
	var bits := 0
	for byte: int in b:
		buffer = (buffer << 8) | byte
		bits += 8
		while bits >= 5:
			bits -= 5
			out += ALPHABET[(buffer >> bits) & 31]
		buffer &= (1 << bits) - 1
	if bits > 0:
		out += ALPHABET[(buffer << (5 - bits)) & 31]
	return out


static func _from_base32(text: String) -> PackedByteArray:
	var out := PackedByteArray()
	var buffer := 0
	var bits := 0
	for c: String in text:
		var ch := c
		if ch == "O":
			ch = "0"
		elif ch == "I" or ch == "L":
			ch = "1"
		var v := ALPHABET.find(ch)
		if v < 0:
			return PackedByteArray()
		buffer = (buffer << 5) | v
		bits += 5
		if bits >= 8:
			bits -= 8
			out.append((buffer >> bits) & 0xFF)
			buffer &= (1 << bits) - 1
	return out
