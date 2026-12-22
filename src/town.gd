extends Node3D
## The plaza district of the stylized town, with the light running from day to night,
## a gun in hand and targets to shoot. Not the game yet: the place where its look, frame
## rate and gunplay are worked out.
## Run: godot --path .                play, fullscreen
##      godot --path . -- --shots     save day, dusk and night shots to shots/
##      godot --path . -- --bench     print fps per quality preset and time of day
##      godot --path . -- --selftest  fire each gun at the targets and print what happened

const Kit := preload("res://src/world/mesh_kit.gd")
const PlayerScript := preload("res://src/people/player.gd")
const GunScript := preload("res://src/guns/gun.gd")
const TargetScript := preload("res://src/people/target.gd")
const CrosshairScript := preload("res://src/ui/crosshair.gd")
const BotScript := preload("res://src/people/bot.gd")
const LootScript := preload("res://src/world/loot.gd")
const RoundsScript := preload("res://src/guns/rounds.gd")
const BlastsScript := preload("res://src/guns/blasts.gd")
const ZoneScript := preload("res://src/world/zone.gd")
const MenuScript := preload("res://src/ui/menu.gd")
const MinimapScript := preload("res://src/ui/minimap.gd")
const TacMapScript := preload("res://src/ui/tacmap.gd")
const Island := preload("res://src/world/island.gd")
const Sfx := preload("res://src/sfx.gd")
const Ground := preload("res://src/world/ground.gd")
const Keys := preload("res://src/ui/keys.gd")
const Rooms := preload("res://src/world/rooms.gd")
const Places := preload("res://src/world/places.gd")
const CRATE_COUNT := 14
const RANGE := Vector2(-135.0, -5.0)  # the shooting range west of the town, where the practice dummies stand
var BOT_COUNT := 50  # how many bots a match has; --bots=N on the command line overrides it for a measurement
const CARS := "res://assets/kk_city/"
const CAR_SCALE := 4.8  # the kit is about 1/5 scale
const FLOOR_H := 3.2
const CYCLE_SECONDS := 60.0  # T runs the whole day in a minute; a real match takes 20
const START := Vector3(3.0, 0.1, 18.0)
const LOOK := Vector3(24.0, 3.0, -30.0)

const PAVING := Color("a48c74")
const GAS := Color(0.36, 0.4, 0.2)
const STONE := Color("c8b292")
const SAND := Color("e2ca90")
const ROOF := Color("e4d9c8")
const TRUNK := Color("8a6a4c")
const LEAF := Color("4f9d4a")
const WOOD := Color("9a6b42")
const CONCRETE := Color("c9c4bb")
const WALLS := [Color("f1e3cf"), Color("6fc3b8"), Color("f2a7a0"), Color("f4cf7e"), Color("e8876b"), Color("a9cbe6"), Color("f6efe4"), Color("d9b1d6")]
const SHUTTERS := [Color("2f7f86"), Color("a3543f"), Color("3f6fa8"), Color("5d8a4c"), Color("7a5a44")]

var quality := 1  # the preset that held 100 fps on a 6K monitor and a MacBook panel
var presets := [
	{"name": "High", "msaa": Viewport.MSAA_4X, "ssao": true, "scale": 1.0, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS},
	{"name": "Medium", "msaa": Viewport.MSAA_2X, "ssao": false, "scale": 0.93, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS},
	{"name": "Low", "msaa": Viewport.MSAA_DISABLED, "ssao": false, "scale": 0.75, "splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS},
]

# The day, as keys along tod 0..1: sun elevation and azimuth in degrees, light colours,
# how far the lamps are on, and moonlight.
var keys := [
	{"t": 0.0, "el": 52.0, "az": 140.0, "sun": Color(1.0, 0.96, 0.88), "e": 1.1, "top": Color(0.16, 0.45, 0.92), "hor": Color(0.60, 0.83, 0.98), "amb": Color(0.62, 0.74, 0.95), "ae": 0.5, "lamp": 0.0, "moon": 0.0, "cloud": Color(1.0, 1.0, 1.0), "sea": Color(0.10, 0.62, 0.72)},
	{"t": 0.5, "el": 27.0, "az": 172.0, "sun": Color(1.0, 0.89, 0.72), "e": 1.1, "top": Color(0.20, 0.44, 0.86), "hor": Color(0.78, 0.84, 0.88), "amb": Color(0.66, 0.72, 0.88), "ae": 0.5, "lamp": 0.0, "moon": 0.0, "cloud": Color(1.0, 0.95, 0.86), "sea": Color(0.12, 0.56, 0.68)},
	{"t": 0.7, "el": 7.0, "az": 192.0, "sun": Color(1.0, 0.58, 0.30), "e": 1.2, "top": Color(0.30, 0.24, 0.56), "hor": Color(1.0, 0.56, 0.30), "amb": Color(0.62, 0.48, 0.62), "ae": 0.45, "lamp": 0.6, "moon": 0.0, "cloud": Color(1.0, 0.62, 0.50), "sea": Color(0.42, 0.34, 0.52)},
	{"t": 0.8, "el": -3.0, "az": 200.0, "sun": Color(1.0, 0.42, 0.25), "e": 0.25, "top": Color(0.13, 0.12, 0.36), "hor": Color(0.78, 0.36, 0.34), "amb": Color(0.36, 0.34, 0.60), "ae": 0.5, "lamp": 1.0, "moon": 0.0, "cloud": Color(0.55, 0.36, 0.50), "sea": Color(0.16, 0.18, 0.40)},
	{"t": 0.9, "el": -14.0, "az": 205.0, "sun": Color(1.0, 0.4, 0.25), "e": 0.0, "top": Color(0.03, 0.05, 0.17), "hor": Color(0.08, 0.15, 0.32), "amb": Color(0.22, 0.32, 0.58), "ae": 0.55, "lamp": 1.0, "moon": 0.4, "cloud": Color(0.14, 0.19, 0.34), "sea": Color(0.04, 0.10, 0.24)},
	{"t": 1.0, "el": -20.0, "az": 210.0, "sun": Color(1.0, 0.4, 0.25), "e": 0.0, "top": Color(0.02, 0.04, 0.14), "hor": Color(0.07, 0.14, 0.30), "amb": Color(0.22, 0.32, 0.58), "ae": 0.55, "lamp": 1.0, "moon": 0.45, "cloud": Color(0.12, 0.17, 0.32), "sea": Color(0.03, 0.09, 0.22)},
]

var player: CharacterBody3D
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var hud: Label
var gun: Node3D
var rounds: Node3D
var blasts: Node3D
var crosshair: Control
var targets: Array[Node3D] = []
var bots: Array[CharacterBody3D] = []
var loot: Node3D
var _alive := 0
var _round_t := 0.0
var _round_over := false
var _scripted := false
var _loading := false  # a round is being set up: it cannot be paused half-made
var mat_lit: StandardMaterial3D
var mat_lamp: StandardMaterial3D
var mat_cloud: StandardMaterial3D
var mat_sea: StandardMaterial3D
var zone: Node3D
var nav: NavigationRegion3D
var menu: CanvasLayer
var minimap: Control
var tacmap: Control
var _gas := 0.0  # 0..1: how far the view has gone into the gas
var _fog_base := Color.WHITE
var blocks: Array = []  # every building's footprint, for the minimap
## "title": the main menu over the town. "play". "pause". "over": the result is up.
var mode := "play"
var _title_cam: Camera3D
var _title_t := 0.0
var _tab_was := false
var _stage_seen := -1
## The way in: the plane crosses the island from the west and the player jumps when they like.
var DROP_FROM := Vector3(-600.0, 250.0, -70.0)  # a new line across the island every match
var DROP_TO := Vector3(-60.0, 250.0, -4.0)  # whoever has not jumped by here is put out, and comes down in the town
const DROP_SPEED := 62.0
var _dropping := false
var _hunt_t := 0.0
var _town_mats: Dictionary
var _nav_ready := false
var _landmarks: Array[Vector2] = []
var _landmark_r: Array[float] = []  # ruins and huts out in the country: crates and bots are drawn to them
var _amb := {}  # the world's bed of sound: sea, night insects, gas, heartbeat
var _drop_t := 0.0
var _plane: MeshInstance3D
var nav_ms := 0
## `--bench --stand-in`: the bench in the small window with the 3D picture drawn at the
## Dell's pixel count (1600×900 × 1.855² = 3440×1440). For when the screen is locked and
## fullscreen is refused. Its numbers stop at the screen's refresh rate and are only for
## comparing one build with another, not for the 100 fps promise.
var _stand_in := false
var kills := 0
var _auto_time := true  # the match carries the light from day to night; the time keys take it over
var lamps: Array[OmniLight3D] = []
var tod := 0.0
var cycling := false
var vsync := true
var _applied_tod := -1.0
var _frame_ms: Array[float] = []
var _low_fps := 0.0
var _hud_t := 0.0


func _ready() -> void:
	Kit.audit = "--audit" in OS.get_cmdline_user_args()
	Sfx.setup_buses()
	Ground.houses = blocks
	Places.paved.clear()
	Places.taken.clear()
	Ground.doors.clear()
	Ground.stairs.clear()
	Ground.paved = Places.paved
	_build_environment()
	_build_town()
	_build_far()
	_build_zone()
	_bake_navigation.call_deferred()
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	add_child(player)
	player.place(START, LOOK)
	_build_targets()
	gun = Node3D.new()
	gun.set_script(GunScript)
	player.cam.add_child(gun)
	gun.setup(player, self)
	rounds = Node3D.new()
	rounds.set_script(RoundsScript)
	add_child(rounds)
	rounds.setup(player, gun)
	gun.rounds = rounds
	blasts = Node3D.new()
	blasts.set_script(BlastsScript)
	add_child(blasts)
	blasts.setup(player, gun, bots)
	var layer := CanvasLayer.new()
	crosshair = Control.new()
	crosshair.set_script(CrosshairScript)
	crosshair.gun = gun
	crosshair.player = player
	crosshair.blasts = blasts
	gun.hit_confirmed.connect(crosshair.on_hit)
	gun.fired.connect(_on_gunshot)
	player.made_noise.connect(_on_player_noise)
	for bed: Array in [["sea", Sfx.surf()], ["night", Sfx.crickets()], ["gas", Sfx.wind()], ["heart", Sfx.heart()]]:
		var p := AudioStreamPlayer.new()
		p.stream = bed[1]
		p.volume_db = -60.0
		add_child(p)
		p.play()
		_amb[bed[0]] = p
	(_amb["gas"] as AudioStreamPlayer).pitch_scale = 0.45
	var chime := AudioStreamPlayer.new()  # a new stage, the gas on the move
	chime.stream = Sfx.tones([440.0, 660.0, 990.0], 0.5, 6.0, 0.2)
	chime.volume_db = -12.0
	add_child(chime)
	crosshair.announced.connect(chime.play)
	gun.kill_made.connect(func(head: bool, metres: float, by: String) -> void:
		crosshair.on_kill("%s  ·  %s%d m" % [tr(by), tr("Headshot  ·  ") if head else "", int(metres)], head))
	player.hurt_from.connect(crosshair.on_hurt)
	player.died.connect(_on_player_died)
	player.collision_mask = 1 | 2 | Island.LAYER | 16 | 32  # scenery, bots, the open land and crates
	loot = Node3D.new()
	loot.set_script(LootScript)
	add_child(loot)
	loot.setup(player, gun)
	loot.took.connect(crosshair.on_took)
	crosshair.loot = loot
	layer.add_child(crosshair)
	minimap = Control.new()
	minimap.set_script(MinimapScript)
	minimap.player = player
	minimap.zone = zone
	minimap.blocks = blocks
	layer.add_child(minimap)
	tacmap = Control.new()
	tacmap.set_script(TacMapScript)
	tacmap.player = player
	tacmap.zone = zone
	tacmap.blocks = blocks
	tacmap.chart = Island.chart()
	tacmap.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(tacmap)
	menu = CanvasLayer.new()
	menu.set_script(MenuScript)
	add_child(menu)
	menu.changed.connect(_apply_setting)
	menu.play.connect(_start_match)
	menu.restart.connect(_start_match)
	menu.resume.connect(_resume)
	menu.to_title.connect(_to_title)
	_title_cam = Camera3D.new()
	_title_cam.fov = 55.0
	_title_cam.far = 900.0
	add_child(_title_cam)
	hud = Label.new()
	hud.visible = false
	hud.position = Vector2(18, 14)
	hud.label_settings = LabelSettings.new()
	hud.label_settings.font_size = 15
	hud.label_settings.outline_size = 5
	hud.label_settings.outline_color = Color(0, 0, 0, 0.75)
	layer.add_child(hud)
	add_child(layer)
	get_window().size_changed.connect(_on_resize)
	_on_resize()
	_apply_time()
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--bots="):
			BOT_COUNT = int(arg.trim_prefix("--bots="))
	AudioServer.set_bus_mute(0, not args.is_empty())  # the scripted runs fire a lot; only play has sound
	_scripted = not args.is_empty()
	menu.owns_pointer = not _scripted
	gun.infinite = _scripted
	if _scripted:
		menu.path = "user://settings_check.cfg"  # the checks never touch the real settings
		for arg: String in args:
			if arg.begins_with("--lang="):
				TranslationServer.set_locale(arg.trim_prefix("--lang="))
		hud.visible = true
	else:
		mode = "title"
		menu.load_settings()
		for key: String in menu.values:
			if key != "fullscreen":
				_apply_setting(key)
	for i in 2:  # the town's collision exists only after a physics step, and placing bots needs it
		await get_tree().physics_frame
	if _scripted:
		await _new_round()
	if "--shots" in args:
		_shots.call_deferred()
	elif "--probe" in args:  # what the window and the screens report, for display problems
		_scripted = false
		_go_fullscreen()
		await get_tree().create_timer(3.0).timeout
		var w := get_window()
		if "--move" in args:  # what F10 does
			_next_screen()
			await get_tree().create_timer(3.0).timeout
		print("PROBE screens=%d primary=%d current=%d" % [DisplayServer.get_screen_count(), DisplayServer.get_primary_screen(), w.current_screen])
		for i in DisplayServer.get_screen_count():
			print("PROBE screen %d: size %s pos %s scale %s" % [i, DisplayServer.screen_get_size(i), DisplayServer.screen_get_position(i), DisplayServer.screen_get_scale(i)])
		print("PROBE window mode %d size %s pos %s viewport %s 3d scale %s fov %s" % [w.mode, w.size, w.position, get_viewport().get_visible_rect().size, get_viewport().scaling_3d_scale, player.cam.fov])
		get_viewport().get_texture().get_image().save_png("res://shots/probe.png")
		get_tree().quit()
	elif "--audit" in args:
		_audit()
		get_tree().quit()
	elif "--packcheck" in args:
		_pack_check()
		get_tree().quit()
	elif "--groundcheck" in args:  # does the land that is drawn lie where the land that is walked on does?
		var space := get_world_3d().direct_space_state
		var worst := 0.0
		var total := 0.0
		var n := 0
		for i in 4000:
			var p := _wild_point()
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 90.0, p.y), Vector3(p.x, -10.0, p.y), 8))
			if hit.is_empty():
				continue
			var gap := absf(float(hit["position"].y) - Island.height(p.x, p.y))
			worst = maxf(worst, gap)
			total += gap
			n += 1
		print("GROUND %d points: drawn and walked land differ by %.3f m at most, %.3f m on average" % [n, worst, total / maxf(n, 1)])
		get_tree().quit()
	elif "--selftest" in args:
		_selftest.call_deferred()
	elif "--bench" in args:
		_stand_in = "--stand-in" in args
		if not _stand_in:
			get_window().mode = Window.MODE_FULLSCREEN
		_bench.call_deferred()
	elif "--matchsim" in args:
		_match_sim.call_deferred()
	elif "--dropsim" in args:
		_drop_sim()
	elif "--menushots" in args:
		_menu_shots.call_deferred()
	else:
		if menu.values["fullscreen"]:
			_go_fullscreen()
		_to_title()


# --- menus, pause and the settings ---------------------------------------------------------

## The main menu: the town at golden hour, seen from a camera that circles the plaza.
func _to_title() -> void:
	get_tree().paused = false
	mode = "title"
	menu.in_match = false
	menu.close()
	await _new_round()
	for b in bots:
		b.passive = true
	player.frozen = true
	player.invulnerable = true
	crosshair.visible = false
	minimap.visible = false
	hud.visible = false
	_title_cam.current = true
	_set_tod(0.66)
	menu.open("title")


func _start_match() -> void:
	get_tree().paused = false
	menu.close()
	mode = "play"
	menu.in_match = true
	_loading = true
	await _new_round()
	_loading = false
	player.invulnerable = false
	crosshair.visible = true
	minimap.visible = true
	hud.visible = menu.values["debug"]
	player.cam.current = true
	if not _scripted:
		_begin_drop()


## The match opens in the air: in the plane, over the west of the island, heading for the town.
func _begin_drop() -> void:
	if _plane == null:
		var k := Kit.new()
		k.box(Vector3(0, 0, 0), Vector3(3.2, 3.0, 24.0), Color("e9e4d8"))
		k.frustum(Vector3(0, -1.5, -15.0), Vector2(3.2, 6.0), Vector2(2.0, 6.0), 2.4, Color("e9e4d8"))
		k.box(Vector3(0, 1.0, 1.0), Vector3(34.0, 0.5, 5.0), Color("c9c4b8"))
		k.box(Vector3(0, 1.2, 11.0), Vector3(12.0, 0.4, 3.0), Color("c9c4b8"))
		k.box(Vector3(0, 3.4, 11.0), Vector3(0.5, 4.4, 3.4), Color("d9534a"))
		for side: float in [-8.0, 8.0]:
			k.tube(Vector3(side, 0.2, -2.6), Vector3(side, 0.2, 2.6), 1.0, 1.0, 6, Color("56595c"))
		_plane = MeshInstance3D.new()
		_plane.mesh = k.commit(_materials_far())
		add_child(_plane)
	var turn := randf() * TAU
	var across := Vector2(cos(turn), sin(turn))
	var over := Island.CENTRE - across * 500.0
	var until := Island.CENTRE + across * 300.0
	while Island.shore(until.x, until.y) < 40.0:  # the last place to jump is over dry land
		until -= across * 20.0
	DROP_FROM = Vector3(over.x, 250.0, over.y)
	DROP_TO = Vector3(until.x, 250.0, until.y)
	var dir := (DROP_TO - DROP_FROM).normalized()
	_plane.rotation.y = atan2(-dir.x, -dir.z)
	_plane.visible = true
	_dropping = true
	_drop_t = 0.0
	player.place(DROP_FROM + Vector3(0, -5.0, 0), DROP_FROM + dir * 60.0 + Vector3(0, -40.0, 0))
	player.board()
	# The bots ride the same plane and jump where the line passes nearest the place each is going.
	var line := Vector2(DROP_TO.x - DROP_FROM.x, DROP_TO.z - DROP_FROM.z)
	for b in bots:
		var want := Vector2(b.position.x, b.position.z)
		var t := clampf((want - Vector2(DROP_FROM.x, DROP_FROM.z)).dot(line) / line.length_squared(), 0.03, 1.0)
		var out := Vector2(DROP_FROM.x, DROP_FROM.z) + line * t
		var land: Vector3 = b.position
		if want.distance_to(out) > 330.0:  # too far to glide: it comes down as near as it can get
			land = _free_spot(out + (want - out).normalized() * 330.0, 45.0)
		b.passive = true
		b.begin_drop(t * line.length() / DROP_SPEED + randf_range(0.0, 1.2), Vector3(out.x, DROP_FROM.y - 6.0, out.y), land)
	tacmap.wide = true
	tacmap.route = [DROP_FROM, DROP_TO]


func _physics_process(dt: float) -> void:
	if not _dropping:
		return
	_drop_t += dt
	var dir := (DROP_TO - DROP_FROM).normalized()
	var along := _drop_t * DROP_SPEED
	_plane.global_position = DROP_FROM + dir * along
	_plane.visible = along < 2500.0
	gun.visible = false
	if player.drop == "plane":
		player.global_position = _plane.global_position + Vector3(0, -5.0, 0)
		var ready := _drop_t > 1.5
		crosshair.hint = tr("%s   Jump out") % Keys.label("jump") if ready else ""
		crosshair.altitude = player.global_position.y
		if (ready and Keys.down("jump")) or along >= DROP_FROM.distance_to(DROP_TO):
			player.jump_out(dir * DROP_SPEED)
	elif player.drop != "":
		var steer := tr("%s %s %s %s   Steer") % [Keys.label("forward"), Keys.label("left"), Keys.label("back"), Keys.label("right")]
		crosshair.hint = tr("%s   Open parachute      %s") % [Keys.label("jump"), steer] if player.drop == "fall" else steer
		crosshair.altitude = player.above
	else:  # down
		_end_drop()


func _end_drop() -> void:
	_dropping = false
	_plane.visible = false
	gun.visible = true
	crosshair.hint = ""
	crosshair.altitude = -1.0
	tacmap.wide = false
	tacmap.route = []
	for b in bots:
		if not b.dropping:
			b.passive = false


func _pause() -> void:
	if mode != "play" or _round_over or _loading:
		return
	mode = "pause"
	get_tree().paused = true
	menu.open("pause")


func _resume() -> void:
	if mode != "pause":
		return
	mode = "play"
	menu.close()
	get_tree().paused = false


## The match is decided: the banner first, then the result screen.
func _finish(won: bool) -> void:
	_round_over = true
	zone.running = false
	var place := 1 if won else _alive + 1
	var seconds := int(_round_t)
	if _scripted:
		return
	await get_tree().create_timer(1.8).timeout
	if mode == "play" and _round_over:
		mode = "over"
		player.frozen = true
		menu.show_result(won, place, BOT_COUNT + 1, kills, seconds, gun.stats)


## One setting changed, in the menu or when the saved ones were read.
func _apply_setting(key: String) -> void:
	var v: Variant = menu.values[key]
	match key:
		"language":
			menu.speak()
		"sens":
			player.sens = player.BASE_SENS * float(v)
		"ads_sens":
			player.ads_sens = float(v)
		"fov":
			player.fov = float(v)
		"difficulty":
			BotScript.set_level(int(v))
		"quality":
			_set_quality(int(v))
		"match_len":
			zone.length = clampi(int(v), 0, 2)  # from the next match on
		"fps_cap":
			Engine.max_fps = [0, 100, 120, 144][clampi(int(v), 0, 3)] if not _scripted else 0
		"vsync":
			vsync = v
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
		"volume":
			AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(v), 1.0) / 100.0))
			AudioServer.set_bus_mute(0, float(v) < 1.0 or _scripted)
		"view_motion":
			player.view_motion = v
		"fullscreen":
			if v:
				_go_fullscreen()
			else:
				get_window().mode = Window.MODE_WINDOWED
		"debug":
			hud.visible = v and (mode == "play" or mode == "pause")


## A whole match at eight times speed with the player standing in the plaza unhurt, to see
## what the bots do as the circle closes: how many the circle catches at each stage.
## The real way in, with nobody at the keys: the plane flies its whole route, drops the player at
## the end, and the parachute opens by itself.
func _drop_sim() -> void:
	_scripted = false
	await _start_match()
	AudioServer.set_bus_mute(0, true)
	player.invulnerable = true
	var in_plane := 0.0
	var falling := 0.0
	var gliding := 0.0
	var waited := 0.0
	while _dropping and waited < 60.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		waited += dt
		match player.drop:
			"plane": in_plane += dt
			"fall": falling += dt
			"chute": gliding += dt
	for wait in 3000:  # the last of the bots may still be under a parachute
		if not bots.any(func(b: Node) -> bool: return b.dropping):
			break
		await get_tree().physics_frame
	var awake := bots.all(func(b: Node) -> bool: return not b.passive and not b.dropping)
	var down := bots.filter(func(b: Node) -> bool: return b.state != "dead" and absf(b.global_position.y - maxf(Island.height(b.global_position.x, b.global_position.z), -0.6)) < 9.0).size()
	print("DROP bots: %d of %d on the ground or a floor, %d alive" % [down, bots.size(), _alive])
	var good: bool = not _dropping and player.is_on_floor() and in_plane > 5.0 and falling > 1.0 and gliding > 2.0 and awake and gun.visible
	print("DROP: plane %.1f s, fall %.1f s, parachute %.1f s, down at %s, bots awake %s, gun shown %s -> %s" % [in_plane, falling, gliding, player.global_position, awake, gun.visible, "ok" if good else "FAIL"])
	get_tree().quit(0 if good else 1)


