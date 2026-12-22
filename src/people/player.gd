extends CharacterBody3D
## First-person walker. Keys follow Warzone's PC layout where the game has the action:
## WASD, Shift sprint (tap it twice for the short faster tactical sprint), Space jump or climb over what is in
## front, C or Left Ctrl crouch or slide when sprinting, 4 armour plate, Q medkit; click captures the mouse.

signal stepped(sprinting: bool)
## A sound someone nearby could hear, and from how many metres: steps by pace, a landing, a slide.
signal made_noise(reach: float)
signal landed(speed: float)
signal hurt_from(from: Vector3)
signal died

const Sfx := preload("res://src/sfx.gd")
const Ground := preload("res://src/world/ground.gd")
const Keys := preload("res://src/ui/keys.gd")
const Kit := preload("res://src/world/mesh_kit.gd")
const JOG := 5.6
const SPRINT := 7.6
const TAC_SPRINT := 9.4  # the short faster sprint, gun held up out of the way
const TAC_TIME := 3.0  # seconds of it when full
const TAC_RECHARGE := 5.0  # seconds to refill from empty
const SLIDE_TIME := 0.85
const SLIDE_END := 3.6  # metres per second a slide has slowed to when it ends
const MANTLE_LOW := 0.45  # lower than this a jump clears it
const MANTLE_HIGH := 2.15  # higher than this cannot be climbed
const GRAVITY := 22.0
const GROUND_ACCEL := 60.0  # metres per second squared: quick to start and to stop, so it never feels like sliding
const AIR_ACCEL := 12.0
## How far away a bot hears each way of moving, in metres.
const NOISE_JOG := 7.0
const NOISE_SPRINT := 14.0
const NOISE_TAC := 20.0
const NOISE_LAND := 10.0
const NOISE_SLIDE := 10.0
## The drop: metres a second down and across, in free fall and under the parachute.
const FALL_SINK := 46.0
const FALL_GLIDE := 26.0
const CHUTE_SINK := 8.5
const CHUTE_GLIDE := 13.0
const CHUTE_AUTO := 55.0  # it opens by itself this far above whatever is below
const STRIDE := 2.1  # metres per step at a jog
const ARMOR_MAX := 150.0  # three plates
const PLATE := 50.0
const MEDKITS_MAX := 3
const HEAL := 60.0  # health one medkit gives back
const HEAL_TIME := 1.6  # seconds it takes, with the gun lowered
const EYE := Vector3(0, 1.62, 0)
const CROUCH_EYE := 1.0
const CROUCH_SPEED := 0.55  # of normal speed
const STAND_HEIGHT := 1.75
const CROUCH_HEIGHT := 1.15
const MAX_HFOV := 96.0  # degrees across. A wider view than this stretches things at the edges of an ultrawide screen.
const GRENADES_MAX := 3
const PLATES_MAX := 5  # spare plates carried
const PLATE_TIME := 1.0  # seconds to put one on
const FOVS := [60.0, 70.0, 80.0, 50.0]  # vertical degrees; 60 was the comfortable one in earlier tests
const SENS := [0.0022, 0.003, 0.0015]
const BASE_SENS := 0.0022  # radians per mouse count at a sensitivity of 1.0

