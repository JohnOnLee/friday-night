extends SceneTree
## Every word the player can see has to be in every file in locale/, with the same blanks in the same order.
## godot --headless --path . --script tools/check_words.gd

const Weapons := preload("res://src/guns/weapons.gd")
const Keys := preload("res://src/ui/keys.gd")
const Island := preload("res://src/world/island.gd")


func _init() -> void:
	var words := {}  # each one, and where it was found
	# what stands in the code inside tr() or translate()
	var call := RegEx.create_from_string("(?:\\btr|\\btranslate)\\(\"((?:[^\"\\\\]|\\\\.)*)\"\\)")
	for file in _scripts("res://src"):
		for m in call.search_all(FileAccess.get_file_as_string(file)):
			words[m.get_string(1).c_unescape()] = file.get_file()
	# what stands in tables and is looked up by name
	for g: Dictionary in Weapons.LIST:
		words[g["name"]] = "weapons.gd"
	for p: Dictionary in Weapons.PARTS:
		words[p["short"]] = "weapons.gd"
	for a: Array in Keys.ACTIONS:
		words[a[1]] = "keys.gd"
	for code: int in Keys.NAMES:
		if code < 0:  # the mouse; keys are called what is printed on them
			words[Keys.NAMES[code]] = "keys.gd"
	for a: Dictionary in Island.AREAS:
		words[a["name"]] = "island.gd"
	var blank := RegEx.create_from_string("%[0-9.]*[a-z%]|\\{[a-z]+\\}")
	var bad := 0
	for file in DirAccess.get_files_at("res://locale"):
		if not file.ends_with(".po"):
			continue
		var t: Translation = load("res://locale/" + file)
		var known := t.get_message_list()
		for w: String in words:
			var said := str(t.get_message(w))
			if not w in known or said == "":
				print("  %s has no \"%s\" (%s)" % [file, w.c_escape(), words[w]])
				bad += 1
				continue
			var want := blank.search_all(w).map(func(m: RegExMatch) -> String: return m.get_string())
			var got := blank.search_all(said).map(func(m: RegExMatch) -> String: return m.get_string())
			if w.contains("{"):  # named blanks may change places
				want.sort()
				got.sort()
			if want != got:
				print("  %s: the blanks in \"%s\" are %s, not %s" % [file, w.c_escape(), got, want])
				bad += 1
		for w in known:
			if w != "" and not words.has(w):
				print("  %s has \"%s\", which the game no longer says" % [file, w.c_escape()])
				bad += 1
	print("WORDS %d, in every language -> %s" % [words.size(), "ok" if bad == 0 else "FAIL"])
	quit(0 if bad == 0 else 1)


func _scripts(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			found.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		found.append_array(_scripts(folder.path_join(inner)))
	return found
