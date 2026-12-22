extends Node
## Plays the scenes of the short film on the README, one a run, the same way every time. `tools/film.sh`
## records them and joins them. Everything in them is the game as it is played: keys are pressed, rounds
## fly, bots fall when they are hit.

const Town := preload("res://src/town.gd")
const Island := preload("res://src/world/island.gd")

var town: Town
var _look := Callable()  # where the player turns to, asked again every frame
var _quick := 6.0  # how fast
var _held := {}
var _firing := false
var _next := 0.0


func play(scene: String) -> void:
	seed(5)
	AudioServer.set_bus_mute(0, false)
	town.hud.visible = false
	town.player.invulnerable = true
	for i in town.gun.reserve.size():
		town.gun.reserve[i] = int(town.gun.Weapons.LIST[i]["mag"]) * 4
	town.crosshair.clear()
	match scene:
		"drop":
			await _drop()
		"fight":
			await _fight()
		"scope":
			await _scope()
		"grenade":
			await _grenade()
		"title":
			await _title()
		_:
			print("FILM has no scene called ", scene)
	print("FILM cut %d" % Engine.get_process_frames())
	get_tree().quit()


func _action() -> void:
	print("FILM action %d" % Engine.get_process_frames())


func _process(dt: float) -> void:
	for code: Key in _held:  # a window that is not in front lets go of its keys
		if not Input.is_physical_key_pressed(code):
			_key(code, true)
	if _look.is_valid():
		var to: Vector3 = _look.call() - town.player.cam.global_position
		var ease := 1.0 - exp(-dt * _quick)
		town.player.yaw = lerp_angle(town.player.yaw, atan2(-to.x, -to.z), ease)
		town.player.pitch = lerpf(town.player.pitch, atan2(to.y, Vector2(to.x, to.z).length()), ease)
	_next -= dt
	if _firing and _next <= 0.0 and town.gun.ammo[town.gun.index] > 0:
		town.gun.fire()
		_next = 60.0 / float(town.gun.spec["rpm"])


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _hold(code: Key) -> void:
	_held[code] = true


func _let_go(code: Key) -> void:
	_held.erase(code)
	_key(code, false)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Puts a bot somewhere, awake or not, with its armour off so that a burst is enough.
func _cast(i: int, at: Vector3, towards: Vector3, awake: bool) -> CharacterBody3D:
	var b := town.bots[i]
	b.global_position = at
	b.reset_physics_interpolation()
	b.face(atan2(towards.x - at.x, towards.z - at.z) + PI)
	b.passive = not awake
	b.armor = 0.0
	return b


## Where to aim at a bot: ahead of one that runs, by as much as the turning lags behind.
func _chest(b: CharacterBody3D) -> Callable:
	return func() -> Vector3: return b.global_position + Vector3(0, 1.2, 0) + Vector3(b.velocity.x, 0, b.velocity.z) * (1.0 / _quick + 0.03)


## Out of the plane, down through the air, the parachute opens over the island.
func _drop() -> void:
	town._scripted = false
	await town._start_match()
	town.player.invulnerable = true
	town._set_tod(0.12)
	town.DROP_FROM = Vector3(-330.0, 250.0, 118.0)
	town.DROP_TO = Vector3(20.0, 250.0, -10.0)
	var dir := (town.DROP_TO - town.DROP_FROM).normalized()
	town._plane.rotation.y = atan2(-dir.x, -dir.z)
	town._drop_t = 0.0
	var spot := Vector3(0.0, 0.0, -5.0)
	town.player.place(town.DROP_FROM, spot)
	town.player.board()
	_look = func() -> Vector3: return spot
	_quick = 2.0
	# Others are on their way down between here and the town.
	for i in 16:
		var on := town.DROP_FROM + dir * (165.0 + i * 5.0) + Vector3(-dir.z, 0, dir.x) * (((i * 7) % 16) - 7.5) * 7.0
		town.bots[i].begin_drop(0.0, Vector3(on.x, 236.0 - (i * 5) % 9 * 7.0, on.z), Vector3(on.x + 40.0, 0.1, on.z - 14.0))
	await _wait(2.6)
	_action()
	await _wait(0.4)
	town.player.jump_out(dir * town.DROP_SPEED)
	_hold(KEY_W)
	await _wait(1.8)
	town.player.open_chute()
	await _wait(1.8)


