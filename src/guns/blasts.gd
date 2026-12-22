extends Node3D
## Grenades: the player's throw, the bots', their flight and bounces, and what they do when they go off.
## Holding the key pulls the pin and shows where the throw will go; the fuse burns from that moment, so
## holding on longer leaves less time to run from it. A blast goes through nothing: a wall, a trunk or a
## crate between it and a body saves the body.

const Sfx := preload("res://src/sfx.gd")
const Kit := preload("res://src/world/mesh_kit.gd")
const GunModel := preload("res://src/guns/gun_model.gd")
const Keys := preload("res://src/ui/keys.gd")
const FUSE := 3.6
const FALL := 13.0  # a little over nature's, so an arc is quick
const THROW := 17.0  # metres a second
const HOLD := 0.22  # the shortest time between pulling the pin and letting go
const RADIUS := 8.0
const DEADLY := 2.6  # metres within which it does all its damage
const DAMAGE := 150.0
const EDGE := 12.0  # and what is left of it at the rim
const STOPS := 1 | 8 | 16 | 32
const SIZE := 0.07
const WARN := 11.0  # metres from the player inside which a live one is shown
const SOUND_SPEED := 340.0

var player: CharacterBody3D
var gun: Node3D
var bots: Array = []
var live: Array[Dictionary] = []  # {node, at, vel, fuse, by, still, told}
var holding := false
var scripted := false  # the scripted runs pull and let go by hand
var cook := 0.0  # seconds the pin has been out
var blown := 0  # how many have gone off, for the scripted runs

var _hand: Node3D
var _arc: MultiMesh
var _arc_node: MultiMeshInstance3D
var _ring: MeshInstance3D
var _after := 0.0
var _mesh: ArrayMesh
var _bursts: Array[Dictionary] = []
var _next := 0
var _scorches: Array[MeshInstance3D] = []
var _scorch_i := 0
var _pin: AudioStreamPlayer
var _throw: AudioStreamPlayer
var _knock: AudioStreamPlayer3D
var _far: AudioStream


func setup(p_player: CharacterBody3D, p_gun: Node3D, p_bots: Array) -> void:
	player = p_player
	gun = p_gun
	bots = p_bots
	_mesh = shape()
	_build_hand()
	_build_arc()
	_build_bursts()
	_pin = _flat(Sfx.single("pin"), -6.0)
	_throw = _flat(Sfx.swish(), -9.0)
	_knock = AudioStreamPlayer3D.new()
	_knock.stream = Sfx.recorded("bounce")
	_knock.unit_size = 5.0
	_knock.max_distance = 40.0
	_knock.max_polyphony = 4
	add_child(_knock)


func clear() -> void:
	for g in live:
		g["node"].queue_free()
	live.clear()
	_let_down()
	for s in _scorches:
		s.visible = false


## The grenade itself: a ribbed olive body with a lever down its side.
static func shape() -> ArrayMesh:
	var k := Kit.new()
	var olive := Color("5c6630")
	k.tube(Vector3(0, -0.045, 0), Vector3(0, -0.02, 0), 0.026, 0.04, 10, olive)
	k.tube(Vector3(0, -0.02, 0), Vector3(0, 0.022, 0), 0.04, 0.04, 10, olive)
	k.tube(Vector3(0, 0.022, 0), Vector3(0, 0.045, 0), 0.04, 0.02, 10, olive)
	k.tube(Vector3(0, -0.047, 0), Vector3(0, -0.045, 0), 0.0, 0.026, 10, olive.darkened(0.3))
	for y: float in [-0.012, 0.012]:
		k.tube(Vector3(0, y - 0.003, 0), Vector3(0, y + 0.003, 0), 0.042, 0.042, 10, olive.darkened(0.28))
	k.tube(Vector3(0, 0.045, 0), Vector3(0, 0.068, 0), 0.015, 0.013, 8, Color("8c949c"))
	k.box(Vector3(0, 0.072, 0.012), Vector3(0.018, 0.007, 0.05), Color("8c949c"))
	k.box(Vector3(0, 0.03, 0.044), Vector3(0.016, 0.08, 0.006), Color("8c949c"))
	k.box(Vector3(0, -0.032, 0), Vector3(0.074, 0.007, 0.074), Color("e0b53a"))
	return k.commit({"solid": _paint()})


static func _paint() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.75
	return mat


# --- the player's throw ----------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if Keys.hit(e, "grenade"):
		pull()


