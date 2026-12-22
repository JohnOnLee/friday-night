extends Node3D
## Every round in the air, the player's and the bots' alike. A round leaves at its gun's own speed
## (`v` in weapons.gd), falls as it goes, and lands when it gets there, so a far target has to be led.
## Its place at any moment is worked out from where and how it left, so what is drawn and what hits agree.
##
## All of them are drawn in two calls: a bright streak that flies with the round, and a thin wake it
## leaves behind, which on a sniper rifle hangs in the air for a moment and shows where the shot came from.

const Weapons := preload("res://src/guns/weapons.gd")
const FALL := 9.8
const REACH := 420.0  # metres after which a round is forgotten
const SHOWN := 192  # the most streaks and wakes drawn at once
const JOIN := 26.0  # metres over which a round drawn from the muzzle joins the line it really flies, from the eye
const NEAR := 70.0  # metres from the player inside which a round is followed every tick; further off, in longer steps


class Shot:
	var from: Vector3
	var dir: Vector3
	var speed: float
	var t := 0.0  # seconds since it left, as far as it has been followed
	var due := 0.0  # seconds it has flown and not yet been followed
	var at: Vector3
	var mask: int
	var skip: Array[RID]
	var by: Node3D  # the gun or the bot that fired it
	var mine := false  # the player's
	var spec: Dictionary
	var share: Dictionary  # what the balls of one shot have in common
	var damage := 0.0
	var flown := false  # it has landed, or gone too far; only its picture is left
	var past := false  # it has been heard going by
	# what is drawn
	var shift: Vector3  # from the eye to the muzzle
	var seen := 0.0  # seconds since it left, as drawn
	var stop := INF  # the moment it landed
	var tint: Color
	var width: float
	var streak: float  # metres
	var wake: float  # how strong its wake is
	var linger: float  # seconds the wake hangs after it

	func place(s: float) -> Vector3:
		return from + dir * speed * s + Vector3(0, -0.5 * FALL * s * s, 0)

	func shown(s: float) -> Vector3:
		return place(s) + shift * maxf(0.0, 1.0 - speed * s / JOIN)


var player: CharacterBody3D
var gun: Node3D
var _shots: Array[Shot] = []
var _blows: Array[Dictionary] = []  # shots of bots that landed on somebody this tick
var _streaks: MultiMesh
var _wakes: MultiMesh


func setup(p_player: CharacterBody3D, p_gun: Node3D) -> void:
	player = p_player
	gun = p_gun
	_streaks = _ribbons("pow(along, 1.3)", 2.6)
	_wakes = _ribbons("pow(along, 0.35)", 1.5)  # seen from behind, most of what shows is its near end


func clear() -> void:
	_shots.clear()
	_blows.clear()


## Rounds of `by` still on their way.
func flying(by: Node3D) -> int:
	return _shots.filter(func(s: Shot) -> bool: return s.by == by and not s.flown).size()


## Sends one round off. `share` is the same dictionary for every ball of a shot.
func fire(by: Node3D, from: Vector3, dir: Vector3, muzzle: Vector3, spec: Dictionary, damage: float, mask: int, skip: Array, share: Dictionary) -> void:
	var s := Shot.new()
	s.by = by
	s.mine = by == gun
	s.from = from
	s.at = from
	s.dir = dir
	s.speed = spec["v"]
	s.shift = muzzle - from
	s.mask = mask
	s.skip.assign(skip)
	s.spec = spec
	s.damage = damage
	s.share = share
	var look: Array = spec["trace"]
	s.width = look[0]
	s.streak = look[1]
	s.wake = look[2]
	s.linger = look[3]
	s.tint = Color(3.0, 1.9, 0.45) if s.mine else Color(3.2, 0.7, 0.2)  # gold for the player, red for whoever shoots back
	_shots.append(s)
	_follow(s, 1.0 / Engine.physics_ticks_per_second)  # the first stretch at once: point-blank waits for nothing


func _physics_process(dt: float) -> void:
	var ear: Vector3 = player.cam.global_position
	for s in _shots:
		if s.flown:
			continue
		s.due += dt
		if s.due * s.speed > 24.0 or s.at.distance_to(ear) < NEAR + s.speed * s.due:
			_follow(s, s.due)
			s.due = 0.0
	for share in _blows:  # all the balls that met one body in this tick are one blow
		var by: Variant = share["by"]
		for who: Node3D in share["hurts"]:
			if not is_instance_valid(who):
				continue
			if who == player:
				player.hurt(share["hurts"][who], share["from"])
			elif is_instance_valid(by):
				who.shot_by(by, float(share["hurts"][who]) * 0.2)  # bot against bot runs long, so the match does
		share["hurts"] = {}
	_blows.clear()