func _match_sim() -> void:
	_scripted = false
	await _start_match()
	AudioServer.set_bus_mute(0, true)
	player.place(START, LOOK)  # the sim starts on the ground: no drop
	_end_drop()
	player.invulnerable = true
	player.frozen = true
	if "--away" in OS.get_cmdline_user_args():  # out of sight, so the bots roam and do not fight
		player.place(Vector3(0, 0.1, 130), Vector3(0, 1.6, 0))
	Engine.time_scale = 8.0
	Engine.max_physics_steps_per_frame = 32
	var seen := -1
	var was_closing := false
	var climbed := {}  # bots seen above the ground floor at any moment
	var shots := 0
	while zone.running and _alive > 0:
		await get_tree().create_timer(1.0, false).timeout
		for b in bots:
			if b.state != "dead" and b.global_position.y > 2.0:
				climbed[b] = true
		if zone.stage != seen or zone.closing != was_closing:
			seen = zone.stage
			was_closing = zone.closing
			var caught := 0
			var outside := 0
			var up := 0
			for b in bots:
				if b.gassed:
					caught += 1
				elif b.state != "dead":
					if zone.outside(b.global_position):
						outside += 1
					if b.global_position.y > 2.0:
						up += 1
			print("MATCH %3d s  stage %d %s  radius %5.1f  alive %d  outside now %d  upstairs %d  lost to the circle %d" % [zone.elapsed, zone.stage + 1, "closing" if zone.closing else "waiting", zone.radius, _alive, outside, up, caught])
	for b in bots:
		shots += b.shots_fired
	print("MATCH ended around %s, %s" % [zone.end_point, Island.area_at(zone.end_point.x, zone.end_point.y, 400.0)])
	print("MATCH end at %d s: alive %d, bots that went upstairs at some point %d of %d, shots fired at the player %d, grenades gone off %d" % [zone.elapsed, _alive, climbed.size(), BOT_COUNT, shots, blasts.blown])
	get_tree().quit()


## Each menu screen saved as a picture, over the title view.
func _menu_shots() -> void:
	_scripted = false
	await _to_title()
	_scripted = true
	AudioServer.set_bus_mute(0, true)
	await _frames(30)
	menu._result = {"won": true, "place": 1, "of": BOT_COUNT + 1, "kills": 6, "seconds": 412, "stats": {"shots": 214, "hits": 96, "heads": 11, "damage": 1840.0, "longest": 47.0}}
	for which: String in ["title", "settings", "controls", "pause", "result", "guns"]:
		menu.open(which)
		await _frames(12)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/menu_%s.png" % which)
	get_tree().quit()


## Fullscreen on the widest screen attached: the external monitor when there is one, the
## laptop's own panel otherwise. F10 moves the game to the next screen.
func _go_fullscreen() -> void:
	var w := get_window()
	var widest := 0
	for i in DisplayServer.get_screen_count():
		if DisplayServer.screen_get_size(i).x > DisplayServer.screen_get_size(widest).x:
			widest = i
	w.current_screen = widest
	w.mode = Window.MODE_FULLSCREEN


func _next_screen() -> void:
	var w := get_window()
	var to := (w.current_screen + 1) % DisplayServer.get_screen_count()
	w.mode = Window.MODE_WINDOWED
	w.current_screen = to
	w.mode = Window.MODE_FULLSCREEN


func _process(dt: float) -> void:
	if cycling:
		tod = minf(1.0, tod + dt / CYCLE_SECONDS)
		cycling = tod < 1.0
	# The light moves slowly, so the sky is refreshed ten times a second, not every frame.
	if absf(tod - _applied_tod) > 0.0001 and Engine.get_process_frames() % 6 == 0:
		_apply_time()
	if mode == "play" and Keys.down("map_hold") != _tab_was:  # the full map while its key is held
		_tab_was = not _tab_was
		tacmap.visible = _tab_was
	if mode != "play":
		tacmap.visible = false
	if mode == "title":
		_title_t += dt
		var a := _title_t * 0.05 + 0.9
		_title_cam.position = Vector3(6.0 + sin(a) * 46.0, 17.0, 2.0 + cos(a) * 46.0)
		_title_cam.look_at(Vector3(6.0, 3.0, 0.0))
	if not _round_over and mode == "play":
		_round_t += dt
		if not _scripted:
			_run_match(dt)
	# The bed of sound follows where the player is and what hour it is.
	var playing := mode == "play" and not _round_over
	# The sea is all round the island. `shore` is how far inland the player is; the town's own slab hides its
	# beach from it, so there the distance to that beach counts. High up it fades.
	var at := player.global_position
	var inland := minf(maxf(Island.shore(at.x, at.z), 0.0), absf(at.x - 70.0) if Island.PAVED.grow(30.0).has_point(Vector2(at.x, at.z)) else INF)
	var near_sea := clampf(1.0 - inland / 110.0, 0.0, 1.0) * clampf(1.0 - at.y / 90.0, 0.0, 1.0)
	_bed("sea", lerpf(-34.0, -15.0, near_sea) if mode != "pause" else -60.0, dt)
	_bed("night", -22.0 if tod > 0.8 and mode != "pause" else -60.0, dt)
	_bed("gas", -11.0 if playing and crosshair.outside else -60.0, dt)
	_bed("heart", -5.0 if playing and player.health < 35.0 and player.health > 0.0 else -60.0, dt)
	_frame_ms.append(dt * 1000.0)
	_hud_t += dt
	if _hud_t >= 0.5:
		_hud_t = 0.0
		_frame_ms.sort()
		_low_fps = 1000.0 / _frame_ms[int(_frame_ms.size() * 0.99)]
		_frame_ms.clear()
		var size: Vector2 = Vector2(get_window().size) * _render_scale()
		var phase := tr("Day") if tod < 0.6 else tr("Dusk") if tod < 0.85 else tr("Night")
		var across := rad_to_deg(2.0 * atan(tan(deg_to_rad(player.cam.fov) * 0.5) * size.x / size.y))
		hud.text = tr("%d fps · lowest 1%%: %d fps · %d×%d · quality %s · vertical sync %s\nThe keys are under Controls in the Esc menu  ` hides this\n%s (%d%%)   F5 day  F6 dusk  F7 night  T let the day run  [ ] change the hour\nF1 view angle %d° high, %d° wide  F2 mouse speed  F3 quality  F4 vertical sync  F8 view sway") % [
			Engine.get_frames_per_second(), _low_fps, size.x, size.y, tr(presets[quality]["name"]), tr("On") if vsync else tr("Off"),
			phase, tod * 100.0, player.cam.fov, across]


func _unhandled_input(e: InputEvent) -> void:
	if Keys.hit(e, "map"):
		tacmap.visible = not tacmap.visible and mode == "play"
		return
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:  # the keys that always work
		KEY_ESCAPE:
			if not _scripted:
				_pause()
			return
		KEY_Z:
			if tacmap.visible:
				tacmap.wide = not tacmap.wide
			return
		KEY_QUOTELEFT:
			menu.set_value("debug", not menu.values["debug"])
			return
		KEY_F10:
			_next_screen()
			return
		KEY_F9, KEY_F11:  # macOS keeps F11 for Show Desktop, so F9 does the same
			menu.set_value("fullscreen", get_window().mode != Window.MODE_FULLSCREEN)
			return
	if not hud.visible:  # the rest are the builder's keys, live only while the performance readout is up
		return
	match e.keycode:
		KEY_F5:
			_set_tod(0.1)
		KEY_F6:
			_set_tod(0.72)
		KEY_F7:
			_set_tod(1.0)
		KEY_T:
			_auto_time = false
			tod = 0.0 if tod >= 1.0 or not cycling else tod
			cycling = not cycling
		KEY_BRACKETLEFT:
			_set_tod(maxf(0.0, tod - 0.04))
		KEY_BRACKETRIGHT:
			_set_tod(minf(1.0, tod + 0.04))
		KEY_F1:
			player.cycle_fov()
		KEY_F2:
			player.cycle_sens()
		KEY_F3:
			_set_quality((quality + 1) % presets.size())
		KEY_F4:
			vsync = not vsync
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
		KEY_F8:
			player.view_motion = not player.view_motion


func _set_tod(t: float) -> void:
	_auto_time = false
	tod = t
	cycling = false
	_apply_time()


## The share of the window's pixels the 3D view is drawn at. macOS gives a large external
## monitor a doubled backing store (6880x2880 for a 3440x1440 panel); drawing all of it
## costs four times the pixels for no visible gain, so that case is drawn at the panel's own size.
func _render_scale() -> float:
	if _stand_in:
		return minf(2.0, float(presets[quality]["scale"]) * 1.855)
	var doubled := get_window().size.x > 4000
	return float(presets[quality]["scale"]) * (0.5 if doubled else 1.0)


## Fullscreen only reports its real size after it is applied, and the readout has to
## stay legible on a 3024-pixel laptop panel and a doubled 6880-pixel monitor alike.
func _on_resize() -> void:
	_set_quality(quality)
	var area := Vector2(get_window().size)
	var u := area.y / 900.0
	minimap.size = Vector2(200.0, 200.0) * u
	minimap.position = Vector2(24.0 * u, 24.0 * u)
	hud.position = Vector2(24.0 * u, 276.0 * u)
	hud.label_settings.font_size = maxi(15, get_window().size.x / 105)
	hud.label_settings.outline_size = hud.label_settings.font_size / 3


func _set_quality(i: int) -> void:
	quality = i
	var p: Dictionary = presets[i]
	var vp := get_viewport()
	vp.msaa_3d = p["msaa"]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if p["msaa"] == Viewport.MSAA_DISABLED else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = _render_scale()
	env.ssao_enabled = p["ssao"]
	sun.directional_shadow_mode = p["splits"]
	moon.directional_shadow_mode = p["splits"]


# --- light --------------------------------------------------------------------------

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 12.0
	sky_mat.sun_curve = 0.08
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.0006
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.1
	env.glow_intensity = 0.7
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	sun.light_angular_distance = 0.0  # crisp shadows: the soft kind breaks into grain and stripes on a slope
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 150.0
	for light: DirectionalLight3D in [sun, moon]:
		light.shadow_bias = 0.03  # at the usual 0.1 the shade right under an eave leaks out in stripes
	moon.light_color = Color(0.6, 0.72, 1.0)
	moon.basis = Basis.looking_at(-_sky_dir(42.0, -35.0))
	add_child(moon)


func _sky_dir(el_deg: float, az_deg: float) -> Vector3:
	var el := deg_to_rad(el_deg)
	var az := deg_to_rad(az_deg)
	return Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az))


func _key(name: String) -> Variant:
	for i in keys.size() - 1:
		var a: Dictionary = keys[i]
		var b: Dictionary = keys[i + 1]
		if tod <= b["t"]:
			return lerp(a[name], b[name], clampf((tod - a["t"]) / (b["t"] - a["t"]), 0.0, 1.0))
	return keys[-1][name]


func _apply_time() -> void:
	_applied_tod = tod
	var energy: float = _key("e")
	sun.visible = energy > 0.01
	sun.light_energy = energy
	sun.light_color = _key("sun")
	sun.basis = Basis.looking_at(-_sky_dir(maxf(_key("el"), 1.5), _key("az")))
	var moonlight: float = _key("moon")
	moon.visible = moonlight > 0.01
	moon.light_energy = moonlight
	var top: Color = _key("top")
	var hor: Color = _key("hor")
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor
	sky_mat.ground_bottom_color = hor.darkened(0.4)
	env.ambient_light_color = _key("amb")
	env.ambient_light_energy = _key("ae")
	_fog_base = hor.lerp(top, 0.25)
	env.fog_light_color = _fog_base.lerp(GAS, _gas)
	var lamp: float = _key("lamp")
	mat_lit.emission_energy_multiplier = lamp * 2.6
	mat_lamp.emission_energy_multiplier = lamp * 4.0
	for l in lamps:
		l.visible = lamp > 0.02
		l.light_energy = lamp * 4.5
	mat_cloud.albedo_color = _key("cloud")
	mat_sea.albedo_color = _key("sea")
	zone.mat.set_shader_parameter("strength", 0.55 - lamp * 0.3)  # at night the town should still be what you see


# --- town ---------------------------------------------------------------------------

func _build_town() -> void:
	_town_mats = _materials()
	var k := Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7

	# ground, plaza, beach and the sea wall
	k.box(Vector3(-60, -1.0, -30), Vector3(240, 2.0, 320), PAVING, "solid", true)
	k.box(Vector3(0, 0.03, 0), Vector3(60, 0.06, 44), STONE)
	for i in 5:  # paler bands across the plaza, so the ground reads as paving
		k.box(Vector3(-24.0 + i * 12.0, 0.035, 0), Vector3(0.5, 0.07, 44), STONE.lightened(0.1))
	k.xf = Transform3D(Basis(Vector3(0, 0, 1), -atan2(1.9, 26.0)), Vector3(72.9, -1.2, -30))
	k.box(Vector3.ZERO, Vector3(26.2, 0.5, 320), SAND, "solid", true)
	k.xf = Transform3D.IDENTITY
	k.box(Vector3(260, -3.4, -30), Vector3(400, 1.0, 320), SAND.darkened(0.3), "solid", true)
	k.box(Vector3(59, 0.45, 62), Vector3(0.7, 0.9, 136), ROOF, "solid", true)
	k.box(Vector3(59, 0.45, -104), Vector3(0.7, 0.9, 172), ROOF, "solid", true)

	# the plaza's own buildings
	var arcade_at := Vector3(-29, 0, 7)
	_house(k, arcade_at, 26, 10, 2, WALLS[4], PI * 0.5, rng)
	_arcade(k, arcade_at, PI * 0.5, 26, 10, WALLS[4])
	_open_house(k, Vector3(-17, 0, -27), 12, 10, 2, WALLS[1], 0.0, rng)
	_open_house(k, Vector3(2, 0, -28), 16, 12, 2, WALLS[0], 0.0, rng, true)
	_pergola(k, Vector3(2, 0, -19.6), 12.0)
	_open_house(k, Vector3(21, 0, -27), 11, 10, 1, WALLS[2], 0.0, rng, false, "shop")
	_open_house(k, Vector3(40, 0, -27), 12, 10, 2, WALLS[3], 0.0, rng)
	_open_house(k, Vector3(37, 0, 8), 14, 12, 2, WALLS[1], -PI * 0.5, rng)
	_open_house(k, Vector3(38, 0, 26), 10, 10, 1, WALLS[6], -PI * 0.5, rng, false, "shop")
	_open_house(k, Vector3(-8, 0, 29), 14, 10, 2, WALLS[5], PI, rng)
	_open_house(k, Vector3(12, 0, 30), 12, 10, 1, WALLS[7], PI, rng, false, "hut")

	# the streets behind, so the view and the frame rate are those of a district, not a set
	for row in 3:
		var x := -74.0
		while x < 54.0:
			var w := rng.randf_range(9.0, 13.0)
			if rng.randf() > 0.12:
				_house(k, Vector3(x + w * 0.5, 0, -48.0 - row * 17.0), w, rng.randf_range(9.0, 11.0), rng.randi_range(1, 3), WALLS[rng.randi() % WALLS.size()], 0.0, rng, rng.randf() < 0.2, rng.randf() < 0.25)
			x += w + rng.randf_range(2.5, 5.0)
	for col in 2:
		var z := -30.0
		while z < 44.0:
			var w := rng.randf_range(9.0, 13.0)
			_house(k, Vector3(-52.0 - col * 17.0, 0, z + w * 0.5), w, rng.randf_range(9.0, 11.0), rng.randi_range(1, 3), WALLS[rng.randi() % WALLS.size()], PI * 0.5, rng, false, rng.randf() < 0.25)
			z += w + rng.randf_range(2.5, 5.0)

	# palms
	for p: Array in [[-13, -17, 0.5, 0.2], [11, -16, 2.6, 0.32], [27, -11, 4.0, 0.25], [27, 12, 1.2, 0.2], [-19, 20, 5.2, 0.3], [20, 19, 3.3, 0.22], [47, -3, 0.4, 0.35], [49, 18, 2.2, 0.25]]:
		_palm(k, Vector3(p[0], 0, p[1]), rng.randf_range(8.0, 11.5), p[2], p[3], rng)
	for i in 12:
		_palm(k, Vector3(56.0 + rng.randf_range(-1.0, 1.0), 0, -90.0 + i * 15.0 + rng.randf_range(-3.0, 3.0)), rng.randf_range(7.5, 11.0), rng.randf_range(0.0, TAU), rng.randf_range(0.15, 0.4), rng)

	# props
	for b: Array in [[-6.5, 12.0, 0.35], [-2.2, 13.4, 0.2], [9.5, 13.0, -0.25], [24.0, 1.5, 1.3]]:
		_barrier(k, Vector3(b[0], 0, b[1]), b[2])
	for c: Array in [[29.0, 0.6, 3.0, 1.2], [29.2, 0.6, 4.4, 1.2], [29.1, 1.75, 3.7, 1.1], [27.6, 0.5, 4.0, 1.0], [-20.5, 0.55, -4.0, 1.1], [15.0, 0.5, -19.5, 1.0]]:
		_crate(k, Vector3(c[0], c[1], c[2]), c[3], rng)
	for pot: Array in [[-19.3, 15.0], [-19.3, 4.5], [-19.3, -1.0], [-4.5, -19.5], [8.5, -19.5], [30.0, 13.0]]:
		_planter(k, Vector3(pot[0], 0, pot[1]), rng)
	for l: Array in [[-12, -20], [15, -20], [29, -4], [29, 17], [-18, 22], [45, -12], [57, -19], [57, -5], [5, 23]]:
		_street_lamp(k, Vector3(l[0], 0, l[1]))
	for z: float in [-3.4, 7.0, 17.4]:
		_hanging_lantern(k, Vector3(-22.4, 3.3, z))

	_dress_plaza(k, rng)

	var mats := _town_mats
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(mats)
	add_child(mi)
	add_child(k.make_body())

	_car("car_hatchback", Vector3(-10, 0.02, -9), 1.4)
	_car("car_sedan", Vector3(22, 0.02, -5), -0.2)
	_car("car_taxi", Vector3(46, 0.02, -15), PI * 0.5)
	_car("car_stationwagon", Vector3(-3, 0.02, -40), PI * 0.5)


func _materials() -> Dictionary:
	var solid := StandardMaterial3D.new()
	solid.vertex_color_use_as_albedo = true
	solid.vertex_color_is_srgb = true
	solid.roughness = 1.0
	solid.metallic_specular = 0.0
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.13, 0.22, 0.33)
	glass.roughness = 0.4
	mat_lit = StandardMaterial3D.new()
	mat_lit.albedo_color = Color(0.16, 0.24, 0.34)
	mat_lit.emission_enabled = true
	mat_lit.emission = Color(1.0, 0.74, 0.40)
	mat_lamp = StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(0.95, 0.9, 0.78)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.76, 0.42)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.8, 0.2)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.75, 0.15)
	glow.emission_energy_multiplier = 2.0
	return {"solid": solid, "glass": glass, "lit": mat_lit, "lamp": mat_lamp, "glow": glow}


## A stucco house `w` wide and `d` deep. Its front faces +Z before `yaw` is applied.
func _house(k: Kit, pos: Vector3, w: float, d: float, floors: int, wall: Color, yaw: float, rng: RandomNumberGenerator, awning := false, balcony := false) -> void:
	var base := Transform3D(Basis(Vector3.UP, yaw), pos)
	blocks.append([pos, w, d, yaw])
	var h := floors * FLOOR_H + 0.5
	var shutter: Color = SHUTTERS[rng.randi() % SHUTTERS.size()]
	k.xf = base
	k.box(Vector3(0, h * 0.5, 0), Vector3(w, h, d), wall, "solid", true)
	k.box(Vector3(0, 0.3, 0), Vector3(w + 0.14, 0.6, d + 0.14), wall.darkened(0.14))
	k.box(Vector3(0, h + 0.12, 0), Vector3(w + 0.5, 0.24, d + 0.5), ROOF)
	k.box(Vector3(0, h + 0.42, 0), Vector3(w * 0.3, 0.6, d * 0.3), wall.darkened(0.08))
	for face in 4:
		var fw := w if face % 2 == 0 else d
		var fz := (d if face % 2 == 0 else w) * 0.5
		k.xf = base * Transform3D(Basis(Vector3.UP, face * PI * 0.5), Vector3.ZERO)
		var n := maxi(1, int(fw / 3.4))
		for fl in floors:
			for i in n:
				var x := (i + 0.5 - n * 0.5) * (fw / n)
				if face == 0 and fl == 0 and i == n / 2:
					k.box(Vector3(x, 1.1, fz + 0.03), Vector3(1.15, 2.2, 0.1), shutter.darkened(0.15))
					k.box(Vector3(x, 0.08, fz + 0.35), Vector3(1.6, 0.16, 0.7), ROOF.darkened(0.1))
				else:
					var y := fl * FLOOR_H + 1.95
					k.box(Vector3(x, y, fz + 0.02), Vector3(1.0, 1.3, 0.06), Color.WHITE, "lit" if rng.randf() < 0.45 else "glass")
					k.box(Vector3(x, y - 0.72, fz + 0.08), Vector3(1.3, 0.12, 0.2), ROOF)
					for s: float in [-1.0, 1.0]:
						k.box(Vector3(x + s * 0.76, y, fz + 0.05), Vector3(0.46, 1.34, 0.08), shutter)
	k.xf = base
	if awning:
		k.xf = base * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(20.0)), Vector3(0, FLOOR_H - 0.3, d * 0.5 + 1.0))
		var stripes := int(w * 0.8)
		for i in stripes:
			k.box(Vector3((i + 0.5 - stripes * 0.5) * (w * 0.8 / stripes), 0, 0), Vector3(w * 0.8 / stripes, 0.08, 2.2), Color("f6efe4") if i % 2 == 0 else Color("e9a13b"))
		k.xf = base
	if balcony and floors > 1:
		var bw := w * 0.55
		k.box(Vector3(0, FLOOR_H + 0.25, d * 0.5 + 0.65), Vector3(bw, 0.16, 1.3), ROOF)
		k.box(Vector3(0, FLOOR_H + 1.25, d * 0.5 + 1.26), Vector3(bw, 0.08, 0.08), WOOD)
		var posts := int(bw / 0.5)
		for i in posts + 1:
			k.box(Vector3(-bw * 0.5 + i * bw / posts, FLOOR_H + 0.78, d * 0.5 + 1.26), Vector3(0.06, 0.9, 0.06), WOOD)
	k.xf = Transform3D.IDENTITY