## The pin comes out. False when there is none to throw or the hands are busy.
func pull() -> bool:
	if holding or player.grenades <= 0 or (player.frozen and not scripted) or player.health <= 0.0 or player.hands_busy():
		return false
	holding = true
	player.throwing = true
	cook = 0.0
	_pin.play()
	return true


func _let_down() -> void:
	holding = false
	_after = 0.0
	if player != null:
		player.throwing = false
	_hand.visible = false
	_arc_node.visible = false
	_ring.visible = false


## Lets go of the one in hand.
func throw_it() -> void:
	holding = false
	player.grenades -= 1
	_after = 0.3
	_throw.play()
	toss(_from(), _way(), FUSE - cook, gun)


func _from() -> Vector3:
	var b: Basis = player.cam.global_basis
	return player.cam.global_position + b.x * 0.16 - b.y * 0.1 - b.z * 0.25


func _way() -> Vector3:
	var b: Basis = player.cam.global_basis
	return (-b.z + Vector3(0, 0.22, 0)).normalized() * THROW + player.velocity * 0.6


## Sends one off; `by` is the gun for the player's, or the bot.
func toss(from: Vector3, vel: Vector3, fuse: float, by: Node3D) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _mesh
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	node.global_position = from
	live.append({"node": node, "at": from, "vel": vel, "fuse": fuse, "by": by, "still": false, "told": false, "turn": Vector3(randf_range(5, 11), randf_range(-6, 6), 0)})


## Moves {at, vel, still} on by `dt`: it falls, bounces off what it meets, rolls and stops. Returns true when it touched something.
func _step(g: Dictionary, dt: float) -> bool:
	if g["still"]:
		return false
	g["vel"] += Vector3(0, -FALL * dt, 0)
	var vel: Vector3 = g["vel"]
	var at: Vector3 = g["at"]
	var next := at + vel * dt
	var q := PhysicsRayQueryParameters3D.create(at, next + vel.normalized() * SIZE, STOPS, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit["normal"] == Vector3.ZERO:
		g["at"] = next
		return false
	var n: Vector3 = hit["normal"]
	g["at"] = hit["position"] + n * SIZE
	var into := n * vel.dot(n)
	var along := vel - into
	g["vel"] = along * 0.68 - into * 0.36
	if n.y > 0.6 and (g["vel"] as Vector3).length() < 0.9:
		g["still"] = true
	return true


## Where a throw goes: its places until it settles or its time is up.
func path(from: Vector3, vel: Vector3, time: float, dt := 1.0 / 40.0) -> PackedVector3Array:
	var g := {"at": from, "vel": vel, "still": false}
	var way := PackedVector3Array([from])
	var t := 0.0
	while t < time and not g["still"]:
		_step(g, dt)
		way.append(g["at"])
		t += dt
	return way


## The throw a bot needs to put one down at `to`, lobbed over whatever stands between; ZERO when it cannot be done.
func lob(from: Vector3, to: Vector3, fuse: float) -> Vector3:
	var flat := Vector2(to.x - from.x, to.z - from.z)
	var d := flat.length()
	for degrees: float in [42.0, 58.0]:
		var a := deg_to_rad(degrees)
		var under := 2.0 * cos(a) * cos(a) * (d * tan(a) - (to.y - from.y))
		if under <= 0.0:
			continue
		var v := sqrt(FALL * d * d / under) * 0.93  # it rolls on a little after it lands
		if v > THROW * 1.15:
			continue
		var vel := Vector3(flat.x / d * cos(a), sin(a), flat.y / d * cos(a)) * v
		var way := path(from, vel, fuse)
		if way[-1].distance_to(to) < 4.5 and way[-1].distance_to(from) > RADIUS:
			return vel
	return Vector3.ZERO


## Live ones near enough to `p` to matter.
func near(p: Vector3) -> Array[Dictionary]:
	return live.filter(func(g: Dictionary) -> bool: return g["at"].distance_to(p) < WARN)


func _process(dt: float) -> void:
	if holding:
		cook += dt
		if player.health <= 0.0 or (player.frozen and not scripted):
			_let_down()
		elif cook >= FUSE:  # held too long
			var at := _from()
			player.grenades -= 1
			_let_down()
			_go_off({"at": at, "by": gun})
		elif cook >= HOLD and not scripted and not Keys.down("grenade"):
			throw_it()
	elif _after > 0.0:
		_after -= dt
		if _after <= 0.0:
			_let_down()
	var ready := smoothstep(0.0, HOLD, cook) if holding else 0.0
	_hand.visible = holding or _after > 0.0
	_hand.position = Vector3(0.2, -0.34, -0.55).lerp(Vector3(0.23, -0.13, -0.58), ready) if holding else Vector3(0.12, -0.12 - (0.3 - _after) * 1.6, -0.62)
	_hand.rotation.x = 0.5 * ready if holding else -0.6
	(_hand.get_child(0) as Node3D).visible = holding
	_show_arc()
	for b in _bursts:
		if b["t"] <= 0.0:
			continue
		b["t"] -= dt
		var gone: float = 1.0 - b["t"] / 0.34
		(b["light"] as OmniLight3D).light_energy = 14.0 * maxf(0.0, 1.0 - gone * 1.5)
		var ball: MeshInstance3D = b["ball"]
		ball.visible = b["t"] > 0.0
		ball.scale = Vector3.ONE * lerpf(1.2, 4.6, sqrt(clampf(gone, 0.0, 1.0)))
		(ball.material_override as StandardMaterial3D).albedo_color = Color(2.6, 1.5, 0.5) * maxf(0.0, 1.0 - gone)


func _show_arc() -> void:
	_arc_node.visible = holding and cook >= HOLD * 0.5
	_ring.visible = false
	if not _arc_node.visible:
		return
	var way := path(_from(), _way(), maxf(0.2, FUSE - cook), 1.0 / 30.0)
	var n := mini(_arc.instance_count, way.size() - 2)
	for i in maxi(0, n):
		var p := way[i + 2]
		var far: float = p.distance_to(player.cam.global_position)
		_arc.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.012 + far * 0.0028)), p))
	_arc.visible_instance_count = maxi(0, n)
	_ring.visible = true
	_ring.global_position = way[-1] + Vector3(0, 0.04 - SIZE, 0)


