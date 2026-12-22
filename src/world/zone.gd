extends Node3D
## The closing circle, with gas outside it. It waits, closes to a smaller circle somewhere inside itself, and
## repeats until nothing is left. Anyone outside it loses health, more with each stage.

## Each stage: [seconds waiting, seconds closing, radius it closes to, health lost per second outside].
## The seconds here are the short match, about ten minutes; TIMES holds them for every length.
const STAGES := [
	[45.0, 110.0, 150.0, 2.0],  # the whole island closes down to one area: time to land and run in
	[70.0, 50.0, 90.0, 3.0],
	[60.0, 45.0, 50.0, 5.0],
	[50.0, 40.0, 24.0, 8.0],
	[45.0, 35.0, 8.0, 12.0],
	[35.0, 30.0, 0.0, 20.0],
]
## Seconds [waiting, closing] in each stage, by match length: about 10, 15 and 20 minutes. The time goes
## mostly to the first stages, for searching; the last circles stay quick.
const TIMES := [
	[[45.0, 110.0], [70.0, 50.0], [60.0, 45.0], [50.0, 40.0], [45.0, 35.0], [35.0, 30.0]],
	[[125.0, 150.0], [105.0, 85.0], [90.0, 65.0], [70.0, 50.0], [55.0, 35.0], [40.0, 30.0]],
	[[180.0, 180.0], [150.0, 110.0], [125.0, 85.0], [100.0, 60.0], [75.0, 50.0], [50.0, 35.0]],
]
const START_RADIUS := 560.0  # the whole island
const START_CENTRE := Vector2(-360.0, -20.0)
const TOWN_CENTRE := Vector2(8.0, -3.0)
const Island := preload("res://src/world/island.gd")
## The last circles end somewhere on the open plaza, never inside a wall.
const END_AREA := Rect2(-16.0, -15.0, 44.0, 33.0)

var centre := START_CENTRE
var radius := START_RADIUS
var next_centre := START_CENTRE
var next_radius := START_RADIUS
var stage := 0
var closing := false
var running := false
var timer := 0.0
var elapsed := 0.0
var mat: ShaderMaterial
var length := 2  # which of TIMES the next match runs by
var _times: Array = TIMES[2]
var end_point := TOWN_CENTRE  # where this match ends: somewhere in one of the areas, new each time

var _from_centre := START_CENTRE
var _from_radius := START_RADIUS
var _wall: MeshInstance3D
var _ring: MeshInstance3D


func _ready() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 tint : source_color = vec3(0.47, 0.52, 0.26);
uniform float strength = 1.0;
// The edge of the gas: thick near the ground, thinning upward, drifting.
void fragment() {
	float up = 1.0 - UV.y;
	float drift = 0.5 + 0.5 * sin(UV.x * 260.0 + TIME * 0.35 + sin(UV.y * 9.0 + TIME * 0.2) * 2.0);
	float billow = 0.5 + 0.5 * sin(UV.x * 97.0 - TIME * 0.22 + UV.y * 14.0);
	float body = (1.0 - smoothstep(0.12, 0.75, up)) * (0.7 + 0.3 * drift * billow);
	ALBEDO = tint * (0.55 + 0.45 * strength) * (0.85 + 0.25 * drift);
	ALPHA = clamp(body * 0.9, 0.0, 0.9);
}
"""
	mat = ShaderMaterial.new()
	mat.shader = shader
	_wall = _cylinder(160.0, mat)  # tall enough to stand over the fort's hill
	# Where the circle is going next: a low white line on the ground.
	var line := StandardMaterial3D.new()
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.cull_mode = BaseMaterial3D.CULL_DISABLED
	line.albedo_color = Color(1, 1, 1, 0.8)
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring = _cylinder(0.5, line)
	_place()


func _cylinder(height: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = height
	mesh.radial_segments = 96
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func reset() -> void:
	centre = START_CENTRE
	radius = START_RADIUS
	next_centre = centre
	next_radius = radius
	stage = 0
	closing = false
	running = false
	elapsed = 0.0
	_place()


func start() -> void:
	reset()
	running = true
	_times = TIMES[length]
	timer = _times[0][0]
	end_point = _pick_end()
	_pick_next()


func total() -> float:
	var sum := 0.0
	for s: Array in _times:
		sum += float(s[0]) + float(s[1])
	return sum


func outside(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(centre) > radius


## Health lost per second by anyone outside right now.
func harm() -> float:
	return STAGES[mini(stage, STAGES.size() - 1)][3]


func label() -> String:
	if not running:
		return ""
	return tr("Stage %d  ·  Closing  %d:%02d") % [stage + 1, ceili(timer) / 60, ceili(timer) % 60] if closing else tr("Stage %d  ·  Gas in  %d:%02d") % [stage + 1, ceili(timer) / 60, ceili(timer) % 60]


func _process(dt: float) -> void:
	if running:
		advance(dt)


func advance(dt: float) -> void:
	elapsed += dt
	timer -= dt
	if closing:
		var t := 1.0 - clampf(timer / float(_times[stage][1]), 0.0, 1.0)
		radius = lerpf(_from_radius, next_radius, t)
		centre = _from_centre.lerp(next_centre, t)
		if timer <= 0.0:
			stage += 1
			closing = false
			if stage >= STAGES.size():
				running = false
			else:
				timer = _times[stage][0]
				_pick_next()
	elif timer <= 0.0:
		closing = true
		timer = _times[stage][1]
		_from_radius = radius
		_from_centre = centre
	_place()


## The next circle lies wholly inside this one, pulled toward the open plaza.
func _pick_next() -> void:
	next_radius = STAGES[stage][2]
	var around := randf() * TAU
	var want := end_point + Vector2(cos(around), sin(around)) * next_radius * 0.5 * sqrt(randf())
	var room := maxf(0.0, radius - next_radius)
	next_centre = centre + (want - centre).limit_length(room)


## A point on dry land in one of the areas, picked afresh for every match.
func _pick_end() -> Vector2:
	var areas: Array = Island.AREAS.filter(func(a: Dictionary) -> bool: return a["name"] != "Lighthouse")
	var a: Dictionary = areas[randi() % areas.size()]
	for attempt in 30:
		var turn := randf() * TAU
		var p: Vector2 = a["at"] + Vector2(cos(turn), sin(turn)) * 40.0 * sqrt(randf())
		if Island.shore(p.x, p.y) < 30.0:
			continue
		# Not where a house stands: the last circle has to be ground a body can reach.
		var clear := true
		if Island.BUILDINGS.has(a["name"]):
			for b: Array in Island.BUILDINGS[a["name"]]:
				if p.distance_to(a["at"] + Vector2(b[0], b[1])) < maxf(b[2], b[3]) * 0.75 + 2.0:
					clear = false
		if clear:
			return p
	return a["at"]


func _place() -> void:
	var r := maxf(radius, 0.3)
	_wall.position = Vector3(centre.x, 30.0, centre.y)
	_wall.scale = Vector3(r, 1.0, r)
	_ring.visible = running and next_radius < radius - 0.5 and next_radius > 0.5
	_ring.position = Vector3(next_centre.x, 0.3, next_centre.y)
	_ring.scale = Vector3(maxf(next_radius, 0.3), 1.0, maxf(next_radius, 0.3))
