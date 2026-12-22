extends Control
## Everything drawn over the view: crosshair, hit marker, the sniper's scope, ammo, health,
## where a hit on the player came from, and the round's messages. The hit marker is the
## visual half of a hit landing: white for the body, grey for a limb, gold for the head,
## red and larger for a kill.

const Keys := preload("res://src/ui/keys.gd")
const COLORS := {
	"body": Color.WHITE, "plate": Color.WHITE, "limb": Color(0.75, 0.78, 0.8), "head": Color(1.0, 0.82, 0.25),
	"kill": Color(1.0, 0.25, 0.2), "headkill": Color(1.0, 0.25, 0.2),
}

signal announced

var gun: Node3D
var player: CharacterBody3D
var status := ""  # large line in the middle: the round's result
var sub := ""
var left := 0  # bots still standing
var kills := 0
var loot: Node3D
var blasts: Node3D
var zone_text := ""
var closing := false
var _feed: Array[Dictionary] = []  # {text, life, gold}: kills, newest last
var _banner := ""
var hint := ""  # what a key does right now, while dropping
var altitude := -1.0  # metres to the ground while dropping; under zero hides it
var _banner_life := 0.0
var outside := false  # the player is outside the circle
var _toasts: Array[Dictionary] = []  # {text, life}
var _mark := 0.0
var _kind := "body"
var _hurts: Array[Dictionary] = []  # {from: Vector3, life: float}
var _sting := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func on_hit(kind: String) -> void:
	_kind = kind
	_mark = 1.0


func on_hurt(from: Vector3) -> void:
	_hurts.append({"from": from, "life": 1.0})
	_sting = 1.0


## A line in the kill feed, top right.
func on_kill(text: String, gold := false) -> void:
	_feed.append({"text": text, "life": 1.0, "gold": gold})
	if _feed.size() > 5:
		_feed.pop_front()


## A large line across the top for a few seconds: a new stage, the gas on the move.
func announce(text: String) -> void:
	_banner = text
	_banner_life = 1.0
	announced.emit()


func clear() -> void:
	_feed.clear()
	_toasts.clear()
	_banner_life = 0.0


func on_took(text: String) -> void:
	_toasts.append({"text": text, "life": 1.0})
	if _toasts.size() > 4:
		_toasts.pop_front()


func _process(dt: float) -> void:
	for t in _toasts:
		t["life"] -= dt * 0.5
	for f in _feed:
		f["life"] -= dt * 0.16
	_feed = _feed.filter(func(f: Dictionary) -> bool: return f["life"] > 0.0)
	_banner_life = maxf(0.0, _banner_life - dt * 0.3)
	_toasts = _toasts.filter(func(t: Dictionary) -> bool: return t["life"] > 0.0)
	_mark = maxf(0.0, _mark - dt * (2.6 if _kind.ends_with("kill") else 5.0))
	_sting = maxf(0.0, _sting - dt * 3.0)
	for h in _hurts:
		h["life"] -= dt * 0.8
	_hurts = _hurts.filter(func(h: Dictionary) -> bool: return h["life"] > 0.0)
	queue_redraw()