func _physics_process(dt: float) -> void:
	for g in live.duplicate():
		g["fuse"] -= dt
		var fast: float = (g["vel"] as Vector3).length()
		if _step(g, dt):
			if fast > 2.0 and g["at"].distance_to(player.global_position) < 40.0:
				_knock.global_position = g["at"]
				_knock.volume_db = clampf(remap(fast, 2.0, 14.0, -14.0, 2.0), -14.0, 2.0)
				_knock.play()
			if not g["told"]:  # it is down: whoever stands near it sees it
				g["told"] = true
				for b: Node3D in bots:
					if b.global_position.distance_to(g["at"]) < RADIUS + 2.0:
						b.see_grenade(g["at"], g["by"])
		var node: MeshInstance3D = g["node"]
		node.global_position = g["at"]
		if not g["still"]:
			node.rotation += (g["turn"] as Vector3) * dt * minf(1.0, fast * 0.15)
		if g["fuse"] <= 0.0:
			live.erase(g)
			node.queue_free()
			_go_off(g)


# --- going off --------------------------------------------------------------------------------

## How much of a blast at `at` reaches a body whose places are `spots`: nothing when all of them are behind something.
func _reaches(at: Vector3, spots: Array[Vector3], skip: Array[RID]) -> float:
	var open := 0
	for s in spots:
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, s, STOPS, skip)).is_empty():
			open += 1
	return 0.0 if open == 0 else lerpf(0.55, 1.0, float(open) / spots.size())


static func harm(d: float) -> float:
	if d >= RADIUS:
		return 0.0
	return DAMAGE if d <= DEADLY else lerpf(DAMAGE * 0.8, EDGE, (d - DEADLY) / (RADIUS - DEADLY))