var cam: Camera3D
var yaw := 0.0
var pitch := 0.0
var fov_i := 0
var sens_i := 0
var fov := 60.0  # vertical degrees; the settings menu sets it
var sens := BASE_SENS
var ads_sens := 1.0  # times the sensitivity while aiming down a sight
var drop := ""  # "" on foot; "plane" riding in; "fall" in free fall; "chute" under the parachute
var above := 0.0  # metres to whatever is straight below, while dropping
var chute_opens := 0
var _drop_t := 0.0
var _chute: MeshInstance3D
var _wind: AudioStreamPlayer
var frozen := false  # shots and the benchmark drive the view themselves
var kick := Vector2.ZERO  # recoil added to the view: x up, y sideways, in radians
var sway := Vector2.ZERO  # the sight's drift while aiming, set by the gun: x sideways, y up
var kick_recover := 0.12  # radians per second the view settles back; the gun in hand sets it
var zoom := 1.0  # the gun sets it while aiming down the sight
var speed_scale := 1.0  # the gun slows the player while aiming
var hold_sprint := false  # the gun sets it: no sprinting while firing or aiming
var sprinting := false
var step_phase := 0.0  # 0..1 through one step; the gun bobs on the same beat
var health := 100.0
var armor := 0.0  # takes damage before health does
var medkits := 0
var grenades := 0
var throwing := false  # a grenade is in the other hand; blasts.gd sets it
var healing := 0.0  # seconds left on the medkit being used
var plates := 0  # spare plates carried, put on with 4
var plating := 0.0  # seconds left on the plate being put on
var crouching := false
var tac := false  # tactical sprinting now
var tac_left := TAC_TIME
var sliding := 0.0  # seconds left of the slide
var mantling := 0.0  # seconds left of the climb
var eye_y := 1.62  # where the eye is now; bots look and aim by it
var invulnerable := false  # the benchmark must not end with the player down
var view_motion := true  # the small step bob and landing dip of the view; off if it causes motion sickness
var _kick_goal := Vector2.ZERO
var _dip := 0.0
var _dip_speed := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
var _steps := {}  # a player for each surface and pace
var _cap: CapsuleShape3D
var _col: CollisionShape3D
var _hurt_sound: AudioStreamPlayer
var _kit := {}  # plate going on, wound being dressed, armour giving way
var _ctrl_was := false
var _jump_was := false
var _shift_at := -10.0  # when Shift last went down, for the double tap
var _slide_dir := Vector2.ZERO
var _slide_speed := 0.0
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_time := 1.0
var _mantle_dir := Vector3.ZERO
var _slide_sound: AudioStreamPlayer


func _ready() -> void:
	_col = CollisionShape3D.new()
	_cap = CapsuleShape3D.new()
	_cap.radius = 0.35
	_cap.height = STAND_HEIGHT
	_col.shape = _cap
	_col.position.y = STAND_HEIGHT * 0.5
	add_child(_col)
	# The camera follows the interpolated body every rendered frame, so movement
	# stays smooth at display rates above the physics tick.
	cam = Camera3D.new()
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = FOVS[0]
	cam.near = 0.08
	cam.far = 3000.0
	add_child(cam)
	cam.current = true
	floor_snap_length = 0.35  # stays on a stair going down, where it would otherwise hop
	for surface: String in Ground.SURFACES:
		for pace: String in ["walk", "run"]:
			var p := AudioStreamPlayer.new()
			p.stream = Sfx.steps(surface, pace)
			p.max_polyphony = 3
			add_child(p)
			_steps[surface + pace] = p
	_hurt_sound = AudioStreamPlayer.new()
	_hurt_sound.stream = Sfx.thud(0.14, 80.0)
	_hurt_sound.volume_db = -2.0
	add_child(_hurt_sound)
	for name: String in ["plate_on", "heal", "plate_break"]:
		_kit[name] = AudioStreamPlayer.new()
		_kit[name].stream = Sfx.single(name)
		_kit[name].volume_db = -3.0
		add_child(_kit[name])
	_slide_sound = AudioStreamPlayer.new()
	_slide_sound.stream = Sfx.swish()
	_slide_sound.volume_db = -9.0
	_slide_sound.pitch_scale = 0.55
	add_child(_slide_sound)
	_wind = AudioStreamPlayer.new()
	_wind.stream = Sfx.wind()
	add_child(_wind)
	# The parachute: a canopy overhead and four lines down to the shoulders, seen by looking up.
	var k := Kit.new()
	k.frustum(Vector3(0, 7.2, 0), Vector2(8.0, 8.0), Vector2(4.6, 4.6), 1.7, Color("e8843a"))
	k.box(Vector3(0, 7.25, 0), Vector3(8.1, 0.12, 1.6), Color("f4f1ea"))
	k.box(Vector3(0, 7.25, 0), Vector3(1.6, 0.12, 8.1), Color("f4f1ea"))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		k.tube(Vector3(corner.x * 3.8, 7.2, corner.y * 3.8), Vector3(corner.x * 0.3, 1.5, 0.0), 0.02, 0.02, 3, Color("2c3136"))
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = 1.0
	cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # lit cloth would be black from underneath
	_chute = MeshInstance3D.new()
	_chute.mesh = k.commit({"solid": cloth})
	_chute.visible = false
	add_child(_chute)
	stepped.connect(func(fast: bool) -> void:
		_footfall(-24.0 if crouching else -8.0 if tac else -11.0 if fast else -14.0, fast)
		# Ducked, nobody hears a thing: that is the quiet way to move.
		made_noise.emit(0.0 if crouching else NOISE_TAC if tac else NOISE_SPRINT if fast else NOISE_JOG))
	landed.connect(func(speed: float) -> void:
		_footfall(clampf(-14.0 + speed, -12.0, -3.0), true)
		if speed > 4.0:
			made_noise.emit(NOISE_LAND))


