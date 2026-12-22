extends CanvasLayer
## The menus: title, pause, settings, controls and the result of a match. It also owns the
## settings themselves: their values, their file, and the signal that says one changed.
## It keeps working while the game is paused.

signal play  # start a match from the title
signal resume
signal restart
signal to_title
signal changed(key: String)

const DEFAULTS := {
	"language": 0,  # which of LANGUAGES
	"sens": 1.0,  # times the base mouse sensitivity
	"ads_sens": 1.0,  # times that again while aiming
	"fov": 60.0,  # vertical degrees
	"quality": 1,
	"difficulty": 0,  # how good the bots are: 0 easy, 1 normal, 2 hard
	"vsync": true,
	"fps_cap": 0,  # 0 none, then 100, 120, 144
	"volume": 80.0,
	"match_len": 2,
	"view_motion": true,
	"fullscreen": true,
	"debug": false,
}
const Weapons := preload("res://src/guns/weapons.gd")
const Keys := preload("res://src/ui/keys.gd")
## The languages to choose from, each in its own words. The first follows the computer. A new one goes at the end.
const LANGUAGES := [["", ""], ["en", "English"], ["ko", "한국어"]]
const INK := Color("fff6e6")
const GOLD := Color("ffc94a")

var values := DEFAULTS.duplicate()
var path := "user://settings.cfg"
var screen := ""  # "", "title", "pause", "settings", "controls", "result"
var _home := "title"  # where Back goes from settings and controls
var _dim: ColorRect
var _column: VBoxContainer
var _band: ColorRect
var _result := {}
var _chosen := ""  # and the one changed last, so the highlight stays on it
var _asking := ""  # the action waiting for its new key
var _fit := 1.0  # how far the screen being built is shrunk so that all of it shows
## Whether a match is on, and whether this menu decides when the pointer shows (not in the scripted runs).
var in_match := false
var owns_pointer := false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP  # a click on the menu never reaches the game
	_dim.mouse_force_pass_scroll_events = false  # nor does the wheel, which would change guns
	add_child(_dim)
	visible = false
	get_window().size_changed.connect(func() -> void:
		if visible:
			_build())


# --- settings ----------------------------------------------------------------------------

func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key: String in DEFAULTS:
		var v: Variant = file.get_value("settings", key, DEFAULTS[key])
		if typeof(v) == typeof(DEFAULTS[key]):
			values[key] = v
	if not file.has_section_key("settings", "language"):  # saved before there was a choice, by someone playing in Korean
		values["language"] = 2
	var saved := {}
	if file.has_section("keys"):
		for action: String in file.get_section_keys("keys"):
			saved[action] = file.get_value("keys", action)
	Keys.restore(saved)


func save_settings() -> void:
	var file := ConfigFile.new()
	for key: String in values:
		file.set_value("settings", key, values[key])
	for action: String in Keys.bound:
		file.set_value("keys", action, Keys.bound[action])
	file.save(path)


func set_value(key: String, v: Variant) -> void:
	values[key] = v
	changed.emit(key)
	save_settings()


## Puts the chosen language on. What the game says is written in English in the code; locale/ holds the others.
func speak() -> void:
	var code: String = LANGUAGES[clampi(int(values["language"]), 0, LANGUAGES.size() - 1)][0]
	TranslationServer.set_locale(code if code != "" else OS.get_locale())


# --- screens ------------------------------------------------------------------------------

func open(which: String) -> void:
	if which == "title" or which == "pause" or which == "result":
		_home = which
	screen = which
	_asking = ""
	_chosen = ""
	visible = true
	_build()


func close() -> void:
	screen = ""
	visible = false


func show_result(won: bool, place: int, of: int, kills: int, seconds: int, stats := {}) -> void:
	_result = {"won": won, "place": place, "of": of, "kills": kills, "seconds": seconds, "stats": stats}
	open("result")


func _u() -> float:
	return get_viewport().get_visible_rect().size.y / 900.0 * _fit


## The pointer shows whenever a menu is up, no match is on, or another app is in front, and only then
## hides. One rule, held to every frame, so no order of events can leave a menu without a pointer.
func _process(_dt: float) -> void:
	if not owns_pointer:
		return
	var want := Input.MOUSE_MODE_CAPTURED if in_match and not visible and get_window().has_focus() else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != want:
		Input.mouse_mode = want