func _go_off(g: Dictionary) -> void:
	blown += 1
	var at: Vector3 = g["at"] + Vector3(0, 0.2, 0)
	var by: Variant = g["by"]
	var mine: bool = is_instance_valid(by) and by == gun
	_show_burst(at)
	# Everything with hit zones in reach: bots, dummies and plates.
	var ball := SphereShape3D.new()
	ball.radius = RADIUS
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = at
	q.collision_mask = 1 | 4
	var bodies := {}
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 256):
		if hit["collider"].has_meta("target"):
			var who: Node3D = hit["collider"].get_meta("target")
			if not bodies.has(who):
				bodies[who] = [] as Array[RID]
			(bodies[who] as Array[RID]).append(hit["rid"])
	var share := {"best": "", "blast": true}
	for who: Node3D in bodies:
		var tall := 1.0 if who.get("_crouched") == true else 1.6
		var spots: Array[Vector3] = []
		for h: float in [0.25, tall * 0.6, tall]:
			spots.append(who.global_position + Vector3(0, h, 0))
		var skip: Array[RID] = bodies[who]
		skip.append(player.get_rid())
		var blow := harm(at.distance_to(spots[1])) * _reaches(at, spots, skip)
		if blow <= 0.0 or (is_instance_valid(by) and who == by):
			continue
		if mine or not who.has_method("shot_by"):
			var kind: String = who.take_hit(blow, (who.global_position - at).normalized(), false)
			if mine:
				if kind != "plate":
					gun.stats["damage"] += blow
				gun.credit(kind, false, at.distance_to(player.global_position), tr("Grenade"), share)
		elif is_instance_valid(by):
			who.shot_by(by, blow * 0.6)
	var me: Array[Vector3] = [player.global_position + Vector3(0, 0.25, 0), player.global_position + Vector3(0, player.eye_y * 0.6, 0), player.global_position + Vector3(0, player.eye_y, 0)]
	var far := at.distance_to(me[1])
	var hurt := harm(far) * _reaches(at, me, [player.get_rid()])
	if hurt > 0.0 and player.drop == "":
		player.hurt(hurt if mine or not is_instance_valid(by) else hurt * by.blast_share(), at)
	if far < 28.0 and player.drop == "":  # the ground shakes
		var jolt := (1.0 - far / 28.0) * 2.6
		player.add_kick(deg_to_rad(jolt), deg_to_rad(randf_range(-1.0, 1.0) * jolt * 0.7))
	for b: Node3D in bots:
		b.hear(at, 75.0, null if mine else by if is_instance_valid(by) else null)


func _show_burst(at: Vector3) -> void:
	var b := _bursts[_next]
	_next = (_next + 1) % _bursts.size()
	b["t"] = 0.34
	(b["root"] as Node3D).global_position = at
	(b["ball"] as MeshInstance3D).visible = true
	for p: CPUParticles3D in [b["chips"], b["smoke"], b["sparks"]]:
		p.restart()
		p.emitting = true
	var down := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - Vector3(0, 1.0, 0), 1 | 8, [player.get_rid()]))
	if not down.is_empty():
		var s := _scorches[_scorch_i]
		_scorch_i = (_scorch_i + 1) % _scorches.size()
		var n: Vector3 = down["normal"]
		s.global_position = down["position"] + n * 0.03
		s.global_basis = Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.98 else Vector3.RIGHT).rotated(n, randf() * TAU)
		s.visible = true
	# Sharp from near, a rolling boom from far off, and late by the time sound takes.
	var d: float = player.cam.global_position.distance_to(at)
	var close: AudioStreamPlayer3D = b["sound"]
	var boom: AudioStreamPlayer3D = b["boom"]
	var away := smoothstep(40.0, 150.0, d) * PI * 0.5
	close.volume_db = linear_to_db(maxf(cos(away), 0.001)) + 3.0
	boom.volume_db = linear_to_db(maxf(sin(away), 0.001)) + 3.0
	for p: AudioStreamPlayer3D in [close, boom]:
		if p.volume_db < -40.0 or d > p.max_distance:
			continue
		if d < 12.0:
			p.play()
		else:
			get_tree().create_timer(d / SOUND_SPEED, false).timeout.connect(p.play)


# --- built once --------------------------------------------------------------------------------

func _flat(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p


func _build_hand() -> void:
	_hand = Node3D.new()
	var held := MeshInstance3D.new()
	held.mesh = _mesh
	held.position = Vector3(0, 0.05, -0.01)
	held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hand.add_child(held)
	var k := Kit.new()
	GunModel.hand(k, Vector3(0, 0, 0.02), Vector3(0.14, -0.22, 0.42), false, gun.GLOVE, gun.SLEEVE)
	var arm := MeshInstance3D.new()
	arm.mesh = k.commit({"solid": _paint()})
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hand.add_child(arm)
	_hand.visible = false
	player.cam.add_child(_hand)


func _build_arc() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.95, 0.75)
	var dot := SphereMesh.new()
	dot.radius = 1.0
	dot.height = 2.0
	dot.radial_segments = 6
	dot.rings = 3
	dot.material = mat
	_arc = MultiMesh.new()
	_arc.transform_format = MultiMesh.TRANSFORM_3D
	_arc.mesh = dot
	_arc.instance_count = 120
	_arc.visible_instance_count = 0
	_arc_node = MultiMeshInstance3D.new()
	_arc_node.multimesh = _arc
	_arc_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_arc_node.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1500, 4000))
	add_child(_arc_node)
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.34
	hoop.outer_radius = 0.42
	hoop.rings = 24
	hoop.ring_segments = 4
	hoop.material = mat
	_ring = MeshInstance3D.new()
	_ring.mesh = hoop
	_ring.scale = Vector3(1, 0.3, 1)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ring.visible = false
	add_child(_ring)