## Stand at `pos` and look toward `target`.
func place(pos: Vector3, target: Vector3) -> void:
	position = pos
	_end_drop()
	sliding = 0.0
	mantling = 0.0
	tac = false
	set_crouch(false)
	eye_y = EYE.y
	var d := target - (pos + EYE)
	yaw = atan2(-d.x, -d.z)
	pitch = atan2(d.y, Vector2(d.x, d.z).length())
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_sync_camera(pos)


func cycle_fov() -> float:
	fov_i = (fov_i + 1) % FOVS.size()
	fov = FOVS[fov_i]
	return fov


func cycle_sens() -> int:
	sens_i = (sens_i + 1) % SENS.size()
	sens = SENS[sens_i]
	return sens_i


func _unhandled_input(e: InputEvent) -> void:
	if Keys.code_of(e) != 0 and not frozen:
		if Keys.hit(e, "medkit"):
			use_medkit()
		elif Keys.hit(e, "plate"):
			use_plate()
		elif Keys.hit(e, "crouch"):
			if sprinting:
				slide()
			else:
				set_crouch(not crouching)
		elif Keys.hit(e, "sprint"):
			var now := Time.get_ticks_msec() / 1000.0
			if now - _shift_at < 0.32:
				tac_sprint()
			_shift_at = now
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not frozen:
		# Zoomed in, the same hand movement should cover the same distance on screen.
		var turn := sens / zoom * (ads_sens if zoom > 1.01 else 1.0)
		yaw -= e.relative.x * turn
		pitch = clampf(pitch - e.relative.y * turn, -1.45, 1.45)


## A bot's shot landed. `from` is where it was fired from, for the direction marker.
func hurt(amount: float, from: Vector3) -> void:
	if health <= 0.0 or invulnerable:
		return
	var soaked := minf(armor, amount)
	armor -= soaked
	if soaked > 0.0 and armor <= 0.0:
		_kit["plate_break"].play()
	health = maxf(0.0, health - (amount - soaked))
	_hurt_sound.play()
	add_kick(deg_to_rad(randf_range(0.3, 0.6)), deg_to_rad(randf_range(-0.5, 0.5)))  # a hit jolts the aim
	hurt_from.emit(from)
	if health <= 0.0:
		frozen = true
		died.emit()


## Ducks or stands. Standing is refused under something too low to stand beneath.
func set_crouch(on: bool) -> void:
	if on == crouching:
		return
	if not on:
		var up := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, CROUCH_HEIGHT, 0), global_position + Vector3(0, STAND_HEIGHT + 0.1, 0), 1, [get_rid()])
		if is_inside_tree() and not get_world_3d().direct_space_state.intersect_ray(up).is_empty():
			return
	crouching = on
	_cap.height = CROUCH_HEIGHT if on else STAND_HEIGHT
	_col.position.y = _cap.height * 0.5


func hands_busy() -> bool:
	return healing > 0.0 or plating > 0.0 or mantling > 0.0 or throwing or drop != ""


## Riding in the plane: whoever flies it moves the body.
func board() -> void:
	drop = "plane"
	velocity = Vector3.ZERO
	set_crouch(false)


## Out of the plane, keeping some of its speed.
func jump_out(carry: Vector3) -> void:
	if drop == "plane":
		start_fall(carry * 0.2 + Vector3(0, -6.0, 0))


func start_fall(v := Vector3(0, -10.0, 0)) -> void:
	drop = "fall"
	_drop_t = 0.0
	velocity = v
	_wind.play()


func open_chute() -> void:
	if drop != "fall":
		return
	drop = "chute"
	chute_opens += 1
	_chute.visible = true
	velocity.y *= 0.35  # the canopy catches
	_dip = -0.12
	_slide_sound.pitch_scale = 0.4
	_slide_sound.play()


