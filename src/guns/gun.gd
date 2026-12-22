extends Node3D
## The gun in the player's hands: its model, firing, light per-gun recoil, and everything
## that sells a hit. It is a child of the player's camera; effects that stay in the world
## (marks, dust, shells) are parented to `world`. The rounds themselves fly in rounds.gd, which hands
## each one back to `landed` when it gets somewhere.

signal hit_confirmed(kind: String)  # "body", "limb", "head", "kill", "headkill" or "plate"
signal fired
signal kill_made(head: bool, metres: float, by: String)

const Weapons := preload("res://src/guns/weapons.gd")
const Kit := preload("res://src/world/mesh_kit.gd")
const Model := preload("res://src/guns/gun_model.gd")
const GLOVE := Color("2b2d31")
const SLEEVE := Color("59663c")
const Sfx := preload("res://src/sfx.gd")
const Ground := preload("res://src/world/ground.gd")
const Keys := preload("res://src/ui/keys.gd")
## Scenery and hit zones, not the bots' walking capsules.
const MEETS := 1 | 4 | 8 | 16 | 32
## Which result of a shot counts for more, when several pellets land.
const RANK := ["", "plate", "limb", "body", "head", "kill"]
## How each gun's moving part goes after a shot: [metres back, seconds before it starts, seconds
## there and back]. The pump and the bolt are worked by hand, after the shot.
const ACTIONS := {"rifle": [0.025, 0.0, 0.07], "pistol": [0.035, 0.0, 0.09], "smg": [0.02, 0.0, 0.06], "lmg": [0.022, 0.0, 0.07], "shotgun": [0.09, 0.14, 0.42], "sniper": [0.07, 0.3, 0.75], "knife": [0.0, 0.0, 1.0]}
## What a reload sounds like, as [share of the way through, sound, pitch]: light guns click high,
## heavy ones low, and the shotgun takes its shells one at a time.
const RELOADS := {
	"rifle": [[0.22, "mag_out", 1.0], [0.62, "mag_in", 1.0], [0.88, "rack", 1.0]],
	"pistol": [[0.2, "mag_out", 1.35], [0.6, "mag_in", 1.35], [0.86, "rack", 1.4]],
	"smg": [[0.22, "mag_out", 1.18], [0.6, "mag_in", 1.18], [0.86, "rack", 1.2]],
	"sniper": [[0.2, "mag_out", 0.8], [0.58, "mag_in", 0.8], [0.8, "rack", 0.7], [0.9, "rack", 0.85]],
	"lmg": [[0.14, "rack", 0.6], [0.3, "mag_out", 0.65], [0.62, "mag_in", 0.6], [0.78, "shell", 0.8], [0.92, "rack", 0.65]],
	"shotgun": [[0.14, "shell", 1.0], [0.3, "shell", 1.04], [0.46, "shell", 0.97], [0.62, "shell", 1.02], [0.86, "rack", 0.8]],
	"knife": [],
}
const RESTS := {"rifle": Vector3(0.2, -0.2, -0.36), "pistol": Vector3(0.16, -0.19, -0.5), "smg": Vector3(0.19, -0.2, -0.4), "sniper": Vector3(0.2, -0.2, -0.42), "knife": Vector3(0.2, -0.2, -0.42), "shotgun": Vector3(0.2, -0.2, -0.38), "lmg": Vector3(0.21, -0.22, -0.36)}
## Where the gun sits while aiming: its sight on the centre of the view.
const AIMED := {"rifle": Vector3(0, -0.075, -0.4), "pistol": Vector3(0, -0.05, -0.38), "smg": Vector3(0, -0.092, -0.3), "sniper": Vector3(0.02, -0.15, -0.5), "knife": Vector3(0.2, -0.2, -0.42), "shotgun": Vector3(0, -0.062, -0.4), "lmg": Vector3(0, -0.102, -0.42)}
const MUZZLES := {"rifle": Vector3(0, 0.005, -0.64), "pistol": Vector3(0, 0.012, -0.2), "smg": Vector3(0, 0.005, -0.33), "sniper": Vector3(0, 0.005, -0.8), "knife": Vector3(0, 0.05, -0.2), "shotgun": Vector3(0, 0.012, -0.7), "lmg": Vector3(0, 0.005, -0.74)}

