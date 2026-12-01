extends RefCounted

const COMMON_NAME := "purrbox"
const ISSUER := "CN=purrbox,O=Purrbox"
const NOT_BEFORE := "20200101000000"
const NOT_AFTER := "20491231235959"


static func make_key() -> CryptoKey:
	return Crypto.new().generate_rsa(2048)


static func make_cert(key: CryptoKey) -> X509Certificate:
	return Crypto.new().generate_self_signed_certificate(key, ISSUER, NOT_BEFORE, NOT_AFTER)


static func clean_pem(pem: String) -> String:
	var out := PackedStringArray()
	for line: String in pem.split("\n"):
		var kept := ""
		for c: String in line.strip_edges():
			var code := c.unicode_at(0)
			if (code > 32 and code < 127) or code == 32:
				kept += c
		if not kept.is_empty():
			out.append(kept)
	return "\n".join(out) + "\n"


static func pem_body(pem: String) -> PackedByteArray:
	var body := ""
	for line: String in clean_pem(pem).split("\n"):
		var l := line.strip_edges()
		if l.is_empty() or l.begins_with("-----"):
			continue
		body += l
	if body.is_empty():
		return PackedByteArray()
	return Marshalls.base64_to_raw(body)


static func sha256(bytes: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		h.update(bytes)
	return h.finish()


static func cert_fingerprint(cert_pem: String) -> PackedByteArray:
	return sha256(pem_body(cert_pem))


static func device_id(public_pem: String) -> String:
	var der := pem_body(public_pem)
	if der.is_empty():
		return ""
	return sha256(der).hex_encode()


static func public_pem(key: CryptoKey) -> String:
	return clean_pem(key.save_to_string(true))


static func cert_pem(cert: X509Certificate) -> String:
	return clean_pem(cert.save_to_string())


static func load_public(pem: String) -> CryptoKey:
	var k := CryptoKey.new()
	if k.load_from_string(pem, true) != OK:
		return null
	return k


static func sign(key: CryptoKey, text: String) -> String:
	var sig := Crypto.new().sign(HashingContext.HASH_SHA256, sha256(text.to_utf8_buffer()), key)
	return Marshalls.raw_to_base64(sig)


static func verify(public_pem_text: String, text: String, sig_b64: String) -> bool:
	var k := load_public(public_pem_text)
	if k == null or sig_b64.is_empty():
		return false
	var sig := Marshalls.base64_to_raw(sig_b64)
	if sig.is_empty():
		return false
	return Crypto.new().verify(HashingContext.HASH_SHA256, sha256(text.to_utf8_buffer()), sig, k)


static func random_hex(bytes: int) -> String:
	return Crypto.new().generate_random_bytes(bytes).hex_encode()


static func same(a: PackedByteArray, b: PackedByteArray) -> bool:
	if a.size() != b.size() or a.is_empty():
		return false
	return Crypto.new().constant_time_compare(a, b)
