extends SceneTree
## Writes the licences of Godot and of what is built into it to the file named after `--`. Whoever hands on a
## built game has to hand these on with it.


func _init() -> void:
	var out := PackedStringArray(["Friday Night is made with Godot Engine (https://godotengine.org).", "", Engine.get_license_text(), "", "Godot contains the following parts.", ""])
	for part: Dictionary in Engine.get_copyright_info():
		out.append(part["name"])
		for piece: Dictionary in part["parts"]:
			for owner: String in piece["copyright"]:
				out.append("  (c) " + owner)
			out.append("  Licence: " + piece["license"])
		out.append("")
	var texts := Engine.get_license_info()
	for name: String in texts:
		out.append_array(["---- " + name, "", texts[name], ""])
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string("\n".join(out))
	print("NOTICES %d parts, %d licences" % [Engine.get_copyright_info().size(), texts.size()])
	quit()
