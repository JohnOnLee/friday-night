extends CharacterBody3D
## An enemy. It wanders until it sees or hears the player, then fires short bursts, ducks
## behind whatever blocks the player's view, and comes back out. Where it is hit matters:
## each part of the body is its own hit zone (head, body, limb).
##
## It walks on the navigation mesh baked from the town's collision, so it goes round walls,
## through doors and up stairs. Cover and firing spots are found by casting rays at points
## around itself, so it needs no hand-placed map data.

signal died

const Model := preload("res://src/people/bot_model.gd")
const Sfx := preload("res://src/sfx.gd")
const Island := preload("res://src/world/island.gd")
const Ground := preload("res://src/world/ground.gd")
const Weapons := preload("res://src/guns/weapons.gd")
const WORLD := 1  # scenery and the player
const BODIES := 2  # bots' own movement capsules
const HITBOX := 4  # what the player's shots hit
const LOOSE := 32 | 16  # rocks, trunks, furniture and crates: its routes do not know about them, it steers round them
const LEAVES := 64  # bushes and low branches: they hide whoever is behind them and stop nothing
const EYE := Vector3(0, 1.5, 0)
## Its hit zones while it kneels, in the order they are made: [middle, size]. They follow the kneeling body,
## which sits back so that its head stays inside the capsule and never comes through the wall it hides behind.
const KNEELING := [
	[Vector3(0, 1.01, -0.15), Vector3(0.28, 0.32, 0.32)], [Vector3(0, 0.65, 0.15), Vector3(0.5, 0.5, 0.42)], [Vector3(0, 0.2, 0.15), Vector3(0.44, 0.4, 0.6)],
	[Vector3(-0.32, 0.64, 0.01), Vector3(0.13, 0.26, 0.44)], [Vector3(0.32, 0.64, 0.01), Vector3(0.13, 0.26, 0.44)],
]
const KNEEL_HIP := Vector3(0, 0.4, 0.33)
const SHOULDER := Model.SHOULDER - Vector3(0, Model.HIP, 0)
const KNEEL_LEAN := 0.67
const KNEEL_LEGS := [[1.66, -1.97], [0.72, -2.25]]  # one foot planted, the other knee down: [hip, knee]

## How good the bots are. They start easy on purpose; raise these to tighten.
## sight / hearing: metres. view: degrees it sees ahead while unaware. reaction: seconds from
## seeing the player to the first shot. spread: degrees of aim error. bursts: how many bursts
## before it goes for cover. hide: seconds it stays behind cover. lead: how much of the way a running foe
## will have gone by the time a round gets there it allows for. grenades: how many of them carry one. wary: the chance it runs from one
## at its feet. stray: metres its own throw may miss by. blast: what its blast does to the player, as a share.
const LEVELS := [
	{  # easy
		"health": 100.0, "sight": 70.0, "view": 120.0, "hearing": 45.0, "reaction": 0.8,
		"spread": 3.0, "damage": 8.0, "burst": 3, "shot_gap": 0.13, "pause": [1.2, 2.2],
		"bursts": [1, 2], "hide": [1.5, 3.0], "lead": 0.6, "grenades": 0.35, "wary": 0.55, "stray": 2.6, "blast": 0.6, "walk": 2.0, "run": 4.6,
	},
	{  # normal
		"health": 100.0, "sight": 75.0, "view": 130.0, "hearing": 55.0, "reaction": 0.5,
		"spread": 2.2, "damage": 10.0, "burst": 4, "shot_gap": 0.12, "pause": [0.9, 1.7],
		"bursts": [2, 3], "hide": [1.2, 2.4], "lead": 0.85, "grenades": 0.5, "wary": 0.8, "stray": 1.8, "blast": 0.8, "walk": 2.2, "run": 5.0,
	},
	{  # hard
		"health": 100.0, "sight": 85.0, "view": 140.0, "hearing": 65.0, "reaction": 0.3,
		"spread": 1.5, "damage": 12.0, "burst": 5, "shot_gap": 0.11, "pause": [0.6, 1.2],
		"bursts": [2, 4], "hide": [0.9, 1.8], "lead": 1.0, "grenades": 0.7, "wary": 0.95, "stray": 1.1, "blast": 1.0, "walk": 2.4, "run": 5.4,
	},
]
## How a bot handles each gun, by its place in weapons.gd. damage, burst, pause and spread multiply
## the level's own numbers. gap: seconds between shots. keep: the distance it likes to fight from.
## reach: how near it has to be to fire. react: seconds more before the first shot. mag and reload: the
## moment to push it. far: the pitch it booms at from far off. share: how many bots carry one.
const GUNS := {
	0: {"damage": 1.0, "gap": 1.0, "burst": 1.0, "pause": 1.0, "spread": 1.0, "keep": 18.0, "reach": 300.0, "react": 0.0, "mag": 24, "reload": 2.6, "far": 1.0, "share": 0.32},
	1: {"damage": 1.1, "gap": 2.0, "burst": 0.7, "pause": 0.8, "spread": 1.1, "keep": 12.0, "reach": 45.0, "react": 0.0, "mag": 12, "reload": 1.8, "far": 1.2, "share": 0.12},
	2: {"damage": 0.6, "gap": 0.55, "burst": 2.0, "pause": 1.0, "spread": 1.35, "keep": 9.0, "reach": 40.0, "react": 0.0, "mag": 32, "reload": 2.0, "far": 1.15, "share": 0.22},
	3: {"damage": 3.6, "gap": 1.0, "burst": 0.0, "pause": 1.7, "spread": 0.45, "keep": 45.0, "reach": 300.0, "react": 0.7, "mag": 5, "reload": 3.6, "far": 0.82, "share": 0.1},
	5: {"damage": 0.6, "gap": 1.0, "burst": 0.0, "pause": 0.75, "spread": 1.0, "keep": 5.0, "reach": 18.0, "react": 0.0, "mag": 6, "reload": 3.0, "far": 0.85, "share": 0.14, "pellets": 6, "cone": 3.0},
	6: {"damage": 0.85, "gap": 0.8, "burst": 2.4, "pause": 1.2, "spread": 1.3, "keep": 22.0, "reach": 300.0, "react": 0.2, "mag": 60, "reload": 4.6, "far": 0.94, "share": 0.1},
}
const HEAL := 50.0  # what a medkit gives back
const HEAL_TIME := 3.4  # seconds it takes, ducked: the moment to go after it
const HEAL_UNDER := 65.0
const HURT := 40.0  # health under which it hides longer and keeps its distance
const HEAR_ERROR := 0.18  # how far off it places a sound, as a share of the distance
const CLOSE := 12.0  # metres inside which it fires long bursts and keeps moving
const FAR := 38.0  # and past which it fires short ones
const SOUND_SPEED := 340.0
static var SKILL: Dictionary = LEVELS[0]


static func set_level(i: int) -> void:
	SKILL = LEVELS[clampi(i, 0, LEVELS.size() - 1)]


static var _shot_sound: AudioStream
static var _gun_sounds := {}
static var _heal_sound: AudioStream
static var _far_sound: AudioStream
static var _whiz_sound: AudioStream

