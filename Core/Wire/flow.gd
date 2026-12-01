extends RefCounted

const Pipe := preload("res://Core/Wire/pipe.gd")
const Keys := preload("res://Core/Wire/keys.gd")

const CHUNK := 65536
const BLOCK := 8388608
const PARTIAL_DIR := ".purrbox-partial"
const SPARE_BYTES := 268435456
const BAD_CHARS := "<>:\"/\\|?*"
const RESERVED := ["CON", "PRN", "AUX", "NUL",
	"COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
	"LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"]


static func safe_name(raw: String) -> String:
	var n := raw.replace("\\", "/").get_file()
	var out := ""
	for c: String in n:
		if c.unicode_at(0) < 32 or BAD_CHARS.contains(c):
			out += "_"
		else:
			out += c
	out = out.strip_edges()
	while out.ends_with(".") or out.ends_with(" "):
		out = out.left(-1)
	if out.is_empty():
		out = "file"
	if out.split(".")[0].strip_edges().to_upper() in RESERVED:
		out = "_" + out
	if out.length() > 180:
		var ext := out.get_extension().left(20)
		out = out.left(180 - ext.length() - 1) + "." + ext if not ext.is_empty() else out.left(180)
	return out


static func unique_in(dir: String, name: String) -> String:
	if not FileAccess.file_exists(dir.path_join(name)) and not DirAccess.dir_exists_absolute(dir.path_join(name)):
		return name
	var stem := name.get_basename()
	var ext := name.get_extension()
	var i := 2
	while true:
		var candidate := "%s (%d)" % [stem, i]
		if not ext.is_empty():
			candidate += "." + ext
		if not FileAccess.file_exists(dir.path_join(candidate)):
			return candidate
		i += 1
	return name


static func valid_tid(tid: String) -> bool:
	if tid.length() != 32:
		return false
	for c: String in tid:
		if not "0123456789abcdef".contains(c):
			return false
	return true


static func transfer_id(own_id: String, path: String, size: int) -> String:
	var stamp := FileAccess.get_modified_time(path)
	return Keys.sha256(("%s|%s|%d|%d" % [own_id, path, size, stamp]).to_utf8_buffer()).hex_encode().left(32)


static func _partial(inbox: String, peer_id: String, tid: String) -> String:
	return inbox.path_join(PARTIAL_DIR).path_join(peer_id.left(16)).path_join(tid)


static func resume_point(inbox: String, peer_id: String, tid: String, size: int) -> int:
	var base := _partial(inbox, peer_id, tid)
	if not FileAccess.file_exists(base + ".json") or not FileAccess.file_exists(base + ".part"):
		return 0
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	if not meta is Dictionary or int(meta.get("size", -1)) != size:
		return 0
	var verified := int(meta.get("verified", 0))
	var f := FileAccess.open(base + ".part", FileAccess.READ)
	if f == null or f.get_length() < verified or verified % BLOCK != 0 or verified > size:
		return 0
	return verified


static func room_for(inbox: String, need: int) -> String:
	var d := DirAccess.open(inbox)
	if d == null:
		return "The folder files are saved into is missing."
	var left := d.get_space_left()
	if left > 0 and need + SPARE_BYTES > left:
		return "There is not enough room on the disk for this file. It needs %s and %s is free." % [
			String.humanize_size(need), String.humanize_size(maxi(0, left - SPARE_BYTES))]
	return ""


static func send_file(p: Pipe, path: String, size: int, at: int, task: RefCounted) -> bool:
	if at < 0 or at > size or (at % BLOCK != 0 and at != size):
		p.refuse("The other side asked to resume from a place that cannot be right.")
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		p.refuse("The file could not be opened on the sending side.")
		return false
	if f.get_length() != size:
		p.refuse("The file changed size since it was offered, so it is being refused rather than sent half old and half new.")
		return false
	f.seek(at)
	var pos := at
	task.begin(size, at)
	while pos < size:
		var block_end := mini(size, (pos / BLOCK + 1) * BLOCK)
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		while pos < block_end:
			if task.stopping():
				p.refuse("The sender stopped. What arrived so far is kept, so sending again picks up from there.")
				p.why = "Stopped."
				return false
			var n := mini(CHUNK, block_end - pos)
			var b := f.get_buffer(n)
			if b.size() != n:
				p.refuse("The file could not be read on the sending side.")
				return false
			h.update(b)
			if not p.send_data(b):
				return false
			pos += n
			task.advance(pos)
		if not p.send({"t": "blk", "at": block_end, "sha": h.finish().hex_encode()}):
			return false
	return true


static func receive_file(p: Pipe, inbox: String, peer_id: String, tid: String, name: String,
		size: int, at: int, task: RefCounted) -> Dictionary:
	var base := _partial(inbox, peer_id, tid)
	DirAccess.make_dir_recursive_absolute(base.get_base_dir())
	var f: FileAccess
	if at > 0:
		f = FileAccess.open(base + ".part", FileAccess.READ_WRITE)
		if f != null:
			f.resize(at)
			f.seek(at)
	else:
		f = FileAccess.open(base + ".part", FileAccess.WRITE)
	if f == null:
		return {"why": "The file could not be written into the receiving folder."}
	_save_meta(base, name, size, at)
	var verified := at
	var pos := at
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	task.begin(size, at)
	while verified < size:
		if task.stopping():
			p.refuse("The receiver stopped. What arrived so far is kept, so sending again picks up from there.")
			return {"why": "Stopped."}
		var fr := p.next()
		if fr.is_empty():
			return {"why": p.why}
		var block_end := mini(size, verified + BLOCK)
		if int(fr.kind) == Pipe.DATA:
			var b: PackedByteArray = fr.data
			if pos + b.size() > block_end:
				return {"why": "The other side sent more than it said it would."}
			f.store_buffer(b)
			if f.get_error() != OK:
				return {"why": "Writing the file failed. The disk may be full."}
			h.update(b)
			pos += b.size()
			task.advance(pos)
			continue
		var m: Dictionary = fr.msg
		if str(m.get("t", "")) == "err":
			return {"why": str(m.get("why", "The sender stopped."))}
		if str(m.get("t", "")) != "blk" or int(m.get("at", -1)) != pos or pos != block_end:
			return {"why": "The other side answered out of order."}
		if str(m.get("sha", "")) != h.finish().hex_encode():
			f.resize(verified)
			return {"why": "A piece of the file arrived damaged. Sending again picks up from the last good piece."}
		f.flush()
		verified = pos
		_save_meta(base, name, size, verified)
		h = HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
	f.close()
	var final_name := unique_in(inbox, safe_name(name))
	if DirAccess.rename_absolute(base + ".part", inbox.path_join(final_name)) != OK:
		return {"why": "The file arrived but could not be moved into the receiving folder."}
	DirAccess.remove_absolute(base + ".json")
	DirAccess.remove_absolute(base.get_base_dir())
	DirAccess.remove_absolute(base.get_base_dir().get_base_dir())
	return {"saved": final_name, "from": at}


static func _save_meta(base: String, name: String, size: int, verified: int) -> void:
	var f := FileAccess.open(base + ".json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"name": name, "size": size, "verified": verified}))