var player: CharacterBody3D
var world: Node3D
var rounds: Node3D
var last_hit := ""  # what the last round to land did, for the scripted runs
var index := 0
var spec: Dictionary
var ammo: Array[int] = []
var spread := 0.0  # degrees, read by the crosshair
var reloading := 0.0  # seconds left
var aim := 0.0  # 0 at the hip .. 1 fully down the sight; the crosshair reads it
var force_aim := false  # the scripted runs aim without a mouse

var slots: Array[int] = [Weapons.START]  # the guns carried, two at most
var slot := 0
var reserve: Array[int] = []  # spare rounds per gun, outside the magazine
var fitted: Array[Dictionary] = []  # what each gun carried was modified with: {slot: place in Weapons.PARTS}
var infinite := false  # the scripted runs reload without spending rounds

var _cooldown := 0.0
var _blocked := true  # the click that captures the mouse must not also fire
var _trigger_was := false
var _punch := 0.0
var _racked := true
## What the player did this match, for the result screen.
var stats := {"shots": 0, "hits": 0, "heads": 0, "damage": 0.0, "longest": 0.0}
var _burst := 0  # shots fired in this pull of the trigger; it picks the place on the recoil path
var _since_shot := 9.0
var _sprint_out := 0.0  # seconds until the gun is ready after a sprint
var _tilt := 0.0
var _roll := 0.0
var _stage := 0  # which reload sounds have played
var _reload_time := 1.0
var _sway_t := 0.0
var breath := 4.0  # seconds of steady aim left on a scope
var holding_breath := false
var _raise := 0.0
var _walk := 0.0
var _run := 0.0
var swings := 0
var _stab := false  # a quick melee is waiting for the blade to come up
var _back_to := -1  # the gun to return to after a quick melee
var _slash := 0.0  # 1 at the start of a swing, 0 when it is over
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _models: Array[Node3D] = []
var _flash: MeshInstance3D
var _flash_light: OmniLight3D
var _flash_t := 0.0
var _marks: Array[MeshInstance3D] = []
var _puffs: Array[CPUParticles3D] = []
var _shells: Array[Dictionary] = []
var _next := {"mark": 0, "puff": 0, "shell": 0}
var _shot_sounds: Array[AudioStream] = []
var _tails: Array[AudioStreamPlayer] = []  # each gun's shot coming back from open country
var _rooms: Array[AudioStreamPlayer] = []  # and off the walls of a room
var _tail_due := false
var _players := {}


func setup(p_player: CharacterBody3D, p_world: Node3D) -> void:
	player = p_player
	world = p_world
	for w: Dictionary in Weapons.LIST:
		ammo.append(w["mag"])
		reserve.append(0)
		fitted.append({})
		_models.append(_build_model(w["shape"], []))
		var s: Dictionary = w["sound"]
		var taped := Sfx.recorded(w["shape"])  # a recording of a real shot where there is one
		_shot_sounds.append(taped if taped != null else Sfx.shot(s["length"], s["thump"], s["crack"]))
		_tails.append(_echo(Sfx.single(str(w["shape"]) + "_tail"), float(w.get("loud", 0.0)), 3))
		_rooms.append(_echo(Sfx.single(str(w["shape"]) + "_room"), float(w.get("loud", 0.0)), 10))
	_build_effects()
	_sound("shot", null, -7.0, 8)
	_sound("body", Sfx.thud(0.09, 150.0), -3.0, 4)
	_sound("tick", Sfx.tones([2100.0, 3150.0], 0.07, 60.0, 0.5), -5.0, 4)
	_sound("head", Sfx.tones([2900.0, 4350.0, 5800.0], 0.12, 38.0, 0.6), -3.0, 4)
	_sound("kill", Sfx.tones([880.0, 1320.0, 1760.0], 0.3, 13.0, 0.3), -3.0, 2)
	_sound("plate", Sfx.tones([1240.0, 1975.0, 2890.0, 3460.0], 0.6, 7.0, 0.8), -4.0, 4)
	_sound("swish", Sfx.swish(), -6.0, 3)
	_sound("click", Sfx.recorded("click"), -4.0, 2)
	_sound("mag_out", Sfx.recorded("mag_out"), -4.0, 2)
	_sound("mag_in", Sfx.recorded("mag_in"), -4.0, 2)
	_sound("rack", Sfx.recorded("rack"), -4.0, 3)
	_sound("shell", Sfx.recorded("shell"), -4.0, 3)
	select(0)