var player: CharacterBody3D
var zone: Node3D  # the closing circle; bots move inside it like the player has to
var health: float = SKILL["health"]
var state := "patrol"  # patrol, fight, to_cover, hide, push, dead
var passive := false  # the scripted runs park a bot so it can be shot at
var shots_fired := 0
var took_cover := false
var felled := false  # another bot finished it
var others: Array = []  # every bot in the match; any of them is an enemy, like the player
var foe: Node3D  # who it is fighting now: the player or another bot
var bot_kills := 0
var _dodge := 0.0
var _at_corner := 0.0
var _dodge_side := 1.0
static var _spot_tick := -1
var _cover_t := 0.0
var _cover_tries := 0
var _cover_asked := false
var dropping := false  # still in the plane or under its parachute
var _drop_wait := 0.0
var _drop_t := 0.0
var _drop_from := Vector3.ZERO
var _drop_to := Vector3.ZERO
var _canopy: MeshInstance3D
const DROP_FALL := 46.0
const DROP_CHUTE := 8.5
const DROP_OPEN := 55.0
const BOT_SIGHT := 28.0  # bots pick each other out from nearer than they do the player
var gassed := false  # it was the circle that finished it, not the player
var chip_color := Color("3b4a5c")

var _mat: StandardMaterial3D
var _model: Node3D
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _torso: Node3D
var _vest: MeshInstance3D  # seen while its plate holds
var _recoil := 0.0
var _hold_up := 0.0
var _zones: Array[StaticBody3D] = []
var _standing: Array = []  # where each hit zone is while it stands: [middle, size]
var _sound: AudioStreamPlayer3D
var _boom: AudioStreamPlayer3D  # the same shot as it sounds from far off
var _whiz: AudioStreamPlayer3D  # its round going past the player
var _feet: AudioStreamPlayer3D
var _gear: AudioStreamPlayer3D
var weapon := 0  # which gun it carries, by its place in weapons.gd; set before it enters the game
var own: Dictionary = GUNS[0]
var mag := 24
var reload_time := 2.6
var kits := 0
var grenades := 0
var parts := {}  # what its gun was modified with; it fights the same, but that is what it leaves behind
var armor := 0.0
var heals := 0
var loot: Node3D
var rounds: Node3D  # where its rounds fly
var blasts: Node3D  # and its grenades
var thrown := 0
var fled := 0  # grenades it has run from
var _toss := 0.0  # seconds until the grenade in its hand goes
var _toss_way := Vector3.ZERO
var _toss_wait := 4.0
var _healing := 0.0
var _errand := {}  # the crate it is on its way to
var _hand: MeshInstance3D
var _kit: AudioStreamPlayer3D
var reloading := 0.0
var reloads := 0
var _step_run := 0.0
var heard := 0  # sounds it has reacted to
var steps := 0  # footfalls it has made
var _goal := Vector3.ZERO
var _path := PackedVector3Array()
var _path_i := 0
var _over := {}  # the corners of its route it gets to by climbing, and how high the thing in the way is
var _climb := 0.0  # seconds left of the climb it is on
var _climb_time := 1.0
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _climb_top := 0.0
var climbs := 0
var _steer_t := randf() * 0.1
var _bend := 0.0  # how far it turns off its route to pass what is in the way
var _bend_side := 1.0
var _aside := Vector2.ZERO  # and out of other bots' way
var _retries := 0
static var _feeler: PhysicsShapeQueryParameters3D
var _moving := false
var _speed := 0.0
var _timer := 0.0
var _look_timer := 0.0
var _sees := false
var _unseen := 0.0
var _aim_t := 0.0  # seconds it has had its foe in sight: the aim settles over the first two
var _scan := 0.0
var _call := 0.0
var _side := 0.0  # -1 or 1: it likes to come round that side of its foe; 0: the straight way
var _react := 0.0
var _shot_timer := 0.0
var _burst_left := 0
var _bursts_left := 1
var _last_known := Vector3.ZERO
var _stuck := 0.0
var _hopped := false
var _stride := 0.0
var _flash := 0.0
var _fall := 0.0
var _face := 0.0
var _crouched := false
var _crouch := 0.0


func _ready() -> void:
	collision_layer = BODIES
	collision_mask = WORLD | LOOSE
	floor_constant_speed = true  # a hill does not slow it
	floor_max_angle = deg_to_rad(58.0)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 1.0
	_mat.metallic_specular = 0.0
	_mat.emission_enabled = true
	_mat.emission = Color.WHITE
	_mat.emission_energy_multiplier = 0.0
	_model = Node3D.new()
	add_child(_model)
	_torso = Node3D.new()  # all above the hips, which leans and sinks as one
	_torso.position.y = Model.HIP
	_model.add_child(_torso)
	_part(Model.body(randi() % Model.LOOKS), _torso).position.y = -Model.HIP
	_vest = _part(Model.vest(), _torso)
	_vest.position.y = -Model.HIP
	_vest.visible = false
	for s: float in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(0.1 * s, Model.HIP, 0)
		_model.add_child(hip)
		_part(Model.thigh(), hip)
		var knee := Node3D.new()
		knee.position.y = -Model.KNEE
		hip.add_child(knee)
		_part(Model.shin(), knee)
		_legs.append(hip)
		_knees.append(knee)
	_hand = _part(null, _torso)
	_hand.position = SHOULDER
	_zone(Vector3(0, 1.68, 0), Vector3(0.28, 0.34, 0.28), "head")
	_zone(Vector3(0, 1.2, 0), Vector3(0.5, 0.6, 0.3), "body")
	_zone(Vector3(0, 0.45, 0), Vector3(0.44, 0.9, 0.28), "limb")
	for s: float in [-1.0, 1.0]:
		_zone(Vector3(0.32 * s, 1.26, -0.12), Vector3(0.13, 0.22, 0.46), "limb")
	if _shot_sound == null:
		_shot_sound = Sfx.recorded("bot")
		if _shot_sound == null:
			_shot_sound = Sfx.shot(0.3, 105.0, 0.5)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = _shot_sound
	_sound.unit_size = 14.0
	_sound.max_distance = 200.0
	_sound.max_polyphony = 4  # a burst's shots ring over each other
	_sound.position = EYE
	add_child(_sound)
	if _far_sound == null:
		_far_sound = Sfx.single("bot_far")
		_whiz_sound = Sfx.recorded("whiz")
	_boom = AudioStreamPlayer3D.new()
	_boom.stream = _far_sound
	_boom.unit_size = 30.0
	_boom.max_distance = 420.0
	_boom.max_polyphony = 3
	_boom.position = EYE
	add_child(_boom)
	_whiz = AudioStreamPlayer3D.new()
	_whiz.stream = _whiz_sound
	_whiz.unit_size = 3.0
	_whiz.max_distance = 20.0
	_whiz.max_polyphony = 3
	_whiz.top_level = true
	add_child(_whiz)
	_feet = AudioStreamPlayer3D.new()  # at the boots, so a bot overhead sounds overhead
	_feet.unit_size = 5.0
	_feet.max_distance = 45.0
	_feet.position = Vector3(0, 0.1, 0)
	add_child(_feet)
	_gear = AudioStreamPlayer3D.new()  # the magazine coming out and going in
	_gear.stream = Sfx.recorded("mag_in")
	_gear.volume_db = 4.0
	_gear.unit_size = 4.0
	_gear.max_distance = 30.0
	_gear.position = Vector3(0, 1.2, 0)
	add_child(_gear)
	_face = rotation.y
	_timer = randf_range(0.0, 2.0)
	_look_timer = randf_range(0.0, 0.1)
	_side = [-1.0, 0.0, 1.0][randi() % 3]
	if _heal_sound == null:
		_heal_sound = Sfx.single("heal")
	_kit = AudioStreamPlayer3D.new()
	_kit.stream = _heal_sound
	_kit.unit_size = 4.0
	_kit.max_distance = 25.0
	_kit.position = Vector3(0, 0.9, 0)
	add_child(_kit)
	carry(weapon)