## The fall and the glide: W A S D steer, looking down dives, Space opens the parachute.
func _drop_move(dt: float) -> void:
	if drop == "plane":
		return
	_drop_t += dt
	var input := Vector2.ZERO
	if Keys.down("forward"):
		input.y -= 1
	if Keys.down("back"):
		input.y += 1
	if Keys.down("left"):
		input.x -= 1
	if Keys.down("right"):
		input.x += 1
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var want := fwd * -input.y + Vector3(cos(yaw), 0, -sin(yaw)) * input.x
	if want.length() > 1.0:
		want = want.normalized()
	var ray := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 800.0, 1 | 8, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	above = global_position.y - float(hit["position"].y) if hit else 800.0
	var space := Keys.down("jump")
	if drop == "fall":
		var dive := clampf(-pitch / 1.2, 0.0, 1.0)  # looking down goes down faster and less far
		var glide := FALL_GLIDE * (1.0 - dive * 0.6)
		var flat := want * glide if want != Vector3.ZERO else fwd * glide * 0.25 * (1.0 - dive)
		velocity = velocity.move_toward(Vector3(flat.x, -lerpf(FALL_SINK * 0.8, FALL_SINK * 1.25, dive), flat.z), 40.0 * dt)
		if above < CHUTE_AUTO or (space and not _jump_was and _drop_t > 0.6):
			open_chute()
	else:
		var flat := want * CHUTE_GLIDE if want != Vector3.ZERO else fwd * 2.0
		velocity = velocity.move_toward(Vector3(flat.x, -CHUTE_SINK, flat.z), 30.0 * dt)
	_jump_was = space
	_wind.volume_db = lerpf(-34.0, -9.0, clampf(velocity.length() / 50.0, 0.0, 1.0))
	move_and_slide()
	if is_on_floor():
		_end_drop()
		landed.emit(3.0)
		_was_on_floor = true
		_jump_was = true
		velocity = Vector3.ZERO


func _end_drop() -> void:
	drop = ""
	if _chute != null:
		_chute.visible = false
		_wind.stop()


## The faster sprint, while there is some left and Shift stays down.
func tac_sprint() -> void:
	if tac_left > 0.4 and not crouching:
		tac = true


## Drops into a slide along the way the player is running.
func slide() -> bool:
	var flat := Vector2(velocity.x, velocity.z)
	if sliding > 0.0 or mantling > 0.0 or not is_on_floor() or flat.length() < JOG:
		return false
	set_crouch(true)
	sliding = SLIDE_TIME
	_slide_dir = flat.normalized()
	_slide_speed = flat.length() * 1.12
	tac = false
	_dip_speed -= 0.5
	_slide_sound.pitch_scale = 0.55
	_slide_sound.play()
	made_noise.emit(NOISE_SLIDE)
	return true


## Climbs onto or over what is in front, if it is between knee and reach height and there is
## room on top: a wall, a crate, a window sill. Returns whether a climb began.
func mantle() -> bool:
	if mantling > 0.0 or not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var fwd := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
	var hit := {}
	for h: float in [0.3, 0.9, 1.4]:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, h, 0), global_position + Vector3(0, h, 0) + fwd * 0.95, 1, [get_rid()])
		hit = space.intersect_ray(q)
		if not hit.is_empty():
			break
	if hit.is_empty():
		return false
	var normal: Vector3 = hit["normal"]
	var into := Vector3(-normal.x, 0, -normal.z)
	if absf(normal.y) > 0.4 or into.length() < 0.5 or into.normalized().dot(fwd) < 0.5:
		return false
	into = into.normalized()
	var face: Vector3 = hit["position"]
	# The top of it, found from above just behind its face.
	var probe := face + into * 0.12
	var down := PhysicsRayQueryParameters3D.create(Vector3(probe.x, global_position.y + MANTLE_HIGH + 0.3, probe.z), Vector3(probe.x, global_position.y + 0.3, probe.z), 1, [get_rid()])
	var top := space.intersect_ray(down)
	if top.is_empty():
		return false
	var top_y: float = top["position"].y
	var rise := top_y - global_position.y
	if rise < MANTLE_LOW or rise > MANTLE_HIGH:
		return false
	# The way over must be open: nothing between the player and the far side, just above the top.
	var end := Vector3(face.x, top_y + 0.04, face.z) + into * 0.8
	var over := PhysicsRayQueryParameters3D.create(Vector3(global_position.x, top_y + 0.3, global_position.z), end + Vector3(0, 0.26, 0), 1, [get_rid()])
	if not space.intersect_ray(over).is_empty():
		return false
	if not _fits(space, end, CROUCH_HEIGHT):
		return false
	if not _fits(space, end, STAND_HEIGHT):
		set_crouch(true)  # through a window: ducked
	if sliding > 0.0:
		sliding = 0.0
	_mantle_from = global_position
	_mantle_to = end
	_mantle_dir = into
	_mantle_time = 0.26 + rise * 0.2
	mantling = _mantle_time
	velocity = Vector3.ZERO
	tac = false
	_dip_speed -= 0.35
	return true


