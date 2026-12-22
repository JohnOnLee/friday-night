extends Control
## The full map, up while Tab is held or after M. North is up. The game keeps running under it.

const Island := preload("res://src/world/island.gd")
const Keys := preload("res://src/ui/keys.gd")
const PANEL := Color(0.04, 0.07, 0.09, 0.9)
const GOLD := Color(1.0, 0.79, 0.29)

var player: CharacterBody3D
var zone: Node3D
var blocks: Array = []
var left := 0
var kills := 0
var wide := false  # the whole island, or the town around the circle; Z switches
var chart: Texture2D  # the island from above
var route: Array = []  # the plane's way in, while it flies: [from, to]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(_dt: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var area := get_viewport_rect().size
	var u := area.y / 900.0
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, area), Color(0.02, 0.04, 0.05, 0.78))
	var side := area.y - 110.0 * u
	var map := Rect2(area.x * 0.5 - side * 0.5 - 130.0 * u, 55.0 * u, side, side)
	var CENTRE := Vector2(-360.0, -20.0) if wide else Vector2(2.0, -22.0)  # the middle of what the map shows, in metres
	var SPAN := 1090.0 if wide else 230.0  # metres across
	var k := side / SPAN
	var origin := map.position + map.size * 0.5
	draw_rect(map, Color(0.09, 0.12, 0.13))
	# Everything on the map is clipped to it by drawing the frame's surround last.
	var to_map := func(p: Vector2) -> Vector2: return origin + (p - CENTRE) * k
	draw_rect(map, Color(0.07, 0.2, 0.26))  # sea
	if chart != null:
		draw_texture_rect(chart, Rect2(to_map.call(Vector2(Island.X0, Island.Z0)), Vector2(Island.NX, Island.NZ) * Island.CELL * k), false)
	for road: Array in Island.ROADS:
		var line := PackedVector2Array()
		for p: Vector2 in road:
			line.append(to_map.call(p))
		draw_polyline(line, Color(0.85, 0.8, 0.62, 0.75), (2.0 if wide else 4.0) * u)
	if not wide:
		draw_rect(Rect2(to_map.call(Vector2(-30, -22)), Vector2(60, 44) * k), Color(0.24, 0.24, 0.21))
	for b: Array in ([] if wide else blocks):
		var centre: Vector3 = b[0]
		var at: Vector2 = to_map.call(Vector2(centre.x, centre.z))
		var e := Vector2(b[1], b[2]) * k * 0.5
		var corners := PackedVector2Array()
		for c: Vector2 in [Vector2(-e.x, -e.y), Vector2(e.x, -e.y), Vector2(e.x, e.y), Vector2(-e.x, e.y)]:
			corners.append(at + c.rotated(-float(b[3])))
		draw_colored_polygon(corners, Color(0.62, 0.62, 0.58))
	for i in 9:
		var g := map.position + map.size * (float(i) / 8.0)
		draw_line(Vector2(g.x, map.position.y), Vector2(g.x, map.end.y), Color(1, 1, 1, 0.07), 1.0)
		draw_line(Vector2(map.position.x, g.y), Vector2(map.end.x, g.y), Color(1, 1, 1, 0.07), 1.0)
	if wide:
		for a: Dictionary in Island.AREAS:
			var name_w := font.get_string_size(tr(a["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(17.0 * u)).x
			var at: Vector2 = to_map.call(a["at"]) + Vector2(-name_w * 0.5, -14.0 * u)
			if not map.has_point(at) or not map.has_point(at + Vector2(name_w, 0)):
				continue  # the lighthouse stands off the map's edge
			draw_string_outline(font, at, tr(a["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(17.0 * u), int(5.0 * u), Color(0, 0, 0, 0.7))
			draw_string(font, at, tr(a["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(17.0 * u), Color.WHITE)
		if route.size() == 2:
			draw_dashed_line(to_map.call(Vector2(route[0].x, route[0].z)), to_map.call(Vector2(route[1].x, route[1].z)), Color(1, 1, 1, 0.9), 2.5 * u, 10.0 * u)
	else:
		draw_string(font, to_map.call(Vector2(-7, 2)), tr("Plaza"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(17.0 * u), Color(1, 1, 1, 0.75))
		draw_string(font, to_map.call(Vector2(62, 40)), tr("Beach"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * u), Color(1, 1, 1, 0.6))
	if zone.running:
		var c: Vector2 = to_map.call(zone.centre)
		var zr: float = maxf(zone.radius, 0.3) * k
		var band := side * 2.0
		draw_arc(c, zr + band * 0.5, 0.0, TAU, 96, Color(0.85, 0.16, 0.12, 0.2 if wide else 0.34), band)
		draw_arc(c, zr, 0.0, TAU, 128, Color.WHITE, 2.5 * u)
		if zone.next_radius > 0.5 and zone.next_radius < zone.radius - 0.5:
			var n: Vector2 = to_map.call(zone.next_centre)
			draw_arc(n, zone.next_radius * k, 0.0, TAU, 96, GOLD, 2.0 * u)
			var me2 := Vector2(player.global_position.x, player.global_position.z)
			if me2.distance_to(zone.next_centre) > zone.next_radius:  # the way in, when the next circle is somewhere else
				var from: Vector2 = to_map.call(me2)
				draw_dashed_line(from, n + (from - n).normalized() * zone.next_radius * k, Color(1, 1, 1, 0.8), 2.0 * u, 8.0 * u)
	var me: Vector2 = to_map.call(Vector2(player.global_position.x, player.global_position.z))
	var facing := Vector2(-sin(player.yaw), -cos(player.yaw))
	var across := Vector2(-facing.y, facing.x)
	var a := 9.0 * u
	draw_colored_polygon(PackedVector2Array([me + facing * a * 1.6, me - facing * a + across * a, me - facing * a * 0.4, me - facing * a - across * a]), GOLD)
	# the surround, over anything that ran past the map's edge
	draw_rect(Rect2(0, 0, area.x, map.position.y), Color(0.02, 0.04, 0.05))
	draw_rect(Rect2(0, map.end.y, area.x, area.y - map.end.y), Color(0.02, 0.04, 0.05))
	draw_rect(Rect2(0, 0, map.position.x, area.y), Color(0.02, 0.04, 0.05))
	draw_rect(Rect2(map.end.x, 0, area.x - map.end.x, area.y), Color(0.02, 0.04, 0.05))
	draw_rect(map, Color(1, 1, 1, 0.35), false, 1.5 * u)
	for i in 8:  # lettered across and numbered down
		var cell := side / 8.0
		draw_string(font, Vector2(map.position.x + cell * (i + 0.5) - 5.0 * u, map.position.y - 8.0 * u), char(65 + i), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * u), Color(1, 1, 1, 0.5))
		draw_string(font, Vector2(map.position.x - 20.0 * u, map.position.y + cell * (i + 0.5) + 5.0 * u), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * u), Color(1, 1, 1, 0.5))
	# the column on the right: the match so far, and what the marks mean
	var x := map.end.x + 36.0 * u
	var y := map.position.y + 30.0 * u
	draw_string(font, Vector2(x, y), tr("Tactical map"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(30.0 * u), Color.WHITE)
	y += 46.0 * u
	draw_rect(Rect2(x, y - 26.0 * u, 250.0 * u, 76.0 * u), PANEL)
	draw_string(font, Vector2(x + 14.0 * u, y), zone.label() if zone.running else tr("The circle has stopped"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(19.0 * u), Color(0.6, 0.95, 1.0))
	draw_string(font, Vector2(x + 14.0 * u, y + 34.0 * u), tr("Alive %d     Kills %d") % [left + 1, kills], HORIZONTAL_ALIGNMENT_LEFT, -1, int(19.0 * u), Color.WHITE)
	y += 96.0 * u
	for row: Array in [[Color.WHITE, tr("Circle now")], [GOLD, tr("Next circle")], [Color(0.85, 0.16, 0.12), tr("Gas")], [GOLD, tr("You")]]:
		draw_rect(Rect2(x, y - 13.0 * u, 16.0 * u, 16.0 * u), row[0])
		draw_string(font, Vector2(x + 28.0 * u, y), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(17.0 * u), Color(1, 1, 1, 0.8))
		y += 30.0 * u
	draw_string(font, Vector2(x, map.end.y - 8.0 * u), tr("%s while held  ·  %s on and off  ·  Z whole island / near by") % [Keys.label("map_hold"), Keys.label("map")], HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * u), Color(1, 1, 1, 0.5))