func select(i: int) -> void:
	if i < 0 or i >= Weapons.LIST.size():
		return
	index = i
	spec = Weapons.tuned(i, fitted[i])
	reloading = 0.0
	_burst = 0
	_tail_due = false
	aim = 0.0
	_raise = 1.0
	spread = spec["spread"]
	for m in _models.size():
		_models[m].visible = m == i
	(_players["shot"] as AudioStreamPlayer).stream = _shot_sounds[i]
	(_players["shot"] as AudioStreamPlayer).volume_db = float(spec.get("loud", -7.0))
	var muzzle: Vector3 = MUZZLES[spec["shape"]]
	_flash.position = muzzle + Vector3(0, 0, -0.06)
	_flash_light.position = muzzle + Vector3(0, 0.05, -0.2)
	player.kick_recover = deg_to_rad(spec["recover"])


func refill() -> void:
	for i in ammo.size():
		ammo[i] = Weapons.tuned(i, fitted[i])["mag"]
	reloading = 0.0


## Makes gun `i` the plain one or a modified one: its numbers and its look.
func modify(i: int, parts: Dictionary) -> void:
	if parts == fitted[i]:
		return
	fitted[i] = parts.duplicate()
	_models[i].queue_free()
	_models[i] = _build_model(Weapons.LIST[i]["shape"], parts.values().map(func(p: int) -> String: return Weapons.PARTS[p]["look"]))
	_models[i].visible = i == index
	if i == index:
		spec = Weapons.tuned(i, parts)


## What a round starts with: the starting gun, a full magazine and a few spare rounds.
func reset_loadout() -> void:
	stats = {"shots": 0, "hits": 0, "heads": 0, "damage": 0.0, "longest": 0.0}
	for i in reserve.size():
		reserve[i] = 0
		modify(i, {})
	refill()
	reserve[Weapons.START] = Weapons.START_RESERVE
	slots = [Weapons.START]
	slot = 0
	select(Weapons.START)


## One stab with the blade from whatever is in hand, then back to that gun. Warzone's melee key.
func quick_melee() -> void:
	if player.frozen or player.hands_busy() or _stab:
		return
	if index != Weapons.KNIFE:
		_back_to = index
		select(Weapons.KNIFE)
	_stab = true


func use_slot(s: int) -> void:
	_back_to = -1
	if s >= 0 and s < slots.size() and slots[s] != index:
		slot = s
		select(slots[s])


## Takes a gun with `loaded` rounds in it, plain or modified with `parts`. With both hands full it replaces the
## gun in hand and returns [that gun, its rounds, its parts] to be left on the ground; otherwise returns []. One of
## the same kind only gives its rounds, unless it was modified differently: then the two are swapped.
func give_weapon(i: int, loaded: int, parts := {}) -> Array:
	if i in slots:
		if parts.is_empty() or parts == fitted[i]:
			reserve[i] += loaded
			return []
		var old := [i, ammo[i], fitted[i]]
		modify(i, parts)
		ammo[i] = loaded
		slot = slots.find(i)
		select(i)
		return old
	var swapped: Array = []
	if slots.size() < 2:
		slots.append(i)
		slot = slots.size() - 1
	else:
		var held := slots[slot]
		swapped = [held, ammo[held], fitted[held]]
		slots[slot] = i
	modify(i, parts)
	ammo[i] = loaded
	select(i)
	return swapped


