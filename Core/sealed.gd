extends Node

const PREFIXES := [
	"identity",
	"identity.current",
	"roles",
	"secret",
	"password",
	"purrbox.name",
	"index.roots",
	"module.",
	"peers",
	"grant",
]

const NEVER_LEAVES := [
	"identity",
	"roles",
	"secret",
	"password",
	"peers",
	"grant",
	"index.roots",
]

signal refused(key: String, why: String)

var _extra: PackedStringArray = PackedStringArray()


func is_sealed(key: String) -> bool:
	for p: String in PREFIXES:
		if key == p or key.begins_with(p):
			return true
	for p: String in _extra:
		if key == p or key.begins_with(p):
			return true
	return false


func never_leaves(key: String) -> bool:
	for p: String in NEVER_LEAVES:
		if key == p or key.begins_with(p):
			return true
	return false


func seal(prefix: String) -> bool:
	if prefix == "" or _extra.has(prefix):
		return false
	_extra.append(prefix)
	return true


func sealed_prefixes() -> PackedStringArray:
	var out := PackedStringArray(PREFIXES)
	out.append_array(_extra)
	return out


func may_write(key: String, from_device: String) -> bool:
	if not is_sealed(key):
		return true
	return Identity.is_local(from_device)


func may_read(key: String, from_device: String) -> bool:
	if never_leaves(key):
		return Identity.is_local(from_device)
	if not is_sealed(key):
		return true
	return Identity.is_local(from_device)


func filter_for_wire(data: Dictionary) -> Dictionary:
	var out := {}
	for k: String in data.keys():
		if never_leaves(k):
			continue
		out[k] = data[k]
	return out


func refuse(key: String, from_device: String) -> String:
	var why := ""
	if never_leaves(key):
		why = ("This is a Purrbox setting, and Purrbox settings only exist on the machine "
			+ "that is the Purrbox. They are not sent anywhere, so nothing can read them "
			+ "from a phone or another computer, including yours.")
	elif is_sealed(key):
		why = ("This can only be changed from the machine that is the Purrbox. If it could "
			+ "be changed from anywhere else, anyone holding an unlocked phone that is "
			+ "already let in could grant themselves everything.")
	else:
		why = "That is allowed from here."
	refused.emit(key, why)
	return why


func explain(key: String) -> String:
	if never_leaves(key):
		return "Master only, and never sent to another device at all."
	if is_sealed(key):
		return "Master only. Readable here, changeable only here."
	return "Ordinary. Syncs like anything else."


func check_sync_tables(tables: PackedStringArray) -> PackedStringArray:
	var bad := PackedStringArray()
	for t: String in tables:
		if is_sealed(t) or never_leaves(t):
			bad.append(t)
	return bad
