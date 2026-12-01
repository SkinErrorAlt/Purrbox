extends RefCounted

const Keys := preload("res://Core/Wire/keys.gd")
const Pipe := preload("res://Core/Wire/pipe.gd")

const PROTOCOL := "purrbox-wire-1"
const MAGIC := "PURR"
const ASK_CERT := "C"
const ASK_TLS := "T"
const DIAL_MS := 10000


static func _nonce_ok(n: String) -> bool:
	if n.length() != 64:
		return false
	for c: String in n:
		if not "0123456789abcdef".contains(c):
			return false
	return true


static func _tcp(host: String, port: int, halt: Callable) -> Dictionary:
	var tcp := StreamPeerTCP.new()
	if tcp.connect_to_host(host, port) != OK:
		return {"why": "%s:%d is not an address that can be dialled." % [host, port]}
	var deadline := Time.get_ticks_msec() + DIAL_MS
	while true:
		tcp.poll()
		var st := tcp.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED:
			tcp.set_no_delay(true)
			return {"tcp": tcp}
		if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE \
				or Time.get_ticks_msec() > deadline or (halt.is_valid() and bool(halt.call())):
			tcp.disconnect_from_host()
			return {"why": ("Could not reach the other Purrbox at %s:%d. It may be closed, or its "
				+ "router may not be letting connections in.") % [host, port]}
		OS.delay_usec(2000)
	return {}


static func fetch_cert(host: String, port: int, expect_fp: PackedByteArray, halt: Callable) -> Dictionary:
	var c := _tcp(host, port, halt)
	if c.has("why"):
		return c
	var p := Pipe.new(c.tcp)
	p.timeout_ms = DIAL_MS
	p.halt = halt
	if not p.put((MAGIC + ASK_CERT).to_ascii_buffer()):
		return {"why": p.why}
	var m := p.expect("cert")
	p.close()
	if m.is_empty():
		return {"why": p.why if not p.why.is_empty() else "The other side did not answer like a Purrbox."}
	var pem := Keys.clean_pem(str(m.get("pem", "")))
	var fp := Keys.cert_fingerprint(pem)
	if not Keys.same(fp.slice(0, expect_fp.size()), expect_fp):
		return {"why": ("Something answered at that address, but it is not the Purrbox the invite "
			+ "was made by. Nothing was sent. If the owner made a new invite, use that one.")}
	return {"cert": pem}


static func dial(host: String, port: int, cert_pem: String, halt: Callable) -> Dictionary:
	var cert := X509Certificate.new()
	if cert.load_from_string(cert_pem) != OK:
		return {"why": "The certificate saved for that Purrbox is damaged. Join it again with a new invite."}
	var c := _tcp(host, port, halt)
	if c.has("why"):
		return c
	var tcp: StreamPeerTCP = c.tcp
	var plain := Pipe.new(tcp)
	plain.timeout_ms = DIAL_MS
	if not plain.put((MAGIC + ASK_TLS).to_ascii_buffer()):
		return {"why": plain.why}
	var tls := StreamPeerTLS.new()
	if tls.connect_to_stream(tcp, Keys.COMMON_NAME, TLSOptions.client(cert)) != OK:
		tcp.disconnect_from_host()
		return {"why": "Could not start a secure connection to that Purrbox."}
	var hs := _settle(tls, halt)
	if not hs.is_empty():
		tcp.disconnect_from_host()
		return {"why": hs}
	var p := Pipe.new(tcp, tls)
	p.halt = halt
	return {"pipe": p}


static func _settle(tls: StreamPeerTLS, halt: Callable) -> String:
	var deadline := Time.get_ticks_msec() + DIAL_MS
	while tls.get_status() == StreamPeerTLS.STATUS_HANDSHAKING:
		tls.poll()
		if Time.get_ticks_msec() > deadline or (halt.is_valid() and bool(halt.call())):
			return "The secure connection took too long to start."
		OS.delay_usec(1000)
	if tls.get_status() != StreamPeerTLS.STATUS_CONNECTED:
		return ("The secure connection was refused. Either side may have a damaged certificate, "
			+ "or something between the two is not the Purrbox it claims to be.")
	return ""