## A house that can be entered: thin walls with a door front and back, open windows, a stair
## up each floor and a flat roof with a parapet. The front is the side `yaw` turns toward +z.
func _open_house(k: Kit, pos: Vector3, w: float, d: float, floors: int, wall: Color, yaw: float, rng: RandomNumberGenerator, balcony := false, kind := "home") -> void:
	var base := Transform3D(Basis(Vector3.UP, yaw), pos)
	blocks.append([pos, w, d, yaw])
	var inside := Kit.new()
	Rooms.furnish(inside, base, w, d, floors, FLOOR_H, kind)
	_add_inside(inside)
	var shutter: Color = SHUTTERS[rng.randi() % SHUTTERS.size()]
	var hw := w * 0.5
	var hd := d * 0.5
	var t := 0.25
	var boards := WOOD.lightened(0.45)
	var ceiling := Color("f3ede2")
	var run := 5.0  # metres a stair takes to climb one floor
	var z0 := -hd + 1.2
	k.xf = base
	k.box(Vector3(0, 0.04, 0), Vector3(w - 2.0 * t, 0.08, d - 2.0 * t), boards)
	k.box(Vector3(0, 0.08, hd + 0.35), Vector3(1.9, 0.16, 0.7), ROOF.darkened(0.1))
	for f in floors:
		var y0 := f * FLOOR_H
		var front: Array = [[w * 0.2, 1.2, 1.0, 2.3], [w * 0.8, 1.2, 1.0, 2.3]]
		var back: Array = [[w * 0.3, 1.2, 1.0, 2.3]]
		if f == 0:
			front.append([w * 0.5, 1.5, 0.0, 2.3])
			back.append([w * 0.7, 1.5, 0.0, 2.3])
		else:
			front.append([w * 0.5, 1.4, 0.0, 2.2] if balcony and f == 1 else [w * 0.5, 1.2, 1.0, 2.3])
			back.append([w * 0.7, 1.2, 1.0, 2.3])
		_wall(k, base, Vector3(-hw, y0, hd - t * 0.5), Vector3(hw, y0, hd - t * 0.5), FLOOR_H, t, wall, front, 1.0, shutter)
		_wall(k, base, Vector3(-hw, y0, -hd + t * 0.5), Vector3(hw, y0, -hd + t * 0.5), FLOOR_H, t, wall, back, -1.0, shutter)
		_wall(k, base, Vector3(-hw + t * 0.5, y0, -hd + t), Vector3(-hw + t * 0.5, y0, hd - t), FLOOR_H, t, wall, [[(d - 2.0 * t) * 0.8, 1.2, 1.0, 2.3]], 1.0, shutter)
		_wall(k, base, Vector3(hw - t * 0.5, y0, -hd + t), Vector3(hw - t * 0.5, y0, hd - t), FLOOR_H, t, wall, [[(d - 2.0 * t) * 0.8, 1.2, 1.0, 2.3]], -1.0, shutter)
		k.xf = base
		# The stair to the next floor, on alternating sides: treads to look at, one ramp to walk on.
		var side := -1.0 if f % 2 == 0 else 1.0
		var sx := side * (hw - t - 0.85)
		var steps := 14
		for i in steps:
			k.box(Vector3(sx, y0 + (i + 1) * FLOOR_H / steps - 0.08, z0 + (i + 0.5) * run / steps), Vector3(1.7, 0.16, run / steps + 0.04), boards.darkened(0.15))
		var pitch := atan2(FLOOR_H, run)
		var middle := Vector3(sx, y0 + FLOOR_H * 0.5, z0 + run * 0.5) - Vector3(0, cos(pitch), -sin(pitch)) * 0.1
		k.solids.append([base * Transform3D(Basis(Vector3.RIGHT, -pitch), middle), Vector3(1.7, 0.2, Vector2(run, FLOOR_H).length())])
		if minf(absf(base.basis.z.x), absf(base.basis.z.z)) > 0.02:  # onto the stair and off it, for a house that stands askew
			Ground.doors.append([base * Vector3(sx - side * 1.6, y0 + 0.1, z0 - 0.1), base * Vector3(sx, y0 + 0.74, z0 + 1.0)])
			var strip: Array[Vector3] = []
			for c: Array in [[-0.3, 0.2], [0.3, 0.2], [0.3, 1.0], [-0.3, 1.0]]:
				strip.append(base * Vector3(sx + c[0], y0 + FLOOR_H * float(c[1]) + 0.1, z0 + run * float(c[1])))
			Ground.stairs.append(strip)
			Ground.doors.append([base * Vector3(sx, y0 + FLOOR_H - 0.4, z0 + run - 0.6), base * Vector3(sx, y0 + FLOOR_H + 0.1, z0 + run + 0.8)])
			Ground.doors.append([base * Vector3(sx, y0 + FLOOR_H + 0.1, z0 + run + 0.8), base * Vector3(sx - side * 2.0, y0 + FLOOR_H + 0.1, z0 + run + 0.8)])  # round the end of the rail
		# The floor above, or the roof, with the hole the stair comes up through.
		var top := f == floors - 1
		var slab := ROOF.darkened(0.06) if top else boards
		var ys := y0 + FLOOR_H - 0.1
		var near := z0 + 0.8  # the hole starts early, so there is clear headroom all the way up
		for piece: Array in [
			[Vector3(-side * 0.85, ys, 0), Vector3(2.0 * (hw - t) - 1.7, 0.2, d - 2.0 * t)],
			[Vector3(sx, ys, (-hd + t + near) * 0.5), Vector3(1.7, 0.2, near + hd - t)],
			[Vector3(sx, ys, (z0 + run + hd - t) * 0.5), Vector3(1.7, 0.2, hd - t - z0 - run)],
		]:
			k.box(piece[0], piece[1], slab, "solid", true)
			k.box(piece[0] - Vector3(0, 0.11, 0), Vector3(piece[1].x, 0.02, piece[1].z), ceiling)  # a pale ceiling under it
		# A rail along the open side of the stair hole: nobody steps off the stair sideways or falls in.
		k.box(Vector3(sx - side * 0.89, y0 + FLOOR_H + 0.5, (near + z0 + run) * 0.5), Vector3(0.08, 1.0, z0 + run - near), Color("efe6d4"), "solid", true)
		k.box(Vector3(sx - side * 0.89, y0 + FLOOR_H + 1.02, (near + z0 + run) * 0.5), Vector3(0.16, 0.08, z0 + run - near + 0.1), WOOD)
		for i in 5:  # posts, and a board along the foot
			k.box(Vector3(sx - side * 0.89, y0 + FLOOR_H + 0.5, lerpf(near + 0.05, z0 + run - 0.05, i / 4.0)), Vector3(0.13, 1.0, 0.1), WOOD)
		k.box(Vector3(sx - side * 0.89, y0 + FLOOR_H + 0.08, (near + z0 + run) * 0.5), Vector3(0.11, 0.16, z0 + run - near), WOOD.darkened(0.12))
		# A lamp that is always on: a room is dim even at noon.
		var bulb := OmniLight3D.new()
		bulb.position = base * Vector3(0, y0 + 2.6, 0)
		bulb.light_color = Color(1.0, 0.86, 0.66)
		bulb.light_energy = 0.9
		bulb.omni_range = maxf(w, d) * 0.75
		bulb.omni_attenuation = 0.8
		bulb.distance_fade_enabled = true  # a room's lamp costs nothing from across the plaza
		bulb.distance_fade_begin = 32.0
		bulb.distance_fade_length = 8.0
		add_child(bulb)
		k.box(Vector3(0, y0 + 2.86, 0), Vector3(0.3, 0.12, 0.3), Color.WHITE, "glow")
	# roof edge
	var yr := floors * FLOOR_H
	for e: Array in [[Vector3(-hw, yr, hd - t * 0.5), Vector3(hw, yr, hd - t * 0.5)], [Vector3(-hw, yr, -hd + t * 0.5), Vector3(hw, yr, -hd + t * 0.5)], [Vector3(-hw + t * 0.5, yr, -hd + t), Vector3(-hw + t * 0.5, yr, hd - t)], [Vector3(hw - t * 0.5, yr, -hd + t), Vector3(hw - t * 0.5, yr, hd - t)]]:
		_wall(k, base, e[0], e[1], 1.0, t, wall, [])
	k.xf = base
	k.box(Vector3(0, yr + 1.04, hd - t * 0.5), Vector3(w + 0.2, 0.08, t + 0.2), ROOF)
	k.box(Vector3(0, yr + 1.04, -hd + t * 0.5), Vector3(w + 0.2, 0.08, t + 0.2), ROOF)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * (hw - t * 0.5), yr + 1.04, 0), Vector3(t + 0.2, 0.08, d + 0.2), ROOF)
	if not balcony:  # a striped awning and a name board over the front door
		var stripe := (int(absf(pos.x)) % 3) * 2
		k.xf = base * Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, 2.75, hd + 0.75))
		for n in 6:
			k.box(Vector3(-1.25 + n * 0.5, 0, 0), Vector3(0.5, 0.05, 1.6), STRIPES[stripe] if n % 2 == 0 else STRIPES[1])
		k.xf = base
		k.box(Vector3(0, FLOOR_H - 0.15, hd + 0.06), Vector3(3.2, 0.5, 0.08), Color("2c3a3f"))
		k.box(Vector3(0, FLOOR_H - 0.15, hd + 0.11), Vector3(2.2, 0.16, 0.02), Color.WHITE, "lamp")
	if balcony and floors > 1:
		var bw := w * 0.55
		k.box(Vector3(0, FLOOR_H - 0.1, hd + 0.75), Vector3(bw, 0.2, 1.5), ROOF, "solid", true)
		k.box(Vector3(0, FLOOR_H + 0.5, hd + 1.46), Vector3(bw, 1.0, 0.08), WOOD, "solid", true)
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(s * (bw * 0.5 - 0.04), FLOOR_H + 0.5, hd + 0.75), Vector3(0.08, 1.0, 1.5), WOOD, "solid", true)
	k.xf = Transform3D.IDENTITY


## One high hall: a great door in front, a smaller one behind, windows along the sides and a roof on beams.
func _hall(k: Kit, pos: Vector3, w: float, d: float, wall: Color, yaw: float, kind: String) -> void:
	var base := Transform3D(Basis(Vector3.UP, yaw), pos)
	blocks.append([pos, w, d, yaw])
	var hw := w * 0.5
	var hd := d * 0.5
	var t := 0.25
	var h: float = {"dock": 4.4, "hangar": 4.4, "barn": 4.2, "church": 5.2}[kind]
	var door: float = {"dock": 5.0, "hangar": 9.0, "barn": 4.4, "church": 2.0}[kind]
	var tall: float = {"dock": 3.7, "hangar": 4.0, "barn": 3.5, "church": 3.2}[kind]
	if kind == "barn":
		wall = Color("a8443a")
	elif kind == "church":
		wall = Color("f6efe2")
	k.xf = base
	k.box(Vector3(0, 0.04, 0), Vector3(w - 2.0 * t, 0.08, d - 2.0 * t), Color("b5b0a4") if kind != "barn" else Color("b79a6c"))
	k.box(Vector3(0, 0.05, hd + 0.3), Vector3(door + 0.6, 0.1, 0.8), ROOF.darkened(0.15))
	_wall(k, base, Vector3(-hw, 0, hd - t * 0.5), Vector3(hw, 0, hd - t * 0.5), h, t, wall, [[hw, door, 0.0, tall]])
	var back: Array = [[w * 0.7, 1.8, 0.0, 2.5]] if kind != "church" else []
	if kind != "church":
		back.append([w * 0.3, 1.4, 1.0, 2.3])
	else:
		back = [[w * 0.8, 1.3, 0.0, 2.3]]
	_wall(k, base, Vector3(-hw, 0, -hd + t * 0.5), Vector3(hw, 0, -hd + t * 0.5), h, t, wall, back, -1.0)
	for s: float in [-1.0, 1.0]:
		_wall(k, base, Vector3(s * (hw - t * 0.5), 0, -hd + t), Vector3(s * (hw - t * 0.5), 0, hd - t), h, t, wall, [[(d - 0.5) * 0.25, 1.4, 1.0, 2.4], [(d - 0.5) * 0.75, 1.4, 1.0, 2.4]], -s)
	var line: Array = []
	var roof := Color("4f9a9c")
	match kind:
		"hangar":
			roof = Color("a9b2b5")
			for i in 9:
				var a := PI * (1.0 - i / 8.0)
				line.append(Vector2(cos(a) * (hw + 0.1), h + sin(a) * 3.4))
		"barn":
			roof = Color("8d9396")
			line = [Vector2(-hw - 0.4, h - 0.1), Vector2(-hw * 0.62, h + 2.2), Vector2(0, h + 3.5), Vector2(hw * 0.62, h + 2.2), Vector2(hw + 0.4, h - 0.1)]
		"church":
			roof = Color("c8553d")
			line = [Vector2(-hw - 0.3, h - 0.1), Vector2(0, h + 2.4), Vector2(hw + 0.3, h - 0.1)]
		_:
			line = [Vector2(-hw - 0.5, h - 0.1), Vector2(0, h + w * 0.13), Vector2(hw + 0.5, h - 0.1)]
	Places.hall_roof(k, base, d, line, h, roof, wall)
	k.xf = base
	var leaf := Color("2f7f86") if kind == "dock" else Color("7d878b") if kind == "hangar" else WOOD.darkened(0.2)
	if kind == "barn":
		leaf = Color("f1ecdf")
	for s: float in [-1.0, 1.0]:  # its doors, slid open against the wall
		var half := minf(door * 0.5, hw - door * 0.5 - 0.2)
		var x := s * (door * 0.5 + half * 0.5 + 0.05)
		k.box(Vector3(x, tall * 0.5 + 0.05, hd + 0.1), Vector3(half, tall, 0.1), leaf if kind != "barn" else wall.darkened(0.1))
		if kind == "barn":  # white boards crossed over red
			for y: float in [0.15, tall - 0.05]:
				k.box(Vector3(x, y, hd + 0.17), Vector3(half, 0.18, 0.05), leaf)
			for e: float in [-1.0, 1.0]:
				k.box(Vector3(x + e * (half * 0.5 - 0.09), tall * 0.5, hd + 0.17), Vector3(0.18, tall, 0.05), leaf)
				k.xf = base * Transform3D(Basis(Vector3(0, 0, 1), e * atan2(half, tall)), Vector3(x, tall * 0.5, hd + 0.16))
				k.box(Vector3.ZERO, Vector3(0.16, Vector2(half, tall).length() - 0.2, 0.05), leaf)
				k.xf = base
		else:
			for i in int(half / 0.5):
				k.box(Vector3(x - half * 0.5 + (i + 0.5) * half / int(half / 0.5), tall * 0.5 + 0.05, hd + 0.16), Vector3(0.08, tall, 0.04), leaf.darkened(0.12))
	if kind != "church":
		k.box(Vector3(0, tall + 0.18, hd + 0.14), Vector3(minf(door * 2.0 + 0.4, w), 0.14, 0.2), Color("3d4750"))
	else:  # a round window, and a bell in its own small gable
		k.tube(Vector3(0, 4.7, hd - 0.02), Vector3(0, 4.7, hd + 0.06), 0.75, 0.75, 12, ROOF)
		k.tube(Vector3(0, 4.7, hd + 0.06), Vector3(0, 4.7, hd + 0.07), 0.6, 0.0, 12, Color("3f6fa8"))
	k.box(Vector3(0, h - 0.35, 0), Vector3(1.4, 0.1, 0.3), Color.WHITE, "glow")
	k.xf = Transform3D.IDENTITY
	for z: float in ([0.0] if d < 13.0 else [-0.22, 0.22]):
		var bulb := OmniLight3D.new()
		bulb.position = base * Vector3(0, h - 0.7, z * d)
		bulb.light_color = Color(1.0, 0.88, 0.7)
		bulb.light_energy = 1.1
		bulb.omni_range = maxf(w, d) * 0.75
		bulb.omni_attenuation = 0.8
		bulb.distance_fade_enabled = true
		bulb.distance_fade_begin = 32.0
		bulb.distance_fade_length = 8.0
		add_child(bulb)
	var inside := Kit.new()
	Places.hall_inside(inside, base, w, d, kind)
	_add_inside(inside)


## What stands in one building: its own mesh, so it is drawn only from near enough to be seen through a window.
func _add_inside(k: Kit) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(_town_mats)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # indoors, under a lamp that throws none
	mi.visibility_range_end = 85.0
	mi.visibility_range_end_margin = 10.0
	add_child(mi)
	add_child(k.make_loose())


## A wall from `a` to `b` in the house's own space, `h` high, with openings cut in it.
## Each opening is [distance along the wall to its centre, width, bottom, top]; one that
## starts above the floor is a window and gets a sill and shutters on the `out` side.
func _wall(k: Kit, base: Transform3D, a: Vector3, b: Vector3, h: float, t: float, color: Color, gaps: Array, out := 1.0, shutter := Color.TRANSPARENT) -> void:
	var along := b - a
	k.xf = base * Transform3D(Basis(Vector3.UP, atan2(-along.z, along.x)), a)
	gaps.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var at := 0.0
	for g: Array in gaps:
		var g0: float = g[0] - g[1] * 0.5
		if g0 > at:
			k.box(Vector3((at + g0) * 0.5, h * 0.5, 0), Vector3(g0 - at, h, t), color, "solid", true)
		if g[2] == 0.0 and g[1] < 2.2 and minf(absf(k.xf.basis.z.x), absf(k.xf.basis.z.z)) > 0.02:
			Ground.doors.append([k.xf * Vector3(g[0], 0.1, 1.0), k.xf * Vector3(g[0], 0.1, -1.0)])
		if g[2] > 0.0:
			k.box(Vector3(g[0], g[2] * 0.5, 0), Vector3(g[1], g[2], t), color, "solid", true)
			k.box(Vector3(g[0], g[2] - 0.05, out * (t * 0.5 + 0.06)), Vector3(g[1] + 0.3, 0.1, 0.2), ROOF)
			if shutter.a > 0.0:
				for s: float in [-1.0, 1.0]:
					k.box(Vector3(g[0] + s * (g[1] * 0.5 + 0.25), (g[2] + g[3]) * 0.5, out * (t * 0.5 + 0.03)), Vector3(0.46, g[3] - g[2], 0.06), shutter)
		if g[3] < h:
			k.box(Vector3(g[0], (g[3] + h) * 0.5, 0), Vector3(g[1], h - g[3], t), color, "solid", true)
		at = g[0] + g[1] * 0.5
	if at < along.length():
		k.box(Vector3((at + along.length()) * 0.5, h * 0.5, 0), Vector3(along.length() - at, h, t), color, "solid", true)
	k.xf = Transform3D.IDENTITY


## A row of arches in front of a house, roofed over as a covered walk.
func _arcade(k: Kit, pos: Vector3, yaw: float, w: float, d: float, wall: Color) -> void:
	var base := Transform3D(Basis(Vector3.UP, yaw), pos)
	var depth := 3.4
	var bays := 5
	for i in bays:
		k.xf = base * Transform3D(Basis.IDENTITY, Vector3((i + 0.5 - bays * 0.5) * (w / bays), 0, d * 0.5 + depth))
		Places.arch(k, w / bays, 4.5, 3.6, 2.2, 0.6, wall)
	for s: float in [-1.0, 1.0]:
		k.xf = base * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(s * (w * 0.5 - 0.3), 0, d * 0.5 + depth * 0.5))
		Places.arch(k, depth, 4.5, 2.2, 2.2, 0.6, wall)
	k.xf = base
	k.box(Vector3(0, 4.62, d * 0.5 + depth * 0.5 + 0.15), Vector3(w + 0.3, 0.24, depth + 0.9), ROOF)
	k.box(Vector3(0, 0.04, d * 0.5 + depth * 0.5), Vector3(w, 0.08, depth), STONE.darkened(0.12))
	k.xf = Transform3D.IDENTITY


# --- what makes the plaza a place: a fountain, a market, a café, lights overhead ------
## The middle of the plaza stays open: that is where fights happen and where the checks run.
const STRIPES := [Color("e8574a"), Color("f6efe4"), Color("2f8fa8"), Color("f6efe4"), Color("f0b63a"), Color("f6efe4")]
const FLAGS := [Color("e8574a"), Color("f0b63a"), Color("2f8fa8"), Color("6fc3b8"), Color("f2a7a0")]

func _dress_plaza(k: Kit, rng: RandomNumberGenerator) -> void:
	var fountain := Vector3(17, 0, 5)
	_fountain(k, fountain)
	for a: float in [0.6, 2.2, 3.8, 5.4]:
		_seat(k, fountain + Vector3(cos(a), 0, sin(a)) * 4.6, PI * 0.5 - a)
	# the market along the arcade side
	_stall(k, Vector3(-15.5, 0, 1.5), PI * 0.5, 0, rng)
	_stall(k, Vector3(-15.5, 0, 8.5), PI * 0.5, 2, rng)
	_stall(k, Vector3(-15.5, 0, 16.0), PI * 0.5, 4, rng)
	for b: Array in [[-17.2, 5.0, 0], [-17.4, 12.3, 2], [-16.6, 12.9, 0], [31.0, -8.5, 2], [13.2, -19.0, 0], [-21.0, -9.5, 2]]:
		_barrel(k, Vector3(b[0], 0, b[1]), STRIPES[b[2]])
	# the café on the south side
	for t: Array in [[8.5, 23.0, 0], [12.5, 22.2, 2], [16.5, 23.0, 4]]:
		_cafe_table(k, Vector3(t[0], 0, t[1]), STRIPES[t[2]], rng)
	_sign_board(k, Vector3(19.4, 0, 21.4), -0.5)
	_sign_board(k, Vector3(-13.6, 0, -1.4), 1.1)
	_lamp_light(Vector3(-15.5, 2.3, 8.5), 10.0)
	_lamp_light(Vector3(12.5, 2.4, 22.6), 10.0)
	# lights and flags overhead, from lamp post to lamp post and in to the fountain's mast
	var top := 4.9
	var posts := [Vector3(-12, top, -20), Vector3(15, top, -20), Vector3(29, top, -4), Vector3(29, top, 17), Vector3(5, top, 23), Vector3(-18, top, 22)]
	for i in posts.size():
		_string(k, posts[i], posts[(i + 1) % posts.size()], 0.9, i % 2 == 1)
	var mast := fountain + Vector3(0, 6.2, 0)
	for i: int in [1, 2, 3, 4]:
		_string(k, mast, posts[i], 0.7, i % 2 == 0)


func _fountain(k: Kit, pos: Vector3) -> void:
	var stone := CONCRETE.lightened(0.05)
	var water := Color("4fb6d6")
	for i in 8:
		k.xf = Transform3D(Basis(Vector3.UP, TAU * i / 8.0), pos)
		k.box(Vector3(0, 0.35, 2.4), Vector3(2.05, 0.7, 0.45), stone, "solid", true)
		k.box(Vector3(0, 0.73, 2.4), Vector3(2.2, 0.08, 0.6), stone.lightened(0.08))
	for i in 2:
		k.xf = Transform3D(Basis(Vector3.UP, PI * 0.25 * i), pos)
		k.box(Vector3(0, 0.25, 0), Vector3(4.3, 0.5, 4.3), water)
	k.xf = Transform3D(Basis.IDENTITY, pos)
	k.frustum(Vector3(0, 0.3, 0), Vector2(1.0, 1.0), Vector2(0.6, 0.6), 1.5, stone, "solid", true)
	k.frustum(Vector3(0, 1.8, 0), Vector2(0.7, 0.7), Vector2(1.9, 1.9), 0.3, stone.lightened(0.06))
	k.box(Vector3(0, 2.08, 0), Vector3(1.6, 0.06, 1.6), water)
	k.frustum(Vector3(0, 2.1, 0), Vector2(0.4, 0.4), Vector2(0.25, 0.25), 0.7, stone)
	k.box(Vector3(0, 2.95, 0), Vector3(0.34, 0.34, 0.34), water.lightened(0.3))
	k.tube(Vector3(0, 2.8, 0), Vector3(0, 6.3, 0), 0.06, 0.04, 5, Color("3d4750"))  # the mast the lights hang from
	k.xf = Transform3D.IDENTITY


func _seat(k: Kit, pos: Vector3, yaw: float) -> void:
	k.xf = Transform3D(Basis(Vector3.UP, yaw), pos)
	k.box(Vector3(0, 0.45, 0), Vector3(1.9, 0.08, 0.5), WOOD.lightened(0.1))
	k.box(Vector3(0, 0.8, -0.24), Vector3(1.9, 0.4, 0.07), WOOD.lightened(0.1))
	for sx: float in [-0.8, 0.8]:
		k.box(Vector3(sx, 0.22, 0), Vector3(0.08, 0.44, 0.46), Color("3d4750"))
	k.solids.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), Vector3(1.9, 0.5, 0.5)])
	k.xf = Transform3D.IDENTITY


