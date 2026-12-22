extends Control
## The round map in the top left corner. It turns with the player, so ahead is always up.
## It shows the town's buildings, the circle, the one it is closing to, and the gas outside
## as red. It does not show bots.

const REACH := 60.0  # metres from the middle to the rim

var player: CharacterBody3D
var zone: Node3D
var blocks: Array = []  # [centre Vector3, width, depth, yaw] for each building
var _mask: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Everything drawn outside the round face is thrown away.
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float radius = 100.0;
uniform vec2 centre = vec2(100.0);
varying vec2 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() { if (length(at - centre) > radius) { COLOR.a = 0.0; } }
"""
	_mask = ShaderMaterial.new()
	_mask.shader = shader
	material = _mask


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	var r := size.x * 0.5
	if r < 8.0:  # not laid out yet
		return
	_mask.set_shader_parameter("radius", r)
	_mask.set_shader_parameter("centre", global_position + Vector2(r, r))
	var half := Vector2(r, r)
	var scale_m := r / REACH
	var me := Vector2(player.global_position.x, player.global_position.z)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.11, 0.13, 0.82))
	draw_set_transform(half, player.yaw, Vector2.ONE)  # the world turns under a fixed arrow
	for b: Array in blocks:
		var centre: Vector3 = b[0]
		var at := (Vector2(centre.x, centre.z) - me) * scale_m
		if at.length() > r * 1.6:
			continue
		var e := Vector2(b[1], b[2]) * scale_m * 0.5
		var turn := -float(b[3])
		var corners := PackedVector2Array()
		for c: Vector2 in [Vector2(-e.x, -e.y), Vector2(e.x, -e.y), Vector2(e.x, e.y), Vector2(-e.x, e.y)]:
			corners.append(at + c.rotated(turn))
		draw_colored_polygon(corners, Color(0.78, 0.76, 0.7, 0.62))
	if zone.running:
		var line := maxf(1.5, r / 45.0)
		var c: Vector2 = (zone.centre - me) * scale_m
		var zr: float = maxf(zone.radius, 0.3) * scale_m
		var wide := r * 6.0
		draw_arc(c, zr + wide * 0.5, 0.0, TAU, 72, Color(0.85, 0.16, 0.12, 0.42), wide)  # the gas
		draw_arc(c, zr, 0.0, TAU, 96, Color(1, 1, 1, 0.95), line)
		if zone.next_radius > 0.5 and zone.next_radius < zone.radius - 0.5:
			draw_arc((zone.next_centre - me) * scale_m, zone.next_radius * scale_m, 0.0, TAU, 64, Color(1.0, 0.85, 0.3, 0.95), line)
	# North, on the rim.
	var font := get_theme_default_font()
	var north := Vector2(0, -(r - r * 0.16))
	draw_set_transform(half + north.rotated(player.yaw), 0.0, Vector2.ONE)
	draw_string(font, Vector2(-r * 0.07, r * 0.07), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 0.2), Color(1, 1, 1, 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var a := r / 9.0
	draw_colored_polygon(PackedVector2Array([half + Vector2(0, -a * 1.5), half + Vector2(a, a), half + Vector2(0, a * 0.4), half + Vector2(-a, a)]), Color.WHITE)
	draw_arc(half, r - 1.0, 0.0, TAU, 96, Color(1, 1, 1, 0.55), maxf(1.5, r / 50.0))