func add_ammo(i: int, amount: int) -> void:
	reserve[i] += amount


func reload() -> void:
	if reloading <= 0.0 and ammo[index] < int(spec["mag"]) and (infinite or reserve[index] > 0):
		# An empty gun takes longer: the bolt has to be worked as well.
		_reload_time = float(spec["reload"]) * (1.15 if ammo[index] == 0 else 1.0)
		reloading = _reload_time
		_stage = 0
		_play("click")


func _process(dt: float) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var pressed := Keys.down("fire")
	if not captured:
		_blocked = true
	elif not pressed:
		_blocked = false
	var trigger: bool = pressed and captured and not _blocked and not player.frozen and _raise < 0.25 and not player.hands_busy()
	# Out of a sprint the gun has to come down before it can fire, slower for a heavy gun and after a tactical sprint.
	if player.sprinting:
		_sprint_out = float(spec["sprint_fire"]) * (1.5 if player.tac else 1.0)
	else:
		_sprint_out = maxf(0.0, _sprint_out - dt)
	var wants_fire := trigger
	trigger = trigger and _sprint_out <= 0.0
	_since_shot += dt
	if _since_shot > 60.0 / float(spec["rpm"]) * 1.8 + 0.12:
		_burst = 0
	if _stab and _raise < 0.25:
		_stab = false
		fire()
	elif not _stab and _back_to >= 0 and _slash <= 0.0 and _cooldown <= 0.0:
		var gun_i := _back_to
		_back_to = -1
		select(gun_i)
	var want_aim: bool = reloading <= 0.0 and not spec.has("melee") and (force_aim or (captured and not player.frozen and Keys.down("aim")))
	aim = move_toward(aim, 1.0 if want_aim else 0.0, dt / float(spec["ads_time"]))
	player.zoom = lerpf(1.0, spec["zoom"], smoothstep(0.0, 1.0, aim))
	player.speed_scale = lerpf(spec["move"], spec["aim_move"], aim)
	player.hold_sprint = aim > 0.0 or _cooldown > 0.0 or wants_fire
	# The sight drifts while aiming. Shift holds the breath on a scope, for as long as there is breath.
	holding_breath = spec.get("scope", false) and aim > 0.9 and Keys.down("sprint") and breath > 0.0
	breath = maxf(0.0, breath - dt) if holding_breath else minf(4.0, breath + dt * 0.8)
	_sway_t += dt
	var drift := deg_to_rad(float(spec["sway"])) * aim * (0.12 if holding_breath else 1.0) * (0.6 if player.crouching else 1.0)
	player.sway = Vector2(sin(_sway_t * 1.3) + 0.5 * sin(_sway_t * 2.9), cos(_sway_t * 1.1) * 0.7 + 0.4 * sin(_sway_t * 3.7)) * drift
	_cooldown = maxf(0.0, _cooldown - dt)
	spread = move_toward(spread, spec["spread"], dt * 5.0)
	if reloading > 0.0:
		reloading -= dt
		var done := 1.0 - reloading / _reload_time
		var marks: Array = RELOADS[spec["shape"]]
		while _stage < marks.size() and done > float(marks[_stage][0]):
			var p: AudioStreamPlayer = _players[marks[_stage][1]]
			p.pitch_scale = marks[_stage][2]
			p.play()
			_stage += 1
		if reloading <= 0.0:
			var take: int = int(spec["mag"]) - ammo[index]
			if not infinite:
				take = mini(take, reserve[index])
				reserve[index] -= take
			ammo[index] += take
			_play("click")
	elif trigger and _cooldown <= 0.0 and (spec["auto"] or not _trigger_was):
		if ammo[index] > 0 or spec.has("melee"):
			fire()
		else:
			reload()
	_trigger_was = trigger
	_animate(dt)