## A market stall: a counter to duck behind under a striped roof. Its front faces +Z before `yaw`.
func _stall(k: Kit, pos: Vector3, yaw: float, stripe: int, rng: RandomNumberGenerator) -> void:
	var base := Transform3D(Basis(Vector3.UP, yaw), pos)
	k.xf = base
	k.box(Vector3(0, 0.5, 0.5), Vector3(3.0, 1.0, 0.9), WOOD.lightened(0.12), "solid", true)
	k.box(Vector3(0, 1.03, 0.5), Vector3(3.2, 0.06, 1.1), WOOD.darkened(0.1))
	for sx: float in [-1.5, 1.5]:
		for sz: float in [-0.9, 0.95]:
			k.box(Vector3(sx, 1.25, sz), Vector3(0.1, 2.5, 0.1), WOOD.darkened(0.15))
	var goods := [Color("f08a2e"), Color("d8423a"), Color("7ab648"), Color("f2d544")]
	for i in 4:
		k.box(Vector3(-1.1 + i * 0.73, 1.16, 0.5), Vector3(0.6, 0.2, 0.7), WOOD.darkened(0.25))
		k.box(Vector3(-1.1 + i * 0.73, 1.3, 0.5), Vector3(0.5, 0.12, 0.6), goods[(i + stripe) % 4])
	k.box(Vector3(-0.9, 0.35, -0.6), Vector3(0.7, 0.7, 0.7), WOOD.lightened(rng.randf_range(0.0, 0.15)), "solid", true)
	k.xf = base * Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 2.6, 0.1))
	for i in 7:
		k.box(Vector3(-1.5 + i * 0.5, 0, 0), Vector3(0.5, 0.06, 2.7), STRIPES[stripe] if i % 2 == 0 else STRIPES[1])
		k.box(Vector3(-1.5 + i * 0.5, -0.16, 1.35), Vector3(0.5, 0.3, 0.04), STRIPES[stripe] if i % 2 == 0 else STRIPES[1])
	k.xf = Transform3D.IDENTITY


func _barrel(k: Kit, pos: Vector3, color: Color) -> void:
	k.xf = Transform3D(Basis.IDENTITY, pos)
	k.tube(Vector3.ZERO, Vector3(0, 1.05, 0), 0.42, 0.42, 8, color.darkened(0.1))
	k.box(Vector3(0, 1.04, 0), Vector3(0.56, 0.04, 0.56), color.darkened(0.3))
	for y: float in [0.3, 0.75]:
		k.tube(Vector3(0, y, 0), Vector3(0, y + 0.06, 0), 0.45, 0.45, 8, Color("3d4750"))
	k.solids.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.52, 0)), Vector3(0.8, 1.05, 0.8)])
	k.xf = Transform3D.IDENTITY


func _cafe_table(k: Kit, pos: Vector3, color: Color, rng: RandomNumberGenerator) -> void:
	k.xf = Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), pos)
	k.tube(Vector3.ZERO, Vector3(0, 2.5, 0), 0.05, 0.04, 5, Color("efe9df"))
	k.frustum(Vector3(0, 0.7, 0), Vector2(0.95, 0.95), Vector2(0.95, 0.95), 0.06, Color("efe9df"))
	k.frustum(Vector3(0, 2.15, 0), Vector2(2.7, 2.7), Vector2(0.2, 0.2), 0.55, color)
	k.frustum(Vector3(0, 2.05, 0), Vector2(2.76, 2.76), Vector2(2.76, 2.76), 0.1, Color("f6efe4"))
	for a: float in [0.0, PI]:
		var c := Vector3(cos(a), 0, sin(a)) * 0.95
		k.box(c + Vector3(0, 0.45, 0), Vector3(0.42, 0.06, 0.42), color.darkened(0.15))
		k.box(c * 1.2 + Vector3(0, 0.75, 0), Vector3(0.42 if absf(c.z) > 0.5 else 0.06, 0.6, 0.06 if absf(c.z) > 0.5 else 0.42), color.darkened(0.15))
		k.box(c + Vector3(0, 0.22, 0), Vector3(0.3, 0.44, 0.3), Color("efe9df"))
	k.solids.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.38, 0)), Vector3(0.95, 0.76, 0.95)])
	k.xf = Transform3D.IDENTITY


## A folding board on the ground, the kind a café puts out.
func _sign_board(k: Kit, pos: Vector3, yaw: float) -> void:
	for side: float in [-1.0, 1.0]:
		k.xf = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.22 * side), pos + Vector3(0, 0.55, 0))
		k.box(Vector3(0, 0, 0.12 * side), Vector3(0.7, 1.1, 0.04), Color("2c3a3f"))
		k.box(Vector3(0, 0.2, 0.145 * side), Vector3(0.46, 0.08, 0.01), Color("f6efe4"))
		k.box(Vector3(0, 0.0, 0.145 * side), Vector3(0.36, 0.06, 0.01), Color("f0b63a"))
		k.box(Vector3(0, -0.18, 0.145 * side), Vector3(0.42, 0.06, 0.01), Color("f6efe4"))
	k.xf = Transform3D.IDENTITY


## A wire that sags from `a` to `b`, hung with bulbs that glow at night, or with flags.
func _string(k: Kit, a: Vector3, b: Vector3, sag: float, flags: bool) -> void:
	var n := maxi(4, int(a.distance_to(b) / 1.3))
	var along := (b - a).normalized()
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		k.tube(prev, p, 0.015, 0.015, 3, Color("2b2b2b"))
		if i < n:
			if flags:
				k.quad(p - along * 0.22, p + along * 0.22, p + along * 0.02 - Vector3.UP * 0.5, p - along * 0.02 - Vector3.UP * 0.5, along.cross(Vector3.UP), FLAGS[i % FLAGS.size()], "solid", true)
			else:
				k.box(p - Vector3.UP * 0.1, Vector3(0.14, 0.16, 0.14), Color.WHITE, "lamp")
		prev = p


func _pergola(k: Kit, pos: Vector3, w: float) -> void:
	k.xf = Transform3D(Basis.IDENTITY, pos)
	for s: float in [-1.0, -0.33, 0.33, 1.0]:
		k.box(Vector3(s * w * 0.5, 1.5, 0), Vector3(0.22, 3.0, 0.22), WOOD, "solid", true)
	k.box(Vector3(0, 3.05, 0), Vector3(w + 0.6, 0.18, 0.22), WOOD)
	for i in int(w / 0.9) + 1:
		k.box(Vector3(-w * 0.5 + i * 0.9, 3.2, -1.0), Vector3(0.12, 0.12, 2.8), WOOD.darkened(0.1))
	k.xf = Transform3D.IDENTITY


func _palm(k: Kit, pos: Vector3, height: float, lean_dir: float, lean: float, rng: RandomNumberGenerator) -> void:
	k.xf = Transform3D(Basis(Vector3.UP, lean_dir), pos)
	var segs := 7
	var p := Vector3.ZERO
	for i in segs:
		var ang := lean * (i + 1.0) / segs
		var q := p + Vector3(sin(ang), cos(ang), 0) * (height / segs)
		k.tube(p, q, lerpf(0.34, 0.2, float(i) / segs), lerpf(0.34, 0.2, (i + 1.0) / segs), 6, TRUNK.darkened(0.1 * (i % 2)))
		p = q
	k.solids.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, height * 0.3, 0)), Vector3(0.6, height * 0.6, 0.6)])
	var fronds := 9
	for f in fronds:
		var a := TAU * f / fronds + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var length := rng.randf_range(3.4, 4.4)
		var green := LEAF.lightened(rng.randf_range(-0.08, 0.12))
		var widths := [0.22, 0.85, 0.7, 0.42, 0.05]
		var prev := p
		for s in 4:
			var pitch := lerpf(0.75, -1.0, (s + 1.0) / 4.0)
			var next := prev + (out * cos(pitch) + Vector3.UP * sin(pitch)) * (length / 4.0)
			var w0: float = widths[s]
			var w1: float = widths[s + 1]
			k.quad(prev - side * w0, prev + side * w0, next + side * w1, next - side * w1, Vector3.UP, green.darkened(0.06 * s), "solid", true)
			prev = next
	k.xf = Transform3D.IDENTITY


func _barrier(k: Kit, pos: Vector3, yaw: float) -> void:
	k.xf = Transform3D(Basis(Vector3.UP, yaw), pos)
	k.frustum(Vector3.ZERO, Vector2(3.2, 0.9), Vector2(3.2, 0.6), 0.3, CONCRETE, "solid", true)
	k.frustum(Vector3(0, 0.3, 0), Vector2(3.2, 0.6), Vector2(3.0, 0.24), 0.75, CONCRETE.lightened(0.06), "solid", true)
	k.xf = Transform3D.IDENTITY


func _crate(k: Kit, centre: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	k.xf = Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), centre)
	var c := WOOD.lightened(rng.randf_range(0.0, 0.15))
	k.box(Vector3.ZERO, Vector3.ONE * size, c, "solid", true)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0, s * size * 0.42, 0), Vector3(size + 0.06, size * 0.12, size + 0.06), c.darkened(0.2))
	k.xf = Transform3D.IDENTITY


func _planter(k: Kit, pos: Vector3, rng: RandomNumberGenerator) -> void:
	k.xf = Transform3D(Basis.IDENTITY, pos)
	k.frustum(Vector3.ZERO, Vector2(0.6, 0.6), Vector2(0.9, 0.9), 0.75, Color("c8693f"), "solid", true)
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf_range(-0.2, 0.2)
		var tip := Vector3(cos(a) * 0.75, 1.75 + rng.randf_range(-0.2, 0.3), sin(a) * 0.75)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.16
		var root := Vector3(0, 0.75, 0)
		k.quad(root - side, root + side, tip + side * 0.1, tip - side * 0.1, Vector3(cos(a), 0.3, sin(a)), LEAF.darkened(0.1 + 0.03 * i), "solid", true)
	k.xf = Transform3D.IDENTITY


func _street_lamp(k: Kit, pos: Vector3) -> void:
	k.xf = Transform3D(Basis.IDENTITY, pos)
	k.tube(Vector3.ZERO, Vector3(0, 4.2, 0), 0.1, 0.07, 6, Color("3d4750"))
	k.box(Vector3(0, 4.45, 0), Vector3(0.42, 0.5, 0.42), Color.WHITE, "lamp")
	k.box(Vector3(0, 4.75, 0), Vector3(0.56, 0.1, 0.56), Color("3d4750"))
	k.xf = Transform3D.IDENTITY
	_lamp_light(pos + Vector3(0, 4.3, 0), 15.0)


func _hanging_lantern(k: Kit, pos: Vector3) -> void:
	k.xf = Transform3D(Basis.IDENTITY, pos)
	k.box(Vector3(0, 0.6, 0), Vector3(0.05, 0.9, 0.05), Color("2b2b2b"))
	k.box(Vector3.ZERO, Vector3(0.36, 0.5, 0.36), Color.WHITE, "lamp")
	k.xf = Transform3D.IDENTITY
	_lamp_light(pos, 11.0)


func _lamp_light(pos: Vector3, reach: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.72, 0.42)
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 12.0
	add_child(l)
	lamps.append(l)


func _car(model: String, pos: Vector3, yaw: float) -> void:
	var n: Node3D = load(CARS + model + ".gltf").instantiate()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * CAR_SCALE
	add_child(n)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.5, 4.4)
	col.shape = shape
	body.position = pos + Vector3(0, 0.75, 0)
	body.rotation.y = yaw
	body.add_child(col)
	add_child(body)


# --- everything far away -------------------------------------------------------------

func _build_far() -> void:
	var k := Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	# the headland and its lighthouse
	var head := Vector3(215, -2.5, -150)
	k.mound(head, 60.0, 17.0, 12, 4, Color("7fa863"), rng)
	k.mound(head + Vector3(-70, 0, 40), 40.0, 9.0, 10, 3, Color("8fb36c"), rng)
	var top := head + Vector3(0, 16.0, 0)
	k.tube(top, top + Vector3(0, 15, 0), 2.8, 1.9, 10, Color("f4f1ea"))
	k.tube(top + Vector3(0, 6, 0), top + Vector3(0, 9, 0), 2.46, 2.26, 10, Color("d9534a"))
	k.box(top + Vector3(0, 16.0, 0), Vector3(2.4, 2.0, 2.4), Color.WHITE, "lamp")
	k.tube(top + Vector3(0, 17.0, 0), top + Vector3(0, 19.5, 0), 2.3, 0.0, 10, Color("d9534a"))
	for i in 6:
		var at := head + Vector3(rng.randf_range(-45, 20), 9.0, rng.randf_range(-20, 35))
		k.box(at, Vector3(rng.randf_range(6, 10), 12.0, rng.randf_range(6, 9)), WALLS[rng.randi() % WALLS.size()])
	# hills behind the town and islands out at sea
	for h: Array in [[-300, -380, 190, 42], [-60, -480, 240, 58], [200, -600, 260, 70], [-430, -80, 200, 46], [-380, 230, 170, 36], [620, -460, 150, 44], [820, -120, 190, 56], [700, 300, 130, 32]]:
		if h[0] < 300:  # the island itself stands there now
			continue
		k.mound(Vector3(h[0], -3, h[1]), h[2], h[3], 9, 3, Color("5f86ad").lerp(Color("6f9d5c"), 0.55 if h[0] < 300 else 0.2), rng)
	var mats := _materials_far()
	Island.add_pad(RANGE, 42.0)
	_pick_landmarks()
	Island.build(self, mats)
	_build_range()
	_build_areas()
	if not OS.get_cmdline_user_args().has("--no-country"):  # a measurement can leave it out
		_build_country()
	if not OS.get_cmdline_user_args().is_empty():
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		for b: Array in blocks:
			lo = lo.min(Vector2(b[0].x, b[0].z) - Vector2(b[1], b[2]) * 0.5)
			hi = hi.max(Vector2(b[0].x, b[0].z) + Vector2(b[1], b[2]) * 0.5)
		print("town: buildings span %s to %s" % [lo, hi])
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(mats)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	mat_sea = StandardMaterial3D.new()
	mat_sea.roughness = 0.35
	mat_sea.metallic_specular = 0.6
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(7000, 7000)
	sea.mesh = plane
	sea.material_override = mat_sea
	sea.position = Vector3(0, -1.25, 0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

	mat_cloud = StandardMaterial3D.new()
	mat_cloud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_cloud.disable_fog = true
	var blob := SphereMesh.new()
	blob.radial_segments = 8
	blob.rings = 4
	blob.radius = 1.0
	blob.height = 2.0
	for i in 14:
		var a := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(500.0, 1300.0)
		var centre := Vector3(cos(a) * dist, rng.randf_range(170.0, 330.0), sin(a) * dist)
		for j in rng.randi_range(3, 5):
			var c := MeshInstance3D.new()
			c.mesh = blob
			c.material_override = mat_cloud
			c.position = centre + Vector3(rng.randf_range(-70, 70), rng.randf_range(-8, 12), rng.randf_range(-40, 40))
			c.scale = Vector3(rng.randf_range(50, 95), rng.randf_range(16, 30), rng.randf_range(40, 70))
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(c)


## Every other area gets the town's own kind of buildings: walls, doors, windows, rooms, stairs.
func _build_areas() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for a: Dictionary in Island.AREAS:
		if not Island.BUILDINGS.has(a["name"]):
			continue
		var k := Kit.new()
		var near := Kit.new()  # the small things around the houses, left out of the picture from far off
		var paving: Color = {"Fort": Color("c9b993"), "Harbour": Color("b9b3a4"), "Quarry": Color("d8d2c0"), "Hill Village": STONE, "Airstrip": Color("8a8d90"), "Farm": Color("b79a6c"), "Resort": Color("f1ecdf"), "Palm Grove": Color("c9b78a")}[a["name"]]
		var barrels := [Color("3f8fb0"), Color("c8553d"), Color("5fa36a"), Color("d9a441")]
		for b: Array in Island.BUILDINGS[a["name"]]:
			var x: float = a["at"].x + float(b[0])
			var z: float = a["at"].y + float(b[1])
			var pos := Vector3(x, Island.height(x, z) + 0.04, z)
			k.xf = Transform3D(Basis(Vector3.UP, b[5]), pos)
			k.box(Vector3(0, -1.2, 0), Vector3(float(b[2]) + 0.5, 2.4, float(b[3]) + 0.5), Color("b9b3a4"))  # a footing, for ground that is not level
			k.xf = Transform3D.IDENTITY
			var wall: Color = WALLS[rng.randi() % WALLS.size()]
			var own: Array = {"Fort": [Color("d6c49b"), Color("cbb88d")], "Harbour": [Color("efe4cb"), Color("e6d6b4")], "Quarry": [Color("ddd8ca"), Color("a9cbe6")], "Airstrip": [Color("e9e4d6"), Color("d5dcd9")], "Resort": [Color("f2b59a"), Color("f6d3b0"), Color("f2b59a")]}.get(a["name"], [])
			if not own.is_empty():  # some places are built of one thing
				wall = own[rng.randi() % own.size()]
			if b[7] in Island.HALLS:
				_hall(k, pos, b[2], b[3], wall, b[5], b[7])
			elif b[6]:
				_open_house(k, pos, b[2], b[3], b[4], wall, b[5], rng, b[7] == "hotel", b[7])
				if b[7] == "tower":
					Places.tower_cab(k, Transform3D(Basis(Vector3.UP, b[5]), pos), b[2], b[3], float(b[4]) * FLOOR_H)
			else:
				_house(k, pos, b[2], b[3], b[4], wall, b[5], rng)
			# What stands around it: a paved apron, barrels and a stack of boxes to fight from, something green.
			var house := k
			k = near
			var base := Transform3D(Basis(Vector3.UP, b[5]), pos)
			var hw: float = float(b[2]) * 0.5
			var hd: float = float(b[3]) * 0.5
			k.xf = base
			k.box(Vector3(0, -0.565, 0), Vector3(float(b[2]) + 7.0, 1.2, float(b[3]) + 7.0), paving)
			if b[7] == "church":  # nothing piled at its door
				k = house
				continue
			k.box(Vector3(-hw + 1.4, 0.6, hd + 2.2), Vector3(1.3, 1.2, 1.3), WOOD, "solid", true)
			k.box(Vector3(-hw + 2.8, 0.45, hd + 2.4), Vector3(1.1, 0.9, 1.1), WOOD.lightened(0.12), "solid", true)
			k.box(Vector3(-hw + 1.6, 1.55, hd + 2.2), Vector3(0.9, 0.7, 0.9), WOOD.darkened(0.1), "solid", true)
			k.box(Vector3(hw + 2.4, 0.5, -hd + 1.5), Vector3(0.5, 1.0, 3.2), paving.darkened(0.2), "solid", true)  # a low wall at the corner
			k.xf = Transform3D.IDENTITY
			_barrel(k, base * Vector3(hw - 0.9, 0, hd + 1.6), barrels[rng.randi() % barrels.size()])
			_barrel(k, base * Vector3(hw - 2.1, 0, hd + 2.0), barrels[rng.randi() % barrels.size()])
			_planter(k, base * Vector3(0.5 * hw, 0, hd + 0.9), rng)
			if a["name"] == "Resort" or (a["name"] in ["Hill Village", "Farm", "Palm Grove"] and rng.randf() < 0.4):
				_palm(k, base * Vector3(hw + 3.0, 0, hd + 2.5), rng.randf_range(6.0, 9.0), rng.randf() * TAU, rng.randf_range(0.4, 1.4), rng)
			if rng.randf() < 0.5:
				_seat(k, base * Vector3(-0.4 * hw, 0, hd + 3.4), b[5] + PI)
			k = house
		k.xf = Transform3D.IDENTITY
		near.xf = Transform3D.IDENTITY
		Places.dress(a["name"], k, near)
		var mi := MeshInstance3D.new()
		mi.mesh = k.commit(_town_mats)
		add_child(mi)
		add_child(k.make_body())
		add_child(k.make_loose())
		var small := MeshInstance3D.new()
		small.mesh = near.commit(_town_mats)
		small.visibility_range_end = 260.0
		small.visibility_range_end_margin = 20.0
		add_child(small)
		add_child(near.make_body())
		add_child(near.make_loose())


## How far `p` is from the nearest house of any area.
func _house_gap(p: Vector2) -> float:
	var best := INF
	for a: Dictionary in Island.AREAS:
		if Island.BUILDINGS.has(a["name"]) and p.distance_to(a["at"]) < 140.0:
			for b: Array in Island.BUILDINGS[a["name"]]:
				best = minf(best, p.distance_to(a["at"] + Vector2(b[0], b[1])) - maxf(b[2], b[3]) * 0.75)
	return best


## How far `p` is from the nearest road.
func _road_gap(p: Vector2) -> float:
	var best := INF
	for road: Array in Island.ROADS:
		for i in road.size() - 1:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, road[i], road[i + 1])))
	return best


## Whether small things may stand at `p`: 0 nothing, 1 only grass and flowers, 2 anything.
func _room(p: Vector2) -> int:
	if Island.shore(p.x, p.y) < 9.0 or Island.TOWN.grow(8.0).has_point(p) or Island.height(p.x, p.y) < 0.25:
		return 0
	if p.distance_to(RANGE) < 46.0 or _road_gap(p) < 4.5 or _house_gap(p) < 4.0:
		return 0
	if Places.taken.has(Vector2i(floori(p.x), floori(p.y))) or Places.paved.any(func(r: Rect2) -> bool: return r.grow(1.0).has_point(p)):
		return 0
	for i in _landmarks.size():
		if p.distance_to(_landmarks[i]) < _landmark_r[i]:
			return 0
	for a: Dictionary in Island.AREAS:
		if a.has("flat") and p.distance_to(a["at"]) < float(a["flat"]) * 1.05:
			return 0 if a["name"] in ["Fort", "Harbour", "Quarry", "Airstrip"] else 1
	return 2


## Where the ruins, huts and hamlets of the open country stand. Chosen before the land is shaped,
## so the ground can be levelled under each.
func _pick_landmarks() -> void:
	seed(7)
	for n in 9000:
		if _landmarks.size() >= 34:
			break
		var p := _wild_point()
		if _house_gap(p) < 55.0 or p.distance_to(RANGE) < 80.0 or _road_gap(p) < 16.0:
			continue
		if Island.height(p.x, p.y) < 0.8:
			continue  # the land dips under the town's paving and its beach: a house there would be buried
		if _landmarks.any(func(q: Vector2) -> bool: return q.distance_to(p) < 78.0):
			continue
		var hamlet := _landmarks.size() % 3 == 2
		var wide := 26.0 if hamlet else 12.0
		if Island.AREAS.any(func(a: Dictionary) -> bool: return Places.REACH.has(a["name"]) and p.distance_to(a["at"]) < float(Places.REACH[a["name"]]) + wide):
			continue  # what stands around an area reaches further than its houses do
		_landmarks.append(p)
		_landmark_r.append(24.0 if hamlet else 10.0)
		Island.add_pad(p, 20.0 if hamlet else 9.0)
	randomize()


