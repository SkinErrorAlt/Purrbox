extends RefCounted

const WELCOME := 1
const NAME := 2
const FOLDERS := 3
const YOU := 4
const LOOK := 5
const DONE := 6
const COUNT := 6

const IDS := ["welcome", "name", "folders", "you", "look", "done"]


static func title(step: int) -> String:
	return Naming.of("setup.step." + IDS[step - 1], _fallback_title(step))


static func _fallback_title(step: int) -> String:
	return ["Welcome", "Name", "Folders", "You", "Look", "Done"][step - 1]


static func question(step: int) -> String:
	return _app([
		"Is this the machine that keeps your files?",
		"What is this @APP@ called?",
		"Any folders to add now?",
		"Who are you?",
		"Pick a look",
		"That is it.",
	][step - 1])


static func sub(step: int) -> String:
	return _app([
		"There is one @APP@ per set of files, and this is where it lives.",
		"A name, so people know which one they are looking at.",
		"Optional. Skip it and add folders whenever you want.",
		"One profile to start with. Yours.",
		"Last, on purpose. The five steps before this look the same for everybody.",
		"Everything below can be changed later, from Settings.",
	][step - 1])


static func note(step: int) -> String:
	return _app([
		"Whichever you pick, only the machine holding the files can change profiles, roles and"
			+ " passwords. Not a second computer, and not a phone.",
		"You can change this whenever you want. It does not rename anything on disk.",
		"@APP@ only ever looks inside the folders you add. Nothing else on the machine is"
			+ " visible to it, or to anybody you let in. Sharing files with friends works with"
			+ " none added at all.",
		"This is the owner profile, and it can never be locked out of its own @APP@. Everyone"
			+ " else gets added later, with a role that says what they can reach.",
		"This changes how @APP@ looks and nothing about how it works. The steps, their order"
			+ " and their names stay exactly where they are, in every theme.",
		"Nothing here is final. Every one of these lives in Settings from now on.",
	][step - 1])


static func primary(step: int) -> String:
	if step == DONE:
		return "Open " + Naming.of("app.name", "Purrbox")
	return "Next"


static func _app(s: String) -> String:
	return s.replace("@APP@", Naming.of("app.name", "Purrbox"))