func _unhandled_input(e: InputEvent) -> void:
	if Keys.hit(e, "gun1"):
		use_slot(0)
	elif Keys.hit(e, "gun2"):
		use_slot(1)
	elif Keys.hit(e, "knife"):
		_back_to = -1
		if index != Weapons.KNIFE:
			select(Weapons.KNIFE)
	elif Keys.hit(e, "melee") or (Keys.code_of(e) == -MOUSE_BUTTON_XBUTTON1 and not -MOUSE_BUTTON_XBUTTON1 in Keys.bound.values()):
		quick_melee()
	elif Keys.hit(e, "reload"):
		reload()
	elif e is InputEventMouseButton and e.pressed and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		use_slot((slot + 1) % slots.size())


## Fires once. A blade lands at once and the result is returned; a round is only sent off, and what it does
## comes back through `landed`.
func fire() -> String:
	var melee: bool = spec.has("melee")
	if not melee:
		ammo[index] -= 1
	_cooldown = 60.0 / float(spec["rpm"])
	var cam: Camera3D = player.cam
	var b := cam.global_basis
	var steady := 0.7 if player.crouching else 1.0  # ducked, the gun is steadier
	var from := cam.global_position
	if melee:
		var reach := float(spec["reach"])
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - b.z * reach, MEETS, [player.get_rid()]))
		return _after_shot(true, steady, _strike(hit, spec, from, -b.z, {"best": ""}) if hit else "")
	stats["shots"] += 1
	last_hit = ""
	var share := {"best": ""}
	for pellet in int(spec.get("pellets", 1)):
		var off := deg_to_rad(spread * steady * lerpf(1.0, spec["aim_spread"], aim)) * sqrt(randf())
		var roll := randf() * TAU
		var dir := (-b.z + (b.x * cos(roll) + b.y * sin(roll)) * tan(off)).normalized()
		rounds.fire(self, from, dir, _flash.global_position, spec, float(spec["damage"]), MEETS, [player.get_rid()], share)
	return _after_shot(false, steady, "")


## A round of the player's has got somewhere.
func landed(shot: RefCounted, hit: Dictionary) -> void:
	_strike(hit, shot.spec, shot.from, shot.dir, shot.share)


## What a round or the blade does where it lands. `share` remembers the best of one shot's balls, so that eight
## of them count as one hit.
func _strike(hit: Dictionary, what: Dictionary, from: Vector3, dir: Vector3, share: Dictionary) -> String:
	var end: Vector3 = hit["position"]
	var body: Object = hit["collider"]
	if not body.has_meta("target"):
		scar(end, hit["normal"], 6)
		return ""
	var target: Node3D = body.get_meta("target")
	# Where it lands decides the damage: the gun's own head multiplier, less for a limb.
	var zone: String = body.get_meta("zone", "body")
	var head := zone == "head"
	var part := float(what["head"]) if head else Weapons.LIMB if zone == "limb" else 1.0
	part *= Weapons.left_at(what, from.distance_to(end))  # weaker far away, each gun by its own curve
	var kind: String = target.take_hit(float(what["damage"]) * part, dir, head)
	if kind != "plate" and kind != "":
		stats["damage"] += float(what["damage"]) * part
		if head:
			stats["heads"] += 1
	if kind == "body" and zone == "limb":
		kind = "limb"
	_puff(end, hit["normal"], target.chip_color, 14 if kind == "kill" else 8)
	credit(kind, head, from.distance_to(end), what["name"], share)
	return kind


## Says that something of the player's hit: the sound, the marker, the count, the line in the feed.
func credit(kind: String, head: bool, metres: float, by: String, share: Dictionary) -> void:
	last_hit = kind if RANK.find(kind) > RANK.find(last_hit) else last_hit
	var shown := "headkill" if kind == "kill" and head else kind
	_play({"plate": "plate", "head": "head", "kill": "kill", "headkill": "kill"}.get(shown, "tick"))
	if shown == "headkill":
		_play("head")
	if kind != "plate":
		_play("body")
	if kind == "kill":  # each of them, when one blast or one shell takes two
		stats["longest"] = maxf(stats["longest"], metres)
		kill_made.emit(head, metres, by)
	if RANK.find(kind) <= RANK.find(share["best"]):
		return
	if kind != "plate" and share["best"] in ["", "plate"] and not share.has("blast"):  # a blast is no shot, so it is no hit either
		stats["hits"] += 1
	share["best"] = kind
	hit_confirmed.emit(shown)