## The open country between the areas: hamlets, huts and ruins, stone walls, fields, poles and
## fences and a parked car along the roads, and everywhere rocks, bushes, grass, flowers and trees.
## Built in squares, each left out of the picture from far off.
func _build_country() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	seed(41)  # the same country every time, so what the audit measured is what is played; chance is set loose again at the end
	var cells := {}
	var trunks := {}
	var kit := func(p: Vector2) -> Kit:
		var id := Vector2i(floori(p.x / 110.0), floori(p.y / 110.0))
		if not cells.has(id):
			cells[id] = Kit.new()
		return cells[id]
	var block := func(p: Vector2, xf: Transform3D, size: Vector3) -> void:  # stops bodies and shots; the walking mesh leaves it out
		var id := Vector2i(floori(p.x / 110.0), floori(p.y / 110.0))
		if not trunks.has(id):
			trunks[id] = Kit.new()
		(trunks[id] as Kit).solids.append([xf, size])
	var leaves := {}
	var screen := func(p: Vector2, xf: Transform3D, size: Vector3) -> void:  # hides whoever is behind it from the bots, and stops nothing
		var id := Vector2i(floori(p.x / 110.0), floori(p.y / 110.0))
		if not leaves.has(id):
			leaves[id] = Kit.new()
		(leaves[id] as Kit).solids.append([xf, size])
	var thin := {}  # rails and wires: too thin to throw a clean shadow, so they throw none
	var slim := func(p: Vector2) -> Kit:
		var id := Vector2i(floori(p.x / 110.0), floori(p.y / 110.0))
		if not thin.has(id):
			thin[id] = Kit.new()
		return thin[id]
	var rock := Color("a9a59a")
	var greens := [Color("4f9a4a"), Color("3f8743"), Color("67a94f"), Color("5a9440")]
	var blooms := [Color("f2d34f"), Color("e2574c"), Color("f4f1ea"), Color("b678d6")]
	for i in _landmarks.size():
		var p := _landmarks[i]
		var k: Kit = kit.call(p)
		var pos := Vector3(p.x, Island.height(p.x, p.y) + 0.04, p.y)
		var yaw := rng.randf() * TAU
		var base := Transform3D(Basis(Vector3.UP, yaw), pos)
		if i % 3 == 0:  # a hut that can be entered
			k.xf = base
			k.box(Vector3(0, -1.0, 0), Vector3(9.6, 2.0, 8.6), rock.darkened(0.1))
			k.xf = Transform3D.IDENTITY
			_open_house(k, pos, 9.0, 8.0, 1, WALLS[rng.randi() % WALLS.size()], yaw, rng)
		elif i % 3 == 2:  # a hamlet: three houses round a yard with a well
			k.xf = base
			k.box(Vector3(0, -1.72, 0), Vector3(30, 3.5, 30), Color("c9b78a"))
			k.tube(Vector3(0, 0, 0), Vector3(0, 0.9, 0), 1.1, 1.1, 8, rock)
			k.box(Vector3(0, 1.9, 0), Vector3(2.6, 0.14, 1.6), ROOF)
			k.box(Vector3(-1.1, 1.0, 0), Vector3(0.14, 2.0, 0.14), WOOD, "solid", true)
			k.box(Vector3(1.1, 1.0, 0), Vector3(0.14, 2.0, 0.14), WOOD, "solid", true)
			for wall: Array in [[-14.6, 0.0, 0.5, 20.0], [0.0, 14.6, 16.0, 0.5]]:  # a yard wall on two sides
				k.box(Vector3(wall[0], 0.6, wall[1]), Vector3(wall[2], 1.2, wall[3]), rock.lightened(0.04), "solid", true)
			k.xf = Transform3D.IDENTITY
			_open_house(k, base * Vector3(0, 0, -9.5), 10.0, 8.0, 2, WALLS[rng.randi() % WALLS.size()], yaw, rng)
			_house(k, base * Vector3(9.5, 0, 2.0), 8.0, 7.0, 1, WALLS[rng.randi() % WALLS.size()], yaw - PI * 0.5, rng)
			_open_house(k, base * Vector3(-8.5, 0, 5.0), 9.0, 8.0, 1, WALLS[rng.randi() % WALLS.size()], yaw + PI * 0.5, rng)
			_barrel(k, base * Vector3(3.0, 0, 3.0), Color("3f8fb0"))
			_barrel(k, base * Vector3(3.9, 0, 3.6), Color("c8553d"))
			_planter(k, base * Vector3(-3.0, 0, -4.4), rng)
		else:  # what is left of a stone house: broken walls to fight around
			k.xf = base
			k.box(Vector3(0, -1.0, 0), Vector3(9.0, 2.0, 7.0), rock.darkened(0.16))
			for w: Array in [[-4.2, 0.0, 0.5, 6.6, 2.6], [4.2, 1.2, 0.5, 3.6, 1.7], [-1.6, -3.3, 5.0, 0.5, 2.1], [2.6, -3.3, 2.4, 0.5, 1.1], [-2.4, 3.3, 3.6, 0.5, 1.5], [3.0, 3.3, 2.0, 0.5, 2.4]]:
				k.box(Vector3(w[0], float(w[4]) * 0.5, w[1]), Vector3(w[2], w[4], w[3]), rock.lightened(rng.randf_range(-0.05, 0.08)), "solid", true)
			for bit in 5:
				k.box(Vector3(rng.randf_range(-3.5, 3.5), 0.2, rng.randf_range(-2.6, 2.6)), Vector3(rng.randf_range(0.4, 0.9), 0.4, rng.randf_range(0.4, 0.9)), rock.darkened(0.08))
		k.xf = Transform3D.IDENTITY
	# Along every road: a pole each thirty metres with the wire between, a rail fence on some
	# stretches, and now and then a car left at the side.
	var cars := ["car_hatchback", "car_sedan", "car_taxi", "car_stationwagon"]
	var parked := 0
	for road: Array in Island.ROADS:
		var last_top := Vector3.INF
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			var along := (b - a).normalized()
			var side := Vector2(-along.y, along.x)
			var steps := int(a.distance_to(b) / 30.0)
			for n in steps:
				var p: Vector2 = a + along * (n + 0.5) * 30.0 + side * 5.2
				if _house_gap(p) < 6.0 or Island.TOWN.grow(10.0).has_point(p) or Places.taken.has(Vector2i(floori(p.x), floori(p.y))):
					last_top = Vector3.INF
					continue
				var k: Kit = kit.call(p)
				var foot := Vector3(p.x, Island.height(p.x, p.y) - 0.4, p.y)
				k.tube(foot, foot + Vector3(0, 7.2, 0), 0.13, 0.09, 5, Color("7a5a3c"))
				k.xf = Transform3D(Basis(Vector3.UP, atan2(along.x, along.y)), foot + Vector3(0, 6.7, 0))
				k.box(Vector3.ZERO, Vector3(1.8, 0.1, 0.1), Color("6b4d33"))
				k.xf = Transform3D.IDENTITY
				block.call(p, Transform3D(Basis.IDENTITY, foot + Vector3(0, 3.5, 0)), Vector3(0.3, 7.0, 0.3))
				var top := foot + Vector3(0, 6.75, 0)
				if last_top != Vector3.INF and last_top.distance_to(top) < 70.0:
					var mid := (last_top + top) * 0.5 - Vector3(0, 0.7, 0)  # the wire hangs a little
					var kw: Kit = slim.call(p)
					kw.tube(last_top, mid, 0.025, 0.025, 3, Color("2b2b2b"))
					kw.tube(mid, top, 0.025, 0.025, 3, Color("2b2b2b"))
				last_top = top
				if rng.randf() < 0.45:  # a stretch of rail fence on the other side
					for rail in 5:
						var q: Vector2 = a + along * ((n + 0.5) * 30.0 + (rail - 2) * 3.0) - side * 5.0
						if _house_gap(q) < 5.0:
							continue
						var kq: Kit = slim.call(q)
						kq.xf = _along_slope(q, -along, 1.5)
						kq.box(Vector3(-1.5, 0.2, 0), Vector3(0.14, 1.7, 0.14), Color("8a6a48"))
						kq.box(Vector3(0, 0.85, 0), Vector3(3.0, 0.1, 0.07), Color("9c7a54"))
						kq.box(Vector3(0, 0.45, 0), Vector3(3.0, 0.1, 0.07), Color("9c7a54"))
						kq.xf = Transform3D.IDENTITY
				elif rng.randf() < 0.22 and parked < 14:
					var q: Vector2 = a + along * (n + 0.5) * 30.0 - side * 3.6
					if _house_gap(q) > 8.0 and Island.steep(q.x, q.y) < 0.07:  # only where it can stand level
						parked += 1
						_car(cars[parked % cars.size()], Vector3(q.x, Island.height(q.x, q.y) + 0.02, q.y), atan2(along.x, along.y) + rng.randf_range(-0.3, 0.3))
	# Fields: rows of crops in strips that follow the ground.
	var crops := [Color("d9b34a"), Color("7fae4a"), Color("b98a4e"), Color("9bbf58")]
	var fields := 0
	for n in 400:
		if fields >= 22:
			break
		var p := _wild_point()
		if _room(p) != 2 or _road_gap(p) < 22.0:
			continue
		var tilt := absf(Island.height(p.x + 14.0, p.y) - Island.height(p.x - 14.0, p.y)) + absf(Island.height(p.x, p.y + 14.0) - Island.height(p.x, p.y - 14.0))
		if tilt > 3.0 or _landmarks.any(func(q: Vector2) -> bool: return q.distance_to(p) < 42.0):
			continue
		fields += 1
		var yaw := rng.randf() * PI
		var u := Vector2(cos(yaw), sin(yaw))
		var v := Vector2(-u.y, u.x)
		var crop: Color = crops[rng.randi() % crops.size()]
		for row in 9:
			for seg in 7:
				var q: Vector2 = p + v * (row - 4) * 2.6 + u * (seg - 3) * 4.0
				if _room(q) != 2 or Island.steep(q.x, q.y) > 0.3:
					continue
				var kq: Kit = kit.call(q)
				kq.xf = _along_slope(q, u, 2.1)
				kq.frustum(Vector3(0, -0.4, 0), Vector2(4.2, 1.7), Vector2(4.2, 0.6), 0.85, crop.lightened(0.05 * (row % 2)))
				kq.xf = Transform3D.IDENTITY
		for stack in 3:  # bales left at the edge
			var q: Vector2 = p + u * 16.0 + v * (stack - 1) * 3.0
			if _room(q) == 2 and Island.steep(q.x, q.y) < 0.2:
				var kq: Kit = kit.call(q)
				var xf := Transform3D(Basis(Vector3.UP, -yaw), Vector3(q.x, Island.height(q.x, q.y), q.y))
				kq.xf = xf
				kq.box(Vector3(0, 0.2, 0), Vector3(1.4, 2.0, 2.2), Color("d9b34a").darkened(0.1))
				kq.xf = Transform3D.IDENTITY
				block.call(q, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), Vector3(1.4, 1.2, 2.2))
	# Stone walls, a dozen metres at a time, across the open ground.
	for n in 110:
		var p := _wild_point()
		if _room(p) != 2 or _road_gap(p) < 8.0:
			continue
		var k: Kit = kit.call(p)
		var yaw := rng.randf() * PI
		var along := Vector2(cos(yaw), -sin(yaw))
		for step in 6:
			if rng.randf() < 0.18:
				continue  # a gap where it has fallen in
			var q: Vector2 = p + along * (step - 2.5) * 2.2
			if Island.steep(q.x, q.y) > 0.6:
				continue  # no wall stands on a rock face
			k.xf = _along_slope(q, along, 1.1)
			k.box(Vector3(0, -0.1, 0), Vector3(2.2, 2.4, 0.55), rock.lightened(rng.randf_range(-0.06, 0.06)), "solid", true)
			k.box(Vector3(0, 1.14, 0), Vector3(2.0, 0.12, 0.7), rock.darkened(0.12))
		k.xf = Transform3D.IDENTITY
	# The small things.
	for n in 15000:
		var p := Island.CENTRE + Vector2(rng.randf_range(-1.0, 1.0) * Island.HALF.x, rng.randf_range(-1.0, 1.0) * Island.HALF.y)
		var room := _room(p)
		if room == 0:
			continue
		var k: Kit = kit.call(p)
		var foot := Vector3(p.x, Island.height(p.x, p.y) - 0.05, p.y)
		k.xf = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), foot)
		var kind := rng.randf() if room == 2 else rng.randf_range(0.58, 1.0)
		var slope := Island.steep(p.x, p.y)
		if slope > 0.9 and kind >= 0.13:  # nothing grows on a rock face
			k.xf = Transform3D.IDENTITY
			continue
		var sink := slope * 1.3 + 0.2  # how far a thing a couple of metres wide must go into the ground to leave no gap downhill
		var drop := func(o: Vector3) -> Vector3:  # the same spot, on the ground there
			var spot: Vector3 = k.xf * o
			return Vector3(o.x, Island.height(spot.x, spot.z) - foot.y, o.z)
		var fall := func(o: Vector3, half: float) -> float:  # how far under `o` the ground falls away at the corners of a thing that wide
			var most := 0.0
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var corner: Vector3 = k.xf * (o + Vector3(c.x * half, 0, c.y * half))
				most = maxf(most, foot.y + o.y - Island.height(corner.x, corner.z))
			return most + 0.15
		var green: Color = greens[rng.randi() % greens.size()]
		if kind < 0.13:  # a rock big enough to duck behind
			var w := rng.randf_range(1.2, 3.0)
			var deep := w * rng.randf_range(0.7, 1.1)
			var high := rng.randf_range(0.9, 1.9)
			sink = fall.call(Vector3.ZERO, w * 0.6)
			k.frustum(Vector3(0, -sink, 0), Vector2(w * 1.1, deep * 1.1), Vector2(w * 0.55, w * 0.5), high + sink, rock.lightened(rng.randf_range(-0.08, 0.06)))
			var chip: Vector3 = drop.call(Vector3(w * 0.5, 0, w * 0.2))
			var chip_sink: float = fall.call(chip, w * 0.27)
			k.frustum(chip - Vector3(0, chip_sink, 0), Vector2(w * 0.5, w * 0.5), Vector2(w * 0.25, w * 0.2), 0.5 + chip_sink, rock.darkened(0.08))
			block.call(p, k.xf * Transform3D(Basis.IDENTITY, Vector3(0, high * 0.5 - 0.2, 0)), Vector3(w * 0.8, high, deep * 0.8))
		elif kind < 0.38:  # a bush
			var w := rng.randf_range(1.0, 2.0)
			sink = fall.call(Vector3.ZERO, w * 0.5)
			k.frustum(Vector3(0, -sink, 0), Vector2(w, w), Vector2(w * 0.5, w * 0.5), w * 0.55 + sink, green)
			var side: Vector3 = drop.call(Vector3(w * 0.45, 0, w * 0.2))
			var side_sink: float = fall.call(side, w * 0.35)
			k.frustum(side - Vector3(0, side_sink, 0), Vector2(w * 0.7, w * 0.7), Vector2(w * 0.3, w * 0.3), w * 0.4 + side_sink, green.lightened(0.08))
			screen.call(p, k.xf * Transform3D(Basis.IDENTITY, Vector3(0, w * 0.25, 0)), Vector3(w * 0.75, w * 0.6, w * 0.75))
		elif kind < 0.58:  # a tree, often with another beside it
			for tree in (1 if rng.randf() < 0.5 else 3):
				var o := Vector3(tree * rng.randf_range(2.5, 4.0), 0, (tree % 2) * rng.randf_range(2.0, 4.0))
				var spot: Vector3 = k.xf * o
				if tree > 0 and _room(Vector2(spot.x, spot.z)) != 2:
					continue
				o.y = Island.height(spot.x, spot.z) - 0.05 - foot.y
				var tall := rng.randf_range(4.5, 8.5)
				k.box(o + Vector3(0, tall * 0.2 - 0.3, 0), Vector3(0.7, tall * 0.4 + 0.6, 0.7), Color("7a5a3c"))  # as wide as whoever hides behind it
				k.frustum(o + Vector3(0, tall * 0.3, 0), Vector2(3.2, 3.2), Vector2(1.4, 1.4), tall * 0.3, green.darkened(0.12))
				k.frustum(o + Vector3(0, tall * 0.55, 0), Vector2(2.3, 2.3), Vector2(0.2, 0.2), tall * 0.45, green.darkened(0.05))
				block.call(p, k.xf * Transform3D(Basis.IDENTITY, o + Vector3(0, tall * 0.2, 0)), Vector3(0.7, tall * 0.4, 0.7))
				screen.call(p, k.xf * Transform3D(Basis.IDENTITY, o + Vector3(0, tall * 0.45, 0)), Vector3(2.2, tall * 0.3, 2.2))
		elif kind < 0.9:  # tufts of grass
			for tuft in 5:
				var o: Vector3 = drop.call(Vector3(rng.randf_range(-1.4, 1.4), 0, rng.randf_range(-1.4, 1.4))) 
				var here: Vector3 = k.xf * o
				var dip := 0.05 + Island.steep(here.x, here.z) * 0.3  # by the slope under this tuft, not under the clump
				if dip > 0.32:
					continue  # on a rock face
				k.frustum(o - Vector3(0, dip, 0), Vector2(0.34, 0.34), Vector2(0.04, 0.04), rng.randf_range(0.35, 0.7) + dip, green.lightened(0.12))
		else:  # flowers
			var bloom: Color = blooms[rng.randi() % blooms.size()]
			for stem in 6:
				var o: Vector3 = drop.call(Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0)))
				k.box(o + Vector3(0, 0.15, 0), Vector3(0.04, 0.5, 0.04), green)
				k.box(o + Vector3(0, 0.44, 0), Vector3(0.16, 0.1, 0.16), bloom)
		k.xf = Transform3D.IDENTITY
	for id: Vector2i in cells:
		var k: Kit = cells[id]
		k.xf = Transform3D.IDENTITY
		var mi := MeshInstance3D.new()
		mi.mesh = k.commit(_town_mats)
		mi.visibility_range_end = 330.0
		mi.visibility_range_end_margin = 20.0
		add_child(mi)
		if not k.solids.is_empty():
			add_child(k.make_body())
	for id: Vector2i in thin:
		var k: Kit = thin[id]
		k.xf = Transform3D.IDENTITY
		var mi := MeshInstance3D.new()
		mi.mesh = k.commit(_town_mats)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 330.0
		mi.visibility_range_end_margin = 20.0
		add_child(mi)
	for id: Vector2i in trunks:  # rocks, trunks, poles and bales stop bodies and shots, but stay out of the bots' walking mesh
		var body: StaticBody3D = (trunks[id] as Kit).make_body()
		body.collision_layer = 32
		add_child(body)
	for id: Vector2i in leaves:
		var body: StaticBody3D = (leaves[id] as Kit).make_body()
		body.collision_layer = 64
		body.collision_mask = 0
		add_child(body)
	randomize()


## Where a thing `half` metres long each way stands at `p`, laid along `dir` and tipped to the slope
## under it, so neither end hangs in the air or goes under.
func _along_slope(p: Vector2, dir: Vector2, half: float) -> Transform3D:
	var a := p - dir * half
	var b := p + dir * half
	var a3 := Vector3(a.x, Island.height(a.x, a.y), a.y)
	var b3 := Vector3(b.x, Island.height(b.x, b.y), b.y)
	var x := (b3 - a3).normalized()
	var z := x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, z.cross(x), z), (a3 + b3) * 0.5)


## Works out, for every shape on the island outside the town, whether it sits on the land: which
## hang in the air, which lie under the ground, and where the land comes up through a road.
func _audit() -> void:
	var all: Array = Kit.pieces
	var cells := {}
	var bounds: Array = []
	for i in all.size():
		var lo: PackedVector3Array = all[i][1]
		var hi: PackedVector3Array = all[i][2]
		var b := AABB(lo[0], Vector3.ZERO)
		for v in lo:
			b = b.expand(v)
		for v in hi:
			b = b.expand(v)
		bounds.append(b)
		if all[i][0] == 2:
			continue
		for cx in range(floori((b.position.x - 0.2) / 4.0), floori((b.end.x + 0.2) / 4.0) + 1):
			for cz in range(floori((b.position.z - 0.2) / 4.0), floori((b.end.z + 0.2) / 4.0) + 1):
				var key := Vector2i(cx, cz)
				if not cells.has(key):
					cells[key] = PackedInt32Array()
				cells[key].append(i)
	var held := func(me: int) -> bool:  # does it rest on another shape that starts lower down? Then what overhangs is meant to.
		var mine: AABB = bounds[me]
		for cx in range(floori(mine.position.x / 4.0), floori(mine.end.x / 4.0) + 1):
			for cz in range(floori(mine.position.z / 4.0), floori(mine.end.z / 4.0) + 1):
				for j: int in cells.get(Vector2i(cx, cz), PackedInt32Array()):
					if j == me:
						continue
					var b: AABB = bounds[j]
					if b.position.x < mine.end.x + 0.2 and b.end.x > mine.position.x - 0.2 and b.position.z < mine.end.z + 0.2 and b.end.z > mine.position.z - 0.2 and b.end.y > mine.position.y - 0.25 and b.position.y < mine.position.y - 0.05:
						return true
		return false
	var found := {}  # "what|shape" -> [count, worst, where]
	var note := func(what: String, b: AABB, kind: int, amount: float) -> void:
		var mid := b.get_center()
		var area := Island.area_at(mid.x, mid.z, 130.0)
		var key := "%s | %s %.1fx%.1fx%.1f | %s" % [what, ["box", "tube", "road"][kind], snappedf(maxf(b.size.x, b.size.z), 0.5), snappedf(minf(b.size.x, b.size.z), 0.5), snappedf(b.size.y, 0.5), area if area != "" else "open country"]
		if not found.has(key):
			found[key] = [0, 0.0, mid]
		found[key][0] += 1
		if amount > found[key][1]:
			found[key][1] = amount
			found[key][2] = mid
	var looked := 0
	var totals := {"floating": 0, "buried": 0, "half buried": 0, "ground through a road": 0, "road off the ground": 0}
	for i in all.size():
		var kind: int = all[i][0]
		var lo: PackedVector3Array = all[i][1]
		var hi: PackedVector3Array = all[i][2]
		var b: AABB = bounds[i]
		var mid := b.get_center()
		if Island._outside_town(mid.x, mid.z) < 3.0 or Island.height(mid.x, mid.z) < 0.4:
			continue  # the town stands on its own slab; piers and boats stand in the sea
		looked += 1
		if kind == 2:
			var low := INF
			var high := -INF
			for s: Vector2 in [Vector2(0.5, 0.5), Vector2(0.5, 0.0), Vector2(0.0, 0.5), Vector2(1.0, 0.5), Vector2(0.5, 1.0), Vector2(0.25, 0.25), Vector2(0.75, 0.75), Vector2(0.25, 0.75), Vector2(0.75, 0.25)]:
				var at := lo[0].lerp(lo[1], s.x).lerp(lo[3].lerp(lo[2], s.x), s.y)
				var over := at.y - Island.height(at.x, at.z)
				low = minf(low, over)
				high = maxf(high, over)
			if low < 0.02:
				totals["ground through a road"] += 1
				note.call("ground through a road", b, kind, 0.02 - low)
			if high > 0.5:
				totals["road off the ground"] += 1
				note.call("road off the ground", b, kind, high)
			continue
		var gaps: Array[float] = []
		for c in lo:
			gaps.append(c.y - Island.height(c.x, c.z))
		var tops: Array[float] = []
		for c in hi:
			tops.append(c.y - Island.height(c.x, c.z))
		var worst := 0.0
		if kind == 1 and b.size.y < 0.3:
			continue  # a rail or a wire: it lies on something else
		if gaps.min() < 2.5 and (kind == 1 or gaps.max() - gaps.min() > 0.08):
			for n in 4:
				if gaps[n] > 0.08 and gaps[n] < 2.5 and gaps[n] > worst:
					worst = gaps[n]
			if worst > 0.0 and held.call(i):
				worst = 0.0
		if worst > 0.0:
			totals["floating"] += 1
			note.call("floating", b, kind, worst)
		elif tops.max() < 0.02 and tops.max() > -2.0 and gaps.max() > -3.0:
			totals["buried"] += 1
			note.call("buried", b, kind, -tops.max())
		elif b.size.y < 1.2 and tops.max() > 0.05 and tops.min() < -0.05 and kind == 0:
			totals["half buried"] += 1
			note.call("half buried", b, kind, -tops.min())
	# Crates on the land: is the ground level under each?
	var tipped := 0
	for c: Dictionary in loot.crates:
		var at: Vector3 = c["node"].global_position
		if Island._outside_town(at.x, at.z) < 3.0 or absf(at.y - Island.height(at.x, at.z)) > 0.5:
			continue
		var hs: Array[float] = []
		for o: Vector2 in [Vector2(-0.45, -0.3), Vector2(0.45, -0.3), Vector2(0.45, 0.3), Vector2(-0.45, 0.3)]:
			hs.append(Island.height(at.x + o.x, at.z + o.y))
		if hs.max() - hs.min() > 0.15:
			tipped += 1
	print("AUDIT %d shapes on the land looked at (of %d built)" % [looked, all.size()])
	for what: String in totals:
		print("AUDIT total %s: %d" % [what, totals[what]])
	print("AUDIT crates on uneven ground: %d of %d" % [tipped, loot.crates.size()])
	var keys := found.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return found[x][0] > found[y][0])
	for key: String in keys.slice(0, 60):
		print("AUDIT %5d  worst %.2f m at (%.0f, %.0f)  %s" % [found[key][0], found[key][1], found[key][2].x, found[key][2].z, key])


## A point on the land, for the screenshot views.
func _stand(x: float, z: float) -> Vector3:
	return Vector3(x, Island.height(x, z) + 0.1, z)


