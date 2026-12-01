extends RefCounted

const Keys := preload("res://Core/Wire/keys.gd")

const PREFIX := "PURR"
const VERSION := 1
const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const FP_BYTES := 16
const TOKEN_BYTES := 8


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
