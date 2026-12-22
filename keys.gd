extends RefCounted
## Which key or mouse button does what. Everything in the game asks here, so a key changed in the menu
## changes everywhere, the hints on screen included. Keys go by their place on the keyboard, so
## typing in Korean or English makes no difference. A mouse button is stored as a negative number.

## Every action that can be changed: [its name in the code, what the menu calls it, its key to begin with].
const ACTIONS := [
	["forward", "앞으로", KEY_W], ["back", "뒤로", KEY_S], ["left", "왼쪽", KEY_A], ["right", "오른쪽", KEY_D],
	["sprint", "달리기 · 숨 참기", KEY_SHIFT], ["jump", "점프 · 넘기 · 낙하산", KEY_SPACE],
	["crouch", "쭈그리기 · 슬라이딩", KEY_C], ["duck", "누르는 동안 쭈그리기", KEY_CTRL],
	["use", "상자 열기 · 총 줍기", KEY_F],
	["fire", "발사", -MOUSE_BUTTON_LEFT], ["aim", "조준", -MOUSE_BUTTON_RIGHT], ["reload", "장전", KEY_R],
	["gun1", "첫째 총", KEY_1], ["gun2", "둘째 총", KEY_2], ["knife", "단검 들기", KEY_3], ["melee", "근접 공격", KEY_V],
	["grenade", "수류탄 · 누르고 겨누기", KEY_E],
	["plate", "방탄판 끼기", KEY_4], ["medkit", "회복 키트", KEY_Q],
	["map_hold", "누르는 동안 지도", KEY_TAB], ["map", "지도 켜고 끄기", KEY_M],
]
## Keys that always do the same thing and cannot be given away.
const FIXED := [KEY_ESCAPE, KEY_F9, KEY_F10, KEY_F11, KEY_QUOTELEFT]
const NAMES := {
	KEY_SPACE: "Space", KEY_CTRL: "Ctrl", KEY_META: "Cmd", KEY_ALT: "Option", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→",
	-MOUSE_BUTTON_LEFT: "마우스 왼쪽", -MOUSE_BUTTON_RIGHT: "마우스 오른쪽", -MOUSE_BUTTON_MIDDLE: "마우스 가운데",
	-MOUSE_BUTTON_XBUTTON1: "마우스 옆 1", -MOUSE_BUTTON_XBUTTON2: "마우스 옆 2",
}

static var bound := defaults()


static func defaults() -> Dictionary:
	var d := {}
	for a: Array in ACTIONS:
		d[a[0]] = int(a[2])
	return d


## Whether the action's key is held down now.
static func down(action: String) -> bool:
	var code: int = bound[action]
	return Input.is_mouse_button_pressed(-code) if code < 0 else Input.is_physical_key_pressed(code)


## Whether this event is the action's key going down.
static func hit(e: InputEvent, action: String) -> bool:
	return code_of(e) == bound[action]


## The key or mouse button an event presses, or 0: nothing pressed, a key repeating, or the wheel.
static func code_of(e: InputEvent) -> int:
	if e is InputEventKey and e.pressed and not e.echo:
		return e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
	if e is InputEventMouseButton and e.pressed and not e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return -e.button_index
	return 0


static func label(action: String) -> String:
	var code: int = bound[action]
	return NAMES[code] if NAMES.has(code) else OS.get_keycode_string(code)


## Gives `action` a key. If another action had it, that one takes the old key, so none is left without.
static func bind(action: String, code: int) -> bool:
	if code == 0 or code in FIXED:
		return false
	for other: String in bound:
		if other != action and bound[other] == code:
			bound[other] = bound[action]
	bound[action] = code
	return true


## Takes saved keys, unless they are damaged: every action needs one, and no two the same.
static func restore(saved: Dictionary) -> void:
	var next := defaults()
	for action: String in next:  # an action newer than the saved keys, whose own key is already in use: it gets a free one
		if not saved.has(action) and next[action] in saved.values():
			for spare: int in [KEY_G, KEY_X, KEY_Z, KEY_T, KEY_B, KEY_H, KEY_5, KEY_6]:
				if not spare in saved.values() and not spare in next.values():
					next[action] = spare
					break
	for action: String in next:
		if typeof(saved.get(action)) == TYPE_INT and int(saved[action]) != 0 and not int(saved[action]) in FIXED:
			next[action] = int(saved[action])
	var seen := {}
	for action: String in next:
		seen[next[action]] = true
	bound = next if seen.size() == next.size() else defaults()