## A run into the plaza at dusk and a fight with three bots.
func _fight() -> void:
	town._set_tod(0.72)
	town.player.place(Vector3(3.0, 0.1, 37.0), Vector3(3.0, 1.6, 10.0))
	town.player.frozen = false
	town.gun.modify(0, {"grip": 2, "mag": 3})
	town.gun.select(0)
	var cast: Array[CharacterBody3D] = [
		_cast(0, Vector3(0.0, 0.1, 6.0), Vector3(3.0, 0.0, 30.0), false),
		_cast(1, Vector3(8.0, 0.1, 9.0), Vector3(3.0, 0.0, 30.0), false),
		_cast(2, Vector3(-6.0, 0.1, 12.0), Vector3(3.0, 0.0, 30.0), false),
	]
	_look = func() -> Vector3: return Vector3(3.0, 1.6, 8.0)
	_hold(KEY_W)
	_hold(KEY_SHIFT)
	await _wait(0.9)
	_action()
	await _wait(1.0)
	for b in cast:
		b.foe = town.player
		b.passive = false
	_let_go(KEY_SHIFT)
	_quick = 11.0
	for b in cast:
		_look = _chest(b)
		town.gun.force_aim = true
		await _wait(0.4)
		_firing = true
		var spent := 0.0
		while b.health > 0.0 and spent < 1.4:
			await get_tree().process_frame
			spent += get_process_delta_time()
		_firing = false
		_let_go(KEY_W)
		await _wait(0.15)
	town.gun.force_aim = false
	await _wait(0.8)


## One shot through the scope.
func _scope() -> void:
	town._set_tod(0.3)
	town.player.place(Vector3(3.0, 0.1, 40.0), Vector3(3.0, 1.5, 4.0))
	town.player.frozen = false
	town.gun.select(3)
	var b := _cast(0, Vector3(-0.6, 0.1, -9.0), Vector3(20.0, 0.0, -9.0), false)
	await _wait(1.6)
	_look = func() -> Vector3: return b.global_position + Vector3(0, 1.66, 0)
	_quick = 4.0
	_action()
	await _wait(0.4)
	town.gun.force_aim = true
	_hold(KEY_SHIFT)
	await _wait(1.5)
	town.gun.fire()
	await _wait(1.0)


## A grenade over the plaza at night, among bots that see it coming.
func _grenade() -> void:
	town._set_tod(1.0)
	town.player.place(Vector3(3.0, 0.1, 25.0), Vector3(3.0, 0.4, 12.0))
	town.player.frozen = false
	town.player.grenades = 2
	town.gun.select(0)
	town.blasts.scripted = true
	await _wait(1.2)
	var held := 2.4
	var end: Vector3 = town.blasts.path(town.blasts._from(), town.blasts._way(), town.blasts.FUSE - held)[-1]
	for i in 3:
		_cast(i, Vector3(end.x, 0.1, end.z) + [Vector3(-1.6, 0, -0.8), Vector3(1.8, 0, -0.4), Vector3(0.3, 0, -2.4)][i], Vector3([3.0, -9.0, 14.0][i], 0.0, [30.0, 12.0, 0.0][i]), false)
	town.blasts.pull()
	await _wait(held - 0.9)
	_action()
	await _wait(0.9)
	town.blasts.throw_it()
	var t := 0.0
	while not town.blasts.live.is_empty() and t < 5.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await _wait(1.3)


## The title, for the end.
func _title() -> void:
	town._scripted = false
	await town._to_title()
	await _wait(1.0)
	_action()
	await _wait(2.6)