func _build_bursts() -> void:
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	var near_sound := Sfx.single("blast")
	_far = Sfx.single("blast_far")
	for i in 4:
		var root := Node3D.new()
		root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(root)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.7, 0.35)
		light.omni_range = 18.0
		light.light_energy = 0.0
		root.add_child(light)
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		glow.billboard_keep_scale = true
		glow.albedo_texture = soft
		var quad := QuadMesh.new()
		quad.size = Vector2(1.4, 1.4)
		var ball := MeshInstance3D.new()
		ball.mesh = quad
		ball.material_override = glow
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.visible = false
		root.add_child(ball)
		# Clods thrown up, sparks thrown out, and a puff of dirty smoke that thins as it spreads.
		var clod := BoxMesh.new()
		clod.size = Vector3(0.09, 0.09, 0.09)
		var chips := _spray(root, clod, 26, 1.1, Vector2(4.0, 11.0), 62.0, -15.0)
		chips.color = Color("6b5a44")
		var bit := BoxMesh.new()
		bit.size = Vector3(0.03, 0.03, 0.22)
		var sparks := _spray(root, bit, 18, 0.35, Vector2(12.0, 24.0), 85.0, -8.0)
		sparks.color = Color(2.4, 1.6, 0.6)
		sparks.particle_flag_align_y = false
		var cloud := QuadMesh.new()
		cloud.size = Vector2(1.7, 1.7)
		var smoke := _spray(root, cloud, 11, 1.5, Vector2(0.8, 3.2), 70.0, 0.7)
		var haze := StandardMaterial3D.new()
		haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		haze.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		haze.billboard_keep_scale = true
		haze.vertex_color_use_as_albedo = true
		haze.albedo_texture = soft
		cloud.material = haze
		smoke.damping_min = 1.5
		smoke.damping_max = 3.0
		smoke.scale_amount_min = 0.8
		smoke.scale_amount_max = 1.7
		smoke.scale_amount_curve = _curve([Vector2(0, 0.4), Vector2(0.25, 1.0), Vector2(1, 1.6)])
		var fade := Gradient.new()
		fade.set_color(0, Color(0.36, 0.31, 0.26, 0.85))
		fade.set_color(1, Color(0.5, 0.48, 0.45, 0.0))
		smoke.color_ramp = fade
		var sound := AudioStreamPlayer3D.new()
		sound.stream = near_sound
		sound.unit_size = 26.0
		sound.max_distance = 220.0
		root.add_child(sound)
		var boom := AudioStreamPlayer3D.new()
		boom.stream = _far
		boom.unit_size = 45.0
		boom.max_distance = 520.0
		root.add_child(boom)
		_bursts.append({"root": root, "t": 0.0, "light": light, "ball": ball, "chips": chips, "sparks": sparks, "smoke": smoke, "sound": sound, "boom": boom})
	var burnt := StandardMaterial3D.new()
	burnt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	burnt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	burnt.albedo_texture = soft
	burnt.albedo_color = Color(0.07, 0.06, 0.05, 0.75)
	var patch := QuadMesh.new()
	patch.size = Vector2(3.0, 3.0)
	for i in 10:
		var s := MeshInstance3D.new()
		s.mesh = patch
		s.material_override = burnt
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.visibility_range_end = 120.0
		s.visible = false
		add_child(s)
		_scorches.append(s)


func _spray(root: Node3D, mesh: Mesh, amount: int, life: float, speed: Vector2, cone: float, pull: float) -> CPUParticles3D:
	if mesh is BoxMesh:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		(mesh as BoxMesh).material = mat
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.mesh = mesh
	p.direction = Vector3.UP
	p.spread = cone
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0, pull, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(p)
	return p


func _curve(points: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 2.0
	for p: Vector2 in points:
		c.add_point(p)
	return c