## A hole and some dust where a round, anybody's, met the scenery.
func scar(at: Vector3, normal: Vector3, amount: int) -> void:
	_mark(at, normal)
	_puff(at, normal, Color(0.86, 0.8, 0.7), amount)


func _after_shot(melee: bool, steady: float, kind: String) -> String:
	if melee:  # no flash, no shell, no noise for the bots to hear
		_slash = 1.0
		swings += 1
		_cooldown = 60.0 / float(spec["rpm"])
		_play("swish")
		return kind
	fired.emit()
	_shell()
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.8, 1.25) * lerpf(1.0, 0.45, aim)  # small when aiming, so it does not hide the target
	_flash_t = 0.045
	_racked = false
	var shot: AudioStreamPlayer = _players["shot"]
	shot.pitch_scale = randf_range(0.98, 1.02)
	shot.play()
	if Ground.roofed(player.global_position, get_world_3d().direct_space_state):
		_rooms[index].play()
		_tail_due = false
	elif spec["auto"]:
		_tail_due = true  # one tail for the whole burst, once it stops
	else:
		_tails[index].play()
	var path: Array = spec["path"]
	var at := _burst if _burst < path.size() else int(spec["path_loop"]) + (_burst - path.size()) % maxi(1, path.size() - int(spec["path_loop"]))
	var side := (float(path[at]) + randf_range(-0.22, 0.22)) * float(spec["kick_side"])
	var jump := lerpf(float(spec["first"]), 1.0, clampf(_burst / 4.0, 0.0, 1.0))
	player.add_kick(deg_to_rad(spec["kick"]) * steady * jump, deg_to_rad(side) * steady)
	_burst += 1
	_since_shot = 0.0
	_punch += float(spec["punch"])
	_tilt += 0.035 * float(spec["tilt"])
	_roll += randf_range(-0.03, 0.03) * float(spec["tilt"])
	spread = minf(spread + float(spec["bloom"]), spec["spread_max"])
	return kind


# --- the model in the hands ------------------------------------------------------------

