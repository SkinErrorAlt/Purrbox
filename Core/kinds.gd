extends RefCounted

enum Kind { OTHER, VIDEO, AUDIO, IMAGE, DOCUMENT, ARCHIVE }

const NAMES := ["other", "video", "audio", "image", "document", "archive"]

const BY_EXT := {
	"mp4": Kind.VIDEO, "mkv": Kind.VIDEO, "mov": Kind.VIDEO, "avi": Kind.VIDEO,
	"webm": Kind.VIDEO, "m4v": Kind.VIDEO, "wmv": Kind.VIDEO, "flv": Kind.VIDEO,
	"mpg": Kind.VIDEO, "mpeg": Kind.VIDEO, "ts": Kind.VIDEO, "m2ts": Kind.VIDEO,
	"ogv": Kind.VIDEO, "3gp": Kind.VIDEO, "mts": Kind.VIDEO,

	"mp3": Kind.AUDIO, "flac": Kind.AUDIO, "wav": Kind.AUDIO, "ogg": Kind.AUDIO,
	"opus": Kind.AUDIO, "m4a": Kind.AUDIO, "aac": Kind.AUDIO, "wma": Kind.AUDIO,
	"aiff": Kind.AUDIO, "alac": Kind.AUDIO, "mid": Kind.AUDIO, "midi": Kind.AUDIO,

	"png": Kind.IMAGE, "jpg": Kind.IMAGE, "jpeg": Kind.IMAGE, "gif": Kind.IMAGE,
	"webp": Kind.IMAGE, "bmp": Kind.IMAGE, "tif": Kind.IMAGE, "tiff": Kind.IMAGE,
	"svg": Kind.IMAGE, "avif": Kind.IMAGE, "heic": Kind.IMAGE, "raw": Kind.IMAGE,
	"cr2": Kind.IMAGE, "nef": Kind.IMAGE, "dng": Kind.IMAGE, "psd": Kind.IMAGE,

	"pdf": Kind.DOCUMENT, "txt": Kind.DOCUMENT, "md": Kind.DOCUMENT,
	"doc": Kind.DOCUMENT, "docx": Kind.DOCUMENT, "odt": Kind.DOCUMENT,
	"rtf": Kind.DOCUMENT, "epub": Kind.DOCUMENT, "srt": Kind.DOCUMENT,
	"ass": Kind.DOCUMENT, "vtt": Kind.DOCUMENT, "json": Kind.DOCUMENT,
	"csv": Kind.DOCUMENT, "xml": Kind.DOCUMENT, "html": Kind.DOCUMENT,

	"zip": Kind.ARCHIVE, "rar": Kind.ARCHIVE, "7z": Kind.ARCHIVE,
	"tar": Kind.ARCHIVE, "gz": Kind.ARCHIVE, "bz2": Kind.ARCHIVE,
	"xz": Kind.ARCHIVE, "iso": Kind.ARCHIVE,
}


static func of_path(path: String) -> int:
	var ext := path.get_extension().to_lower()
	if ext == "":
		return Kind.OTHER
	return int(BY_EXT.get(ext, Kind.OTHER))


static func name_of(kind: int) -> String:
	if kind < 0 or kind >= NAMES.size():
		return "other"
	return NAMES[kind]


static func from_name(n: String) -> int:
	var i := NAMES.find(n.to_lower())
	return i if i >= 0 else Kind.OTHER