## Lays the screen out, measures it, and lays it out smaller if it does not fit the window.
func _build() -> void:
	_fit = 1.0
	for attempt in 4:
		_lay_out()
		var room := get_viewport().get_visible_rect().size
		var need := _column.get_combined_minimum_size() + Vector2(124.0, 56.0) * _u()  # with the margins
		_band.offset_right = minf(maxf(_band.offset_right, need.x), room.x)  # a wide screen gets a wider band first
		var share := minf(room.x / need.x, room.y / need.y)
		if share >= 1.0:
			return
		_fit *= share * 0.98


func _lay_out() -> void:
	if _band != null:
		_band.hide()
		_band.queue_free()
	var u := _u()
	_dim.color = Color(0.02, 0.05, 0.09, 0.3 if screen == "title" else 0.62)
	# A dark band down the left that the menu sits on; the town stays visible beside it.
	var band := ColorRect.new()
	_band = band
	band.color = Color(0.03, 0.07, 0.11, 0.78)
	band.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	band.offset_right = (1000.0 if screen == "guns" else 800.0 if screen == "settings" else 560.0) * u
	band.mouse_filter = Control.MOUSE_FILTER_STOP  # what misses a button stops here and does not reach the game
	band.mouse_force_pass_scroll_events = false
	add_child(band)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", int(84.0 * u))
	margin.add_theme_constant_override("margin_right", int(40.0 * u))
	margin.add_theme_constant_override("margin_top", int(28.0 * u))
	margin.add_theme_constant_override("margin_bottom", int(28.0 * u))
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(margin)
	_column = VBoxContainer.new()
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override("separation", int(10.0 * u))
	margin.add_child(_column)
	match screen:
		"title":
			_label("FRIDAY NIGHT", 76.0, GOLD)
			_label(tr("One match on a Friday night"), 26.0, INK)
			_gap(36.0)
			_button(tr("Play"), func() -> void: play.emit()).grab_focus()
			_button(tr("Weapons"), open.bind("guns"))
			_button(tr("Settings"), open.bind("settings"))
			_button(tr("Controls"), open.bind("controls"))
			_button(tr("Quit"), func() -> void: get_tree().quit())
		"pause":
			_label(tr("Paused"), 60.0, INK)
			_gap(30.0)
			_button(tr("Resume"), func() -> void: resume.emit()).grab_focus()
			_button(tr("New match"), func() -> void: restart.emit())
			_button(tr("Weapons"), open.bind("guns"))
			_button(tr("Settings"), open.bind("settings"))
			_button(tr("Controls"), open.bind("controls"))
			_button(tr("Main menu"), func() -> void: to_title.emit())
			_button(tr("Quit"), func() -> void: get_tree().quit())
		"result":
			var won: bool = _result["won"]
			_label(tr("Victory") if won else tr("You are out"), 76.0, GOLD if won else Color("ff6b5a"))
			_label(tr("Last one standing") if won else tr("Number {place} of {of}").format(_result), 28.0, INK)
			_gap(18.0)
			var st: Dictionary = _result.get("stats", {})
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", int(40.0 * u))
			grid.add_theme_constant_override("v_separation", int(6.0 * u))
			_column.add_child(grid)
			var shots: int = st.get("shots", 0)
			var rows := [
				[tr("Kills"), "%d" % _result["kills"]],
				[tr("Time survived"), "%d:%02d" % [int(_result["seconds"]) / 60, int(_result["seconds"]) % 60]],
				[tr("Damage dealt"), "%d" % int(st.get("damage", 0.0))],
				[tr("Headshots"), "%d" % st.get("heads", 0)],
				[tr("Accuracy"), "%d%%" % (int(100.0 * st.get("hits", 0) / shots) if shots > 0 else 0)],
				[tr("Longest kill"), "%d m" % int(st.get("longest", 0.0))],
			]
			for row: Array in rows:
				grid.add_child(_text(row[0], 24.0, Color(INK, 0.7)))
				grid.add_child(_text(row[1], 26.0, INK))
			_gap(30.0)
			_button(tr("Play again"), func() -> void: restart.emit()).grab_focus()
			_button(tr("Main menu"), func() -> void: to_title.emit())
			_button(tr("Quit"), func() -> void: get_tree().quit())
		"settings":
			_label(tr("Settings"), 60.0, INK)
			_gap(20.0)
			# named in both languages, for whoever cannot read the one that is on
			_cycle("Language · 언어", "language", LANGUAGES.map(func(l: Array) -> String: return l[1] if l[1] != "" else tr("Same as the computer")))
			_slider(tr("Mouse speed"), "sens", 0.3, 3.0, 0.05, "%.2f×")
			_slider(tr("Mouse speed when aiming"), "ads_sens", 0.3, 1.5, 0.05, "%.2f×")
			_slider(tr("View angle (vertical)"), "fov", 50.0, 90.0, 1.0, "%d°")
			_slider(tr("Volume"), "volume", 0.0, 100.0, 5.0, "%d")
			_cycle(tr("Bot difficulty"), "difficulty", [tr("Easy"), tr("Normal"), tr("Hard")])
			_cycle(tr("Match length (next match)"), "match_len", [tr("10 min"), tr("15 min"), tr("20 min")])
			_cycle(tr("Quality"), "quality", [tr("High"), tr("Medium"), tr("Low")])
			_toggle(tr("Vertical sync"), "vsync")
			_cycle(tr("Frame rate limit"), "fps_cap", [tr("None"), "100", "120", "144"])
			_toggle(tr("View sways when walking"), "view_motion")
			_toggle(tr("Fullscreen"), "fullscreen")
			_toggle(tr("Show performance"), "debug")
			_gap(24.0)
			_button(tr("Back"), open.bind(_home)).grab_focus()
		"guns":
			_label(tr("Weapons"), 60.0, INK)
			_label(tr("You start with the pistol and the knife. The rest is in crates."), 20.0, Color(INK, 0.7))
			_gap(10.0)
			var table := GridContainer.new()
			table.columns = 7
			table.add_theme_constant_override("h_separation", int(16.0 * u))
			table.add_theme_constant_override("v_separation", int(9.0 * u))
			_column.add_child(table)
			for head: String in ["", tr("Damage"), tr("Fire rate"), tr("Range"), tr("Recoil control"), tr("Mobility"), tr("Magazine · reload")]:
				table.add_child(_text(head, 16.0, Color(INK, 0.6)))
			for g: Dictionary in Weapons.LIST:
				table.add_child(_text(tr(g["name"]), 22.0, GOLD))
				if g.has("melee"):
					for cell: String in [tr("Kills in two hits"), "", "%.1f m" % g["reach"], "", tr("Fastest"), tr("Silent")]:
						table.add_child(_text(cell, 16.0, INK))
					continue
				var reach: float = g["falloff"][1] if g.has("falloff") else 150.0
				table.add_child(_bar(float(g["damage"]) * int(g.get("pellets", 1)) / 104.0))
				table.add_child(_bar(float(g["rpm"]) / 1000.0))
				table.add_child(_bar(reach / 150.0))
				table.add_child(_bar(1.0 - clampf((float(g["kick"]) + float(g["kick_side"])) / 3.0, 0.0, 0.9)))
				table.add_child(_bar(remap(float(g["move"]), 0.84, 1.08, 0.1, 1.0)))
				table.add_child(_text(tr("%d rounds · %.1f s") % [g["mag"], g["reload"]], 16.0, INK))
			_gap(22.0)
			_button(tr("Back"), open.bind(_home)).grab_focus()
		"controls":
			_label(tr("Controls"), 60.0, INK)
			_label(tr("Pick a key to change, then press the new key or mouse button. A key already in use swaps places."), 20.0, Color(INK, 0.7))
			_gap(8.0)
			var grid := GridContainer.new()
			grid.columns = 4  # two lists side by side, read down the left one first
			grid.add_theme_constant_override("h_separation", int(26.0 * u))
			grid.add_theme_constant_override("v_separation", int(6.0 * u))
			_column.add_child(grid)
			var half := ceili(Keys.ACTIONS.size() * 0.5)
			for i in Keys.ACTIONS.size():
				var a: Array = Keys.ACTIONS[i / 2 + (i % 2) * half]
				grid.add_child(_text(tr(a[1]), 22.0, Color(INK, 0.8)))
				var b := Button.new()
				_styled(b, 22.0)
				b.custom_minimum_size.x = 210.0 * u
				b.text = tr("Press a key") if _asking == a[0] else Keys.label(a[0])
				b.pressed.connect(func() -> void:
					_asking = a[0]
					b.text = tr("Press a key"))
				grid.add_child(b)
				if a[0] == _chosen:
					b.grab_focus.call_deferred()
			_gap(4.0)
			_label(tr("Change guns: mouse wheel      Sprint faster: sprint key twice      Slide: crouch while sprinting"), 19.0, Color(INK, 0.7))
			_label(tr("Menu: Esc      Fullscreen: F9      Next screen: F10"), 19.0, Color(INK, 0.7))
			_gap(8.0)
			_button(tr("Reset all keys"), func() -> void:
				Keys.bound = Keys.defaults()
				save_settings()
				_build())
			var leave := _button(tr("Back"), open.bind(_home))
			if _chosen == "":
				leave.grab_focus()