func _fits(space: PhysicsDirectSpaceState3D, at: Vector3, height: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.33
	shape.height = height
	var q := PhysicsShapeQueryParameters3D.new()
	shape.height = height - 0.1
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, height * 0.5 + 0.1, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return space.intersect_shape(q, 1).is_empty()


## Puts on one spare plate. Holding 4 keeps going until the armour is full.
func use_plate() -> bool:
	if plates <= 0 or armor >= ARMOR_MAX or health <= 0.0 or hands_busy():
		return false
	plates -= 1
	plating = PLATE_TIME
	_kit["plate_on"].play()
	return true


func use_medkit() -> bool:
	if medkits <= 0 or health >= 100.0 or health <= 0.0 or hands_busy():
		return false
	medkits -= 1
	healing = HEAL_TIME
	_kit["heal"].play()
	return true


## Health lost to the circle. It goes past the armour and shows no direction.
func burn(amount: float) -> void:
	if health <= 0.0 or invulnerable:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		frozen = true
		died.emit()


func revive() -> void:
	tac = false
	tac_left = TAC_TIME
	sliding = 0.0
	mantling = 0.0
	health = 100.0
	armor = 2.0 * PLATE  # two plates on at the start, as in Warzone
	plates = 0
	plating = 0.0
	medkits = 0
	grenades = 1
	healing = 0.0
	frozen = false


## Recoil from a shot. The view eases up to it and then settles back to where it was aimed.
func add_kick(up: float, side: float) -> void:
	_kick_goal += Vector2(up, side)


func _process(dt: float) -> void:
	kick = kick.lerp(_kick_goal, 1.0 - exp(-dt * 45.0))
	_kick_goal = _kick_goal.move_toward(Vector2.ZERO, kick_recover * dt)
	_dip_speed += (-_dip * 180.0 - _dip_speed * 22.0) * dt
	_dip += _dip_speed * dt
	eye_y = lerpf(eye_y, CROUCH_EYE if crouching else EYE.y, 1.0 - exp(-dt * 14.0))
	# The setting is the view's height in degrees. On an ultrawide screen that would make the
	# view so wide that things near the edges stretch, so its width is capped.
	var size := get_viewport().get_visible_rect().size
	var half := minf(tan(deg_to_rad(fov) * 0.5), tan(deg_to_rad(MAX_HFOV) * 0.5) * size.y / size.x)
	cam.fov = rad_to_deg(2.0 * atan(half / zoom))
	_sync_camera(get_global_transform_interpolated().origin)


func _sync_camera(origin: Vector3) -> void:
	var motion := Vector3.ZERO
	if view_motion:
		var pace := clampf(Vector2(velocity.x, velocity.z).length() / JOG, 0.0, 1.4) * float(is_on_floor())
		motion.y = _dip - absf(sin(step_phase * PI)) * 0.018 * pace / zoom
	cam.global_position = origin + Vector3(0, eye_y, 0) + motion
	cam.rotation = Vector3(pitch + kick.x + sway.y, yaw + kick.y + sway.x, 0)


func _physics_process(dt: float) -> void:
	if healing > 0.0:
		healing -= dt
		if healing <= 0.0 and health > 0.0:
			health = minf(100.0, health + HEAL)
	if plating > 0.0:
		plating -= dt
		if plating <= 0.0 and health > 0.0:
			armor = minf(ARMOR_MAX, armor + PLATE)
			if Keys.down("plate"):
				use_plate()
	if frozen:
		return
	if drop != "":
		_drop_move(dt)
		return
	if mantling > 0.0:  # the climb carries the body; nothing else moves it
		mantling -= dt
		var t := 1.0 - clampf(mantling / _mantle_time, 0.0, 1.0)
		var flat_t := smoothstep(0.35, 1.0, t)
		global_position = Vector3(lerpf(_mantle_from.x, _mantle_to.x, flat_t), lerpf(_mantle_from.y, _mantle_to.y, smoothstep(0.0, 0.7, t)), lerpf(_mantle_from.z, _mantle_to.z, flat_t))
		if mantling <= 0.0:
			velocity = _mantle_dir * JOG * 0.8
			_was_on_floor = true
		return
	var input := Vector2.ZERO
	if Keys.down("forward"):
		input.y -= 1
	if Keys.down("back"):
		input.y += 1
	if Keys.down("left"):
		input.x -= 1
	if Keys.down("right"):
		input.x += 1
	var on_floor := is_on_floor()
	var ctrl := Keys.down("duck")  # Left Ctrl ducks while it is held; C toggles
	if ctrl != _ctrl_was:
		set_crouch(ctrl)
		_ctrl_was = ctrl
	var jump := Keys.down("jump")
	var shift := Keys.down("sprint")
	# Space climbs what is in front before it jumps: on the press, or held while in the air against a ledge.
	if jump and input.y <= 0 and (not _jump_was or not on_floor) and mantle():
		_jump_was = true
		return
	if sliding > 0.0:
		sliding -= dt
		_slide_speed = move_toward(_slide_speed, SLIDE_END, (SPRINT * 1.12 - SLIDE_END) / SLIDE_TIME * dt)
		var steer := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, 0)
		_slide_dir = (_slide_dir + Vector2(steer.x, steer.z) * dt * 0.9).normalized()
		if jump and not _jump_was:  # a jump cuts the slide short and stands up
			sliding = 0.0
		if sliding <= 0.0 or not on_floor:
			sliding = 0.0
			if jump or (shift and input.y < 0):
				set_crouch(false)
	elif crouching and (jump or (shift and input.y < 0)):  # jumping or sprinting stands up first
		set_crouch(false)
		jump = false
	sprinting = shift and input.y < 0 and on_floor and not hold_sprint and sliding <= 0.0
	var dir := (Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)).normalized()
	sprinting = sprinting and not crouching
	tac = tac and sprinting and tac_left > 0.0
	tac_left = maxf(0.0, tac_left - dt) if tac else minf(TAC_TIME, tac_left + dt * TAC_TIME / TAC_RECHARGE)
	var want := Vector2(dir.x, dir.z) * (TAC_SPRINT if tac else SPRINT if sprinting else JOG) * speed_scale * (CROUCH_SPEED if crouching else 1.0)
	if sliding > 0.0:
		want = _slide_dir * _slide_speed
	var flat := Vector2(velocity.x, velocity.z).move_toward(want, (GROUND_ACCEL if on_floor else AIR_ACCEL) * dt)
	_jump_was = jump
	velocity.x = flat.x
	velocity.z = flat.y
	if on_floor:
		velocity.y = 7.0 if jump else -0.5
		if not _was_on_floor:
			_dip_speed -= minf(_fall_speed * 0.09, 0.9)
			landed.emit(_fall_speed)
		step_phase += (0.0 if sliding > 0.0 else flat.length()) * dt / (STRIDE * (1.25 if sprinting else 1.0))
		if step_phase >= 1.0:
			step_phase -= 1.0
			stepped.emit(sprinting)
		elif flat.length() < 0.5:
			step_phase = 0.0
	else:
		velocity.y -= GRAVITY * dt
		_fall_speed = -velocity.y
	_was_on_floor = on_floor
	move_and_slide()


func _footfall(db: float, hard: bool) -> void:
	var surface := Ground.surface(global_position, get_world_3d().direct_space_state)
	var p: AudioStreamPlayer = _steps[surface + ("run" if hard else "walk")]
	p.volume_db = db
	p.pitch_scale = randf_range(0.94, 1.06)
	p.play()