func _draw() -> void:
	var area := get_viewport_rect().size
	var u := area.y / 900.0  # everything scales with the window, so it reads the same on any display
	var c := area * 0.5
	var font := get_theme_default_font()
	var scope: bool = gun.spec.get("scope", false)
	var scoped: bool = scope and gun.aim > 0.5
	if scope and not scoped and gun.aim > 0.2:  # the view goes black as the eye comes to the scope
		draw_rect(Rect2(Vector2.ZERO, area), Color(0, 0, 0, smoothstep(0.2, 0.5, gun.aim)))
	if scoped:
		# A round window on a black screen, with fine cross lines.
		var r := area.y * 0.46
		draw_rect(Rect2(0, 0, c.x - r, area.y), Color.BLACK)
		draw_rect(Rect2(c.x + r, 0, area.x - c.x - r, area.y), Color.BLACK)
		draw_arc(c, r * 1.25, 0.0, TAU, 128, Color.BLACK, r * 0.5 + 2.0)
		if gun.spec.get("reticle", "") == "x4":  # a red chevron, its point where the round goes
			var red := Color(1.0, 0.2, 0.12)
			for side: float in [-1.0, 1.0]:
				draw_line(c, c + Vector2(side * 13.0, 17.0) * u, red, 3.2 * u)
				draw_line(c + Vector2(side * r * 0.3, 0), c + Vector2(side * r, 0), Color(0, 0, 0, 0.85), 2.0 * u)
			draw_line(c + Vector2(0, r * 0.45), c + Vector2(0, r), Color(0, 0, 0, 0.85), 2.0 * u)
		else:
			draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), Color(0, 0, 0, 0.9), 1.5 * u)
			draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y + r), Color(0, 0, 0, 0.9), 1.5 * u)
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN]:
				draw_line(c + d * r * 0.25, c + d * r, Color.BLACK, 5.0 * u)
		if gun.aim < 0.8:  # and clears again once it is there
			draw_rect(Rect2(Vector2.ZERO, area), Color(0, 0, 0, 1.0 - smoothstep(0.5, 0.8, gun.aim)))
	else:
		# Aiming swaps the spread lines for the sight's own dot.
		var gap: float = (5.0 + gun.spread * 9.0) * u
		var hip := clampf(1.0 - gun.aim * 2.0, 0.0, 1.0)
		if hip > 0.0:
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				draw_line(c + d * gap, c + d * (gap + 9.0 * u), Color(0, 0, 0, 0.6 * hip), 4.0 * u)
				draw_line(c + d * gap, c + d * (gap + 9.0 * u), Color(1, 1, 1, hip), 2.0 * u)
		if gun.aim > 0.5 and (gun.spec["shape"] == "rifle" or gun.spec["shape"] == "lmg" or gun.spec.has("dot")):
			draw_circle(c, 2.4 * u, Color(1.0, 0.2, 0.15))
		else:
			draw_circle(c, 1.4 * u, Color.WHITE)
	if _mark > 0.0:
		var color: Color = COLORS[_kind]
		color.a = minf(1.0, _mark * 1.6)
		var big := 1.5 if _kind.ends_with("kill") else 1.0
		var r0 := (7.0 + (1.0 - _mark) * 4.0) * u * big
		var r1 := r0 + 9.0 * u * big
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := d.normalized()
			draw_line(c + n * r0, c + n * r1, Color(0, 0, 0, color.a * 0.6), 5.0 * u)
			draw_line(c + n * r0, c + n * r1, color, 3.0 * u)
		if _kind == "headkill":  # a gold ring on top: the headshot that finished it
			draw_arc(c, r1 + 5.0 * u, 0.0, TAU, 32, Color(1.0, 0.82, 0.25, color.a), 2.5 * u)
	# Where the shots that hit the player came from: a red arc on that side of the crosshair.
	var cam: Camera3D = player.cam
	for h in _hurts:
		var local: Vector3 = cam.global_basis.inverse() * (h["from"] - cam.global_position)
		var a := atan2(local.z, local.x)
		draw_arc(c, 150.0 * u, a - 0.3, a + 0.3, 12, Color(1.0, 0.15, 0.1, minf(1.0, h["life"] * 1.5)), 12.0 * u)
	# Live grenades near by: which way, and how far.
	for g: Dictionary in blasts.near(player.global_position):
		var way: Vector3 = cam.global_basis.inverse() * (g["at"] - cam.global_position)
		var d := Vector2(way.x, way.z)
		var spot := c + (d.normalized() if d.length() > 0.3 else Vector2.DOWN) * 112.0 * u
		var beat := 0.55 + 0.45 * sin(Time.get_ticks_msec() * (0.012 + 0.02 * clampf(1.0 - g["fuse"] / 3.0, 0.0, 1.0)))
		draw_circle(spot, 17.0 * u, Color(0.05, 0.05, 0.05, 0.75))
		draw_arc(spot, 17.0 * u, 0.0, TAU, 28, Color(1.0, 0.25, 0.15, beat), 3.0 * u)
		_draw_grenade(spot, u, Color(1.0, 0.85, 0.75))
		_text(font, spot + Vector2(-20.0, 33.0) * u, "%d m" % int(way.length()), HORIZONTAL_ALIGNMENT_CENTER, 40.0 * u, 13.0 * u)
	if blasts.holding:  # the fuse of the one in hand, as a ring that closes
		var burnt: float = clampf(blasts.cook / blasts.FUSE, 0.0, 1.0)
		draw_arc(c, 34.0 * u, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - burnt), 40, Color(1.0, 0.35, 0.2) if burnt > 0.6 else Color(1, 1, 1, 0.85), 3.5 * u)
	if _sting > 0.0:
		draw_rect(Rect2(Vector2.ZERO, area), Color(0.8, 0.0, 0.0, _sting * 0.14))
	_draw_vitals(font, area, u)
	_draw_weapon(font, area, u)
	_draw_match(font, area, u)
	if hint != "" and status == "":
		_text(font, Vector2(0, c.y + 150.0 * u), hint, HORIZONTAL_ALIGNMENT_CENTER, area.x, 26.0 * u, GOLD)
	if altitude >= 0.0 and status == "":
		_text(font, Vector2(c.x + 120.0 * u, c.y + 8.0 * u), "%d m" % int(altitude), HORIZONTAL_ALIGNMENT_LEFT, 200.0 * u, 24.0 * u)
		_text(font, Vector2(c.x + 120.0 * u, c.y + 30.0 * u), tr("Height"), HORIZONTAL_ALIGNMENT_LEFT, 200.0 * u, 15.0 * u, Color(1, 1, 1, 0.7))
	if loot.prompt != "" and status == "":  # a tile under the crosshair: the key in a gold cap, then what it does
		var words: String = loot.prompt
		var key := Keys.label("use")
		var cap := maxf(28.0 * u, font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, int(22.0 * u)).x + 14.0 * u)
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(22.0 * u)).x + cap + 50.0 * u
		var tile := Rect2(c.x - wide * 0.5, c.y + 84.0 * u, wide, 40.0 * u)
		draw_rect(tile, PANEL)
		draw_rect(Rect2(tile.position + Vector2(8.0, 6.0) * u, Vector2(cap, 28.0 * u)), GOLD)
		draw_string(font, tile.position + Vector2(8.0, 28.0) * u, key, HORIZONTAL_ALIGNMENT_CENTER, cap, int(22.0 * u), Color(0.08, 0.1, 0.12))
		_text(font, tile.position + Vector2(cap + 22.0 * u, 28.0 * u), words, HORIZONTAL_ALIGNMENT_LEFT, wide, 22.0 * u)
		if loot.detail != "":  # what a modified gun has on it, on a line of its own under the tile
			var more := Rect2(tile.position + Vector2(0, tile.size.y), Vector2(tile.size.x, 26.0 * u))
			draw_rect(more, Color(PURPLE, 0.32))
			_text(font, more.position + Vector2(0, 19.0 * u), loot.detail, HORIZONTAL_ALIGNMENT_CENTER, more.size.x, 16.0 * u, Color(0.95, 0.85, 1.0))
	# The gun is dry: say what to do about it.
	if status == "" and not gun.spec.has("melee") and gun.ammo[gun.index] == 0 and gun.reloading <= 0.0:
		var dry: String = tr("%s  Reload") % Keys.label("reload") if gun.reserve[gun.index] > 0 or gun.infinite else tr("Out of ammo")
		_text(font, Vector2(0, c.y + 60.0 * u), dry, HORIZONTAL_ALIGNMENT_CENTER, area.x, 20.0 * u, Color(1.0, 0.45, 0.35))
	# Breath on a scope: a short bar under the centre that empties while Shift is held.
	if scoped and gun.breath < 3.99:
		var bw := 120.0 * u
		draw_rect(Rect2(c.x - bw * 0.5, c.y + 210.0 * u, bw, 5.0 * u), Color(1, 1, 1, 0.2))
		draw_rect(Rect2(c.x - bw * 0.5, c.y + 210.0 * u, bw * gun.breath / 4.0, 5.0 * u), Color.WHITE)
	if _banner_life > 0.0 and status == "":
		var show := minf(1.0, _banner_life * 5.0)
		draw_rect(Rect2(area.x * 0.5 - 330.0 * u, 118.0 * u, 660.0 * u, 54.0 * u), Color(PANEL, 0.5 * show))  # clear of the minimap
		_text(font, Vector2(0, 156.0 * u), _banner, HORIZONTAL_ALIGNMENT_CENTER, area.x, 30.0 * u, Color(1, 1, 1, show))
	for i in _feed.size():  # the kill feed, under the count of who is left
		var f: Dictionary = _feed[_feed.size() - 1 - i]
		var fade := minf(1.0, f["life"] * 6.0)
		var row := Rect2(area.x - 324.0 * u, (68.0 + i * 30.0) * u, 300.0 * u, 26.0 * u)
		draw_rect(row, Color(PANEL, 0.5 * fade))
		_text(font, row.position + Vector2(10.0, 19.0) * u, f["text"], HORIZONTAL_ALIGNMENT_LEFT, 284.0 * u, 15.0 * u, Color(GOLD, fade) if f["gold"] else Color(1, 1, 1, fade))
	for i in _toasts.size():
		var t: Dictionary = _toasts[_toasts.size() - 1 - i]
		var at := Vector2(0, c.y + (170.0 + i * 28.0) * u)
		draw_string_outline(font, at, t["text"], HORIZONTAL_ALIGNMENT_CENTER, area.x, int(20.0 * u), int(6.0 * u), Color(0, 0, 0, 0.7 * minf(1.0, t["life"] * 3.0)))
		draw_string(font, at, t["text"], HORIZONTAL_ALIGNMENT_CENTER, area.x, int(20.0 * u), Color(1.0, 0.9, 0.5, minf(1.0, t["life"] * 3.0)))
	if status != "":
		draw_rect(Rect2(0, c.y - 150.0 * u, area.x, 150.0 * u), Color(0, 0, 0, 0.45))
		_text(font, Vector2(0, c.y - 85.0 * u), status, HORIZONTAL_ALIGNMENT_CENTER, area.x, 54.0 * u)
		_text(font, Vector2(0, c.y - 30.0 * u), sub, HORIZONTAL_ALIGNMENT_CENTER, area.x, 26.0 * u)