func _animate(dt: float) -> void:
	if _tail_due and _since_shot > 72.0 / float(spec["rpm"]):  # a little over one shot's gap: the burst is over
		_tail_due = false
		_tails[index].play()
	_punch = lerpf(_punch, 0.0, 1.0 - exp(-dt * 16.0))
	_tilt = lerpf(_tilt, 0.0, 1.0 - exp(-dt * 13.0))
	_roll = lerpf(_roll, 0.0, 1.0 - exp(-dt * 10.0))
	_raise = move_toward(_raise, 0.0, dt / float(spec["draw"]))
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var stride: float = player.STRIDE * (1.25 if player.sprinting else 1.0)
	_walk += dt * speed * PI / stride  # one swing left and right every two steps
	_run = move_toward(_run, (1.6 if player.tac else 1.0) if player.sprinting else 0.0, dt / maxf(0.08, float(spec["sprint_fire"])))
	var steady := 1.0 - aim * 0.85
	var look := Vector2(player.yaw, player.pitch)
	var turn := ((look - _last_look) / maxf(dt, 0.001) * 0.012).clampf(-0.05, 0.05)
	_last_look = look
	_sway = _sway.lerp(turn, 1.0 - exp(-dt * 12.0))  # the gun trails a little behind a turn
	var dip := _raise * 0.16 + (0.3 if player.hands_busy() else 0.0)
	if reloading > 0.0:
		dip += sin((1.0 - reloading / _reload_time) * PI) * 0.2
	# The gun drops on each footfall and swings side to side, in time with the footsteps.
	var pace := minf(speed / player.JOG, 1.5) * float(player.is_on_floor()) * steady
	var bob := Vector3(sin(_walk) * 0.007, -absf(sin(player.step_phase * PI)) * 0.012, 0) * pace
	var hip: Vector3 = RESTS[spec["shape"]]
	var sighted: Vector3 = AIMED[spec["shape"]]
	if spec.has("dot"):  # the window of its own sight comes to the centre instead
		sighted.y = -(float(Model.TOPS[spec["shape"]][0]) + Model.DOT_UP)
	var rest := hip.lerp(sighted, smoothstep(0.0, 1.0, aim))
	position = rest + bob + Vector3(-0.03 * _run, -dip - 0.04 * _run, minf(_punch, 0.09) * (1.0 - aim * 0.5))
	_slash = move_toward(_slash, 0.0, dt * 4.5)
	var cut := sin(_slash * PI)  # out and back: a thrust forward and across
	position += Vector3(-0.16 * cut, 0.05 * cut, -0.3 * cut)
	var loading := sin((1.0 - reloading / _reload_time) * PI) if reloading > 0.0 else 0.0  # the gun rolls over to show the magazine
	rotation = Vector3((_punch * 2.2 + _tilt) * (1.0 - aim * 0.7) - dip * 1.6 - _sway.y * steady - 0.15 * _run, -_sway.x * steady + 0.35 * _run, _roll * (1.0 - aim * 0.6) + loading * 0.5)
	rotation += Vector3(-0.25 * cut, 0.5 * cut, 0.0)
	# The parts that move: the action after each shot, the magazine out and in on a reload.
	var act: Array = ACTIONS[spec["shape"]]
	var model := _models[index]
	if model.has_node("Action"):
		var through := clampf((_since_shot - float(act[1])) / float(act[2]), 0.0, 1.0)
		(model.get_node("Action") as Node3D).position.z = float(act[0]) * sin(through * PI)
		if not _racked and float(act[1]) > 0.0 and _since_shot > float(act[1]):  # worked by hand: it has a sound of its own
			_racked = true
			var rack: AudioStreamPlayer = _players["rack"]
			rack.pitch_scale = 0.8 if spec["shape"] == "shotgun" else 0.7
			rack.play()
		var done := 1.0 - reloading / _reload_time if reloading > 0.0 else 1.0
		var out := smoothstep(0.2, 0.3, done) - smoothstep(0.52, 0.62, done)
		(model.get_node("Mag") as Node3D).position.y = -0.32 * out
	_flash_t -= dt
	var scoped: bool = spec.get("scope", false) and aim > 0.5  # the view is going black for the scope; the gun is out of sight before it can cut into the camera
	_models[index].visible = not scoped
	_flash.visible = _flash_t > 0.0 and not scoped
	_flash_light.light_energy = maxf(0.0, _flash_t / 0.045) * 2.5
	var floor_y := player.global_position.y + 0.02
	for s in _shells:
		if s["life"] <= 0.0:
			continue
		s["life"] -= dt
		var node: MeshInstance3D = s["node"]
		s["vel"] += Vector3(0, -12.0, 0) * dt
		node.position += s["vel"] * dt
		node.rotate_x(dt * 14.0)
		if node.position.y < floor_y:
			node.position.y = floor_y
			s["vel"] = Vector3(s["vel"].x * 0.4, -s["vel"].y * 0.35, s["vel"].z * 0.4)
		node.visible = s["life"] > 0.0