## One of the guns, picked by how many bots should have each.
static func any_gun() -> int:
	var r := randf()
	for i: int in GUNS:
		r -= float(GUNS[i]["share"])
		if r <= 0.0:
			return i
	return 0


## Puts gun `i` in its hands, loaded: the look, the sound and the way it fights all follow.
func carry(i: int) -> void:
	weapon = i
	parts = {}
	own = GUNS[i]
	mag = own["mag"]
	reload_time = own["reload"]
	reloading = 0.0
	var shape: String = Weapons.LIST[i]["shape"]
	if not _gun_sounds.has(shape):
		_gun_sounds[shape] = null if shape == "rifle" else Sfx.recorded("bot_" + shape)
	_sound.stream = _gun_sounds[shape] if _gun_sounds[shape] != null else _shot_sound
	_boom.pitch_scale = own["far"]
	_hand.mesh = Model.arms(shape)


func _part(mesh: Mesh, to: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat  # its own, so that only the one that is hit flashes
	to.add_child(mi)
	return mi


## Puts the body in a pose to be photographed: "aim", "walk" or "run".
func pose(how: String) -> void:
	var speed := {"aim": 0.0, "walk": 2.0, "run": 4.6}[how] as float
	_step_legs(speed)
	_hold(1.0, how == "aim", speed, 0.0)


## Legs in step with how fast it goes: the one swinging forward bends at the knee.
func _step_legs(speed: float) -> void:
	var pace := minf(speed / 3.0, 1.0)
	var bend := 0.25 + 0.75 * clampf((speed - 2.0) / 3.0, 0.0, 1.0)
	for i in 2:
		var at := _stride + PI * i
		_legs[i].rotation.x = lerpf((sin(at) * 0.62 + 0.1 * bend) * pace, KNEEL_LEGS[i][0], _crouch)
		_knees[i].rotation.x = lerpf(-(0.12 + bend * 1.15 * maxf(0.0, cos(at))) * pace, KNEEL_LEGS[i][1], _crouch)
	_settle(-0.12 * pace * bend)
	_model.position.y = -0.035 * pace * absf(sin(_stride))


## The hips and what is above them, leaning by `lean` when it stands, down on one knee when it ducks.
func _settle(lean: float) -> void:
	var hips := Vector3(0, Model.HIP, 0).lerp(KNEEL_HIP, _crouch)
	_torso.position = hips
	_torso.rotation.x = lerpf(lean, -KNEEL_LEAN, _crouch)
	for i in 2:
		_legs[i].position = Vector3(_legs[i].position.x, hips.y, hips.z)


## Where the gun points: at its foe in a fight, low while it walks, across the body at a run, down for
## a reload or a medkit. Each pose runs into the next.
func _hold(dt: float, aiming: bool, speed: float, rise: float) -> void:
	var up := rise if aiming else -0.42
	var turn := 0.0
	var roll := 0.0
	if not aiming and speed > 3.0:
		up = -0.3 + sin(_stride * 2.0) * 0.05
		turn = 0.24 + sin(_stride) * 0.07
		roll = -0.15
	if reloading > 0.0:
		up = -0.45
		roll = 0.45 + sin(reloading * 7.0) * 0.08
	elif _healing > 0.0:
		up = -0.5
	var ease := 1.0 - exp(-dt * 11.0)
	_recoil = maxf(0.0, _recoil - dt * 0.9)
	_hold_up = lerpf(_hold_up, up, ease)
	_hand.rotation = Vector3(_hold_up + _recoil - _torso.rotation.x * _crouch, lerpf(_hand.rotation.y, turn, ease), lerpf(_hand.rotation.z, roll, ease))
	_hand.position = SHOULDER + Vector3(0, 0, _recoil * 0.4)


func _zone(centre: Vector3, size: Vector3, zone: String) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = HITBOX
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.position = centre
	body.add_child(col)
	body.set_meta("target", self)
	body.set_meta("zone", zone)
	add_child(body)
	_zones.append(body)
	_standing.append([centre, size])


## Kneeling moves the hit zones along with the body, so what is seen is what can be hit.
func _set_crouch(on: bool) -> void:
	if on == _crouched:
		return
	_crouched = on
	for i in _zones.size():
		var as_is: Array = KNEELING[i] if on else _standing[i]
		_zones[i].position = as_is[0]
		((_zones[i].get_child(0) as CollisionShape3D).shape as BoxShape3D).size = as_is[1]


## A shot from the player landed. The gun has already applied the damage for the part hit.
func take_hit(damage: float, _from_dir: Vector3, head: bool) -> String:
	if state == "dead":
		return "body"
	_flash = 1.0
	health -= _soak(damage)
	if health <= 0.0:
		_die()
		return "kill"
	_struck(player)
	return "head" if head else "body"


## Another bot's round landed.
func shot_by(shooter: Node3D, damage: float) -> void:
	if state == "dead" or dropping:
		return
	_flash = 1.0
	health -= _soak(damage)
	if health <= 0.0:
		felled = true
		shooter.bot_kills += 1
		_die()
		return
	_struck(shooter)


## What is left of a hit after the plate it wears, if any. A plate that takes it flashes blue.
func _soak(damage: float) -> float:
	var stopped := minf(armor, damage)
	armor -= stopped
	_mat.emission = Color(0.35, 0.65, 1.0) if stopped > 0.0 else Color.WHITE
	return damage - stopped


## A medkit, used ducked: behind cover, or when nobody is about. Being disturbed stops it, and it keeps the kit.
func _heal_step(dt: float) -> void:
	var calm := state == "hide" or (state == "patrol" and not _moving and not _sees and _toss <= 0.0)
	if _healing > 0.0:
		_healing -= dt
		if not calm:
			_healing = 0.0
			_kit.stop()
		elif _healing <= 0.0:
			health = minf(float(SKILL["health"]), health + HEAL)
			kits -= 1
			heals += 1
	elif calm and not passive and kits > 0 and health < HEAL_UNDER and reloading <= 0.0 and _climb <= 0.0:
		_healing = HEAL_TIME
		_timer = maxf(_timer, HEAL_TIME + 0.3)
		_kit.play()


## At the crate it set out for: it takes what it can use and leaves the rest lying there.
func _search_crate() -> void:
	var crate := _errand
	_errand = {}
	if crate["open"] or not is_instance_valid(crate["node"]) or crate["node"].global_position.distance_to(global_position) > 2.4:
		return
	for it: Array in loot.bot_open(crate, weapon == Weapons.START):
		match it[0]:
			"plate":
				armor = 50.0
			"medkit":
				kits += 1
			"grenade":
				grenades += 1
			"weapon":
				if GUNS.has(it[1]):
					carry(it[1])
					parts = it[3]
	_timer = randf_range(1.5, 3.0)


func _struck(by: Node3D) -> void:
	if passive:
		return
	foe = by  # whoever is hitting it is the one to deal with
	_last_known = by.global_position
	if state == "patrol":
		_alert(0.5)
	if state == "zone":
		return  # running for the circle: it does not turn back for a fight
	if (state == "fight" or state == "push") and _cover_t <= 0.0:
		_cover_t = 2.5  # looking for cover takes many checks; a hail of rounds asks only once
		_seek_cover()


func _alive(who: Node3D) -> bool:
	if who == player:
		return player.health > 0.0
	return is_instance_valid(who) and who.state != "dead" and not who.dropping


## Out of the plane at `from` after `wait` seconds, down to `to` under a parachute.
func begin_drop(wait: float, from: Vector3, to: Vector3) -> void:
	dropping = true
	_drop_wait = wait
	_drop_t = 0.0
	_drop_from = from
	_drop_to = to
	visible = false
	collision_layer = 0
	global_position = from
	if _canopy == null:
		_canopy = MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.radius = 2.3
		dome.height = 1.7
		dome.is_hemisphere = true
		dome.radial_segments = 10
		dome.rings = 3
		var cloth := StandardMaterial3D.new()
		cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cloth.albedo_color = [Color("e2574c"), Color("f1ecdf"), Color("3f8fb0"), Color("d9a441")][randi() % 4]
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		dome.material = cloth
		_canopy.mesh = dome
		_canopy.position = Vector3(0, 4.2, 0)
		add_child(_canopy)
	_canopy.visible = false


func _drop_step(dt: float) -> void:
	if _drop_wait > 0.0:
		_drop_wait -= dt
		if _drop_wait > 0.0:
			return
	if not visible:
		visible = true
		reset_physics_interpolation()
	_drop_t += dt
	var drop := _drop_from.y - _drop_to.y
	var fall_s := maxf(drop - DROP_OPEN, 0.0) / DROP_FALL
	var total := fall_s + minf(drop, DROP_OPEN) / DROP_CHUTE
	var y := _drop_from.y - DROP_FALL * minf(_drop_t, fall_s) - DROP_CHUTE * maxf(_drop_t - fall_s, 0.0)
	var along := clampf(_drop_t / total, 0.0, 1.0)
	_canopy.visible = _drop_t > fall_s
	global_position = Vector3(lerpf(_drop_from.x, _drop_to.x, along), maxf(y, _drop_to.y), lerpf(_drop_from.z, _drop_to.z, along))
	if _drop_t >= total:
		dropping = false
		_canopy.visible = false
		collision_layer = BODIES
		velocity = Vector3.ZERO
		passive = false
		reset_physics_interpolation()


## Turns the bot to face `yaw` at once. The scripted runs use it to stand a bot up for a shot.
func face(yaw: float) -> void:
	_face = yaw
	rotation.y = yaw
	reset_physics_interpolation()


func _die() -> void:
	state = "dead"
	_moving = false
	collision_layer = 0
	collision_mask = WORLD
	for z in _zones:
		z.get_child(0).set_deferred("disabled", true)
	died.emit()


## Health lost to the circle.
func burn(amount: float) -> void:
	if state == "dead":
		return
	health -= amount
	if health <= 0.0:
		gassed = true
		if OS.get_cmdline_user_args().has("--matchsim"):
			print("GAS %s moving %s path %d/%d at %s goal %s edge %.0f" % [state, _moving, _path_i, _path.size(), global_position.round(), _goal.round(), Vector2(global_position.x, global_position.z).distance_to(zone.centre) - zone.radius])
			var why := ""
			for c in get_slide_collision_count():
				var hit := get_slide_collision(c)
				why += " [%s layer %d normal %s]" % [hit.get_collider().get_class(), hit.get_collider().collision_layer, hit.get_normal().snapped(Vector3.ONE * 0.1)]
			print("   next %s vel %s floor %s%s" % [(_path[_path_i] if _path_i < _path.size() else Vector3.ZERO).round(), velocity.round(), is_on_floor(), why])
		_die()


## Walks to `p` by the navigation mesh. The scripted runs use it to check a route.
func go_to(p: Vector3, walking := false) -> void:
	_go(_on_nav(p), SKILL["walk" if walking else "run"])


## A sound somewhere: a gunshot, or the player's steps with their own shorter `reach`. Close
## enough, and the bot turns to deal with it. It knows only roughly where the sound was, and some
## wait and listen before they go. `by`: the bot that made it, when it was not the player; most only
## look round at somebody else's fight.
func hear(at: Vector3, reach := -1.0, by: Node3D = null) -> void:
	if reach < 0.0:
		reach = float(SKILL["hearing"])
	var d := at.distance_to(global_position)
	if state != "patrol" or passive or dropping or d >= reach:
		return
	heard += 1
	var off := d * HEAR_ERROR
	var about := at + Vector3(randf_range(-off, off), 0, randf_range(-off, off))
	if by != null and randf() > 0.35:
		_moving = false
		_face = atan2(global_position.x - about.x, global_position.z - about.z)
		_timer = randf_range(1.5, 3.0)
		_scan = _timer
		return
	foe = by if by != null else player
	_alert(1.0)
	_last_known = about
	state = "push"
	if randf() < 0.35:
		_timer = randf_range(1.2, 3.0)
	else:
		_go(_spot(false), SKILL["run"])


func _map() -> RID:
	return get_world_3d().navigation_map


## The walkable point nearest `p`.
## A point on the map, at the height of the land there.
func _on_land(p: Vector2) -> Vector3:
	return Vector3(p.x, maxf(Island.height(p.x, p.y), 0.0), p.y)


func _on_nav(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(_map(), p)


func _physics_process(dt: float) -> void:
	if dropping:
		_drop_step(dt)
		return
	_flash = maxf(0.0, _flash - dt * 9.0)
	_mat.emission_energy_multiplier = _flash * 1.4
	if not is_on_floor():
		velocity.y = maxf(velocity.y - 22.0 * dt, -30.0)
	if state == "dead":
		_fall = move_toward(_fall, 1.0, dt * 3.5)
		_model.rotation.x = PI * 0.5 * _fall * _fall
		_model.position.y = 0.14 * _fall
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	if reloading > 0.0:
		var before := reloading
		reloading -= dt
		if before > reload_time * 0.35 and reloading <= reload_time * 0.35:  # the new magazine goes in
			_gear.pitch_scale = 1.15
			_gear.play()
		if reloading <= 0.0:
			mag = own["mag"]
	_heal_step(dt)
	_set_crouch(state == "hide" or _climb > 0.0 or _healing > 0.0)
	_crouch = move_toward(_crouch, 1.0 if _crouched else 0.0, dt * 6.0)
	if _climb > 0.0:
		_climb_step(dt)
		return
	if not passive:
		_look_timer -= dt
		if _look_timer <= 0.0:
			_look_timer = 0.1
			_sees = _can_see()
		_think(dt)
	_move(dt)


# --- deciding -------------------------------------------------------------------------------

func _think(dt: float) -> void:
	_timer -= dt
	_toss_wait -= dt
	if _toss > 0.0:  # winding up: it stands and faces the throw
		_toss -= dt
		_face = atan2(-_toss_way.x, -_toss_way.z)
		if _toss <= 0.0:
			grenades -= 1
			thrown += 1
			blasts.toss(global_position + EYE + global_basis.x * 0.3, _toss_way, blasts.FUSE - 0.6, self)
		return
	_cover_t -= dt
	_call -= dt
	if _cover_asked:
		_cover_asked = false
		if state == "fight" or state == "push" or state == "to_cover":
			_seek_cover(false)
	if state != "patrol" and state != "zone" and (foe == null or not _alive(foe)):
		foe = null
		state = "patrol"
		_moving = false
	# The circle comes first: outside it, or outside the next one while it closes, the bot runs in.
	var unsafe := false
	if zone != null and zone.running:
		var here := Vector2(global_position.x, global_position.z)
		unsafe = here.distance_to(zone.next_centre) > float(zone.next_radius) - 1.0
		# It heads for the next circle as soon as it knows where that is; only a fight inside the
		# circle, while the gas is not yet moving, keeps it where it stands.
		# It leaves in time to walk there: at once if the gas is moving, otherwise when the wait left
		# is no longer than the run ahead of it.
		var run_s := maxf(here.distance_to(zone.next_centre) - float(zone.next_radius), 0.0) * 1.6 / float(SKILL["run"]) + 25.0  # the way round is longer than the straight line
		var urgent: bool = zone.outside(global_position) or (unsafe and (zone.closing or float(zone.timer) < run_s))
		if urgent and state != "zone" and not (state == "fight" and not zone.outside(global_position) and not zone.closing):
			state = "zone"
			var out: Vector2 = (here - zone.next_centre).normalized() * zone.next_radius * randf_range(0.2, 0.7)
			_go(_on_nav(_on_land(zone.next_centre + out)), SKILL["run"])
	match state:
		"patrol":
			if _sees:
				_alert(1.0)
			elif not _moving and _timer > 0.0:  # standing: it looks about
				_scan -= dt
				if _scan <= 0.0:
					_scan = randf_range(0.9, 2.2)
					_face += randf_range(0.5, 1.6) * (1.0 if randf() < 0.5 else -1.0)
			elif not _moving:
				if not _errand.is_empty():
					_search_crate()
					return
				if loot != null and (kits == 0 or armor <= 0.0) and randf() < 0.45:
					var crate: Dictionary = loot.closed_near(global_position, 28.0)
					if not crate.is_empty():
						var by: Vector3 = crate["node"].global_position
						var beside := _on_nav(by + (global_position - by).normalized() * 1.3)
						var in_time: bool = zone == null or not zone.running or Vector2(by.x, by.z).distance_to(zone.next_centre) < float(zone.next_radius) - 2.0
						if in_time and beside.distance_to(by) < 2.2 and _reachable(beside):
							_errand = crate
							_go(beside, SKILL["walk"])
							_timer = 0.0
							if _moving or beside.distance_to(global_position) < 0.8:
								return
							_errand = {}
				var a := randf() * TAU
				var p := global_position + Vector3(cos(a), 0, sin(a)) * randf_range(5.0, 16.0)
				if randf() < 0.4:  # sometimes anywhere it can walk to nearby: into a house, up to a roof
					for attempt in 6:
						var q := NavigationServer3D.map_get_random_point(_map(), 1, false)
						var near_enough := q.distance_to(global_position) < 40.0
						var safe: bool = zone == null or not zone.running or Vector2(q.x, q.z).distance_to(zone.next_centre) < float(zone.next_radius) - 2.0
						if near_enough and safe:
							p = q
							break
				if unsafe:  # drift toward where the circle will be before it has to run
					p = global_position.move_toward(_on_land(zone.next_centre), 14.0)
				_go(_on_nav(p), SKILL["walk"])
				_timer = randf_range(2.0, 5.0)
		"zone":
			if _sees and not unsafe:  # it stops to fight only once it is where the circle will be
				_alert(1.0)
			elif not _moving:
				state = "patrol"
				_timer = 0.5
			elif _sees and _alive(foe) and foe.global_position.distance_to(global_position) < 25.0:
				_last_known = foe.global_position  # it keeps running, but shoots at whoever is this near
				_aim_t += dt
				if _aim_t > float(SKILL["reaction"]) and reloading <= 0.0:
					_burst(dt)
			else:
				_aim_t = 0.0
		"fight":
			if not _sees:
				_unseen += dt
				_aim_t = maxf(0.0, _aim_t - dt)
				if _unseen > 1.2 and _throw_at(_last_known):  # gone behind something: flush them out
					return
				if _unseen > 1.5:
					state = "push"
					_go(_spot(false), SKILL["run"])
				return
			_unseen = 0.0
			_aim_t += dt
			_last_known = foe.global_position
			var close := foe.global_position.distance_to(global_position) < CLOSE
			if not _moving and _timer <= 0.0:  # a step to the side between bursts; up close it hardly stands still
				var side := global_basis.x * randf_range(1.5, 3.0) * (1.0 if randf() < 0.5 else -1.0)
				var step := _on_nav(global_position + side)
				if step.distance_to(global_position + side) < 1.0:
					_go(step, float(SKILL["run"]) * 0.7 if close else float(SKILL["walk"]))
				_timer = randf_range(0.4, 1.0) if close else randf_range(1.0, 2.5)
			_react -= dt
			if _react > 0.0:
				return
			var gap := foe.global_position.distance_to(global_position)
			if gap > float(own["reach"]):  # too far for this gun: move up, unless it is hurt
				if health < HURT:
					_seek_cover()
				elif not _moving or _goal.distance_to(foe.global_position) > gap:
					_go(_on_nav(global_position.move_toward(foe.global_position, minf(gap - float(own["keep"]), 9.0))), SKILL["run"])
				return
			if reloading > 0.0:
				return
			if _burst(dt):
				if reloading > 0.0:  # empty: get out of sight to reload
					_seek_cover()
					return
				_bursts_left -= 1
				if _bursts_left <= 0:
					_seek_cover()
		"to_cover":
			if not _moving:
				# Where it stopped may not be where it meant to stop. Seen from there, it looks again.
				if _cover_tries < 2 and not _covered(global_position, _player_eye()):
					_cover_tries += 1
					_seek_cover(false)
					return
				state = "hide"
				took_cover = true
				_timer = randf_range(SKILL["hide"][0], SKILL["hide"][1]) * (1.8 if health < HURT else 1.0)
				if reloading > 0.0:  # it does not come out with an empty gun
					_timer = maxf(_timer, reloading + 0.2)
		"hide":
			if _sees and reloading <= 0.0 and _alive(foe) and foe.global_position.distance_to(global_position) < 8.0:
				_alert(0.5)  # found: no use staying down
			elif _timer <= 0.0:
				if foe != null and not _sees and _throw_at(_last_known):
					_timer = 1.0
					return
				state = "push"
				_go(_spot(false), SKILL["run"])
		"push":
			if _sees:
				_alert(0.5)
			elif not _moving:
				_unseen += dt
				if _unseen > 4.0:
					state = "patrol"
				elif _timer <= 0.0:  # nothing from here: move up toward where the player last was
					_go(_on_nav(_last_known), SKILL["run"])
					_timer = 1.0


## Sets about throwing a grenade to where its foe was last seen, if it has one and the throw can be made.
func _throw_at(to: Vector3) -> bool:
	if grenades <= 0 or _toss_wait > 0.0 or blasts == null or _climb > 0.0 or _healing > 0.0:
		return false
	_toss_wait = randf_range(5.0, 9.0)
	var d := to.distance_to(global_position)
	if d < 10.0 or d > 27.0:
		return false
	var off := float(SKILL["stray"])
	var way: Vector3 = blasts.lob(global_position + EYE, to + Vector3(randf_range(-off, off), 0, randf_range(-off, off)), blasts.FUSE - 0.6)
	if way == Vector3.ZERO:
		return false
	_toss_way = way
	_toss = 0.55
	_moving = false
	return true


## What a blast of its own does to the player, as a share of the player's own grenades.
func blast_share() -> float:
	return SKILL["blast"]


## A grenade has come down near it. If it notices, and is not already running for the circle, it runs from it.
func see_grenade(at: Vector3, by: Node3D) -> void:
	if passive or dropping or state == "dead" or state == "zone" or randf() > float(SKILL["wary"]):
		return
	if _ray(global_position + EYE, at + Vector3(0, 0.1, 0), WORLD | LOOSE).size() > 0:
		return  # behind something already, or it never saw it come down
	await get_tree().create_timer(randf_range(0.25, 0.55), false, true).timeout
	if state == "dead" or not is_inside_tree():
		return
	var best := global_position
	var most := 0.0
	var off := randf() * TAU
	for i in 10:
		var a := off + TAU * i / 10.0
		var p := _on_nav(global_position + Vector3(cos(a), 0, sin(a)) * 8.0)
		var gain := p.distance_to(at) + (4.0 if not _ray(at + Vector3(0, 0.2, 0), p + Vector3(0, 0.8, 0), WORLD | LOOSE).is_empty() else 0.0)
		if gain > most:
			most = gain
			best = p
	if foe == null or not _alive(foe):
		foe = player
	fled += 1
	_healing = 0.0
	_toss = 0.0
	_last_known = at if by == null else by.global_position
	state = "to_cover"
	_cover_tries = 2  # wherever it ends up will do
	_go(best, float(SKILL["run"]) * 1.15)


## Fires the burst it is on. True when that burst has just ended, or the magazine has.
func _burst(dt: float) -> bool:
	_shot_timer -= dt
	if _shot_timer > 0.0:
		return false
	fire_round()
	if reloading > 0.0:
		return true
	_burst_left -= 1
	_shot_timer = float(SKILL["shot_gap"]) * float(own["gap"])
	if _burst_left > 0:
		return false
	var d := foe.global_position.distance_to(global_position) if _alive(foe) else FAR
	var rest := 0.65 if d < CLOSE else 1.25 if d > FAR else 1.0
	_burst_left = _burst_size()
	_shot_timer = randf_range(SKILL["pause"][0], SKILL["pause"][1]) * rest * float(own["pause"])
	return true


## Long bursts up close, two rounds at a time far off.
func _burst_size() -> int:
	var d := foe.global_position.distance_to(global_position) if foe != null and _alive(foe) else CLOSE
	var rounds := int(SKILL["burst"]) + 2 if d < CLOSE else 2 if d > FAR else int(SKILL["burst"])
	return maxi(1, roundi(rounds * float(own["burst"])))


func _alert(reaction_scale: float) -> void:
	state = "fight"
	_aim_t = 0.0
	_moving = false
	_unseen = 0.0
	_react = float(SKILL["reaction"]) * reaction_scale + float(own["react"])
	_bursts_left = randi_range(SKILL["bursts"][0], SKILL["bursts"][1])
	_shot_timer = 0.0
	_timer = randf_range(1.0, 2.0)
	if foe == null:
		foe = player
	_burst_left = _burst_size()
	if _sees:
		_last_known = foe.global_position


func _seek_cover(first := true) -> void:
	if first:
		_cover_tries = 0
	if Engine.get_physics_frames() == _spot_tick:  # another bot is looking this tick: ask on the next
		_cover_asked = true
		return
	var p := _spot(true)
	if p == global_position:  # nowhere to hide: stand and fight
		_bursts_left = randi_range(SKILL["bursts"][0], SKILL["bursts"][1])
		state = "fight"
		return
	state = "to_cover"
	_go(p, SKILL["run"])


## Sets off for `to` along the navigation mesh.
func _go(to: Vector3, speed: float) -> void:
	var ask := NavigationPathQueryParameters3D.new()
	ask.map = _map()
	ask.start_position = global_position
	ask.target_position = to
	ask.navigation_layers = 1 if state == "to_cover" else 3  # under fire it runs for cover, and climbs nothing
	ask.path_search_max_polygons = 0  # left alone it gives up after 4096, short of the far side of the island
	var got := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(ask, got)
	if state == "zone" and not got.path.is_empty() and got.path[-1].distance_to(to) > 6.0:
		# It stands on something with no way down, such as a block of stone: the way from there back to it
		# ends at the nearest place that has one, and it steps off towards that.
		ask.start_position = to
		ask.target_position = global_position
		NavigationServer3D.query_path(ask, got)
		if not got.path.is_empty() and got.path[-1].distance_to(global_position) < 14.0:
			ask.start_position = got.path[-1]
			ask.target_position = to
		NavigationServer3D.query_path(ask, got)
	_path = got.path
	_over.clear()
	for i in range(1, _path.size()):
		if got.path_types[i - 1] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK and Ground.vaults.has(got.path_rids[i - 1]):
			_over[i] = Ground.vaults[got.path_rids[i - 1]]
	_path_i = 0
	if to != _goal:
		_retries = 0
	_goal = to
	_speed = speed
	_moving = _path.size() > 1 and to.distance_to(global_position) > 0.4
	_stuck = 0.0


# --- seeing and finding places ------------------------------------------------------------

func _ray(from: Vector3, to: Vector3, mask := WORLD) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid(), player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


func _eye_of(who: Node3D) -> Vector3:
	return who.global_position + (Vector3(0, player.eye_y, 0) if who == player else EYE)


func _player_eye() -> Vector3:
	return _eye_of(foe if foe != null and _alive(foe) else player)


## Whether it can see somebody to fight. It keeps the one it is on while it can see them; otherwise
## it takes the nearest it can see, the player or another bot.
func _can_see() -> bool:
	if foe != null and _alive(foe) and _in_view(foe):
		return true
	var best: Node3D = null
	var best_d := INF
	for who: Node3D in others + [player]:
		if who == self or not _alive(who):
			continue
		var d := who.global_position.distance_squared_to(global_position)
		if d < best_d and _in_view(who):
			best = who
			best_d = d
	if best != null:
		foe = best
	return best != null


func _in_view(who: Node3D) -> bool:
	var from := global_position + EYE
	var to := _eye_of(who)
	var d := to - from
	if d.length() > (float(SKILL["sight"]) if who == player else BOT_SIGHT):
		return false
	if state == "patrol":
		var ahead := -global_basis.z
		if rad_to_deg(ahead.angle_to(Vector3(d.x, 0, d.z))) > float(SKILL["view"]) * 0.5:
			return false
	return _ray(from, to, WORLD | LOOSE | LEAVES).is_empty()


## Whether `p` is somewhere the bot can walk to without a long way round.
func _reachable(p: Vector3) -> bool:
	var on := _on_nav(p)
	if Vector2(on.x - p.x, on.z - p.z).length() > 0.8 or absf(on.y - p.y) > 1.0:
		return false
	var path := NavigationServer3D.map_get_path(_map(), global_position, on, true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return path.size() > 1 and length < global_position.distance_to(on) * 2.5 + 4.0


## The nearest place the bot can walk to that is out of the player's sight (hidden) or has
## a line of fire (not hidden). Returns its own position when there is none.
func _spot(hidden: bool) -> Vector3:
	# Looking over all these places is the dearest thing a bot does. Only one bot does it in any
	# one tick, and a bot far from the player does not do it at all: it holds where it stands.
	var tick := Engine.get_physics_frames()
	if tick == _spot_tick or global_position.distance_to(player.global_position) > 140.0:
		return global_position
	_spot_tick = tick
	var eye := _player_eye()
	var best := global_position
	var best_score := INF
	var keep := float(own["keep"]) + (8.0 if health < HURT else 0.0)  # the distance it likes to fight from
	var from_foe := Vector2(global_position.x - eye.x, global_position.z - eye.z)
	for ring: float in ([3.0, 6.0, 10.0, 15.0, 22.0, 30.0] if hidden else [3.0, 6.0, 10.0, 15.0]):
		for i in 16:
			var a := TAU * (i + randf() * 0.5) / 16.0
			var p := global_position + Vector3(cos(a), 0, sin(a)) * ring
			var on := _on_nav(p)  # judged where it will really stand, not where the ring fell
			if (_covered(on, eye) if hidden else _ray(on + EYE, eye, WORLD | LOOSE | LEAVES).is_empty()) and _reachable(p):
				p = on
				var score := ring + (0.0 if hidden else absf(p.distance_to(eye) - keep) * 0.3)
				if not hidden and _side != 0.0:  # so that several do not all come from the same side
					var round_foe := from_foe.angle_to(Vector2(p.x - eye.x, p.z - eye.z)) * _side
					score -= 8.0 * clampf(round_foe, -0.5, 1.0)
				if score < best_score:
					best_score = score
					best = p
		if best_score < INF and hidden:
			break
	return best


## Whether a ducked bot standing at `p` is out of sight from `eye`. Cover only has to hide a ducked
## bot, so a car or a low wall counts; but the whole of it must be hidden, head to feet, and
## still be hidden if it stops a step to either side of the spot.
func _covered(p: Vector3, eye: Vector3) -> bool:
	# A spot on the walking mesh floats a little over the ground: measure from the ground itself.
	var ground := _ray(p + Vector3(0, 0.3, 0), p - Vector3(0, 1.5, 0))
	if not ground.is_empty():
		p.y = ground["position"].y
	var across := Vector3(eye.z - p.z, 0, p.x - eye.x).normalized() * 0.35
	for side: float in [0.0, -1.0, 1.0]:
		for h: float in [1.05, 0.7, 0.4]:
			if _ray(p + across * side + Vector3(0, h, 0), eye, WORLD | LOOSE).is_empty():
				return false
	return true


# --- moving and shooting ------------------------------------------------------------------

func _move(dt: float) -> void:
	var want := Vector2.ZERO
	if _moving:
		while _path_i < _path.size():  # skip the corners already reached
			var gap := _path[_path_i] - global_position
			# On a hillside the route's corners sit above or below the real ground, so height counts
			# only loosely, and a corner it has stood on for a moment is passed whatever its height.
			var near := Vector2(gap.x, gap.z).length() < 0.45
			if near and (absf(gap.y) < 2.4 or _at_corner > 0.5):
				_path_i += 1
				_at_corner = 0.0
				if _over.has(_path_i) and _path_i < _path.size():
					_start_climb()
					return
			else:
				_at_corner = _at_corner + dt if near else 0.0
				break
		if _path_i >= _path.size():
			_moving = false
		else:
			var to := _path[_path_i] - global_position
			want = Vector2(to.x, to.z).normalized() * _speed
			_steer_t -= dt
			if _steer_t <= 0.0:
				_steer_t = 0.1
				_steer(Vector2(to.x, to.z))
			want = (want.rotated(_bend) + _aside * _speed).limit_length(_speed)
			if _dodge > 0.0:  # something its route does not know about is in the way: go round it
				_dodge -= dt
				want = (want.orthogonal() * _dodge_side + want * 0.35).normalized() * _speed
	var flat := Vector2(velocity.x, velocity.z).move_toward(want, 25.0 * dt)
	velocity.x = flat.x
	velocity.z = flat.y
	move_and_slide()
	var real := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	# Footfalls: one every stride, loud at a run and soft at a walk, silent while ducked.
	if is_on_floor() and real > 0.6 and not _crouched:
		_step_run += real * dt
		if _step_run >= (1.9 if real > 3.0 else 1.5):
			_step_run = 0.0
			steps += 1
			_footfall(real > 3.0)
	if _moving and real < 0.4:
		_stuck += dt
		if _stuck > 0.3 and _dodge <= 0.0:
			_dodge = 0.9
			_dodge_side = _bend_side if randf() < 0.7 else -_bend_side
			_stuck = 0.1
			# The corner it is making for may lie inside the rock: let go of any that are this close.
			while _path_i < _path.size() - 1 and not _over.has(_path_i + 1) and Vector2(_path[_path_i].x - global_position.x, _path[_path_i].z - global_position.z).length() < 3.5:
				_path_i += 1
		if _stuck > 0.25 and not _hopped and is_on_floor():  # a low edge in the way, like the side of a stair: hop it
			_hopped = true
			velocity.y = 3.4
		if _stuck > 1.0:
			_moving = false
			if _retries < 2 and global_position.distance_to(_goal) > 1.5:  # look for the way again from here
				_retries += 1
				_go(_goal, _speed)
	else:
		_stuck = 0.0
		_hopped = false
	# Face the player once aware of them, otherwise the way it walks.
	var aware := state == "fight" or (state == "zone" and _aim_t > 0.0) or state == "hide" or (state == "push" and not _moving)
	var toward := (_last_known - global_position) if aware else Vector3(flat.x, 0, flat.y)
	if Vector2(toward.x, toward.z).length() > 0.2:
		_face = atan2(-toward.x, -toward.z)
	rotation.y = lerp_angle(rotation.y, _face, 1.0 - exp(-dt * 10.0))
	_stride += real * dt * 3.2
	_step_legs(real)
	var rise := 0.0
	if aware:
		rise = clampf(atan2(_last_known.y - global_position.y, maxf(Vector2(toward.x, toward.z).length(), 1.0)), -0.7, 0.7)
	_hold(dt, aware, real, rise)
	_vest.visible = armor > 0.0


## Looks a few steps ahead, ten times a second: round a rock, a trunk or a crate before walking into it,
## and to one side of another bot. `to` is the way to the next corner of its route.
func _steer(to: Vector2) -> void:
	_aside = Vector2.ZERO
	var last := _path_i == _path.size() - 1
	for b: Node3D in (others if global_position.distance_squared_to(player.global_position) < 22500.0 else []):  # nobody sees the far ones brush past each other
		if b == self or not is_instance_valid(b) or b.state == "dead" or b.dropping:
			continue
		var off := Vector2(global_position.x - b.global_position.x, global_position.z - b.global_position.z)
		var d := off.length()
		if d < 2.4 and absf(global_position.y - b.global_position.y) < 1.5:
			if last and to.length() < 1.8 and Vector2(b.global_position.x - _goal.x, b.global_position.z - _goal.z).length() < 0.9:
				_moving = false  # somebody has the place already: beside them will do
				return
			var near := 1.0 - d / 2.4
			var away := off / d if d > 0.05 else Vector2.RIGHT.rotated(randf() * TAU)
			_aside += away * near * 0.7
			if to.dot(off) < 0.0:  # it is ahead: each keeps to its own right, so two never mirror each other
				_aside += to.normalized().orthogonal() * -1.0 * near * 1.2
	if last:  # the nearer its own place, the less it gives way, or it would never get there
		_aside *= clampf(to.length() / 2.5, 0.0, 1.0)
	var reach := minf(to.length(), clampf(_speed * 0.6, 1.4, 3.0))
	var dir := to.normalized()
	if _open(dir, reach):
		_bend = 0.0
		return
	# The corner itself may be inside the rock: then make for the one after it.
	if to.length() < 3.0 and _path_i < _path.size() and not _over.has(_path_i + 1):
		_feeler.transform = Transform3D(Basis.IDENTITY, _path[_path_i] + Vector3(0, 0.6, 0))
		_feeler.motion = Vector3.ZERO
		if not get_world_3d().direct_space_state.intersect_shape(_feeler, 1).is_empty():
			if _path_i < _path.size() - 1:
				_path_i += 1
			elif to.length() < 1.6:
				_moving = false
			return
	for far: float in [reach, 0.8]:  # in a tight place a step's worth of room will do
		for turn: float in [0.3, 0.55, 0.85, 1.2, 1.6]:
			for side: float in [_bend_side, -_bend_side]:
				if _open(dir.rotated(turn * side), far) and _no_wall(dir.rotated(turn * side), far):
					_bend = (turn + 0.08) * side
					_bend_side = side
					return
	_bend = 0.0


## Whether the bot can go `reach` metres that way without meeting a rock, a trunk or a crate.
func _open(dir: Vector2, reach: float) -> bool:
	if _feeler == null:
		_feeler = PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.3
		_feeler.shape = ball
		_feeler.collision_mask = LOOSE
	_feeler.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, 0.6, 0))
	_feeler.motion = Vector3(dir.x, 0, dir.y) * reach
	return get_world_3d().direct_space_state.cast_motion(_feeler)[0] >= 1.0


func _no_wall(dir: Vector2, reach: float) -> bool:
	var from := global_position + Vector3(0, 0.6, 0)
	var hit := _ray(from, from + Vector3(dir.x, 0, dir.y) * (reach + 0.3))
	return hit.is_empty() or hit["normal"].y > 0.6  # rising ground is not a wall


## Over a window sill or a low wall: up, across ducked, and down the other side.
func _start_climb() -> void:
	climbs += 1
	_climb_from = global_position
	_climb_to = _path[_path_i]
	_climb_top = maxf(float(_over[_path_i]) - 0.05, _climb_from.y)
	_climb_time = 0.55 + (_climb_top - _climb_from.y) * 0.3
	_climb = _climb_time
	_face = atan2(_climb_from.x - _climb_to.x, _climb_from.z - _climb_to.z)


func _climb_step(dt: float) -> void:
	_climb -= dt
	var t := 1.0 - clampf(_climb / _climb_time, 0.0, 1.0)
	var across := smoothstep(0.2, 1.0, t)
	var p := _climb_from.lerp(_climb_to, across)
	p.y = lerpf(_climb_from.y, _climb_top, smoothstep(0.0, 0.4, t)) if t < 0.6 else lerpf(_climb_top, _climb_to.y + 0.05, smoothstep(0.6, 1.0, t))
	global_position = p
	rotation.y = lerp_angle(rotation.y, _face, 1.0 - exp(-dt * 14.0))
	_legs[0].rotation.x = 1.3 * sin(t * PI)
	_legs[1].rotation.x = -0.4 * sin(t * PI)
	_knees[0].rotation.x = -1.5 * sin(t * PI)
	_knees[1].rotation.x = -1.0 * sin(t * PI)
	_settle(-0.3)
	_hold(dt, false, 4.0, 0.0)
	if _climb <= 0.0:
		var way := Vector2(_climb_to.x - _climb_from.x, _climb_to.z - _climb_from.z).normalized() * _speed * 0.7
		velocity = Vector3(way.x, 0, way.y)
		_path_i += 1
		_footfall(true)


## One round out of the magazine; the last one starts the reload.
func fire_round() -> void:
	_shoot()
	_recoil = minf(_recoil + (0.16 if own["burst"] == 0.0 else 0.05), 0.2)
	mag -= 1
	if mag <= 0:
		reloading = reload_time
		reloads += 1
		_gear.pitch_scale = 0.9
		_gear.play()


## Heard only by somebody near enough, so nothing is worked out for the rest.
func _footfall(running: bool) -> void:
	var ear: Vector3 = player.cam.global_position
	if ear.distance_to(global_position) > _feet.max_distance:
		return
	_feet.stream = Sfx.steps(Ground.surface(global_position, get_world_3d().direct_space_state), "run" if running else "walk")
	_feet.bus = _bus_from(global_position + Vector3(0, 0.4, 0), ear)
	_feet.volume_db = 7.0 if running else -2.0
	_feet.pitch_scale = randf_range(0.92, 1.04)
	_feet.play()


func _bus_from(at: Vector3, ear: Vector3) -> StringName:
	return &"Master" if _ray(at, ear).is_empty() else &"Muffled"


## The shot as the player hears it: sharp from near, a boom from far off, dull through a wall, and
## late by the time sound takes to get there.
func _bang(from: Vector3) -> void:
	var ear: Vector3 = player.cam.global_position
	var d := ear.distance_to(from)
	if d > _boom.max_distance:
		return
	var away := smoothstep(35.0, 120.0, d) * PI * 0.5
	var loud := float(Weapons.LIST[weapon]["loud"]) - float(Weapons.LIST[0]["loud"])  # against a rifle
	_sound.pitch_scale = randf_range(0.96, 1.03)
	_sound.volume_db = linear_to_db(maxf(cos(away), 0.001)) + loud
	_sound.bus = _bus_from(from, ear)
	_boom.volume_db = linear_to_db(maxf(sin(away), 0.001)) + loud
	for p: AudioStreamPlayer3D in [_sound, _boom]:
		if p.volume_db < -40.0 or d > p.max_distance:
			continue
		if d < 12.0:
			p.play()
		else:
			get_tree().create_timer(d / SOUND_SPEED, false).timeout.connect(p.play)


## One of its rounds going past the player's head at `at`.
func whizz(at: Vector3) -> void:
	_whiz.global_position = at
	_whiz.reset_physics_interpolation()
	_whiz.play()


func _shoot() -> void:
	shots_fired += 1
	var from := global_position + EYE - global_basis.z * 0.5
	if foe == null or not _alive(foe):
		foe = player
	var aim := foe.global_position + Vector3(0, (player.eye_y if foe == player else EYE.y) * 0.68, 0)
	var error := deg_to_rad(float(SKILL["spread"]) * float(own["spread"])) * sqrt(randf())
	error *= lerpf(1.7, 0.85, clampf(_aim_t / 2.0, 0.0, 1.0))  # the first rounds go wide, then it settles
	if state == "zone":
		error *= 1.8  # firing on the run
	if Vector2(foe.velocity.x, foe.velocity.z).length() > 3.0:
		error *= 1.5  # a moving target is harder to hit
	if foe != player:
		error *= 3.0  # bots are poor shots at each other, so their fights last and the match does
	var spec: Dictionary = Weapons.LIST[weapon]
	var late := from.distance_to(aim) / float(spec["v"])  # the round takes this long to get there
	aim += Vector3(foe.velocity.x, 0, foe.velocity.z) * late * float(SKILL["lead"]) + Vector3(0, 0.5 * rounds.FALL * late * late, 0)
	var d := (aim - from).normalized()
	var side := d.cross(Vector3.UP).normalized()
	var roll := randf() * TAU
	var dir := (d + (side * cos(roll) + side.cross(d) * sin(roll)) * tan(error)).normalized()
	var share := {"by": self, "from": global_position, "hurts": {}}  # a shotgun's balls add up to one blow for each body they meet
	for n in int(own.get("pellets", 1)):
		var way := dir
		if n > 0:
			var off := tan(deg_to_rad(float(own["cone"]))) * sqrt(randf())
			var turn := randf() * TAU
			way = (dir + (side * cos(turn) + side.cross(d) * sin(turn)) * off).normalized()
		rounds.fire(self, from, way, from + way * 0.4 - Vector3(0, 0.12, 0), spec, float(own["damage"]) * float(SKILL["damage"]), WORLD | LOOSE | BODIES, [get_rid()], share)
	_bang(from)
	# The others hear it too, once in a while and not with every round.
	if _call <= 0.0:
		_call = 5.0
		for o: Node3D in others:
			if o != self and o != foe:
				o.hear(global_position, float(SKILL["hearing"]) * 0.6, self)