const PANEL := Color(0.03, 0.07, 0.11, 0.62)
const GOLD := Color(1.0, 0.79, 0.29)
const PURPLE := Color(0.62, 0.3, 0.85)  # modified guns


func _draw_grenade(at: Vector2, u: float, color: Color) -> void:
	draw_circle(at + Vector2(0, 2.0) * u, 6.5 * u, color)
	draw_rect(Rect2(at + Vector2(-2.5, -8.0) * u, Vector2(5.0, 5.0) * u), color)
	draw_line(at + Vector2(1.0, -8.0) * u, at + Vector2(8.0, -3.0) * u, color, 2.0 * u)


## Health and armour, bottom left.
func _draw_vitals(font: Font, area: Vector2, u: float) -> void:
	var health: float = player.health
	var low := health < 35.0
	if low and health > 0.0:  # the edges close in, in time with the heartbeat
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
		var deep := (1.0 - health / 35.0) * 0.5 + 0.2
		var full := get_viewport_rect().size
		for edge in 6:
			var inset := edge * 14.0 * u
			draw_rect(Rect2(inset, inset, full.x - inset * 2.0, full.y - inset * 2.0), Color(0.8, 0.05, 0.05, deep * (0.1 + 0.06 * beat) * (1.0 - edge / 6.0)), false, 14.0 * u)
	var panel := Rect2(24.0 * u, area.y - 108.0 * u, 336.0 * u, 84.0 * u)
	draw_rect(panel, PANEL)
	draw_rect(Rect2(panel.position, Vector2(4.0 * u, panel.size.y)), Color(0.95, 0.3, 0.25) if low else GOLD)
	_text(font, panel.position + Vector2(16.0 * u, 54.0 * u), "%d" % ceili(health), HORIZONTAL_ALIGNMENT_CENTER, 84.0 * u, 42.0 * u)
	var x := panel.position.x + 112.0 * u
	# The tactical sprint, as a thin line over the panel: it shows while it is in use or refilling.
	if player.tac_left < player.TAC_TIME - 0.01:
		draw_rect(Rect2(panel.position.x, panel.position.y - 8.0 * u, panel.size.x, 4.0 * u), Color(1, 1, 1, 0.18))
		draw_rect(Rect2(panel.position.x, panel.position.y - 8.0 * u, panel.size.x * player.tac_left / player.TAC_TIME, 4.0 * u), GOLD if player.tac else Color(1, 1, 1, 0.75))
	# Armour: three plates, each its own block.
	for i in 3:
		var plate := Rect2(x + i * 70.0 * u, panel.position.y + 14.0 * u, 66.0 * u, 9.0 * u)
		draw_rect(plate, Color(1, 1, 1, 0.14))
		var fill: float = clampf((player.armor - i * player.PLATE) / player.PLATE, 0.0, 1.0)
		draw_rect(Rect2(plate.position, Vector2(plate.size.x * fill, plate.size.y)), Color(0.35, 0.65, 1.0))
	var bar := Rect2(x, panel.position.y + 30.0 * u, 206.0 * u, 14.0 * u)
	draw_rect(bar, Color(1, 1, 1, 0.14))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * health / 100.0, bar.size.y)), Color(0.95, 0.3, 0.25) if low else Color(0.96, 0.96, 0.96))
	var doing := tr("Healing…") if player.healing > 0.0 else tr("Putting on a plate…") if player.plating > 0.0 else ""
	if doing != "":
		_text(font, Vector2(x, panel.position.y + 70.0 * u), doing, HORIZONTAL_ALIGNMENT_LEFT, 220.0 * u, 18.0 * u, GOLD)
	else:
		var at := Vector2(x, panel.position.y + 70.0 * u)
		for kit: Array in [[tr("Plates %d") % player.plates, "plate"], [tr("Medkits %d") % player.medkits, "medkit"]]:  # how many, and the key
			_text(font, at, kit[0], HORIZONTAL_ALIGNMENT_LEFT, 130.0 * u, 16.0 * u)
			_text(font, at + Vector2(font.get_string_size(kit[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(16.0 * u)).x + 6.0 * u, 0), "[%s]" % Keys.label(kit[1]), HORIZONTAL_ALIGNMENT_LEFT, 90.0 * u, 14.0 * u, Color(1, 1, 1, 0.55))
			at.x += 106.0 * u


## The gun in hand and what else is carried, bottom right.
func _draw_weapon(font: Font, area: Vector2, u: float) -> void:
	var panel := Rect2(area.x - 324.0 * u, area.y - 108.0 * u, 300.0 * u, 84.0 * u)
	draw_rect(panel, PANEL)
	draw_rect(Rect2(panel.end.x - 4.0 * u, panel.position.y, 4.0 * u, panel.size.y), GOLD)
	_text(font, panel.position + Vector2(16.0 * u, 30.0 * u), gun.Weapons.title(gun.index, gun.fitted[gun.index]), HORIZONTAL_ALIGNMENT_LEFT, 160.0 * u, 20.0 * u, Color(1, 1, 1, 0.8))
	if not gun.fitted[gun.index].is_empty():
		_text(font, panel.position + Vector2(118.0 * u, 29.0 * u), gun.Weapons.listed(gun.fitted[gun.index]), HORIZONTAL_ALIGNMENT_RIGHT, 170.0 * u, 14.0 * u, Color(0.93, 0.8, 1.0))
	if gun.spec.has("melee"):
		_text(font, panel.position + Vector2(16.0 * u, 66.0 * u), tr("Melee"), HORIZONTAL_ALIGNMENT_LEFT, 200.0 * u, 30.0 * u)
	elif gun.reloading > 0.0:
		_text(font, panel.position + Vector2(16.0 * u, 66.0 * u), tr("Reloading…"), HORIZONTAL_ALIGNMENT_LEFT, 200.0 * u, 30.0 * u, GOLD)
	else:
		var rounds: int = gun.ammo[gun.index]
		var empty: bool = rounds <= int(gun.spec["mag"]) / 5
		_text(font, panel.position + Vector2(60.0 * u, 70.0 * u), "%d" % rounds, HORIZONTAL_ALIGNMENT_RIGHT, 130.0 * u, 46.0 * u, Color(1.0, 0.4, 0.3) if empty else Color.WHITE)
		_text(font, panel.position + Vector2(200.0 * u, 70.0 * u), "/ %d" % gun.reserve[gun.index], HORIZONTAL_ALIGNMENT_LEFT, 90.0 * u, 22.0 * u, Color(1, 1, 1, 0.7))
	var carried: Array = gun.slots + [gun.Weapons.KNIFE]
	for s in carried.size():  # what is carried, the one in hand brighter; the blade is always key 3
		var key := 3 if carried[s] == gun.Weapons.KNIFE else s + 1
		var held: bool = carried[s] == gun.index
		var row := Rect2(panel.position.x + 130.0 * u, panel.position.y - (carried.size() - s) * 30.0 * u - 4.0 * u, 170.0 * u, 26.0 * u)
		draw_rect(row, Color(PANEL, 0.62 if held else 0.35))
		_text(font, row.position + Vector2(10.0 * u, 19.0 * u), "%d" % key, HORIZONTAL_ALIGNMENT_LEFT, 20.0 * u, 16.0 * u, GOLD if held else Color(1, 1, 1, 0.5))
		_text(font, row.position + Vector2(34.0 * u, 19.0 * u), gun.Weapons.title(carried[s], gun.fitted[carried[s]]), HORIZONTAL_ALIGNMENT_LEFT, 130.0 * u, 17.0 * u, Color(1, 1, 1, 1.0 if held else 0.55))
	var pouch := Rect2(panel.position.x, panel.position.y - 34.0 * u, 122.0 * u, 26.0 * u)  # grenades, beside them
	draw_rect(pouch, Color(PANEL, 0.5 if player.grenades > 0 else 0.3))
	var lit := Color(1, 1, 1, 0.95 if player.grenades > 0 else 0.35)
	_draw_grenade(pouch.position + Vector2(17.0, 13.0) * u, u * 0.8, lit)
	_text(font, pouch.position + Vector2(32.0, 19.0) * u, "%d" % player.grenades, HORIZONTAL_ALIGNMENT_LEFT, 30.0 * u, 18.0 * u, lit)
	_text(font, pouch.position + Vector2(52.0, 19.0) * u, "[%s]" % Keys.label("grenade"), HORIZONTAL_ALIGNMENT_LEFT, 68.0 * u, 14.0 * u, Color(1, 1, 1, 0.55))


## Who is left and what the circle is doing, top centre.
func _draw_match(font: Font, area: Vector2, u: float) -> void:
	if status != "":
		return
	_draw_compass(font, area, u)
	var w := 230.0 * u
	var pill := Rect2(area.x - w - 24.0 * u, 22.0 * u, w, 36.0 * u)
	draw_rect(pill, PANEL)
	_text(font, pill.position + Vector2(0, 26.0 * u), tr("Alive %d") % (left + 1), HORIZONTAL_ALIGNMENT_CENTER, w * 0.5, 20.0 * u)
	_text(font, pill.position + Vector2(w * 0.5, 26.0 * u), tr("Kills %d") % kills, HORIZONTAL_ALIGNMENT_CENTER, w * 0.5, 20.0 * u, GOLD)
	draw_rect(Rect2(pill.position.x + w * 0.5 - u, pill.position.y + 8.0 * u, 2.0 * u, 20.0 * u), Color(1, 1, 1, 0.3))
	if zone_text != "":  # under the minimap
		var tag := Rect2(24.0 * u, 232.0 * u, 200.0 * u, 30.0 * u)
		draw_rect(tag, PANEL)
		draw_rect(Rect2(tag.position, Vector2(4.0 * u, tag.size.y)), Color(0.85, 0.2, 0.15) if closing else Color(1, 1, 1, 0.7))
		_text(font, tag.position + Vector2(14.0 * u, 21.0 * u), zone_text, HORIZONTAL_ALIGNMENT_LEFT, 190.0 * u, 16.0 * u)
	if outside:
		draw_rect(Rect2(Vector2.ZERO, area), Color(0.4, 0.42, 0.1, 0.1))
		_text(font, Vector2(0, 150.0 * u), tr("You are in the gas  ·  Get inside the circle"), HORIZONTAL_ALIGNMENT_CENTER, area.x, 26.0 * u, Color(1.0, 0.5, 0.4))


## A strip of bearings along the top: where the view points, with north, east, south and west named.
func _draw_compass(font: Font, area: Vector2, u: float) -> void:
	var heading := fposmod(-rad_to_deg(player.yaw), 360.0)
	var mid := area.x * 0.5
	var per := 4.2 * u  # pixels per degree
	var half := 250.0 * u
	draw_rect(Rect2(mid - half, 18.0 * u, half * 2.0, 34.0 * u), Color(PANEL, 0.4))
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	var first := int(floor((heading - 60.0) / 15.0)) * 15
	for d in range(first, first + 135, 15):
		var x := mid + (float(d) - heading) * per
		if absf(x - mid) > half - 14.0 * u:
			continue
		var fade := 1.0 - absf(x - mid) / half
		var bearing := posmod(d, 360)
		if names.has(bearing):
			_text(font, Vector2(x - 30.0 * u, 42.0 * u), names[bearing], HORIZONTAL_ALIGNMENT_CENTER, 60.0 * u, 18.0 * u, Color(1, 1, 1, fade) if bearing % 90 != 0 else Color(GOLD, fade))
		else:
			_text(font, Vector2(x - 30.0 * u, 40.0 * u), str(bearing), HORIZONTAL_ALIGNMENT_CENTER, 60.0 * u, 13.0 * u, Color(1, 1, 1, fade * 0.7))
	draw_rect(Rect2(mid - u, 14.0 * u, 2.0 * u, 10.0 * u), Color.WHITE)
	_text(font, Vector2(mid - 30.0 * u, 70.0 * u), "%d" % int(heading), HORIZONTAL_ALIGNMENT_CENTER, 60.0 * u, 15.0 * u, Color(1, 1, 1, 0.85))


func _text(font: Font, at: Vector2, text: String, align: HorizontalAlignment, width: float, size: float, color := Color.WHITE) -> void:
	if size < 1.0:
		return
	draw_string_outline(font, at, text, align, width, int(size), int(size * 0.3), Color(0, 0, 0, 0.7 * color.a))
	draw_string(font, at, text, align, width, int(size), color)