func _build_model(shape: String, looks: Array) -> Node3D:
	var k := Kit.new()
	var mg := Kit.new()  # the magazine: it leaves and comes back on a reload
	var ac := Kit.new()  # the part that moves on each shot: slide, handle, bolt or pump
	Model.build(shape, k, mg, ac, looks)
	if shape == "knife":
		Model.hand(k, Vector3(0, 0.04, 0.035), Vector3(0.13, -0.14, 0.45), false, GLOVE, SLEEVE)
	else:
		var at: Array = Model.hands(shape, looks)
		Model.hand(k, at[0], at[0] + Vector3(0.12, -0.15, 0.42), false, GLOVE, SLEEVE)
		Model.hand(k, at[1], at[1] + Vector3(-0.24, -0.17, 0.5), true, GLOVE, SLEEVE)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.8
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit({"solid": mat})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for part: Array in [["Mag", mg], ["Action", ac]]:
		var piece := MeshInstance3D.new()
		piece.name = part[0]
		piece.mesh = (part[1] as Kit).commit({"solid": mat})
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(piece)
	return mi


# --- effects ------------------------------------------------------------------------------

func _build_effects() -> void:
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))

	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_texture = soft
	flash_mat.albedo_color = Color(1.8, 1.3, 0.55)
	_flash = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.15, 0.15)
	_flash.mesh = quad
	_flash.material_override = flash_mat
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	add_child(_flash)
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.75, 0.4)
	_flash_light.omni_range = 9.0
	_flash_light.light_energy = 0.0
	add_child(_flash_light)

	var mark_mat := StandardMaterial3D.new()
	mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mark_mat.albedo_texture = soft
	mark_mat.albedo_color = Color(0.08, 0.07, 0.06, 0.85)
	var dot := QuadMesh.new()
	dot.size = Vector2(0.14, 0.14)
	for i in 48:
		_marks.append(_world_mesh(dot, mark_mat))

	var chip_mat := StandardMaterial3D.new()
	chip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	chip_mat.vertex_color_use_as_albedo = true
	var chip := BoxMesh.new()
	chip.size = Vector3(0.05, 0.05, 0.05)
	chip.material = chip_mat
	for i in 10:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 1.0
		p.lifetime = 0.45
		p.mesh = chip
		p.spread = 38.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 5.5
		p.gravity = Vector3(0, -11.0, 0)
		p.scale_amount_min = 0.4
		p.scale_amount_max = 1.1
		world.add_child(p)
		_puffs.append(p)

	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.85, 0.65, 0.25)
	brass.roughness = 0.5
	var casing := BoxMesh.new()
	casing.size = Vector3(0.012, 0.012, 0.03)
	for i in 16:
		_shells.append({"node": _world_mesh(casing, brass), "vel": Vector3.ZERO, "life": 0.0})


func _world_mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	world.add_child(mi)
	return mi


func _take(pool: String, size: int) -> int:
	var i: int = _next[pool]
	_next[pool] = (i + 1) % size
	return i


func _mark(at: Vector3, normal: Vector3) -> void:
	var m := _marks[_take("mark", _marks.size())]
	m.global_position = at + normal * 0.012
	m.global_basis = Basis.looking_at(-normal, Vector3.UP if absf(normal.y) < 0.98 else Vector3.RIGHT)
	m.visible = true


func _puff(at: Vector3, normal: Vector3, color: Color, amount: int) -> void:
	var p := _puffs[_take("puff", _puffs.size())]
	p.global_position = at + normal * 0.03
	p.direction = normal
	p.color = color
	p.amount = amount
	p.restart()
	p.emitting = true


func _shell() -> void:
	var s := _shells[_take("shell", _shells.size())]
	var b: Basis = player.cam.global_basis
	var node: MeshInstance3D = s["node"]
	node.global_position = global_position + b.x * 0.04 + b.y * 0.03
	s["vel"] = b.x * randf_range(1.6, 2.4) + b.y * randf_range(1.4, 2.2) + player.velocity
	s["life"] = 1.4
	node.visible = true


func _sound(name: String, stream: AudioStream, db: float, voices: int) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.max_polyphony = voices
	add_child(p)
	_players[name] = p


func _echo(stream: AudioStream, db: float, voices: int) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.max_polyphony = voices
	add_child(p)
	return p


func _play(name: String) -> void:
	(_players[name] as AudioStreamPlayer).play()