## Somewhere on dry land, anywhere on the island outside the town.
func _wild_point() -> Vector2:
	for attempt in 60:
		var p := Island.CENTRE + Vector2(randf_range(-1.0, 1.0) * Island.HALF.x, randf_range(-1.0, 1.0) * Island.HALF.y)
		if Island.shore(p.x, p.y) > 25.0 and not Island.TOWN.grow(20.0).has_point(p):
			return p
	return Island.CENTRE


## A free place where a crate can stand level: on a floor, or on land that hardly slopes.
func _level_spot(centre: Vector2, reach: float) -> Vector3:
	var p := _free_spot(centre, reach)
	for attempt in 12:
		if p.y - Island.height(p.x, p.z) > 0.4 or Island.steep(p.x, p.z) < 0.1:
			break
		p = _free_spot(centre, reach)
	return p


## A free place to stand within `reach` metres of `centre`: on a floor or on the land, not in a wall.
func _free_spot(centre: Vector2, reach: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.8
	cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1 | 2 | 16 | 32
	for attempt in 80:
		var turn := randf() * TAU
		var p := centre + Vector2(cos(turn), sin(turn)) * reach * sqrt(randf())
		if Places.pool.grow(0.8).has_point(p):
			continue
		var top := maxf(Island.height(p.x, p.y), 0.0) + 2.2  # under any roof, so rooms count as places too
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.y), Vector3(p.x, top - 6.0, p.y), 1))
		if ground.is_empty() or ground["normal"].y < 0.9 or ground["position"].y < -0.2:
			continue
		q.transform = Transform3D(Basis.IDENTITY, ground["position"] + Vector3(0, 1.15, 0))
		if space.intersect_shape(q, 1).is_empty():
			return ground["position"] + Vector3(0, 0.06, 0)
	return Vector3(centre.x, maxf(Island.height(centre.x, centre.y), 0.0) + 0.1, centre.y)


func _materials_far() -> Dictionary:
	var solid := StandardMaterial3D.new()
	solid.vertex_color_use_as_albedo = true
	solid.vertex_color_is_srgb = true
	solid.roughness = 1.0
	solid.metallic_specular = 0.0
	return {"solid": solid, "lamp": mat_lamp}


## The shrinking play zone: a glowing wall seen from inside.
## The mesh bots walk on, baked from the town's collision: ground, walls, floors and stairs.
func _bake_navigation() -> void:
	var started := Time.get_ticks_msec()
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 1 | 8
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.agent_radius = 0.5  # keeps routes half a metre off walls and stair edges, wider than a bot
	mesh.agent_height = 1.75
	mesh.agent_max_climb = 0.25
	mesh.agent_max_slope = 40.0
	mesh.filter_baking_aabb = AABB(Vector3(-880, -1, -374), Vector3(1040, 75, 700))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, self)
	nav = NavigationRegion3D.new()
	add_child(nav)
	# The whole island takes a few seconds, so it is worked out on another thread while the menu is up.
	NavigationServer3D.bake_from_source_geometry_data_async(mesh, source, func() -> void:
		nav.navigation_mesh = mesh
		nav_ms = Time.get_ticks_msec() - started
		_nav_ready = not _scripted  # the menu need not wait for the ways over; a scripted run does
		var over: int = await Ground.add_vaults(self, mesh)  # windows and low walls a bot can climb
		_nav_ready = true
		if _scripted:
			print("navigation: baked in %d ms, %d polygons, %d ways over" % [nav_ms, mesh.get_polygon_count(), over]))


func _build_zone() -> void:
	zone = Node3D.new()
	zone.set_script(ZoneScript)
	add_child(zone)


# --- targets ---------------------------------------------------------------------------

## Dummies across the plaza at close and middle range, two of them moving, and steel
## plates down the street toward the sea for long shots.
func _build_targets() -> void:
	var y := Island.height(RANGE.x, RANGE.y)
	for d: Array in [[14.0, -8.0, 0.0], [8.0, -4.0, 0.0], [0.0, 4.0, 0.0], [-8.0, -4.0, 3.0], [-18.0, 4.0, 0.0], [-28.0, 0.0, 5.0]]:
		var t := _target(Vector3(RANGE.x + d[0], y + 0.12, RANGE.y + d[1]), PI * 0.5, 100.0)
		t.slide = Vector3(0, 0, d[2])
	for p: Array in [[-4.0, 8.0], [-16.0, -8.0], [-30.0, 8.0]]:
		_target(Vector3(RANGE.x + p[0], y + 0.06, RANGE.y + p[1]), PI * 0.5, 0.0)


## The shooting range: a roofed firing line, lanes, distance boards and an earth bank to stop the rounds.
func _build_range() -> void:
	var k := Kit.new()
	var y := Island.height(RANGE.x, RANGE.y)
	var sand := Color("d9c594")
	var wood := WOOD
	k.xf = Transform3D(Basis.IDENTITY, Vector3(RANGE.x, y, RANGE.y))
	k.box(Vector3(-4, 0.0, 0), Vector3(72, 0.16, 30), Color("cdbf9c"))  # raked gravel
	k.frustum(Vector3(-39, 0, 0), Vector2(9, 32), Vector2(2.5, 28), 6.0, sand.darkened(0.08), "solid", true)  # the bank behind the targets
	for side: float in [-15.5, 15.5]:
		k.frustum(Vector3(-6, 0, side), Vector2(60, 3.2), Vector2(60, 1.0), 1.7, sand.darkened(0.04), "solid", true)
	for lane in 6:  # painted lines between the lanes
		k.box(Vector3(-6, 0.09, -10.0 + lane * 4.0), Vector3(56, 0.02, 0.14), Color("f4f1ea"))
	k.box(Vector3(22.6, 0.09, 0), Vector3(0.3, 0.02, 22), Color("e2574c"))  # the firing line
	for post: Array in [[21.0, -11.0], [21.0, 0.0], [21.0, 11.0], [27.0, -11.0], [27.0, 0.0], [27.0, 11.0]]:
		k.box(Vector3(post[0], 1.6, post[1]), Vector3(0.22, 3.2, 0.22), wood.darkened(0.15), "solid", true)
	k.box(Vector3(24.0, 3.3, 0), Vector3(7.6, 0.18, 23.6), ROOF)
	k.box(Vector3(24.0, 3.5, 0), Vector3(6.0, 0.18, 22.4), ROOF.darkened(0.1))
	for lane in 5:  # a table to shoot from in every lane
		var z := -8.0 + lane * 4.0
		k.box(Vector3(23.4, 0.95, z), Vector3(0.7, 0.1, 2.2), wood.lightened(0.2), "solid", true)
		k.box(Vector3(23.4, 0.45, z - 0.9), Vector3(0.6, 0.9, 0.12), wood)
		k.box(Vector3(23.4, 0.45, z + 0.9), Vector3(0.6, 0.9, 0.12), wood)
		k.box(Vector3(23.4, 1.05, z + 0.5), Vector3(0.3, 0.12, 0.5), Color("5a6b3c"))  # a box of rounds
		k.box(Vector3(21.2, 1.7, z + 2.0), Vector3(1.6, 2.4, 0.08), wood.lightened(0.1))  # a screen between shooters
	for mark: Array in [[12.0, Color("5fa36a")], [-3.0, Color("d9a441")], [-28.0, Color("c8553d")]]:  # 10, 25 and 50 metres
		k.box(Vector3(mark[0], 0.7, -13.4), Vector3(0.12, 1.4, 0.12), wood.darkened(0.2))
		k.box(Vector3(mark[0], 1.5, -13.4), Vector3(0.1, 0.6, 1.1), mark[1])
		k.box(Vector3(mark[0], 0.09, 0), Vector3(0.14, 0.02, 20), mark[1])
	for bag in 9:  # sandbags by the tables
		k.box(Vector3(20.2 + (bag % 3) * 0.05, 0.2 + (bag / 3) * 0.36, -13.0 + (bag % 3) * 0.95), Vector3(0.6, 0.36, 0.9), sand.darkened(0.2 + (bag % 2) * 0.06), "solid", bag % 3 == 0)
	k.box(Vector3(29.0, 0.6, -9.0), Vector3(1.4, 1.2, 3.0), Color("5a6b3c"), "solid", true)  # ammunition lockers
	k.box(Vector3(29.0, 0.6, 8.0), Vector3(1.4, 1.2, 3.0), Color("5a6b3c").darkened(0.1), "solid", true)
	k.tube(Vector3(31.0, 0, -14.0), Vector3(31.0, 7.0, -14.0), 0.09, 0.06, 5, Color("c9ccd0"))
	k.box(Vector3(31.0, 6.4, -13.2), Vector3(0.05, 1.0, 1.6), Color("e2574c"))  # the red flag: range in use
	k.xf = Transform3D.IDENTITY
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(_town_mats)
	add_child(mi)
	add_child(k.make_body())


func _target(pos: Vector3, yaw: float, health: float) -> Node3D:
	var t := Node3D.new()
	t.set_script(TargetScript)
	t.max_health = health
	t.health = health
	t.position = pos
	t.rotation.y = yaw
	add_child(t)
	targets.append(t)
	return t


# --- the round: bots, and how it ends ---------------------------------------------------

## Clears the last round and starts one: the player back at the start, bots placed out of sight.
func _new_round() -> void:
	for b in bots:
		b.queue_free()
	bots.clear()
	rounds.clear()
	blasts.clear()
	player.revive()
	player.frozen = _scripted
	player.place(START, LOOK)
	gun.reset_loadout()
	# Crates first, so bots are not placed inside them: one near the start, one in the middle of the plaza, the rest anywhere.
	loot.clear()
	var spots: Array[Vector3] = [Vector3(5.5, 0.06, 10.0), Vector3(3.0, 0.06, -3.0)]
	for attempt in 200:
		if spots.size() >= CRATE_COUNT:
			break
		var p := _spawn_spot(12.0, false, 1.0)
		if spots.all(func(s: Vector3) -> bool: return s.distance_to(p) > 14.0):
			spots.append(Vector3(p.x, 0.0, p.z))
	for a: Dictionary in Island.AREAS:  # three more in every other area
		if Island.BUILDINGS.has(a["name"]):
			for b: Array in Island.BUILDINGS[a["name"]]:  # one in or beside every house
				spots.append(_level_spot(a["at"] + Vector2(b[0], b[1]), 6.0))
			for n in 3:
				spots.append(_level_spot(a["at"], 60.0))
	spots.append(_free_spot(RANGE + Vector2(27.0, -12.5), 1.5))
	for at in _landmarks:  # and one at every ruin and hut out in the country
		spots.append(_level_spot(at, 5.0))
	loot.stock(spots)
	for i in 2:  # their collision has to exist before bots are placed around them
		await get_tree().physics_frame
	while not _nav_ready:  # baked once, when the game starts; crates are not part of it
		await get_tree().process_frame
	for i in 2:
		await get_tree().physics_frame
	var modified: Array = []
	for i in BOT_COUNT:
		var b := CharacterBody3D.new()
		b.set_script(BotScript)
		b.player = player
		b.zone = zone
		b.others = bots
		b.passive = _scripted
		b.loot = loot
		b.rounds = rounds
		b.blasts = blasts
		if not _scripted or "--matchsim" in OS.get_cmdline_user_args():  # the checks want every bot the same
			b.weapon = BotScript.any_gun()
			b.kits = 1 if randf() < 0.4 else 0
			b.grenades = 1 if randf() < float(BotScript.SKILL["grenades"]) else 0
			if randf() < 0.3:
				modified.append(b)
		if i < 5:
			b.position = _spawn_spot()
		else:  # the rest start out in the other areas and come in with the circle
			var homes: Array = Island.BUILDINGS.keys()
			var home: String = homes[(i - 5) % homes.size()]
			if i % 5 < 2:  # two in five come down in open country, not in any area
				b.position = _free_spot(_landmarks[i % _landmarks.size()] if i % 2 == 0 and not _landmarks.is_empty() else _wild_point(), 12.0)
			else:
				for a: Dictionary in Island.AREAS:
					if a["name"] == home:
						b.position = _free_spot(a["at"], 75.0)
		b.rotation.y = randf() * TAU
		b.died.connect(_on_bot_died.bind(b))
		add_child(b)
		for part: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):  # nobody picks out a figure from further off; its meshes exist only now
			part.visibility_range_end = 420.0
		bots.append(b)
	for b in modified:  # after they have taken up their guns
		b.parts = gun.Weapons.any_parts(b.weapon)
	_alive = BOT_COUNT
	kills = 0
	_round_t = 0.0
	_round_over = false
	_auto_time = true
	cycling = false
	if _scripted or mode != "play":
		zone.reset()
	else:
		zone.start()
		tod = 0.0
	crosshair.left = _alive
	crosshair.kills = 0
	crosshair.clear()
	_stage_seen = -1
	_gas = 0.0
	env.fog_density = 0.0006
	env.fog_sky_affect = 0.0
	crosshair.outside = false
	crosshair.status = ""
	crosshair.sub = ""


## A free spot on the ground at least `away` metres from the player's start and, if `hidden`, out of its sight when one can be found.
func _spawn_spot(away := 24.0, hidden := true, radius := 0.45) -> Vector3:
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(1.7, radius * 2.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1 | 2 | 16 | 32
	var eye := START + Vector3(0, 1.62, 0)
	var fallback := Vector3(20, 0.1, -12)
	for i in 300:
		var p := Vector3(randf_range(-45.0, 55.0), 0.1, randf_range(-42.0, 36.0))
		if p.distance_to(START) < away:
			continue
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 1.1, 0))
		if not space.intersect_shape(q, 1).is_empty():
			continue
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1, 0), p + Vector3(0, -1, 0), 1))
		if ground.is_empty() or absf(ground["position"].y) > 0.3:
			continue
		fallback = p
		if not hidden or not space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), eye, 1 | 16 | 32, [player.get_rid()])).is_empty():
			return p
	return fallback


## The circle and the light, once per frame while a match is on.
func _run_match(dt: float) -> void:
	if _auto_time:
		tod = clampf(zone.elapsed / zone.total(), 0.0, 1.0)
	crosshair.zone_text = zone.label()
	if zone.closing != crosshair.closing or zone.stage != _stage_seen:  # say it once, as it happens
		_stage_seen = zone.stage
		if zone.running:
			crosshair.announce(tr("The gas is closing in") if zone.closing else tr("Stage %d  ·  The next circle is on your map") % (zone.stage + 1))
	crosshair.closing = zone.closing
	# In the small circles nobody hides: every so often the bots learn where the player is.
	_hunt_t -= dt
	if zone.radius < 20.0 and _hunt_t <= 0.0 and player.drop == "":
		_hunt_t = 4.0
		for b in bots:
			b.hear(player.global_position, 1000.0)
	crosshair.outside = zone.outside(player.global_position) and player.drop == ""  # the gas does not reach the sky
	tacmap.left = _alive
	tacmap.kills = kills
	# In the gas the air itself closes in: thick, yellow-green, a few metres of sight.
	_gas = move_toward(_gas, 1.0 if crosshair.outside else 0.0, dt * 1.6)
	env.fog_density = lerpf(0.0006, 0.06, _gas * _gas)
	env.fog_light_color = _fog_base.lerp(GAS, _gas)
	env.fog_sky_affect = _gas
	for b in bots:
		if b.state != "dead" and zone.outside(b.global_position):
			b.burn(zone.harm() * dt)
	if crosshair.outside and _alive > 0:  # bots first: whoever outlasts them in the last circle has won
		player.burn(zone.harm() * dt)


func _bed(name: String, db: float, dt: float) -> void:
	var p: AudioStreamPlayer = _amb[name]
	p.volume_db = move_toward(p.volume_db, db, dt * 45.0)


func _on_gunshot() -> void:
	for b in bots:
		b.hear(player.global_position)


func _on_player_noise(reach: float) -> void:
	if reach <= 0.0:
		return
	for b in bots:
		b.hear(player.global_position, reach)


## A bot that goes down leaves its gun, rounds for the one in hand, and sometimes a plate or a medkit.
func _on_bot_died(bot: Node3D) -> void:
	var at := bot.global_position + Vector3(0, 0.06, 0)
	var held: int = gun.slots[gun.slot]  # the gun, even when the blade did the work
	var left: Array = [[["ammo", held, int(gun.Weapons.LIST[held]["mag"])], at]]
	left.append([["weapon", bot.weapon, maxi(1, mini(bot.mag, gun.Weapons.LIST[bot.weapon]["mag"])), bot.parts], at + Vector3(0, 0, -0.8)])  # and its own gun, as it was
	if randf() < 0.4:
		left.append([["plate", 0, 1], at + Vector3(0.7, 0, 0.3)])
	if bot.kits > 0 or randf() < 0.2:
		left.append([["medkit", 0, 1], at + Vector3(-0.7, 0, 0.3)])
	if bot.grenades > 0:
		left.append([["grenade", 0, 1], at + Vector3(0, 0, 0.9)])
	loot.scatter(left, at)
	_alive -= 1
	if bot.felled:
		if bot.global_position.distance_to(player.global_position) < 120.0:
			crosshair.on_kill(tr("A bot took out another bot"))
	elif not bot.gassed:
		kills += 1
	else:
		crosshair.on_kill(tr("The gas took out a bot"))
	crosshair.left = _alive
	crosshair.kills = kills
	if _alive == 0 and not _round_over:
		crosshair.status = tr("Victory")
		crosshair.sub = tr("Last one standing")
		_finish(true)


func _on_player_died() -> void:
	crosshair.status = tr("You are out")
	crosshair.sub = tr("Number {place} of {of}").format({"place": _alive + 1, "of": BOT_COUNT + 1})
	_finish(false)


# --- shots, benchmark and self-test --------------------------------------------------

func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw


func _shots() -> void:
	hud.visible = false
	player.frozen = true
	var dir := ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var views := [
		["gun", Vector3(RANGE.x + 22.0, Island.height(RANGE.x, RANGE.y) + 0.2, RANGE.y - 8.0), Vector3(RANGE.x + 14.0, Island.height(RANGE.x, RANGE.y) + 1.4, RANGE.y - 8.0)],
		["aim", Vector3(RANGE.x + 22.0, Island.height(RANGE.x, RANGE.y) + 0.2, RANGE.y - 8.0), Vector3(RANGE.x + 14.0, Island.height(RANGE.x, RANGE.y) + 1.4, RANGE.y - 8.0)],
		["bot", Vector3(3.0, 0.1, 10.0), Vector3(3.0, 1.2, 4.0)],
		["scope", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["sniper", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["loot", Vector3(1.5, 0.1, 13.5), Vector3(5.5, 0.5, 10.6)],
		["door", Vector3(2.0, 0.1, -17.0), Vector3(2.0, 1.6, -28.0)],
		["inside", Vector3(6.0, 0.1, -24.0), Vector3(-4.0, 1.4, -31.0)],
		["upstairs", Vector3(4.0, 3.3, -30.0), Vector3(2.0, 4.4, -18.0)],
		["roof", Vector3(2.0, 6.5, -30.0), Vector3(6.0, 3.0, 0.0)],
		["knife", Vector3(3.0, 0.1, 6.4), Vector3(3.0, 1.2, 4.0)],
		["shotgun", Vector3(RANGE.x + 22.0, Island.height(RANGE.x, RANGE.y) + 0.2, RANGE.y - 8.0), Vector3(RANGE.x + 14.0, Island.height(RANGE.x, RANGE.y) + 1.4, RANGE.y - 8.0)],
		["lmg", Vector3(RANGE.x + 22.0, Island.height(RANGE.x, RANGE.y) + 0.2, RANGE.y - 8.0), Vector3(RANGE.x + 14.0, Island.height(RANGE.x, RANGE.y) + 1.4, RANGE.y - 8.0)],
		["aim_lmg", Vector3(RANGE.x + 22.0, Island.height(RANGE.x, RANGE.y) + 0.2, RANGE.y - 8.0), Vector3(RANGE.x + 14.0, Island.height(RANGE.x, RANGE.y) + 1.4, RANGE.y - 8.0)],
		["aim_smg", Vector3(RANGE.x + 22.0, Island.height(RANGE.x, RANGE.y) + 0.2, RANGE.y - 8.0), Vector3(RANGE.x + 14.0, Island.height(RANGE.x, RANGE.y) + 1.4, RANGE.y - 8.0)],
		["aim_shotgun", Vector3(RANGE.x + 22.0, Island.height(RANGE.x, RANGE.y) + 0.2, RANGE.y - 8.0), Vector3(RANGE.x + 14.0, Island.height(RANGE.x, RANGE.y) + 1.4, RANGE.y - 8.0)],
		["sniper_mid", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["aim_pistol", Vector3(RANGE.x + 22.0, Island.height(RANGE.x, RANGE.y) + 0.2, RANGE.y - 8.0), Vector3(RANGE.x + 14.0, Island.height(RANGE.x, RANGE.y) + 1.4, RANGE.y - 8.0)],
		["mod_rifle", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["mod_smg", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["mod_lmg", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["mod_shotgun", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["mod_aim_smg", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["mod_aim_pistol", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["mod_aim_rifle", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["mod_ground", Vector3(3.0, 0.1, 31.0), Vector3(3.0, 0.2, 28.4)],
		["fly_in", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["fly_out", Vector3(3.0, 0.1, 34.0), Vector3(6.0, 9.0, 4.0)],
		["fly_side", Vector3(-6.0, 0.1, 20.0), Vector3(3.0, 1.5, 16.0)],
		["nade_hold", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["nade_blast", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 20.0)],
		["nade_near", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.0, 20.0)],
		["plaza", START, LOOK],
		["island", Vector3(-360, 560, 360), Vector3(-360, 0, -30)],
		["island_east", Vector3(170, 150, 130), Vector3(-200, 0, -40)],
		["island_fort", Vector3(-250, 50, 90), Vector3(-380, 34, -20)],
		["area_fort", Vector3(-380, 33, 14), Vector3(-392, 34, -30)],
		["country", Vector3(-500, 9, 92), Vector3(-560, 6, 130)],
		["range", Vector3(RANGE.x + 34.0, Island.height(RANGE.x, RANGE.y) + 0.2, RANGE.y - 4.0), Vector3(RANGE.x, Island.height(RANGE.x, RANGE.y) + 1.5, RANGE.y)],
		["country_road", _stand(-205, -62), _stand(-260, -90)],
		["country_air", Vector3(-250, 120, 60), Vector3(-420, 0, -40)],
		["country_b", _stand(-200, 40), _stand(-260, 80)],
		["area_harbour", _stand(-318, -188), Vector3(-296, 5, -250)],
		["area_village", Vector3(-650, 19, -150), Vector3(-620, 20, -165)],
		["area_resort", Vector3(-330, 5, 215), Vector3(-336, 9, 170)],
		["area_airstrip", Vector3(-690, 7, 40), Vector3(-640, 8, 10)],
		["area_farm", Vector3(-610, 6, 190), Vector3(-585, 6, 160)],
		["hud", Vector3(4.2, 0.1, 12.2), Vector3(5.5, 0.4, 10.0)],
		["hill_road", _stand(-322, -79), _stand(-372, -42)],
		["hill_side", _stand(-380, 112), _stand(-380, 50)],
		["hill_east", _stand(-262, -24), _stand(-380, -20)],
		["hill_village", _stand(-566, -118), _stand(-650, -160)],
		["hill_quarry", _stand(-474, -208), _stand(-512, -150)],
		["hill_north", _stand(-420, -120), _stand(-380, -40)],
		["gas", Vector3(60.0, 0.1, 70.0), Vector3(10.0, 2.0, 0.0)],
		["tacmap", START, LOOK],
		["tacmap_island", START, LOOK],
		["drop_plane", DROP_FROM + Vector3(150, -5, 18), Vector3(-100, 0, 0)],
		["drop_chute", Vector3(-70, 110, 60), Vector3(10, 0, -10)],
		["drop_up", Vector3(-70, 110, 60), Vector3(-66, 200, 58)],
		["drop_bots", Vector3(8.0, 0.1, 19.0), Vector3(8.0, 13.0, 0.0)],
		["fountain", Vector3(8.0, 0.1, 12.0), Vector3(20.0, 2.0, 2.0)],
		["market", Vector3(-6.0, 0.1, 14.0), Vector3(-18.0, 1.5, 6.0)],
		["cafe", Vector3(3.0, 0.1, 17.0), Vector3(14.0, 1.5, 24.0)],
		["arcade", Vector3(-18.5, 0.1, 21.0), Vector3(-12.0, 2.0, -20.0)],
		["street", Vector3(30.0, 0.1, -12.0), Vector3(120.0, 4.0, -40.0)],
		["over", Vector3(-10.0, 34.0, 62.0), Vector3(10.0, 0.0, -10.0)],
	]
	var only := ""  # --only=name takes just the views whose name starts so
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	for phase: Array in [["day", 0.1], ["dusk", 0.72], ["night", 1.0]]:
		_set_tod(phase[1])
		for v: Array in views:
			if only != "" and not str(v[0]).begins_with(only):
				continue
			player.place(v[1], v[2])
			await _frames(12)
			gun.force_aim = v[0].begins_with("aim") or v[0] == "scope"
			if not gun.force_aim and gun.aim > 0.0:
				gun.aim = 0.0
				await _frames(4)
			bots[0].global_position = Vector3(3.0, 0.1, 4.0)
			bots[0].face(PI)
			var pick := 2 if v[0].ends_with("smg") else 5 if v[0].ends_with("shotgun") else 6 if v[0].ends_with("lmg") else 1 if v[0] == "aim_pistol" else 4 if v[0] == "knife" else 3 if v[0] == "scope" or v[0].begins_with("sniper") else 0
			if gun.index != pick:
				gun.select(pick)
				await _frames(40)
			if gun.force_aim:
				await _frames(60)
			if v[0] == "sniper":
				await _frames(60)  # the gun finishes coming up
			if v[0] == "drop_bots":  # a handful of bots coming down past the camera
				for n in 6:
					bots[10 + n].begin_drop(0.0, Vector3(-6.0 + n * 5.0, 110.0 - n * 8.0, 0.0), Vector3(-4.0 + n * 4.0, 0.1, 6.0 + (n % 2) * 5.0))
				await get_tree().create_timer(5.0).timeout
			if v[0] == "loot":
				loot.open(loot.crates[0])
				await _frames(30)
			if v[0].begins_with("mod_") or v[0].begins_with("fly_") or v[0].begins_with("nade_"):
				await _stage_fight(v[0])
			if v[0] == "sniper_mid":  # halfway up to the eye, where the model is closest to the camera
				gun.force_aim = true
				while gun.aim < 0.75:
					await _frames(1)
			if v[0] == "gun":  # caught mid-burst, so the flash, tracer and hit marker are in the shot
				for i in 3:
					gun.fire()
					await _frames(1)
			if v[0] == "hud":  # everything the HUD can show at once
				crosshair.on_kill("%s  ·  23 m" % tr("Rifle"))
				crosshair.on_kill("%s  ·  %s61 m" % [tr("Sniper"), tr("Headshot  ·  ")], true)
				crosshair.announce(tr("Stage %d  ·  The next circle is on your map") % 2)
				player.tac_left = 1.2
				await _frames(6)
			if v[0].begins_with("drop"):
				gun.visible = false
				crosshair.altitude = player.global_position.y - (0.0 if v[0] == "drop_plane" else 2.0)
				crosshair.hint = tr("%s   Jump out") % "Space" if v[0] == "drop_plane" else tr("%s %s %s %s   Steer") % ["W", "A", "S", "D"]
				player._chute.visible = v[0] != "drop_plane"
				await _frames(4)
			var staged: bool = v[0] == "gas" or v[0].begins_with("tacmap")
			if staged:  # a circle part way through closing, held still
				player.invulnerable = true
				zone.start()
				zone.set_process(false)
				zone.stage = 1
				zone.closing = true
				zone.timer = 23.0
				zone.radius = 45.0
				zone.centre = Vector2(6.0, -6.0)
				zone.next_radius = 26.0
				zone.next_centre = Vector2(-4.0, -12.0)
				zone._place()
				for i in 20:
					_run_match(0.1)
				tacmap.visible = true
				tacmap.wide = v[0] == "tacmap_island"
				tacmap.route = [DROP_FROM, DROP_TO] if tacmap.wide else []
				await _frames(8)
			get_viewport().get_texture().get_image().save_png(dir.path_join("%s_%s.png" % [v[0], phase[0]]))
			crosshair.clear()
			rounds.process_mode = Node.PROCESS_MODE_INHERIT
			rounds.clear()
			blasts.clear()
			blasts.scripted = false
			gun.force_aim = false
			for g in gun.fitted.size():
				gun.modify(g, {})
			crosshair.hint = ""
			crosshair.altitude = -1.0
			gun.visible = true
			player._chute.visible = false
			tacmap.wide = false
			player.tac_left = player.TAC_TIME
			if staged:
				tacmap.visible = false
				zone.reset()
				zone.set_process(true)
				_gas = 0.0
				env.fog_density = 0.0006
				env.fog_sky_affect = 0.0
				_apply_time()
				crosshair.outside = false
				crosshair.zone_text = ""
			print("%s_%s: %dk triangles, %d draw calls" % [v[0], phase[0],
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


## Sets up one of the pictures of modified guns, rounds in the air and grenades.
func _stage_fight(which: String) -> void:
	var g: int = {"mod_smg": 2, "mod_aim_smg": 2, "mod_lmg": 6, "mod_shotgun": 5, "mod_aim_pistol": 1, "fly_side": 3}.get(which, 0)
	if which.begins_with("mod_"):
		gun.modify(g, {0: {"optic": 1, "grip": 2, "mag": 3}, 1: {"optic": 0, "mag": 3}, 2: {"optic": 0, "grip": 2, "mag": 3}, 5: {"optic": 0, "mag": 3}, 6: {"optic": 1, "grip": 2, "mag": 3}}[g])
	gun.select(g)
	gun.force_aim = which.begins_with("mod_aim")
	if which == "mod_ground":
		var n := 0
		for i: int in [0, 1, 2, 3, 5, 6]:
			loot.drop("weapon", i, 10, Vector3(0.6 + n * 0.95, 0.06, 28.2), {"mag": 3} if i == 3 else {"optic": 0, "mag": 3} if i in [1, 5] else {"optic": 1, "grip": 2, "mag": 3})
			n += 1
		loot.drop("grenade", 0, 1, Vector3(3.0, 0.06, 29.3))
	await _frames(70)
	var foe := bots[0]
	if which.begins_with("fly"):  # caught in the air: a bot's burst on its way in, the player's on its way out, a sniper's across
		player.invulnerable = true
		var shots := 1 if which == "fly_side" else 5
		for i in shots:
			if which == "fly_in":
				foe.foe = player
				foe.carry(0)
				foe.fire_round()
			elif which == "fly_out":
				gun.fire()
			else:
				rounds.fire(foe, Vector3(-30.0, 1.6, 12.0), Vector3(1.0, 0.0, 0.05).normalized(), Vector3(-30.0, 1.6, 12.0), gun.Weapons.LIST[3], 0.0, 1, [player.get_rid()], {"by": foe, "from": Vector3.ZERO, "hurts": {}})
			for t in (7 if which == "fly_side" else 3):
				await get_tree().physics_frame
		await _frames(1)
		rounds.process_mode = Node.PROCESS_MODE_DISABLED
	elif which == "nade_hold":
		player.grenades = 2
		blasts.scripted = true
		blasts.pull()
		await get_tree().create_timer(0.5).timeout
	elif which.begins_with("nade"):
		player.invulnerable = true
		blasts.toss(Vector3(3.0, 0.4, 24.0), Vector3.ZERO, 0.4 if which == "nade_blast" else 3.0, foe)
		await get_tree().create_timer(0.5 if which == "nade_blast" else 0.6).timeout


## Turns and walks the view around the plaza with vsync off, firing all the while, for each preset and time of day.
func _bench() -> void:
	hud.visible = false
	player.frozen = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _frames(40)
	print("bench: %s window, 3D drawn at %d%%, display %d Hz" % [get_window().size, _render_scale() * 100.0, DisplayServer.screen_get_refresh_rate(get_window().current_screen)])
	player.invulnerable = true
	for b in bots:  # awake and hunting, so the numbers include them
		b.passive = false
	for q in presets.size():
		_set_quality(q)
		for phase: Array in [["day", 0.1], ["dusk", 0.72], ["night", 1.0], ["sky", 0.1]]:  # sky: the drop, from over the island down to the roofs
			_set_tod(phase[1])
			await _frames(90)
			var times: Array[float] = []
			var t0 := Time.get_ticks_usec()
			var last := t0
			while Time.get_ticks_usec() - t0 < 4000000:
				var a := float(Time.get_ticks_usec() - t0) / 4000000.0 * TAU
				if phase[0] == "sky":
					player.place(Vector3(-300.0, 245.0, -30.0).lerp(Vector3(-30.0, 25.0, 10.0), a / TAU), Vector3(10.0, 0.0, 0.0))
				else:
					player.place(Vector3(sin(a) * 10.0, 0.1, 6.0 + cos(a) * 8.0), Vector3(sin(a + 1.2) * 60.0, 3.0, cos(a + 1.2) * 60.0))
				if times.size() % 12 == 0 and phase[0] != "sky":  # keep firing, so the numbers include the gun's effects
					gun.ammo[gun.index] = gun.spec["mag"]
					gun.fire()
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				times.append((now - last) / 1000.0)
				last = now
			times.sort()
			var total := 0.0
			for t in times:
				total += t
			print("%s %s: avg %d fps, 1%% low %d fps" % [presets[q]["name"], phase[0], 1000.0 * times.size() / total, 1000.0 / times[int(times.size() * 0.99)]])
	get_tree().quit()


## Fires the gun in hand and waits for the round to get where it is going. Returns what it hit.
func _shot_lands() -> String:
	gun.fire()
	while rounds.flying(gun) > 0:
		await get_tree().physics_frame
	return gun.last_hit


## Whether a built game carries what it plays and says: every sound by name, every language. What is missing would
## be silent, not an error, so nobody would notice.
func _pack_check() -> void:
	var missing: Array[String] = []
	var asked := 0
	var takes := ["bot", "bounce", "click", "mag_in", "mag_out", "rack", "shell", "whiz"]
	var one := ["blast", "blast_far", "bot_far", "heal", "pin", "plate_break", "plate_on"]
	for w: Dictionary in gun.Weapons.LIST:
		if not w.has("melee"):
			takes.append(w["shape"])
			one.append_array([w["shape"] + "_tail", w["shape"] + "_room"])
	for s: String in Ground.SURFACES:
		takes.append_array(["step_%s_walk" % s, "step_%s_run" % s])
	for name: String in takes:
		asked += 1
		if Sfx.recorded(name) == null:
			missing.append(name)
	for name: String in one:
		asked += 1
		if Sfx.single(name) == null:
			missing.append(name)
	for l: Array in menu.LANGUAGES:
		asked += 1
		if not l[0] in ["", "en"] and not l[0] in TranslationServer.get_loaded_locales():
			missing.append("the language " + l[0])
	print("PACK %d sounds and languages asked for, missing %s -> %s" % [asked, missing, "ok" if missing.is_empty() else "FAIL"])


## Fires each gun at a dummy until it drops, then a plate, then reloads, and prints the outcome.
func _selftest() -> void:
	if bots.size() != BOT_COUNT:  # the round did not start: say so and stop, not hang
		print("SELFTEST FAILED: %d bots at start" % bots.size())
		get_tree().quit(1)
		return
	player.frozen = true
	await _frames(20)
	var ok := true
	var dummy := targets[0]
	# The recorded shots are found and loaded: every gun but the blade, and the bots.
	var taped := 0
	for stream in gun._shot_sounds:
		if stream is AudioStreamRandomizer:
			taped += 1
	var bot_taped: bool = BotScript._shot_sound is AudioStreamRandomizer
	var tape_ok: bool = taped == gun.Weapons.LIST.size() - 1 and bot_taped
	ok = ok and tape_ok
	print("recorded shots: %d of %d guns, bots %s -> %s" % [taped, gun.Weapons.LIST.size(), bot_taped, "ok" if tape_ok else "FAIL"])
	for i in gun.Weapons.LIST.size():
		if gun.Weapons.LIST[i].has("melee"):
			continue
		gun.select(i)
		for head: bool in [false, true]:
			await get_tree().create_timer(3.2).timeout  # long enough for a dropped dummy to stand up
			player.place(dummy.position + Vector3(0, 0, 7).rotated(Vector3.UP, dummy.rotation.y), dummy.position + Vector3(0, 1.7 if head else 1.2, 0))
			await _frames(3)
			dummy.health = dummy.max_health
			var kinds: Array[String] = []
			var shots := 0
			while shots < 12 and (kinds.is_empty() or kinds[-1] != "kill"):
				gun.spread = 0.0
				kinds.append(await _shot_lands())
				shots += 1
				await get_tree().create_timer(0.5).timeout  # the dummy rocks back when hit; let it stand straight again
			var want := ceili(100.0 / (float(gun.spec["damage"]) * int(gun.spec.get("pellets", 1)) * (float(gun.spec["head"]) if head else 1.0)))
			var good: bool = kinds[-1] == "kill" and shots == want and kinds[0] == ("kill" if want == 1 else "head" if head else "body")
			ok = ok and good
			print("%s %s: %d shots to drop (expected %d), hits %s -> %s" % [gun.spec["name"], "head" if head else "body", shots, want, kinds, "ok" if good else "FAIL"])
		var left: int = gun.ammo[i]
		gun.reload()
		await get_tree().create_timer(float(gun.spec["reload"]) + 0.2).timeout
		var full: bool = left < int(gun.spec["mag"]) and gun.ammo[i] == int(gun.spec["mag"])
		ok = ok and full
		print("%s reload: %d -> %d -> %s" % [gun.spec["name"], left, gun.ammo[i], "ok" if full else "FAIL"])
	var plate := targets[6]
	player.place(plate.position + Vector3(-12, 0, 0), plate.position + Vector3(0, 1.55, 0))
	await _frames(3)
	gun.spread = 0.0
	var plate_kind: String = await _shot_lands()
	ok = ok and plate_kind == "plate"
	print("plate: %s -> %s" % [plate_kind, "ok" if plate_kind == "plate" else "FAIL"])
	player.place(START, Vector3(START.x, 40.0, START.z - 1.0))
	await _frames(3)
	var sky_kind: String = await _shot_lands()
	ok = ok and sky_kind == ""
	print("sky: '%s' -> %s" % [sky_kind, "ok" if sky_kind == "" else "FAIL"])
	# Stairs: up one flight inside the white house and back down, on foot.
	gun.select(gun.Weapons.START)
	player.frozen = false
	player.place(Vector3(-4.9, 0.1, -33.3), Vector3(-4.9, 1.7, -20.0))
	var hold := InputEventKey.new()
	hold.physical_keycode = KEY_W
	hold.keycode = KEY_W
	hold.pressed = true
	Input.parse_input_event(hold)
	await get_tree().create_timer(1.6).timeout
	var up: float = player.position.y
	player.yaw += PI
	await get_tree().create_timer(1.6).timeout
	var down: float = player.position.y
	var let_go := hold.duplicate()
	let_go.pressed = false
	Input.parse_input_event(let_go)
	await get_tree().create_timer(0.2).timeout
	player.frozen = true
	var stairs_ok: bool = absf(up - FLOOR_H) < 0.15 and down < 0.3
	ok = ok and stairs_ok
	print("stairs: up to %.2f m (floor at %.1f), back down to %.2f m -> %s" % [up, FLOOR_H, down, "ok" if stairs_ok else "FAIL"])
	# Recoil: a held trigger draws the same path every time. The rifle goes right over shots 5 to 8, then left over 11 to 14.
	player.place(START, Vector3(START.x, 40.0, START.z - 1.0))
	gun.select(0)
	var same := true
	for burst in 2:
		gun._burst = 0
		var sides: Array[float] = []
		for shot in 14:
			gun.ammo[0] = 30
			var before: float = player._kick_goal.y
			gun.fire()
			sides.append(player._kick_goal.y - before)
		for i in [4, 5, 6, 7]:
			same = same and sides[i] > 0.0
		for i in [10, 11, 12, 13]:
			same = same and sides[i] < 0.0
	player._kick_goal = Vector2.ZERO
	# Each gun moves at its own speed: sniper slowest, then rifle, SMG, pistol, and the blade fastest.
	var paces: Array[float] = []
	for g: int in [3, 0, 2, 1, 4]:
		paces.append(gun.Weapons.LIST[g]["move"])
	var ordered := true
	for i in paces.size() - 1:
		ordered = ordered and paces[i] < paces[i + 1]
	var feel_ok: bool = same and ordered and paces[4] - paces[0] > 0.2
	ok = ok and feel_ok
	gun.select(gun.Weapons.START)
	await get_tree().create_timer(0.5).timeout
	print("gun feel: rifle recoil path repeats %s; speeds sniper to blade %s -> %s" % [same, paces, "ok" if feel_ok else "FAIL"])
	# Sprint, tactical sprint, slide: each is faster than the last, the tactical one runs out, the slide ends ducked.
	player.place(Vector3(-8.0, 0.1, 40.0), Vector3(40.0, 1.7, 40.0))
	player.frozen = false
	gun.use_slot(0)
	var keys: Array[InputEventKey] = []
	for code: Key in [KEY_W, KEY_SHIFT]:
		var k := InputEventKey.new()
		k.physical_keycode = code
		k.keycode = code
		k.pressed = true
		Input.parse_input_event(k)
		keys.append(k)
	await get_tree().create_timer(0.8).timeout
	var sprint_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	player.tac_sprint()
	await get_tree().create_timer(0.8).timeout
	var tac_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	await get_tree().create_timer(2.6).timeout
	var tac_spent: bool = not player.tac and player.tac_left < 0.5
	var slide_from: Vector3 = player.position
	var slid: bool = player.slide()
	await get_tree().create_timer(0.3).timeout
	var slide_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var slide_eye: float = player.eye_y
	for k in keys:
		var up_key := k.duplicate()
		up_key.pressed = false
		Input.parse_input_event(up_key)
	await get_tree().create_timer(0.9).timeout
	var slide_far: float = player.position.distance_to(slide_from)
	var move_ok: bool = sprint_speed > 5.0 and tac_speed > sprint_speed * 1.15 and tac_spent and slid and slide_speed > 5.0 and slide_eye < 1.4 and slide_far > 3.5 and player.crouching and player.sliding <= 0.0
	ok = ok and move_ok
	print("movement: sprint %.1f m/s, tactical %.1f m/s (spent after 3 s: %s), slide %.1f m at %.1f m/s with the eye at %.2f m, ducked after: %s -> %s" % [sprint_speed, tac_speed, tac_spent, slide_far, slide_speed, slide_eye, player.crouching, "ok" if move_ok else "FAIL"])
	# Climbing: over a concrete barrier, in through a window, and not through a plain wall.
	player.place(Vector3(-2.2, 0.1, 14.5), Vector3(-2.2, 1.0, 0.0))
	var over_barrier: bool = player.mantle()
	await get_tree().create_timer(1.0).timeout
	var barrier_z: float = player.position.z
	player.place(Vector3(-20.6, 0.1, -21.2), Vector3(-20.6, 1.6, -40.0))
	var in_window: bool = player.mantle()
	await get_tree().create_timer(1.0).timeout
	var window_z: float = player.position.z
	player.place(Vector3(-18.6, 0.1, -21.2), Vector3(-18.6, 1.6, -40.0))
	var through_wall: bool = player.mantle()
	var climb_ok: bool = over_barrier and barrier_z < 13.2 and in_window and window_z < -22.3 and not through_wall
	ok = ok and climb_ok
	player.frozen = true
	print("climbing: barrier %s (ended at z %.1f, barrier at 13.4), window %s (ended at z %.1f, wall at -22), plain wall refused %s -> %s" % [over_barrier, barrier_z, in_window, window_z, not through_wall, "ok" if climb_ok else "FAIL"])
	# Aiming: the view zooms by the gun's own amount and comes back.
	for i in gun.Weapons.LIST.size():
		if gun.Weapons.LIST[i].has("melee"):
			continue
		gun.select(i)
		var wide: float = player.cam.fov
		gun.force_aim = true
		await get_tree().create_timer(0.5).timeout
		var tight: float = player.cam.fov
		var got := tan(deg_to_rad(wide) * 0.5) / tan(deg_to_rad(tight) * 0.5)
		gun.force_aim = false
		await get_tree().create_timer(0.5).timeout
		var aim_ok: bool = absf(got - float(gun.spec["zoom"])) < 0.01 and is_equal_approx(player.cam.fov, wide) and gun.aim == 0.0
		ok = ok and aim_ok
		print("%s aim: %.1f° -> %.1f° (%.2fx, set %.2fx) -> %.1f° -> %s" % [gun.spec["name"], wide, tight, got, gun.spec["zoom"], player.cam.fov, "ok" if aim_ok else "FAIL"])
	# Walking: W held for two seconds, then released. Steps must sound and the stop must be quick.
	gun.select(0)
	player.place(START, START + Vector3(0, 1.6, -30))
	player.frozen = false
	var counts := [0]
	player.stepped.connect(func(_fast: bool) -> void: counts[0] += 1)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().create_timer(2.0).timeout
	var moved: float = Vector2(player.position.x - START.x, player.position.z - START.z).length()
	var release := key.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().create_timer(0.15).timeout
	var after: float = Vector2(player.velocity.x, player.velocity.z).length()
	var walk_ok: bool = absf(moved - player.JOG * 2.0) < 1.0 and counts[0] >= 4 and counts[0] <= 6 and after < 0.1
	ok = ok and walk_ok
	print("walk: %.1f m in 2 s, %d steps, %.2f m/s 0.15 s after letting go -> %s" % [moved, counts[0], after, "ok" if walk_ok else "FAIL"])
	# Bots: where the shot lands decides the damage.
	player.frozen = true
	player.invulnerable = true
	var bot := bots[0]
	bot.global_position = Vector3(3.0, 0.1, 4.0)
	bot.face(PI)
	for i in 3:
		await get_tree().physics_frame
	gun.select(0)
	gun.refill()
	for part: Array in [["head", 1.68, 1.8], ["body", 1.2, 1.0], ["limb", 0.45, 0.7]]:
		player.place(Vector3(3.0, 0.1, 11.0), bot.global_position + Vector3(0, part[1], 0))
		await _frames(3)
		var before: float = bot.health
		gun.spread = 0.0
		var got: String = await _shot_lands()
		var lost: float = before - bot.health
		var part_ok: bool = got == part[0] and absf(lost - 27.0 * float(part[2])) < 0.01
		ok = ok and part_ok
		print("bot %s: '%s', %.1f damage (expected %.1f) -> %s" % [part[0], got, lost, 27.0 * float(part[2]), "ok" if part_ok else "FAIL"])
		await _frames(3)
	gun.spread = 0.0
	var last: String = await _shot_lands()
	var dead_ok: bool = last == "kill" and bot.state == "dead" and _alive == BOT_COUNT - 1
	ok = ok and dead_ok
	print("bot down: '%s', state %s, %d left -> %s" % [last, bot.state, _alive, "ok" if dead_ok else "FAIL"])
	# The blade: lands only up close, and makes no noise a bot can hear.
	var quiet := bots[3]
	quiet.global_position = Vector3(-8.0, 0.1, 14.0)
	quiet.face(0.0)
	for i in 3:
		await get_tree().physics_frame
	gun.select(gun.Weapons.KNIFE)
	var heard := [0]
	var count_shot := func() -> void: heard[0] += 1
	gun.fired.connect(count_shot)
	player.place(quiet.global_position + Vector3(0, 0, 4.0), quiet.global_position + Vector3(0, 1.2, 0))
	await _frames(3)
	var far: String = gun.fire()
	player.place(quiet.global_position + Vector3(0, 0, 1.6), quiet.global_position + Vector3(0, 1.2, 0))
	await _frames(3)
	var near: String = gun.fire()
	var cut: float = 100.0 - quiet.health
	var again: String = gun.fire()
	gun.fired.disconnect(count_shot)
	var knife_ok: bool = far == "" and near == "body" and is_equal_approx(cut, 55.0) and again == "kill" and heard[0] == 0
	ok = ok and knife_ok
	print("knife: from 4 m '%s', from 1.6 m '%s' for %.0f, second '%s', heard %d times -> %s" % [far, near, cut, again, heard[0], "ok" if knife_ok else "FAIL"])
	# Rounds take their time and fall: one aimed a round's fall high lands on a bot 28 m off, after as long as its
	# speed says; one fired level at a mark passes under it by that much. And a trunk stops them.
	var flight_ok := true
	var far_one := bots[5]
	far_one.global_position = Vector3(3.0, 0.1, 5.0)
	far_one.face(PI)
	for g: int in [3, 1]:
		gun.select(g)
		gun.ammo[g] = 5
		player.kick = Vector2.ZERO
		player._kick_goal = Vector2.ZERO
		player.place(Vector3(3.0, 0.1, 33.0), Vector3(3.0, 1.3, 5.0))
		for i in 4:
			await get_tree().physics_frame
		var due: float = 28.0 / float(gun.spec["v"])
		player.pitch += atan(0.5 * rounds.FALL * due * due / 28.0)
		await _frames(2)
		gun.spread = 0.0
		far_one.health = 100.0
		var t0 := Time.get_ticks_usec()
		var way: String = await _shot_lands()
		var took := (Time.get_ticks_usec() - t0) / 1000000.0
		var on_time: bool = way != "" and took > due * 0.6 and took < due + 0.06
		flight_ok = flight_ok and on_time
		print("flight: %s over 28 m took %.0f ms (its speed says %.0f), hit '%s'" % [gun.spec["name"], took * 1000.0, due * 1000.0, way])
	ok = ok and flight_ok
	print("flight -> %s" % ("ok" if flight_ok else "FAIL"))
	far_one.global_position = Vector3(20.0, 0.1, 30.0)
	gun.select(0)
	# A bot that sees the player shoots; shot at, it goes behind cover.
	var foe := bots[1]
	foe.global_position = Vector3(8.0, 0.1, -4.0)
	foe.face(atan2(5.0, -15.0))
	player.place(Vector3(3.0, 0.1, 11.0), foe.global_position + Vector3(0, 1.2, 0))
	player.invulnerable = false
	for i in 3:
		await get_tree().physics_frame
	foe.passive = false
	var waited := 0.0
	while foe.shots_fired < 3 and waited < 8.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	var fire_ok: bool = foe.shots_fired >= 3
	ok = ok and fire_ok
	print("bot fires: %d shots %.1f s after seeing the player, player health %d -> %s" % [foe.shots_fired, waited, player.health, "ok" if fire_ok else "FAIL"])
	player.place(Vector3(3.0, 0.1, 11.0), foe.global_position + Vector3(0, 1.2, 0))
	await _frames(3)
	gun.spread = 0.0
	await _shot_lands()
	waited = 0.0
	while not foe.took_cover and waited < 10.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	var eye := player.global_position + Vector3(0, 1.62, 0)
	var seen := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foe.global_position + Vector3(0, 0.9, 0), eye, 1 | 16 | 32, [player.get_rid(), foe.get_rid()])).is_empty()
	var cover_ok: bool = foe.took_cover and not seen
	ok = ok and cover_ok
	print("bot cover: reached %s in %.1f s at %s, visible from the player %s -> %s" % [foe.took_cover, waited, foe.global_position, seen, "ok" if cover_ok else "FAIL"])
	var before_hurt: float = player.health + player.armor
	player.hurt(8.0, foe.global_position)
	var hurt_ok: bool = is_equal_approx(before_hurt - player.health - player.armor, 8.0)
	await _new_round()
	await _frames(3)
	var round_ok: bool = hurt_ok and bots.size() == BOT_COUNT and _alive == BOT_COUNT and player.health == 100.0
	ok = ok and round_ok
	print("new round: %d bots, health %d -> %s" % [bots.size(), player.health, "ok" if round_ok else "FAIL"])
	# Loot: a round starts with the pistol only; crates give the rest; rounds, armour and medkits are finite.
	gun.infinite = false
	var start_ok: bool = gun.slots == [gun.Weapons.START] and gun.reserve[gun.Weapons.START] == gun.Weapons.START_RESERVE and loot.crates.size() > 60
	for c: Dictionary in loot.crates:  # two or three guns in every crate, no two alike, and none of them the one in hand
		var held: Array = c["items"].filter(func(it: Array) -> bool: return it[0] == "weapon").map(func(it: Array) -> int: return it[1])
		start_ok = start_ok and held.size() >= 2 and held.size() <= 3 and not held.has(gun.Weapons.START)
		for g: int in held:
			start_ok = start_ok and held.count(g) == 1
	loot.open(loot.crates[0])
	await _frames(3)
	var found: Array = loot.drops.filter(func(d: Dictionary) -> bool: return d["kind"] == "weapon")
	var first: int = found[0]["gun"]
	loot.take(found[0])
	var take_ok: bool = start_ok and gun.slots == [gun.Weapons.START, first] and gun.index == first
	ok = ok and take_ok
	print("loot start: %d crates, picked up %s, carrying %s -> %s" % [loot.crates.size(), gun.spec["name"], gun.slots, "ok" if take_ok else "FAIL"])
	var third: Dictionary = loot.drop("weapon", 3, 5, Vector3(0, 0.06, 40))
	loot.take(third)
	var left_behind: Array = loot.drops.filter(func(d: Dictionary) -> bool: return d["kind"] == "weapon" and d["gun"] == first)
	var swap_ok: bool = gun.slots == [gun.Weapons.START, 3] and left_behind.size() == 1
	ok = ok and swap_ok
	print("loot swap: carrying %s, %d left on the ground -> %s" % [gun.slots, left_behind.size(), "ok" if swap_ok else "FAIL"])
	gun.use_slot(0)
	gun.ammo[gun.index] = 0
	gun.reserve[gun.index] = 5
	gun.reload()
	await get_tree().create_timer(float(gun.spec["reload"]) + 0.2).timeout
	var loaded: int = gun.ammo[gun.index]
	gun.reload()
	var ammo_ok: bool = loaded == 5 and gun.reserve[gun.index] == 0 and gun.reloading <= 0.0
	player.place(Vector3(0, 0.1, 44), Vector3(0, 1.6, 60))
	loot.drop("ammo", gun.index, 24, Vector3(0, 0.06, 44))
	loot.drop("plate", 0, 1, Vector3(0.3, 0.06, 44))
	loot.drop("medkit", 0, 1, Vector3(-0.3, 0.06, 44))
	await _frames(3)
	ammo_ok = ammo_ok and gun.reserve[gun.index] == 24
	ok = ok and ammo_ok
	print("loot ammo: reloaded %d of 5 spare, then walked over 24 -> %d spare -> %s" % [loaded, gun.reserve[gun.index], "ok" if ammo_ok else "FAIL"])
	var carried: int = player.plates
	player.armor = 0.0
	var plated: bool = player.use_plate()
	await get_tree().create_timer(player.PLATE_TIME + 0.2).timeout
	var plate_ok: bool = carried == 1 and plated and player.armor == 50.0 and player.plates == 0
	player.invulnerable = false
	player.hurt(30.0, Vector3.ZERO)
	var mid := [player.armor, player.health]
	player.hurt(60.0, Vector3.ZERO)
	var armor_ok: bool = plate_ok and mid == [20.0, 100.0] and player.armor == 0.0 and player.health == 60.0 and player.medkits == 1
	var used: bool = player.use_medkit()
	await get_tree().create_timer(player.HEAL_TIME + 0.2).timeout
	armor_ok = armor_ok and used and player.health == 100.0 and player.medkits == 0
	ok = ok and armor_ok
	print("loot armour and medkit: after 30 damage %s, after 60 more health 60, after the medkit %d -> %s" % [mid, player.health, "ok" if armor_ok else "FAIL"])
	var before_drops: int = loot.drops.size()
	bots[2].take_hit(999.0, Vector3.FORWARD, false)
	var drop_ok: bool = loot.drops.size() > before_drops
	ok = ok and drop_ok
	print("bot drop: %d new items -> %s" % [loot.drops.size() - before_drops, "ok" if drop_ok else "FAIL"])
	# Crouching lowers the eye and the body, and V stabs and returns to the gun.
	player.place(Vector3(0, 0.1, 44), Vector3(0, 1.6, 60))
	player.set_crouch(true)
	await get_tree().create_timer(0.6).timeout
	var low: float = player.cam.global_position.y - player.global_position.y
	player.set_crouch(false)
	await get_tree().create_timer(0.6).timeout
	var high: float = player.cam.global_position.y - player.global_position.y
	var crouch_ok: bool = absf(low - player.CROUCH_EYE) < 0.03 and absf(high - 1.62) < 0.03
	ok = ok and crouch_ok
	print("crouch: eye at %.2f m ducked, %.2f m standing -> %s" % [low, high, "ok" if crouch_ok else "FAIL"])
	player.frozen = false
	gun.use_slot(0)
	var in_hand: int = gun.index
	var swings_before: int = gun.swings
	gun.quick_melee()
	await get_tree().create_timer(1.2).timeout
	var melee_ok: bool = gun.swings == swings_before + 1 and gun.index == in_hand
	ok = ok and melee_ok
	print("quick melee: %d swing, back to %s -> %s" % [gun.swings - swings_before, gun.spec["name"], "ok" if melee_ok else "FAIL"])
	# Modified guns: the parts change its numbers, stay on it when it is left lying, and go with the round.
	player.frozen = true
	gun.use_slot(1)
	loot.take(loot.drop("weapon", 0, 45, Vector3(0, 0.06, 40), {"optic": 1, "mag": 3}))
	var fitted_ok: bool = gun.index == 0 and gun.spec["zoom"] == 4.0 and gun.spec["mag"] == 45 and gun.ammo[0] == 45
	var spare: int = gun.reserve[0]
	loot.take(loot.drop("weapon", 0, 30, Vector3(0, 0.06, 40)))
	fitted_ok = fitted_ok and gun.reserve[0] == spare + 30 and gun.spec["mag"] == 45  # a plain one only gives its rounds
	loot.take(loot.drop("weapon", 0, 30, Vector3(0, 0.06, 40), {"grip": 2}))
	var old: Array = loot.drops.filter(func(d: Dictionary) -> bool: return d["kind"] == "weapon" and d["gun"] == 0 and d["parts"] == {"optic": 1, "mag": 3} and d["amount"] == 45)
	fitted_ok = fitted_ok and old.size() == 1 and gun.spec["zoom"] == 2.0 and gun.spec["mag"] == 30 and gun.spec["kick"] < gun.Weapons.LIST[0]["kick"]
	var changed := 0
	var all_guns := 0
	for c: Dictionary in loot.crates:
		for it: Array in c["items"]:
			if it[0] == "weapon":
				all_guns += 1
				changed += int(not it[3].is_empty())
	fitted_ok = fitted_ok and absf(float(changed) / all_guns - loot.MODIFIED) < 0.12
	gun.reset_loadout()
	fitted_ok = fitted_ok and gun.fitted[0].is_empty()
	ok = ok and fitted_ok
	print("modified guns: taken, kept, swapped and cleared; %d of %d guns in crates are -> %s" % [changed, all_guns, "ok" if fitted_ok else "FAIL"])
	# A bot's magazine: the last round starts a reload, and it is full again after it.
	var loader := bots[2]
	for b in bots:  # one still standing after the earlier checks
		if b.state != "dead":
			loader = b
	loader.mag = 1
	loader.fire_round()
	var emptied: bool = loader.mag == 0 and loader.reloading > 0.0
	await get_tree().create_timer(loader.reload_time + 0.3).timeout
	var mag_ok: bool = emptied and loader.mag == loader.own["mag"] and loader.reloading <= 0.0 and loader.reloads == 1
	ok = ok and mag_ok
	print("bot magazine: empty starts a reload %s, %d rounds %.1f s later -> %s" % [emptied, loader.mag, loader.reload_time + 0.3, "ok" if mag_ok else "FAIL"])
	# The drop: free fall, the parachute opening by itself, and feet on the open land outside the town.
	player.frozen = false
	var opens_before: int = player.chute_opens
	player.place(Vector3(-140.0, 220.0, 20.0), Vector3(-140.0, 0.0, 10.0))
	player.start_fall()
	var fell := 0.0
	var opened_at := -1.0
	while player.drop != "" and fell < 40.0:
		await get_tree().physics_frame
		fell += get_physics_process_delta_time()
		if opened_at < 0.0 and player.drop == "chute":
			opened_at = player.above
	var fall_ok: bool = player.drop == "" and player.chute_opens == opens_before + 1 and opened_at > 30.0 and player.is_on_floor() and absf(player.global_position.y - Island.height(player.global_position.x, player.global_position.z)) < 1.5
	ok = ok and fall_ok
	print("drop: from 220 m, parachute at %.0f m, down in %.1f s at %s (land there is %.1f m) -> %s" % [opened_at, fell, player.global_position, Island.height(player.global_position.x, player.global_position.z), "ok" if fall_ok else "FAIL"])
	player.frozen = true
	# Grenades: deadly in the open, less at the edge, nothing through a wall; bots run from them and throw them.
	await _new_round()
	player.invulnerable = true
	player.frozen = true
	blasts.scripted = true
	player.place(Vector3(3.0, 0.1, 30.0), Vector3(3.0, 1.6, 0.0))
	var stand := [[6, Vector3(3.0, 0.1, 6.0)], [11, Vector3(4.6, 0.1, 4.2)], [7, Vector3(3.0, 0.1, 10.5)], [8, Vector3(-18.6, 0.1, -23.2)]]
	for at: Array in stand:
		bots[at[0]].global_position = at[1]
	for i in 4:
		await get_tree().physics_frame
	var told := [0]  # kills the feed was told of
	var tell := func(_head: bool, _metres: float, _by: String) -> void: told[0] += 1
	gun.kill_made.connect(tell)
	blasts.toss(Vector3(3.0, 0.3, 4.2), Vector3.ZERO, 0.3, gun)
	blasts.toss(Vector3(-18.6, 0.3, -20.7), Vector3.ZERO, 0.3, gun)
	await get_tree().create_timer(0.6).timeout
	gun.kill_made.disconnect(tell)
	var blast_ok: bool = bots[6].state == "dead" and bots[11].state == "dead" and told[0] == 2 and bots[7].health > 5.0 and bots[7].health < 95.0 and bots[8].health == 100.0 and gun.stats["hits"] == 0
	print("blast: at 1.8 m %s, at 6.3 m %.0f health left, behind a wall %.0f, %d kills told of" % [bots[6].state, bots[7].health, bots[8].health, told[0]])
	bots[7].global_position = Vector3(30.0, 0.1, 30.0)
	var had: int = player.grenades
	var pulled: bool = blasts.pull()
	await get_tree().create_timer(0.4).timeout
	blasts.throw_it()
	await get_tree().create_timer(2.0).timeout
	var flew: float = blasts.live[0]["at"].distance_to(player.global_position) if blasts.live.size() == 1 else 0.0
	await get_tree().create_timer(1.5).timeout
	var throw_ok: bool = pulled and had == 1 and player.grenades == 0 and flew > 12.0 and flew < 40.0 and blasts.live.is_empty() and not player.throwing and not blasts.pull()
	print("throw: went %.1f m, %d left, went off %s" % [flew, player.grenades, blasts.live.is_empty()])
	var skill: Dictionary = BotScript.SKILL
	BotScript.SKILL = skill.duplicate()
	BotScript.SKILL["wary"] = 1.0
	var wary := bots[9]
	wary.global_position = Vector3(3.0, 0.1, 4.0)
	wary.passive = false
	for i in 4:
		await get_tree().physics_frame
	blasts.toss(Vector3(4.2, 1.0, 5.0), Vector3.ZERO, 3.0, gun)
	await get_tree().create_timer(2.6).timeout
	var ran: float = wary.global_position.distance_to(Vector3(4.2, 0.1, 5.0))
	await get_tree().create_timer(0.7).timeout
	var wary_ok: bool = wary.fled == 1 and ran > 5.5 and wary.state != "dead"
	print("bot and grenade: ran to %.1f m from it, %.0f health after" % [ran, wary.health])
	wary.passive = true
	var thrower := bots[10]
	thrower.global_position = Vector3(3.0, 0.1, 4.0)
	thrower.grenades = 1
	thrower._toss_wait = 0.0
	thrower.foe = player
	for i in 4:
		await get_tree().physics_frame
	var target := Vector3(3.0, 0.1, 22.0)
	var can: bool = thrower._throw_at(target)
	thrower.passive = false
	await get_tree().create_timer(2.6).timeout
	thrower.passive = true
	var missed: float = blasts.live[0]["at"].distance_to(target) if blasts.live.size() == 1 else INF
	var lob_ok: bool = can and thrower.thrown == 1 and missed < 7.5
	print("bot throw: %s, came down %.1f m from the mark 18 m off" % [can, missed])
	BotScript.SKILL = skill
	blasts.clear()
	blasts.scripted = false
	var grenades_ok: bool = blast_ok and throw_ok and wary_ok and lob_ok
	ok = ok and grenades_ok
	print("grenades: blast %s, throw %s, bot runs %s, bot throws %s -> %s" % [blast_ok, throw_ok, wary_ok, lob_ok, "ok" if grenades_ok else "FAIL"])
	# Bots find their way: from the plaza, through a door, up a stair, to the first floor.
	await _new_round()
	player.invulnerable = true
	var walker := bots[0]
	walker.global_position = Vector3(2.0, 0.1, -12.0)
	walker.face(0.0)
	for i in 3:
		await get_tree().physics_frame
	var upstairs := Vector3(6.0, FLOOR_H, -30.0)
	walker.go_to(upstairs)
	waited = 0.0
	while walker.global_position.distance_to(upstairs) > 1.5 and waited < 25.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	var route_ok: bool = walker.global_position.distance_to(upstairs) <= 1.5
	ok = ok and route_ok
	print("bot route: plaza to the first floor in %.1f s, ended at %s -> %s" % [waited, walker.global_position, "ok" if route_ok else "FAIL"])
	# Sound: the bot made footfalls on the way, and hears the player's movement by how loud it is.
	var listener := bots[1]
	listener.global_position = Vector3(20.0, 0.1, 20.0)
	for i in 3:
		await get_tree().physics_frame
	player.place(Vector3(20.0, 0.1, 32.0), listener.global_position)  # 12 m away
	listener.passive = false
	listener.state = "patrol"
	var before: int = listener.heard
	_on_player_noise(0.0)  # ducked
	_on_player_noise(player.NOISE_JOG)
	var jog_unheard: bool = listener.heard == before
	_on_player_noise(player.NOISE_SPRINT)
	var sprint_heard: bool = listener.heard == before + 1
	listener.passive = true
	listener.state = "patrol"
	var sound_ok: bool = walker.steps > 8 and jog_unheard and sprint_heard
	ok = ok and sound_ok
	print("sound: bot made %d footfalls on its way up; at 12 m a jog heard %s, a sprint heard %s -> %s" % [walker.steps, not jog_unheard, sprint_heard, "ok" if sound_ok else "FAIL"])
	var stroller := bots[2]
	stroller.global_position = Vector3(1.0, 0.1, -32.5)  # along the back wall, so it meets the stair from the side
	stroller.face(0.0)
	for i in 3:
		await get_tree().physics_frame
	stroller.go_to(upstairs, true)
	waited = 0.0
	while stroller.global_position.distance_to(upstairs) > 1.5 and waited < 25.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	var stroll_ok: bool = stroller.global_position.distance_to(upstairs) <= 1.5
	ok = ok and stroll_ok
	print("bot route at a walk: up the stair in %.1f s, ended at %s -> %s" % [waited, stroller.global_position, "ok" if stroll_ok else "FAIL"])
	# A bot left outside the circle runs back into it.
	var runner := bots[1]
	runner.global_position = Vector3(-30.0, 0.1, 20.0)
	runner.face(0.0)
	for i in 3:
		await get_tree().physics_frame
	zone.start()
	zone.centre = Vector2(10.0, 0.0)
	zone.radius = 20.0
	zone.next_centre = Vector2(10.0, 0.0)
	zone.next_radius = 12.0
	zone.running = false  # hold it still for the test; the bot only reads it
	runner.zone = zone
	zone.set("running", true)
	zone.set_process(false)
	runner.passive = false
	var from_far: float = Vector2(runner.global_position.x, runner.global_position.z).distance_to(zone.centre)
	await get_tree().create_timer(6.0).timeout
	var now_far: float = Vector2(runner.global_position.x, runner.global_position.z).distance_to(zone.centre)
	runner.passive = true
	zone.set_process(true)
	var flee_ok: bool = now_far < from_far - 12.0
	ok = ok and flee_ok
	print("bot and circle: from %.0f m out to %.0f m from the centre in 6 s (circle radius 20) -> %s" % [from_far, now_far, "ok" if flee_ok else "FAIL"])
	# The circle: every next circle lies inside the last, it ends at nothing, and being outside costs health.
	zone.start()
	var inside_ok := true
	var last_radius: float = zone.radius
	var stages_seen := 0
	var seen_stage := -1
	while zone.running:
		if zone.stage != seen_stage:
			seen_stage = zone.stage
			stages_seen += 1
			inside_ok = inside_ok and zone.centre.distance_to(zone.next_centre) + zone.next_radius <= zone.radius + 0.01
		zone.advance(0.25)
		inside_ok = inside_ok and zone.radius <= last_radius + 0.001
		last_radius = zone.radius
	player.revive()
	player.invulnerable = false
	player.frozen = true
	var hp: float = player.health
	var far_bot: float = bots[4].health
	_run_match(1.0)
	var zone_ok: bool = inside_ok and stages_seen == zone.STAGES.size() and zone.radius < 0.01 and absf(zone.elapsed - zone.total()) < 1.0 and player.health < hp and bots[4].health < far_bot
	ok = ok and zone_ok
	print("zone: %d stages over %.0f s, ends at radius %.1f, a second outside costs the player %.0f and a bot %.0f -> %s" % [stages_seen, zone.elapsed, zone.radius, hp - player.health, far_bot - bots[4].health, "ok" if zone_ok else "FAIL"])
	# Settings: a change reaches the game, is saved, and is read back by a fresh menu.
	menu.set_value("fov", 75.0)
	menu.set_value("sens", 2.0)
	menu.set_value("quality", 2)
	var fresh := CanvasLayer.new()
	fresh.set_script(MenuScript)
	fresh.path = menu.path
	add_child(fresh)
	fresh.load_settings()
	var settings_ok: bool = is_equal_approx(player.fov, 75.0) and is_equal_approx(player.sens, player.BASE_SENS * 2.0) and quality == 2 and is_equal_approx(fresh.values["fov"], 75.0) and fresh.values["quality"] == 2
	fresh.queue_free()
	menu.set_value("fov", 60.0)
	menu.set_value("sens", 1.0)
	menu.set_value("quality", 1)
	ok = ok and settings_ok
	print("settings: view angle 75, sensitivity x2, quality 2 reach the game and are read back from the file -> %s" % ("ok" if settings_ok else "FAIL"))
	# Menus: title, a match, pause and back, the result after a win.
	_scripted = false
	await _to_title()
	var title_ok: bool = mode == "title" and menu.screen == "title" and not zone.running and _title_cam.current
	await _start_match()
	var play_ok: bool = mode == "play" and menu.screen == "" and zone.running and player.cam.current and not player.frozen
	_pause()
	var pause_ok: bool = mode == "pause" and get_tree().paused and menu.screen == "pause"
	_resume()
	pause_ok = pause_ok and mode == "play" and not get_tree().paused and menu.screen == ""
	for b in bots.duplicate():
		b.burn(1000.0)
	await get_tree().create_timer(2.4).timeout
	var result_ok: bool = mode == "over" and menu.screen == "result" and menu._result["won"] and menu._result["place"] == 1
	_scripted = true
	menu.close()
	var menus_ok := title_ok and play_ok and pause_ok and result_ok
	ok = ok and menus_ok
	print("menus: title %s, match %s, pause and back %s, result %s -> %s" % [title_ok, play_ok, pause_ok, result_ok, "ok" if menus_ok else "FAIL"])
	print("SELFTEST %s" % ("PASSED" if ok else "FAILED"))
	get_tree().quit(0 if ok else 1)