func _text(text: String, size: float, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(size * _u()))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("outline_size", int(size * _u() * 0.14))
	return l


func _label(text: String, size: float, color: Color) -> void:
	_column.add_child(_text(text, size, color))


## A stat as a bar, `share` of the way full.
func _bar(share: float) -> Control:
	var u := _u()
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.14)
	back.custom_minimum_size = Vector2(110.0, 10.0) * u
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := ColorRect.new()
	fill.color = GOLD
	fill.size = Vector2(110.0 * clampf(share, 0.04, 1.0), 10.0) * u
	back.add_child(fill)
	return back


func _gap(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h * _u()
	_column.add_child(c)


func _flat(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(int(4.0 * _u()))
	s.content_margin_left = 18.0 * _u()
	s.content_margin_right = 18.0 * _u()
	s.content_margin_top = 7.0 * _u()
	s.content_margin_bottom = 7.0 * _u()
	return s


func _styled(b: Button, size: float) -> void:
	b.add_theme_font_size_override("font_size", int(size * _u()))
	b.add_theme_stylebox_override("normal", _flat(Color(1, 1, 1, 0.06)))
	b.add_theme_stylebox_override("hover", _flat(GOLD))
	b.add_theme_stylebox_override("focus", _flat(GOLD))
	b.add_theme_stylebox_override("pressed", _flat(GOLD.darkened(0.15)))
	b.add_theme_color_override("font_color", INK)
	for state: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, Color("14202b"))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_entered.connect(b.grab_focus)  # the pointer and the keys move the same highlight


func _button(text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	_styled(b, 30.0)
	b.custom_minimum_size.x = 380.0 * _u()
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(pressed)
	_column.add_child(b)
	return b


func _row(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(18.0 * _u()))
	var name := _text(text, 24.0, INK)
	name.custom_minimum_size.x = 300.0 * _u()
	row.add_child(name)
	_column.add_child(row)
	return row


func _slider(text: String, key: String, low: float, high: float, step: float, format: String) -> void:
	var row := _row(text)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = values[key]
	s.custom_minimum_size = Vector2(280.0, 30.0) * _u()
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var shown := _text(format % s.value, 24.0, GOLD)
	s.value_changed.connect(func(v: float) -> void:
		shown.text = format % v
		set_value(key, v))
	row.add_child(s)
	row.add_child(shown)


func _toggle(text: String, key: String) -> void:
	_cycle(text, key, [tr("Off"), tr("On")])


## A button that steps through `names` on each press. A yes/no setting is one with two names.
func _cycle(text: String, key: String, names: Array) -> void:
	var row := _row(text)
	var b := Button.new()
	_styled(b, 24.0)
	b.custom_minimum_size.x = 150.0 * _u()
	b.text = names[int(values[key])]
	b.pressed.connect(func() -> void:
		var next := (int(values[key]) + 1) % names.size()
		_chosen = key
		b.text = names[next]
		set_value(key, next == 1 if typeof(DEFAULTS[key]) == TYPE_BOOL else next)
		if key == "language":  # every word on the screen changes
			_build.call_deferred())
	row.add_child(b)
	if key == _chosen:
		b.grab_focus.call_deferred()


func _input(e: InputEvent) -> void:
	if visible and _asking != "":  # the next key or button pressed is the new one; Esc leaves it as it was
		if e is InputEventKey or e is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		var code := Keys.code_of(e)
		if code != 0 and (code == KEY_ESCAPE or Keys.bind(_asking, code)):
			_chosen = _asking
			_asking = ""
			save_settings()
			_build()
		return
	if not visible or not (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE):
		return
	get_viewport().set_input_as_handled()
	if screen == "settings" or screen == "controls" or screen == "guns":
		open(_home)
	elif screen == "pause":
		resume.emit()