func _follow(s: Shot, dt: float) -> void:
	var next := s.place(s.t + dt)
	var q := PhysicsRayQueryParameters3D.create(s.at, next, s.mask, s.skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit["position"] if hit else next
	if not s.mine and not s.past and is_instance_valid(s.by):  # going by the player's head
		var ear: Vector3 = player.cam.global_position
		var nearest := Geometry3D.get_closest_point_to_segment(ear, s.at, end)
		if nearest.distance_to(ear) < 2.5 and nearest.distance_to(s.from) > 4.0 and not (hit and hit["collider"] == player):
			s.past = true
			s.by.whizz(nearest)
	if hit:
		s.flown = true
		s.stop = s.t + s.at.distance_to(end) / s.speed
		s.at = end
		_land(s, hit)
		return
	s.t += dt
	s.at = next
	if s.t * s.speed > REACH:
		s.flown = true
		s.stop = s.t


func _land(s: Shot, hit: Dictionary) -> void:
	if s.mine:
		gun.landed(s, hit)
		return
	var who: Object = hit["collider"]
	if who == player or who.has_method("shot_by"):
		var part := s.damage * Weapons.left_at(s.spec, s.from.distance_to(s.at))
		if s.share["hurts"].is_empty():
			_blows.append(s.share)
		s.share["hurts"][who] = float(s.share["hurts"].get(who, 0.0)) + part
	elif s.at.distance_to(player.global_position) < 60.0:  # chips off whatever took it: the tree the player is behind
		gun.scar(s.at, hit["normal"], 5)


# --- what is seen ---------------------------------------------------------------------------

func _process(dt: float) -> void:
	var n := 0
	var w := 0
	var keep: Array[Shot] = []
	for s in _shots:
		s.seen += dt
		var head := minf(s.seen, s.stop)
		var tail := maxf(0.0, s.seen - s.streak / s.speed)
		if tail < head and n < SHOWN:
			_lay(_streaks, n, s.shown(tail), s.shown(head), s.width, s.tint, 1.0)
			n += 1
		var old := maxf(0.0, s.seen - s.stop)
		var fade := 1.0 - old / s.linger
		if s.wake > 0.0 and fade > 0.0 and w < SHOWN:
			# The far end is youngest. While it flies, the wake reaches back as far as it has not yet faded.
			_lay(_wakes, w, s.shown(maxf(0.0, s.seen - s.linger - 0.05)), s.shown(head), s.width * 1.7, Color(0.93, 0.93, 0.9), s.wake * fade)
			w += 1
		if not s.flown or tail < head or (s.wake > 0.0 and fade > 0.0):
			keep.append(s)
	_shots = keep
	_streaks.visible_instance_count = n
	_wakes.visible_instance_count = w


func _lay(m: MultiMesh, i: int, back: Vector3, front: Vector3, width: float, tint: Color, strength: float) -> void:
	m.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, Vector3.UP, front - back), back))
	m.set_instance_color(i, tint)
	m.set_instance_custom_data(i, Color(width, strength, 0, 0))


## Ribbons from one point to another that always turn their flat side to the eye and are never thinner
## than `least` pixels, so a round far off is a clean line and not a row of dots.
func _ribbons(along: String, least: float) -> MultiMesh:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
varying vec4 tint;
varying float strength;
vec3 clip(vec3 p, vec3 other) {  // a round going past the head: only the part in front of the eye can be drawn
	return p.z > -0.1 ? mix(p, other, clamp((p.z + 0.1) / max(p.z - other.z, 0.0001), 0.0, 1.0)) : p;
}
void vertex() {
	vec3 back = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 front = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 1.0)).xyz;
	vec3 a = clip(back, front);
	vec3 b = clip(front, back);
	vec2 way = b.xy / max(-b.z, 0.1) - a.xy / max(-a.z, 0.1);
	way = length(way) > 0.00001 ? normalize(way) : vec2(0.0, 1.0);
	vec3 p = mix(a, b, VERTEX.z);
	float pixel = 2.0 * max(-p.z, 0.1) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float wide = max(INSTANCE_CUSTOM.x, pixel * %.1f);
	strength = INSTANCE_CUSTOM.y * clamp(INSTANCE_CUSTOM.x / (pixel * 0.35), 0.5, 1.0);
	if (a.z > -0.1 && b.z > -0.1) { strength = 0.0; }
	p.xy += (vec2(-way.y, way.x) * VERTEX.x + way * (VERTEX.z - 0.5) * 0.5) * wide;
	VERTEX = p;
	NORMAL = vec3(0.0, 0.0, 1.0);
	tint = COLOR;
}
void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = UV.y;
	ALBEDO = tint.rgb;
	ALPHA = clamp(strength * smoothstep(0.0, 0.7, across) * %s, 0.0, 1.0);
}
""" % [least, along]
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var strip := ArrayMesh.new()
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 0, 1), Vector3(-0.5, 0, 1)])
	parts[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	parts[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	strip.surface_set_material(0, mat)
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = strip
	m.instance_count = SHOWN
	m.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # placed every drawn frame
	node.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1500, 4000))
	add_child(node)
	return m