static func accept(tcp: StreamPeerTCP, key: CryptoKey, cert: X509Certificate, halt: Callable) -> Dictionary:
	var tls := StreamPeerTLS.new()
	if tls.accept_stream(tcp, TLSOptions.server(key, cert)) != OK:
		return {"why": "Could not start a secure connection."}
	var hs := _settle(tls, halt)
	if not hs.is_empty():
		return {"why": hs}
	var p := Pipe.new(tcp, tls)
	p.halt = halt
	return {"pipe": p}


static func client_hello(p: Pipe, key: CryptoKey, pub_pem: String, own_id: String, own_name: String,
		cert_pem: String, expect_id: String, token: String) -> Dictionary:
	var hi := p.expect("hi")
	if hi.is_empty():
		return {"why": p.why}
	var server_pub := str(hi.get("pub", ""))
	var server_id := Keys.device_id(server_pub)
	if server_id.is_empty() or not _nonce_ok(str(hi.get("nonce", ""))):
		return {"why": "The other side did not answer like a Purrbox."}
	if not expect_id.is_empty() and server_id != expect_id:
		return {"why": ("That Purrbox's identity has changed since you last connected. Nothing was "
			+ "sent. Ask its owner whether they reinstalled, and join again with a new invite.")}
	var mine := Keys.random_hex(32)
	var fp_hex := Keys.cert_fingerprint(cert_pem).hex_encode()
	var sig := Keys.sign(key, "%s|client|%s|%s" % [PROTOCOL, str(hi.nonce), fp_hex])
	var me := {"t": "me", "v": 1, "nonce": mine, "pub": pub_pem, "name": own_name, "sig": sig}
	if not token.is_empty():
		me["token"] = token
	if not p.send(me):
		return {"why": p.why}
	var ok := p.expect("ok")
	if ok.is_empty():
		return {"why": p.why}
	if not Keys.verify(server_pub, "%s|server|%s|%s" % [PROTOCOL, mine, own_id], str(ok.get("sig", ""))):
		return {"why": "The other side could not prove it is the Purrbox it says it is. Nothing was sent."}
	return {"id": server_id, "pub": server_pub, "name": str(ok.get("name", hi.get("name", "")))}


static func server_hello(p: Pipe, key: CryptoKey, pub_pem: String, own_name: String,
		own_cert_pem: String, admit: Callable) -> Dictionary:
	var nonce := Keys.random_hex(32)
	if not p.send({"t": "hi", "v": 1, "nonce": nonce, "pub": pub_pem, "name": own_name}):
		return {"why": p.why}
	var me := p.expect("me")
	if me.is_empty():
		return {"why": p.why}
	var their_pub := str(me.get("pub", ""))
	var cid := Keys.device_id(their_pub)
	var fp_hex := Keys.cert_fingerprint(own_cert_pem).hex_encode()
	if cid.is_empty() or not _nonce_ok(str(me.get("nonce", ""))) \
			or not Keys.verify(their_pub, "%s|client|%s|%s" % [PROTOCOL, nonce, fp_hex], str(me.get("sig", ""))):
		p.refuse("That device could not prove who it is, so it was not let in.")
		return {"why": "A device failed to prove who it is."}
	var name := str(me.get("name", "")).left(64)
	var verdict: String = admit.call(cid, their_pub, name, str(me.get("token", "")))
	if not verdict.is_empty():
		p.refuse(verdict)
		return {"why": verdict}
	var sig := Keys.sign(key, "%s|server|%s|%s" % [PROTOCOL, str(me.nonce), cid])
	if not p.send({"t": "ok", "sig": sig, "name": own_name}):
		return {"why": p.why}
	return {"id": cid, "name": name}
