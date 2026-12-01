extends RefCounted

const EOCD := 0x06054b50
const EOCD64 := 0x06064b50
const LOCATOR64 := 0x07064b50
const CENTRAL := 0x02014b50
const LOCAL := 0x04034b50
const MAX_ENTRIES := 2000000
const WARN_RATIO := 20.0
const BOMB_RATIO := 100.0
const BOMB_BYTES := 1099511627776
const NESTED := ["zip", "7z", "rar", "gz", "tgz", "tar", "xz", "bz2", "zst", "cab", "iso", "jar", "apk"]


static func inspect(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"kind": "", "verdict": "ok"}
	var size := f.get_length()
	if size < 22 or f.get_32() != LOCAL:
		return {"kind": "", "verdict": "ok"}
	var dir := _find_directory(f, size)
	if dir.has("why"):
		return {"kind": "zip", "verdict": "bomb", "why": dir.why, "unpacked": 0, "entries": 0}
	var entries: int = dir.entries
	if entries > MAX_ENTRIES:
		return {"kind": "zip", "verdict": "bomb", "unpacked": 0, "entries": entries,
			"why": "It claims to hold %d files. Nothing ordinary holds that many." % entries}
	f.seek(int(dir.offset))
	var unpacked := 0
	var nested := 0
	var offsets := PackedInt64Array()
	var ends := {}
	for i in entries:
		if f.get_position() + 46 > size or f.get_32() != CENTRAL:
			return {"kind": "zip", "verdict": "bomb", "unpacked": unpacked, "entries": entries,
				"why": "Its list of contents is broken, which ordinary archives never are."}
		f.seek(f.get_position() + 16)
		var packed := int(f.get_32())
		var raw := int(f.get_32())
		var name_len := f.get_16()
		var extra_len := f.get_16()
		var note_len := f.get_16()
		f.seek(f.get_position() + 8)
		var local := int(f.get_32())
		var name := f.get_buffer(name_len).get_string_from_utf8()
		var extra := f.get_buffer(extra_len)
		f.seek(f.get_position() + note_len)
		var wide := _zip64(extra, raw == 0xFFFFFFFF, packed == 0xFFFFFFFF, local == 0xFFFFFFFF)
		if wide.has("raw"):
			raw = wide.raw
		if wide.has("local"):
			local = wide.local
		if wide.has("packed"):
			packed = wide.packed
		if raw < 0 or local < 0 or local >= size:
			return {"kind": "zip", "verdict": "bomb", "unpacked": unpacked, "entries": entries,
				"why": "One of its entries points outside the file, which is how a bomb hides."}
		unpacked += raw
		if ends.has(local):
			return {"kind": "zip", "verdict": "bomb", "unpacked": unpacked, "entries": entries,
				"why": ("Several of its entries share the same data, which is the trick the worst "
					+ "zip bombs use to unpack to far more than they hold.")}
		offsets.append(local)
		ends[local] = local + 30 + name_len + packed
		if name.get_extension().to_lower() in NESTED:
			nested += 1
	offsets.sort()
	for i in range(1, offsets.size()):
		if int(ends[offsets[i - 1]]) > offsets[i]:
			return {"kind": "zip", "verdict": "bomb", "unpacked": unpacked, "entries": entries,
				"why": ("Its entries overlap each other, which is the trick the worst zip bombs "
					+ "use to unpack to far more than they hold.")}
	var ratio := float(unpacked) / float(maxi(1, size))
	var out := {"kind": "zip", "unpacked": unpacked, "entries": entries, "ratio": ratio, "nested": nested}
	if unpacked > BOMB_BYTES or ratio > BOMB_RATIO:
		out.verdict = "bomb"
		out.why = "It is %s but claims to unpack to %s, %d times bigger. That is a zip bomb." % [
			String.humanize_size(size), String.humanize_size(unpacked), int(ratio)]
	elif ratio > WARN_RATIO or nested > 0:
		out.verdict = "warn"
		out.why = "It unpacks to %s" % String.humanize_size(unpacked)
		if nested > 0:
			out.why += " and holds %d more archive%s inside, which is how the worst bombs are built" % [
				nested, "" if nested == 1 else "s"]
		out.why += ". Check who sent it before opening it."
	else:
		out.verdict = "ok"
		out.why = "Unpacks to %s, an ordinary size." % String.humanize_size(unpacked)
	return out


static func _find_directory(f: FileAccess, size: int) -> Dictionary:
	var span := mini(size, 65557)
	f.seek(size - span)
	var tail := f.get_buffer(span)
	var at := -1
	for i in range(tail.size() - 22, -1, -1):
		if tail.decode_u32(i) == EOCD:
			at = i
			break
	if at < 0:
		return {"why": "It starts like a zip but has no list of contents, so it cannot be trusted."}
	var entries := tail.decode_u16(at + 10)
	var dir_size := int(tail.decode_u32(at + 12))
	var offset := int(tail.decode_u32(at + 16))
	if entries == 0xFFFF or offset == 0xFFFFFFFF or dir_size == 0xFFFFFFFF:
		if at < 20 or tail.decode_u32(at - 20) != LOCATOR64:
			return {"why": "It claims to be a very large zip but its large-zip header is missing."}
		var where := int(tail.decode_u64(at - 20 + 8))
		if where < 0 or where + 56 > size:
			return {"why": "Its large-zip header points outside the file."}
		f.seek(where)
		var head := f.get_buffer(56)
		if head.decode_u32(0) != EOCD64:
			return {"why": "Its large-zip header is damaged."}
		entries = int(head.decode_u64(32))
		dir_size = int(head.decode_u64(40))
		offset = int(head.decode_u64(48))
	if offset < 0 or dir_size < 0 or offset + dir_size > size:
		return {"why": "Its list of contents points outside the file."}
	return {"entries": entries, "offset": offset}


static func _zip64(extra: PackedByteArray, want_raw: bool, want_packed: bool, want_local: bool) -> Dictionary:
	var out := {}
	var i := 0
	while i + 4 <= extra.size():
		var tag := extra.decode_u16(i)
		var n := extra.decode_u16(i + 2)
		if tag == 0x0001:
			var p := i + 4
			if want_raw and p + 8 <= i + 4 + n:
				out.raw = int(extra.decode_u64(p))
				p += 8
			if want_packed and p + 8 <= i + 4 + n:
				out.packed = int(extra.decode_u64(p))
				p += 8
			if want_local and p + 8 <= i + 4 + n:
				out.local = int(extra.decode_u64(p))
			return out
		i += 4 + n
	return out
