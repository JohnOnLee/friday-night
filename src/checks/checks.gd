extends Node3D
## The scripted runs: the self-test, whole matches between bots, pictures, measurements. None of it runs in
## play; `town.gd` loads this only when the command line has something after `--`.

const Town := preload("res://src/town.gd")
const Film := preload("res://src/checks/film.gd")
const Kit := preload("res://src/world/mesh_kit.gd")
const BotScript := preload("res://src/people/bot.gd")
const MenuScript := preload("res://src/ui/menu.gd")
const Island := preload("res://src/world/island.gd")
const Sfx := preload("res://src/sfx.gd")
const Ground := preload("res://src/world/ground.gd")

var town: Town


## Starts what the command line asks for, and says whether it asked for anything.
func run(args: PackedStringArray) -> bool:
	if "--shots" in args:
		_shots.call_deferred()
	elif "--probe" in args:
		_probe(args)
	elif "--audit" in args:
		_audit()
		get_tree().quit()
	elif "--packcheck" in args:
		_pack_check()
		get_tree().quit()
	elif "--groundcheck" in args:
		_ground_check()
	elif "--selftest" in args:
		_selftest.call_deferred()
	elif "--bench" in args:
		town._stand_in = "--stand-in" in args
		if not town._stand_in:
			get_window().mode = Window.MODE_FULLSCREEN
		_bench.call_deferred()
	elif "--matchsim" in args:
		_match_sim.call_deferred()
	elif "--dropsim" in args:
		_drop_sim()
	elif "--menushots" in args:
		_menu_shots.call_deferred()
	else:
		for arg in args:
			if arg.begins_with("--film="):
				var film := Film.new()
				film.town = town
				add_child(film)
				film.play.call_deferred(arg.trim_prefix("--film="))
				return true
		return false
	return true


## What the window and the screens report, for display problems.
func _probe(args: PackedStringArray) -> void:
	town._scripted = false
	town._go_fullscreen()
	await get_tree().create_timer(3.0).timeout
	var w := get_window()
	if "--move" in args:  # what F10 does
		town._next_screen()
		await get_tree().create_timer(3.0).timeout
	print("PROBE screens=%d primary=%d current=%d" % [DisplayServer.get_screen_count(), DisplayServer.get_primary_screen(), w.current_screen])
	for i in DisplayServer.get_screen_count():
		print("PROBE screen %d: size %s pos %s scale %s" % [i, DisplayServer.screen_get_size(i), DisplayServer.screen_get_position(i), DisplayServer.screen_get_scale(i)])
	print("PROBE window mode %d size %s pos %s viewport %s 3d scale %s fov %s" % [w.mode, w.size, w.position, get_viewport().get_visible_rect().size, get_viewport().scaling_3d_scale, town.player.cam.fov])
	get_viewport().get_texture().get_image().save_png("res://shots/probe.png")
	get_tree().quit()


## Does the land that is drawn lie where the land that is walked on does?
func _ground_check() -> void:
	var space := get_world_3d().direct_space_state
	var worst := 0.0
	var total := 0.0
	var n := 0
	for i in 4000:
		var p := town._wild_point()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 90.0, p.y), Vector3(p.x, -10.0, p.y), 8))
		if hit.is_empty():
			continue
		var gap := absf(float(hit["position"].y) - Island.height(p.x, p.y))
		worst = maxf(worst, gap)
		total += gap
		n += 1
	print("GROUND %d points: drawn and walked land differ by %.3f m at most, %.3f m on average" % [n, worst, total / maxf(n, 1)])
	get_tree().quit()


## The real way in, with nobody at the keys: the plane flies its whole route, drops the player at
## the end, and the parachute opens by itself.
func _drop_sim() -> void:
	town._scripted = false
	await town._start_match()
	AudioServer.set_bus_mute(0, true)
	town.player.invulnerable = true
	var in_plane := 0.0
	var falling := 0.0
	var gliding := 0.0
	var waited := 0.0
	while town._dropping and waited < 60.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		waited += dt
		match town.player.drop:
			"plane": in_plane += dt
			"fall": falling += dt
			"chute": gliding += dt
	for wait in 3000:  # the last of the bots may still be under a parachute
		if not town.bots.any(func(b: Node) -> bool: return b.dropping):
			break
		await get_tree().physics_frame
	var awake := town.bots.all(func(b: Node) -> bool: return not b.passive and not b.dropping)
	var down := town.bots.filter(func(b: Node) -> bool: return b.state != "dead" and absf(b.global_position.y - maxf(Island.height(b.global_position.x, b.global_position.z), -0.6)) < 9.0).size()
	print("DROP bots: %d of %d on the ground or a floor, %d alive" % [down, town.bots.size(), town._alive])
	var good: bool = not town._dropping and town.player.is_on_floor() and in_plane > 5.0 and falling > 1.0 and gliding > 2.0 and awake and town.gun.visible
	print("DROP: plane %.1f s, fall %.1f s, parachute %.1f s, down at %s, bots awake %s, gun shown %s -> %s" % [in_plane, falling, gliding, town.player.global_position, awake, town.gun.visible, "ok" if good else "FAIL"])
	get_tree().quit(0 if good else 1)


## A whole match at eight times speed with the player standing in the plaza unhurt, to see
## what the bots do as the circle closes: how many the circle catches at each stage.
func _match_sim() -> void:
	town._scripted = false
	await town._start_match()
	AudioServer.set_bus_mute(0, true)
	town.player.place(town.START, town.LOOK)  # the sim starts on the ground: no drop
	town._end_drop()
	town.player.invulnerable = true
	town.player.frozen = true
	if "--away" in OS.get_cmdline_user_args():  # out of sight, so the bots roam and do not fight
		town.player.place(Vector3(0, 0.1, 130), Vector3(0, 1.6, 0))
	Engine.time_scale = 8.0
	Engine.max_physics_steps_per_frame = 32
	var seen := -1
	var was_closing := false
	var climbed := {}  # bots seen above the ground floor at any moment
	var shots := 0
	while town.zone.running and town._alive > 0:
		await get_tree().create_timer(1.0, false).timeout
		for b in town.bots:
			if b.state != "dead" and b.global_position.y > 2.0:
				climbed[b] = true
		if town.zone.stage != seen or town.zone.closing != was_closing:
			seen = town.zone.stage
			was_closing = town.zone.closing
			var caught := 0
			var outside := 0
			var up := 0
			for b in town.bots:
				if b.gassed:
					caught += 1
				elif b.state != "dead":
					if town.zone.outside(b.global_position):
						outside += 1
					if b.global_position.y > 2.0:
						up += 1
			print("MATCH %3d s  stage %d %s  radius %5.1f  alive %d  outside now %d  upstairs %d  lost to the circle %d" % [town.zone.elapsed, town.zone.stage + 1, "closing" if town.zone.closing else "waiting", town.zone.radius, town._alive, outside, up, caught])
	for b in town.bots:
		shots += b.shots_fired
	print("MATCH ended around %s, %s" % [town.zone.end_point, Island.area_at(town.zone.end_point.x, town.zone.end_point.y, 400.0)])
	print("MATCH end at %d s: alive %d, bots that went upstairs at some point %d of %d, shots fired at the player %d, grenades gone off %d" % [town.zone.elapsed, town._alive, climbed.size(), town.BOT_COUNT, shots, town.blasts.blown])
	get_tree().quit()


## Each menu screen saved as a picture, over the title view.
func _menu_shots() -> void:
	town._scripted = false
	await town._to_title()
	town._scripted = true
	AudioServer.set_bus_mute(0, true)
	await _frames(30)
	town.menu._result = {"won": true, "place": 1, "of": town.BOT_COUNT + 1, "kills": 6, "seconds": 412, "stats": {"shots": 214, "hits": 96, "heads": 11, "damage": 1840.0, "longest": 47.0}}
	for which: String in ["title", "settings", "controls", "pause", "result", "guns"]:
		town.menu.open(which)
		await _frames(12)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/menu_%s.png" % which)
	get_tree().quit()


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
	for c: Dictionary in town.loot.crates:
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
	print("AUDIT crates on uneven ground: %d of %d" % [tipped, town.loot.crates.size()])
	var keys := found.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return found[x][0] > found[y][0])
	for key: String in keys.slice(0, 60):
		print("AUDIT %5d  worst %.2f m at (%.0f, %.0f)  %s" % [found[key][0], found[key][1], found[key][2].x, found[key][2].z, key])


## A point on the land, for the screenshot views.
func _stand(x: float, z: float) -> Vector3:
	return Vector3(x, Island.height(x, z) + 0.1, z)


func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw


func _shots() -> void:
	town.hud.visible = false
	town.player.frozen = true
	var dir := ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var views := [
		["gun", Vector3(town.RANGE.x + 22.0, Island.height(town.RANGE.x, town.RANGE.y) + 0.2, town.RANGE.y - 8.0), Vector3(town.RANGE.x + 14.0, Island.height(town.RANGE.x, town.RANGE.y) + 1.4, town.RANGE.y - 8.0)],
		["aim", Vector3(town.RANGE.x + 22.0, Island.height(town.RANGE.x, town.RANGE.y) + 0.2, town.RANGE.y - 8.0), Vector3(town.RANGE.x + 14.0, Island.height(town.RANGE.x, town.RANGE.y) + 1.4, town.RANGE.y - 8.0)],
		["bot", Vector3(3.0, 0.1, 10.0), Vector3(3.0, 1.2, 4.0)],
		["scope", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["sniper", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["loot", Vector3(1.5, 0.1, 13.5), Vector3(5.5, 0.5, 10.6)],
		["door", Vector3(2.0, 0.1, -17.0), Vector3(2.0, 1.6, -28.0)],
		["inside", Vector3(6.0, 0.1, -24.0), Vector3(-4.0, 1.4, -31.0)],
		["upstairs", Vector3(4.0, 3.3, -30.0), Vector3(2.0, 4.4, -18.0)],
		["roof", Vector3(2.0, 6.5, -30.0), Vector3(6.0, 3.0, 0.0)],
		["knife", Vector3(3.0, 0.1, 6.4), Vector3(3.0, 1.2, 4.0)],
		["shotgun", Vector3(town.RANGE.x + 22.0, Island.height(town.RANGE.x, town.RANGE.y) + 0.2, town.RANGE.y - 8.0), Vector3(town.RANGE.x + 14.0, Island.height(town.RANGE.x, town.RANGE.y) + 1.4, town.RANGE.y - 8.0)],
		["lmg", Vector3(town.RANGE.x + 22.0, Island.height(town.RANGE.x, town.RANGE.y) + 0.2, town.RANGE.y - 8.0), Vector3(town.RANGE.x + 14.0, Island.height(town.RANGE.x, town.RANGE.y) + 1.4, town.RANGE.y - 8.0)],
		["aim_lmg", Vector3(town.RANGE.x + 22.0, Island.height(town.RANGE.x, town.RANGE.y) + 0.2, town.RANGE.y - 8.0), Vector3(town.RANGE.x + 14.0, Island.height(town.RANGE.x, town.RANGE.y) + 1.4, town.RANGE.y - 8.0)],
		["aim_smg", Vector3(town.RANGE.x + 22.0, Island.height(town.RANGE.x, town.RANGE.y) + 0.2, town.RANGE.y - 8.0), Vector3(town.RANGE.x + 14.0, Island.height(town.RANGE.x, town.RANGE.y) + 1.4, town.RANGE.y - 8.0)],
		["aim_shotgun", Vector3(town.RANGE.x + 22.0, Island.height(town.RANGE.x, town.RANGE.y) + 0.2, town.RANGE.y - 8.0), Vector3(town.RANGE.x + 14.0, Island.height(town.RANGE.x, town.RANGE.y) + 1.4, town.RANGE.y - 8.0)],
		["sniper_mid", Vector3(3.0, 0.1, 34.0), Vector3(3.0, 1.5, 4.0)],
		["aim_pistol", Vector3(town.RANGE.x + 22.0, Island.height(town.RANGE.x, town.RANGE.y) + 0.2, town.RANGE.y - 8.0), Vector3(town.RANGE.x + 14.0, Island.height(town.RANGE.x, town.RANGE.y) + 1.4, town.RANGE.y - 8.0)],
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
		["plaza", town.START, town.LOOK],
		["island", Vector3(-360, 560, 360), Vector3(-360, 0, -30)],
		["island_east", Vector3(170, 150, 130), Vector3(-200, 0, -40)],
		["island_fort", Vector3(-250, 50, 90), Vector3(-380, 34, -20)],
		["area_fort", Vector3(-380, 33, 14), Vector3(-392, 34, -30)],
		["country", Vector3(-500, 9, 92), Vector3(-560, 6, 130)],
		["range", Vector3(town.RANGE.x + 34.0, Island.height(town.RANGE.x, town.RANGE.y) + 0.2, town.RANGE.y - 4.0), Vector3(town.RANGE.x, Island.height(town.RANGE.x, town.RANGE.y) + 1.5, town.RANGE.y)],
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
		["tacmap", town.START, town.LOOK],
		["tacmap_island", town.START, town.LOOK],
		["drop_plane", town.DROP_FROM + Vector3(150, -5, 18), Vector3(-100, 0, 0)],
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
		town._set_tod(phase[1])
		for v: Array in views:
			if only != "" and not str(v[0]).begins_with(only):
				continue
			town.player.place(v[1], v[2])
			await _frames(12)
			town.gun.force_aim = v[0].begins_with("aim") or v[0] == "scope"
			if not town.gun.force_aim and town.gun.aim > 0.0:
				town.gun.aim = 0.0
				await _frames(4)
			town.bots[0].global_position = Vector3(3.0, 0.1, 4.0)
			town.bots[0].face(PI)
			var pick := 2 if v[0].ends_with("smg") else 5 if v[0].ends_with("shotgun") else 6 if v[0].ends_with("lmg") else 1 if v[0] == "aim_pistol" else 4 if v[0] == "knife" else 3 if v[0] == "scope" or v[0].begins_with("sniper") else 0
			if town.gun.index != pick:
				town.gun.select(pick)
				await _frames(40)
			if town.gun.force_aim:
				await _frames(60)
			if v[0] == "sniper":
				await _frames(60)  # the gun finishes coming up
			if v[0] == "drop_bots":  # a handful of bots coming down past the camera
				for n in 6:
					town.bots[10 + n].begin_drop(0.0, Vector3(-6.0 + n * 5.0, 110.0 - n * 8.0, 0.0), Vector3(-4.0 + n * 4.0, 0.1, 6.0 + (n % 2) * 5.0))
				await get_tree().create_timer(5.0).timeout
			if v[0] == "loot":
				town.loot.open(town.loot.crates[0])
				await _frames(30)
			if v[0].begins_with("mod_") or v[0].begins_with("fly_") or v[0].begins_with("nade_"):
				await _stage_fight(v[0])
			if v[0] == "sniper_mid":  # halfway up to the eye, where the model is closest to the camera
				town.gun.force_aim = true
				while town.gun.aim < 0.75:
					await _frames(1)
			if v[0] == "gun":  # caught mid-burst, so the flash, tracer and hit marker are in the shot
				for i in 3:
					town.gun.fire()
					await _frames(1)
			if v[0] == "hud":  # everything the HUD can show at once
				town.crosshair.on_kill("%s  ·  23 m" % tr("Rifle"))
				town.crosshair.on_kill("%s  ·  %s61 m" % [tr("Sniper"), tr("Headshot  ·  ")], true)
				town.crosshair.announce(tr("Stage %d  ·  The next circle is on your map") % 2)
				town.player.tac_left = 1.2
				await _frames(6)
			if v[0].begins_with("drop"):
				town.gun.visible = false
				town.crosshair.altitude = town.player.global_position.y - (0.0 if v[0] == "drop_plane" else 2.0)
				town.crosshair.hint = tr("%s   Jump out") % "Space" if v[0] == "drop_plane" else tr("%s %s %s %s   Steer") % ["W", "A", "S", "D"]
				town.player._chute.visible = v[0] != "drop_plane"
				await _frames(4)
			var staged: bool = v[0] == "gas" or v[0].begins_with("tacmap")
			if staged:  # a circle part way through closing, held still
				town.player.invulnerable = true
				town.zone.start()
				town.zone.set_process(false)
				town.zone.stage = 1
				town.zone.closing = true
				town.zone.timer = 23.0
				town.zone.radius = 45.0
				town.zone.centre = Vector2(6.0, -6.0)
				town.zone.next_radius = 26.0
				town.zone.next_centre = Vector2(-4.0, -12.0)
				town.zone._place()
				for i in 20:
					town._run_match(0.1)
				town.tacmap.visible = true
				town.tacmap.wide = v[0] == "tacmap_island"
				town.tacmap.route = [town.DROP_FROM, town.DROP_TO] if town.tacmap.wide else []
				await _frames(8)
			get_viewport().get_texture().get_image().save_png(dir.path_join("%s_%s.png" % [v[0], phase[0]]))
			town.crosshair.clear()
			town.rounds.process_mode = Node.PROCESS_MODE_INHERIT
			town.rounds.clear()
			town.blasts.clear()
			town.blasts.scripted = false
			town.gun.force_aim = false
			for g in town.gun.fitted.size():
				town.gun.modify(g, {})
			town.crosshair.hint = ""
			town.crosshair.altitude = -1.0
			town.gun.visible = true
			town.player._chute.visible = false
			town.tacmap.wide = false
			town.player.tac_left = town.player.TAC_TIME
			if staged:
				town.tacmap.visible = false
				town.zone.reset()
				town.zone.set_process(true)
				town._gas = 0.0
				town.env.fog_density = 0.0006
				town.env.fog_sky_affect = 0.0
				town._apply_time()
				town.crosshair.outside = false
				town.crosshair.zone_text = ""
			print("%s_%s: %dk triangles, %d draw calls" % [v[0], phase[0],
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


## Sets up one of the pictures of modified guns, rounds in the air and grenades.
func _stage_fight(which: String) -> void:
	var g: int = {"mod_smg": 2, "mod_aim_smg": 2, "mod_lmg": 6, "mod_shotgun": 5, "mod_aim_pistol": 1, "fly_side": 3}.get(which, 0)
	if which.begins_with("mod_"):
		town.gun.modify(g, {0: {"optic": 1, "grip": 2, "mag": 3}, 1: {"optic": 0, "mag": 3}, 2: {"optic": 0, "grip": 2, "mag": 3}, 5: {"optic": 0, "mag": 3}, 6: {"optic": 1, "grip": 2, "mag": 3}}[g])
	town.gun.select(g)
	town.gun.force_aim = which.begins_with("mod_aim")
	if which == "mod_ground":
		var n := 0
		for i: int in [0, 1, 2, 3, 5, 6]:
			town.loot.drop("weapon", i, 10, Vector3(0.6 + n * 0.95, 0.06, 28.2), {"mag": 3} if i == 3 else {"optic": 0, "mag": 3} if i in [1, 5] else {"optic": 1, "grip": 2, "mag": 3})
			n += 1
		town.loot.drop("grenade", 0, 1, Vector3(3.0, 0.06, 29.3))
	await _frames(70)
	var foe := town.bots[0]
	if which.begins_with("fly"):  # caught in the air: a bot's burst on its way in, the player's on its way out, a sniper's across
		town.player.invulnerable = true
		var shots := 1 if which == "fly_side" else 5
		for i in shots:
			if which == "fly_in":
				foe.foe = town.player
				foe.carry(0)
				foe.fire_round()
			elif which == "fly_out":
				town.gun.fire()
			else:
				town.rounds.fire(foe, Vector3(-30.0, 1.6, 12.0), Vector3(1.0, 0.0, 0.05).normalized(), Vector3(-30.0, 1.6, 12.0), town.gun.Weapons.LIST[3], 0.0, 1, [town.player.get_rid()], {"by": foe, "from": Vector3.ZERO, "hurts": {}})
			for t in (7 if which == "fly_side" else 3):
				await get_tree().physics_frame
		await _frames(1)
		town.rounds.process_mode = Node.PROCESS_MODE_DISABLED
	elif which == "nade_hold":
		town.player.grenades = 2
		town.blasts.scripted = true
		town.blasts.pull()
		await get_tree().create_timer(0.5).timeout
	elif which.begins_with("nade"):
		town.player.invulnerable = true
		town.blasts.toss(Vector3(3.0, 0.4, 24.0), Vector3.ZERO, 0.4 if which == "nade_blast" else 3.0, foe)
		await get_tree().create_timer(0.5 if which == "nade_blast" else 0.6).timeout


## Turns and walks the view around the plaza with vsync off, firing all the while, for each preset and time of day.
func _bench() -> void:
	town.hud.visible = false
	town.player.frozen = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _frames(40)
	print("bench: %s window, 3D drawn at %d%%, display %d Hz" % [get_window().size, town._render_scale() * 100.0, DisplayServer.screen_get_refresh_rate(get_window().current_screen)])
	town.player.invulnerable = true
	for b in town.bots:  # awake and hunting, so the numbers include them
		b.passive = false
	for q in town.presets.size():
		town._set_quality(q)
		for phase: Array in [["day", 0.1], ["dusk", 0.72], ["night", 1.0], ["sky", 0.1]]:  # sky: the drop, from over the island down to the roofs
			town._set_tod(phase[1])
			await _frames(90)
			var times: Array[float] = []
			var t0 := Time.get_ticks_usec()
			var last := t0
			while Time.get_ticks_usec() - t0 < 4000000:
				var a := float(Time.get_ticks_usec() - t0) / 4000000.0 * TAU
				if phase[0] == "sky":
					town.player.place(Vector3(-300.0, 245.0, -30.0).lerp(Vector3(-30.0, 25.0, 10.0), a / TAU), Vector3(10.0, 0.0, 0.0))
				else:
					town.player.place(Vector3(sin(a) * 10.0, 0.1, 6.0 + cos(a) * 8.0), Vector3(sin(a + 1.2) * 60.0, 3.0, cos(a + 1.2) * 60.0))
				if times.size() % 12 == 0 and phase[0] != "sky":  # keep firing, so the numbers include the gun's effects
					town.gun.ammo[town.gun.index] = town.gun.spec["mag"]
					town.gun.fire()
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				times.append((now - last) / 1000.0)
				last = now
			times.sort()
			var total := 0.0
			for t in times:
				total += t
			print("%s %s: avg %d fps, 1%% low %d fps" % [town.presets[q]["name"], phase[0], 1000.0 * times.size() / total, 1000.0 / times[int(times.size() * 0.99)]])
	get_tree().quit()


## Fires the gun in hand and waits for the round to get where it is going. Returns what it hit.
func _shot_lands() -> String:
	town.gun.fire()
	while town.rounds.flying(town.gun) > 0:
		await get_tree().physics_frame
	return town.gun.last_hit


## Whether a built game carries what it plays and says: every sound by name, every language. What is missing would
## be silent, not an error, so nobody would notice.
func _pack_check() -> void:
	var missing: Array[String] = []
	var asked := 0
	var takes := ["bot", "bounce", "click", "mag_in", "mag_out", "rack", "shell", "whiz"]
	var one := ["blast", "blast_far", "bot_far", "heal", "pin", "plate_break", "plate_on"]
	for w: Dictionary in town.gun.Weapons.LIST:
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
	for l: Array in town.menu.LANGUAGES:
		asked += 1
		if not l[0] in ["", "en"] and not l[0] in TranslationServer.get_loaded_locales():
			missing.append("the language " + l[0])
	print("PACK %d sounds and languages asked for, missing %s -> %s" % [asked, missing, "ok" if missing.is_empty() else "FAIL"])


## Fires each gun at a dummy until it drops, then a plate, then reloads, and prints the outcome.
func _selftest() -> void:
	if town.bots.size() != town.BOT_COUNT:  # the round did not start: say so and stop, not hang
		print("SELFTEST FAILED: %d bots at start" % town.bots.size())
		get_tree().quit(1)
		return
	town.player.frozen = true
	await _frames(20)
	var ok := true
	var dummy := town.targets[0]
	# The recorded shots are found and loaded: every gun but the blade, and the bots.
	var taped := 0
	for stream in town.gun._shot_sounds:
		if stream is AudioStreamRandomizer:
			taped += 1
	var bot_taped: bool = BotScript._shot_sound is AudioStreamRandomizer
	var tape_ok: bool = taped == town.gun.Weapons.LIST.size() - 1 and bot_taped
	ok = ok and tape_ok
	print("recorded shots: %d of %d guns, bots %s -> %s" % [taped, town.gun.Weapons.LIST.size(), bot_taped, "ok" if tape_ok else "FAIL"])
	for i in town.gun.Weapons.LIST.size():
		if town.gun.Weapons.LIST[i].has("melee"):
			continue
		town.gun.select(i)
		for head: bool in [false, true]:
			await get_tree().create_timer(3.2).timeout  # long enough for a dropped dummy to stand up
			town.player.place(dummy.position + Vector3(0, 0, 7).rotated(Vector3.UP, dummy.rotation.y), dummy.position + Vector3(0, 1.7 if head else 1.2, 0))
			await _frames(3)
			dummy.health = dummy.max_health
			var kinds: Array[String] = []
			var shots := 0
			while shots < 12 and (kinds.is_empty() or kinds[-1] != "kill"):
				town.gun.spread = 0.0
				kinds.append(await _shot_lands())
				shots += 1
				await get_tree().create_timer(0.5).timeout  # the dummy rocks back when hit; let it stand straight again
			var want := ceili(100.0 / (float(town.gun.spec["damage"]) * int(town.gun.spec.get("pellets", 1)) * (float(town.gun.spec["head"]) if head else 1.0)))
			var good: bool = kinds[-1] == "kill" and shots == want and kinds[0] == ("kill" if want == 1 else "head" if head else "body")
			ok = ok and good
			print("%s %s: %d shots to drop (expected %d), hits %s -> %s" % [town.gun.spec["name"], "head" if head else "body", shots, want, kinds, "ok" if good else "FAIL"])
		var left: int = town.gun.ammo[i]
		town.gun.reload()
		await get_tree().create_timer(float(town.gun.spec["reload"]) + 0.2).timeout
		var full: bool = left < int(town.gun.spec["mag"]) and town.gun.ammo[i] == int(town.gun.spec["mag"])
		ok = ok and full
		print("%s reload: %d -> %d -> %s" % [town.gun.spec["name"], left, town.gun.ammo[i], "ok" if full else "FAIL"])
	var plate := town.targets[6]
	town.player.place(plate.position + Vector3(-12, 0, 0), plate.position + Vector3(0, 1.55, 0))
	await _frames(3)
	town.gun.spread = 0.0
	var plate_kind: String = await _shot_lands()
	ok = ok and plate_kind == "plate"
	print("plate: %s -> %s" % [plate_kind, "ok" if plate_kind == "plate" else "FAIL"])
	town.player.place(town.START, Vector3(town.START.x, 40.0, town.START.z - 1.0))
	await _frames(3)
	var sky_kind: String = await _shot_lands()
	ok = ok and sky_kind == ""
	print("sky: '%s' -> %s" % [sky_kind, "ok" if sky_kind == "" else "FAIL"])
	# Stairs: up one flight inside the white house and back down, on foot.
	town.gun.select(town.gun.Weapons.START)
	town.player.frozen = false
	town.player.place(Vector3(-4.9, 0.1, -33.3), Vector3(-4.9, 1.7, -20.0))
	var hold := InputEventKey.new()
	hold.physical_keycode = KEY_W
	hold.keycode = KEY_W
	hold.pressed = true
	Input.parse_input_event(hold)
	await get_tree().create_timer(1.6).timeout
	var up: float = town.player.position.y
	town.player.yaw += PI
	await get_tree().create_timer(1.6).timeout
	var down: float = town.player.position.y
	var let_go := hold.duplicate()
	let_go.pressed = false
	Input.parse_input_event(let_go)
	await get_tree().create_timer(0.2).timeout
	town.player.frozen = true
	var stairs_ok: bool = absf(up - town.FLOOR_H) < 0.15 and down < 0.3
	ok = ok and stairs_ok
	print("stairs: up to %.2f m (floor at %.1f), back down to %.2f m -> %s" % [up, town.FLOOR_H, down, "ok" if stairs_ok else "FAIL"])
	# Recoil: a held trigger draws the same path every time. The rifle goes right over shots 5 to 8, then left over 11 to 14.
	town.player.place(town.START, Vector3(town.START.x, 40.0, town.START.z - 1.0))
	town.gun.select(0)
	var same := true
	for burst in 2:
		town.gun._burst = 0
		var sides: Array[float] = []
		for shot in 14:
			town.gun.ammo[0] = 30
			var before: float = town.player._kick_goal.y
			town.gun.fire()
			sides.append(town.player._kick_goal.y - before)
		for i in [4, 5, 6, 7]:
			same = same and sides[i] > 0.0
		for i in [10, 11, 12, 13]:
			same = same and sides[i] < 0.0
	town.player._kick_goal = Vector2.ZERO
	# Each gun moves at its own speed: sniper slowest, then rifle, SMG, pistol, and the blade fastest.
	var paces: Array[float] = []
	for g: int in [3, 0, 2, 1, 4]:
		paces.append(town.gun.Weapons.LIST[g]["move"])
	var ordered := true
	for i in paces.size() - 1:
		ordered = ordered and paces[i] < paces[i + 1]
	var feel_ok: bool = same and ordered and paces[4] - paces[0] > 0.2
	ok = ok and feel_ok
	town.gun.select(town.gun.Weapons.START)
	await get_tree().create_timer(0.5).timeout
	print("gun feel: rifle recoil path repeats %s; speeds sniper to blade %s -> %s" % [same, paces, "ok" if feel_ok else "FAIL"])
	# Sprint, tactical sprint, slide: each is faster than the last, the tactical one runs out, the slide ends ducked.
	town.player.place(Vector3(-8.0, 0.1, 40.0), Vector3(40.0, 1.7, 40.0))
	town.player.frozen = false
	town.gun.use_slot(0)
	var keys: Array[InputEventKey] = []
	for code: Key in [KEY_W, KEY_SHIFT]:
		var k := InputEventKey.new()
		k.physical_keycode = code
		k.keycode = code
		k.pressed = true
		Input.parse_input_event(k)
		keys.append(k)
	await get_tree().create_timer(0.8).timeout
	var sprint_speed: float = Vector2(town.player.velocity.x, town.player.velocity.z).length()
	town.player.tac_sprint()
	await get_tree().create_timer(0.8).timeout
	var tac_speed: float = Vector2(town.player.velocity.x, town.player.velocity.z).length()
	await get_tree().create_timer(2.6).timeout
	var tac_spent: bool = not town.player.tac and town.player.tac_left < 0.5
	var slide_from: Vector3 = town.player.position
	var slid: bool = town.player.slide()
	await get_tree().create_timer(0.3).timeout
	var slide_speed: float = Vector2(town.player.velocity.x, town.player.velocity.z).length()
	var slide_eye: float = town.player.eye_y
	for k in keys:
		var up_key := k.duplicate()
		up_key.pressed = false
		Input.parse_input_event(up_key)
	await get_tree().create_timer(0.9).timeout
	var slide_far: float = town.player.position.distance_to(slide_from)
	var move_ok: bool = sprint_speed > 5.0 and tac_speed > sprint_speed * 1.15 and tac_spent and slid and slide_speed > 5.0 and slide_eye < 1.4 and slide_far > 3.5 and town.player.crouching and town.player.sliding <= 0.0
	ok = ok and move_ok
	print("movement: sprint %.1f m/s, tactical %.1f m/s (spent after 3 s: %s), slide %.1f m at %.1f m/s with the eye at %.2f m, ducked after: %s -> %s" % [sprint_speed, tac_speed, tac_spent, slide_far, slide_speed, slide_eye, town.player.crouching, "ok" if move_ok else "FAIL"])
	# Climbing: over a concrete barrier, in through a window, and not through a plain wall.
	town.player.place(Vector3(-2.2, 0.1, 14.5), Vector3(-2.2, 1.0, 0.0))
	var over_barrier: bool = town.player.mantle()
	await get_tree().create_timer(1.0).timeout
	var barrier_z: float = town.player.position.z
	town.player.place(Vector3(-20.6, 0.1, -21.2), Vector3(-20.6, 1.6, -40.0))
	var in_window: bool = town.player.mantle()
	await get_tree().create_timer(1.0).timeout
	var window_z: float = town.player.position.z
	town.player.place(Vector3(-18.6, 0.1, -21.2), Vector3(-18.6, 1.6, -40.0))
	var through_wall: bool = town.player.mantle()
	var climb_ok: bool = over_barrier and barrier_z < 13.2 and in_window and window_z < -22.3 and not through_wall
	ok = ok and climb_ok
	town.player.frozen = true
	print("climbing: barrier %s (ended at z %.1f, barrier at 13.4), window %s (ended at z %.1f, wall at -22), plain wall refused %s -> %s" % [over_barrier, barrier_z, in_window, window_z, not through_wall, "ok" if climb_ok else "FAIL"])
	# Aiming: the view zooms by the gun's own amount and comes back.
	for i in town.gun.Weapons.LIST.size():
		if town.gun.Weapons.LIST[i].has("melee"):
			continue
		town.gun.select(i)
		var wide: float = town.player.cam.fov
		town.gun.force_aim = true
		await get_tree().create_timer(0.5).timeout
		var tight: float = town.player.cam.fov
		var got := tan(deg_to_rad(wide) * 0.5) / tan(deg_to_rad(tight) * 0.5)
		town.gun.force_aim = false
		await get_tree().create_timer(0.5).timeout
		var aim_ok: bool = absf(got - float(town.gun.spec["zoom"])) < 0.01 and is_equal_approx(town.player.cam.fov, wide) and town.gun.aim == 0.0
		ok = ok and aim_ok
		print("%s aim: %.1f° -> %.1f° (%.2fx, set %.2fx) -> %.1f° -> %s" % [town.gun.spec["name"], wide, tight, got, town.gun.spec["zoom"], town.player.cam.fov, "ok" if aim_ok else "FAIL"])
	# Walking: W held for two seconds, then released. Steps must sound and the stop must be quick.
	town.gun.select(0)
	town.player.place(town.START, town.START + Vector3(0, 1.6, -30))
	town.player.frozen = false
	var counts := [0]
	town.player.stepped.connect(func(_fast: bool) -> void: counts[0] += 1)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().create_timer(2.0).timeout
	var moved: float = Vector2(town.player.position.x - town.START.x, town.player.position.z - town.START.z).length()
	var release := key.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().create_timer(0.15).timeout
	var after: float = Vector2(town.player.velocity.x, town.player.velocity.z).length()
	var walk_ok: bool = absf(moved - town.player.JOG * 2.0) < 1.0 and counts[0] >= 4 and counts[0] <= 6 and after < 0.1
	ok = ok and walk_ok
	print("walk: %.1f m in 2 s, %d steps, %.2f m/s 0.15 s after letting go -> %s" % [moved, counts[0], after, "ok" if walk_ok else "FAIL"])
	# Bots: where the shot lands decides the damage.
	town.player.frozen = true
	town.player.invulnerable = true
	var bot := town.bots[0]
	bot.global_position = Vector3(3.0, 0.1, 4.0)
	bot.face(PI)
	for i in 3:
		await get_tree().physics_frame
	town.gun.select(0)
	town.gun.refill()
	for part: Array in [["head", 1.68, 1.8], ["body", 1.2, 1.0], ["limb", 0.45, 0.7]]:
		town.player.place(Vector3(3.0, 0.1, 11.0), bot.global_position + Vector3(0, part[1], 0))
		await _frames(3)
		var before: float = bot.health
		town.gun.spread = 0.0
		var got: String = await _shot_lands()
		var lost: float = before - bot.health
		var part_ok: bool = got == part[0] and absf(lost - 27.0 * float(part[2])) < 0.01
		ok = ok and part_ok
		print("bot %s: '%s', %.1f damage (expected %.1f) -> %s" % [part[0], got, lost, 27.0 * float(part[2]), "ok" if part_ok else "FAIL"])
		await _frames(3)
	town.gun.spread = 0.0
	var last: String = await _shot_lands()
	var dead_ok: bool = last == "kill" and bot.state == "dead" and town._alive == town.BOT_COUNT - 1
	ok = ok and dead_ok
	print("bot down: '%s', state %s, %d left -> %s" % [last, bot.state, town._alive, "ok" if dead_ok else "FAIL"])
	# The blade: lands only up close, and makes no noise a bot can hear.
	var quiet := town.bots[3]
	quiet.global_position = Vector3(-8.0, 0.1, 14.0)
	quiet.face(0.0)
	for i in 3:
		await get_tree().physics_frame
	town.gun.select(town.gun.Weapons.KNIFE)
	var heard := [0]
	var count_shot := func() -> void: heard[0] += 1
	town.gun.fired.connect(count_shot)
	town.player.place(quiet.global_position + Vector3(0, 0, 4.0), quiet.global_position + Vector3(0, 1.2, 0))
	await _frames(3)
	var far: String = town.gun.fire()
	town.player.place(quiet.global_position + Vector3(0, 0, 1.6), quiet.global_position + Vector3(0, 1.2, 0))
	await _frames(3)
	var near: String = town.gun.fire()
	var cut: float = 100.0 - quiet.health
	var again: String = town.gun.fire()
	town.gun.fired.disconnect(count_shot)
	var knife_ok: bool = far == "" and near == "body" and is_equal_approx(cut, 55.0) and again == "kill" and heard[0] == 0
	ok = ok and knife_ok
	print("knife: from 4 m '%s', from 1.6 m '%s' for %.0f, second '%s', heard %d times -> %s" % [far, near, cut, again, heard[0], "ok" if knife_ok else "FAIL"])
	# Rounds take their time and fall: one aimed a round's fall high lands on a bot 28 m off, after as long as its
	# speed says; one fired level at a mark passes under it by that much. And a trunk stops them.
	var flight_ok := true
	var far_one := town.bots[5]
	far_one.global_position = Vector3(3.0, 0.1, 5.0)
	far_one.face(PI)
	for g: int in [3, 1]:
		town.gun.select(g)
		town.gun.ammo[g] = 5
		town.player.kick = Vector2.ZERO
		town.player._kick_goal = Vector2.ZERO
		town.player.place(Vector3(3.0, 0.1, 33.0), Vector3(3.0, 1.3, 5.0))
		for i in 4:
			await get_tree().physics_frame
		var due: float = 28.0 / float(town.gun.spec["v"])
		town.player.pitch += atan(0.5 * town.rounds.FALL * due * due / 28.0)
		await _frames(2)
		town.gun.spread = 0.0
		far_one.health = 100.0
		var t0 := Time.get_ticks_usec()
		var way: String = await _shot_lands()
		var took := (Time.get_ticks_usec() - t0) / 1000000.0
		var on_time: bool = way != "" and took > due * 0.6 and took < due + 0.06
		flight_ok = flight_ok and on_time
		print("flight: %s over 28 m took %.0f ms (its speed says %.0f), hit '%s'" % [town.gun.spec["name"], took * 1000.0, due * 1000.0, way])
	ok = ok and flight_ok
	print("flight -> %s" % ("ok" if flight_ok else "FAIL"))
	far_one.global_position = Vector3(20.0, 0.1, 30.0)
	town.gun.select(0)
	# A bot that sees the player shoots; shot at, it goes behind cover.
	var foe := town.bots[1]
	foe.global_position = Vector3(8.0, 0.1, -4.0)
	foe.face(atan2(5.0, -15.0))
	town.player.place(Vector3(3.0, 0.1, 11.0), foe.global_position + Vector3(0, 1.2, 0))
	town.player.invulnerable = false
	for i in 3:
		await get_tree().physics_frame
	foe.passive = false
	var waited := 0.0
	while foe.shots_fired < 3 and waited < 8.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	var fire_ok: bool = foe.shots_fired >= 3
	ok = ok and fire_ok
	print("bot fires: %d shots %.1f s after seeing the player, player health %d -> %s" % [foe.shots_fired, waited, town.player.health, "ok" if fire_ok else "FAIL"])
	town.player.place(Vector3(3.0, 0.1, 11.0), foe.global_position + Vector3(0, 1.2, 0))
	await _frames(3)
	town.gun.spread = 0.0
	await _shot_lands()
	waited = 0.0
	while not foe.took_cover and waited < 10.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	var eye := town.player.global_position + Vector3(0, 1.62, 0)
	var seen := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foe.global_position + Vector3(0, 0.9, 0), eye, 1 | 16 | 32, [town.player.get_rid(), foe.get_rid()])).is_empty()
	var cover_ok: bool = foe.took_cover and not seen
	ok = ok and cover_ok
	print("bot cover: reached %s in %.1f s at %s, visible from the player %s -> %s" % [foe.took_cover, waited, foe.global_position, seen, "ok" if cover_ok else "FAIL"])
	var before_hurt: float = town.player.health + town.player.armor
	town.player.hurt(8.0, foe.global_position)
	var hurt_ok: bool = is_equal_approx(before_hurt - town.player.health - town.player.armor, 8.0)
	await town._new_round()
	await _frames(3)
	var round_ok: bool = hurt_ok and town.bots.size() == town.BOT_COUNT and town._alive == town.BOT_COUNT and town.player.health == 100.0
	ok = ok and round_ok
	print("new round: %d bots, health %d -> %s" % [town.bots.size(), town.player.health, "ok" if round_ok else "FAIL"])
	# Loot: a round starts with the pistol only; crates give the rest; rounds, armour and medkits are finite.
	town.gun.infinite = false
	var start_ok: bool = town.gun.slots == [town.gun.Weapons.START] and town.gun.reserve[town.gun.Weapons.START] == town.gun.Weapons.START_RESERVE and town.loot.crates.size() > 60
	for c: Dictionary in town.loot.crates:  # two or three guns in every crate, no two alike, and none of them the one in hand
		var held: Array = c["items"].filter(func(it: Array) -> bool: return it[0] == "weapon").map(func(it: Array) -> int: return it[1])
		start_ok = start_ok and held.size() >= 2 and held.size() <= 3 and not held.has(town.gun.Weapons.START)
		for g: int in held:
			start_ok = start_ok and held.count(g) == 1
	town.loot.open(town.loot.crates[0])
	await _frames(3)
	var found: Array = town.loot.drops.filter(func(d: Dictionary) -> bool: return d["kind"] == "weapon")
	var first: int = found[0]["gun"]
	town.loot.take(found[0])
	var take_ok: bool = start_ok and town.gun.slots == [town.gun.Weapons.START, first] and town.gun.index == first
	ok = ok and take_ok
	print("loot start: %d crates, picked up %s, carrying %s -> %s" % [town.loot.crates.size(), town.gun.spec["name"], town.gun.slots, "ok" if take_ok else "FAIL"])
	var third: Dictionary = town.loot.drop("weapon", 3, 5, Vector3(0, 0.06, 40))
	town.loot.take(third)
	var left_behind: Array = town.loot.drops.filter(func(d: Dictionary) -> bool: return d["kind"] == "weapon" and d["gun"] == first)
	var swap_ok: bool = town.gun.slots == [town.gun.Weapons.START, 3] and left_behind.size() == 1
	ok = ok and swap_ok
	print("loot swap: carrying %s, %d left on the ground -> %s" % [town.gun.slots, left_behind.size(), "ok" if swap_ok else "FAIL"])
	town.gun.use_slot(0)
	town.gun.ammo[town.gun.index] = 0
	town.gun.reserve[town.gun.index] = 5
	town.gun.reload()
	await get_tree().create_timer(float(town.gun.spec["reload"]) + 0.2).timeout
	var loaded: int = town.gun.ammo[town.gun.index]
	town.gun.reload()
	var ammo_ok: bool = loaded == 5 and town.gun.reserve[town.gun.index] == 0 and town.gun.reloading <= 0.0
	town.player.place(Vector3(0, 0.1, 44), Vector3(0, 1.6, 60))
	town.loot.drop("ammo", town.gun.index, 24, Vector3(0, 0.06, 44))
	town.loot.drop("plate", 0, 1, Vector3(0.3, 0.06, 44))
	town.loot.drop("medkit", 0, 1, Vector3(-0.3, 0.06, 44))
	await _frames(3)
	ammo_ok = ammo_ok and town.gun.reserve[town.gun.index] == 24
	ok = ok and ammo_ok
	print("loot ammo: reloaded %d of 5 spare, then walked over 24 -> %d spare -> %s" % [loaded, town.gun.reserve[town.gun.index], "ok" if ammo_ok else "FAIL"])
	var carried: int = town.player.plates
	town.player.armor = 0.0
	var plated: bool = town.player.use_plate()
	await get_tree().create_timer(town.player.PLATE_TIME + 0.2).timeout
	var plate_ok: bool = carried == 1 and plated and town.player.armor == 50.0 and town.player.plates == 0
	town.player.invulnerable = false
	town.player.hurt(30.0, Vector3.ZERO)
	var mid := [town.player.armor, town.player.health]
	town.player.hurt(60.0, Vector3.ZERO)
	var armor_ok: bool = plate_ok and mid == [20.0, 100.0] and town.player.armor == 0.0 and town.player.health == 60.0 and town.player.medkits == 1
	var used: bool = town.player.use_medkit()
	await get_tree().create_timer(town.player.HEAL_TIME + 0.2).timeout
	armor_ok = armor_ok and used and town.player.health == 100.0 and town.player.medkits == 0
	ok = ok and armor_ok
	print("loot armour and medkit: after 30 damage %s, after 60 more health 60, after the medkit %d -> %s" % [mid, town.player.health, "ok" if armor_ok else "FAIL"])
	var before_drops: int = town.loot.drops.size()
	town.bots[2].take_hit(999.0, Vector3.FORWARD, false)
	var drop_ok: bool = town.loot.drops.size() > before_drops
	ok = ok and drop_ok
	print("bot drop: %d new items -> %s" % [town.loot.drops.size() - before_drops, "ok" if drop_ok else "FAIL"])
	# Crouching lowers the eye and the body, and V stabs and returns to the gun.
	town.player.place(Vector3(0, 0.1, 44), Vector3(0, 1.6, 60))
	town.player.set_crouch(true)
	await get_tree().create_timer(0.6).timeout
	var low: float = town.player.cam.global_position.y - town.player.global_position.y
	town.player.set_crouch(false)
	await get_tree().create_timer(0.6).timeout
	var high: float = town.player.cam.global_position.y - town.player.global_position.y
	var crouch_ok: bool = absf(low - town.player.CROUCH_EYE) < 0.03 and absf(high - 1.62) < 0.03
	ok = ok and crouch_ok
	print("crouch: eye at %.2f m ducked, %.2f m standing -> %s" % [low, high, "ok" if crouch_ok else "FAIL"])
	town.player.frozen = false
	town.gun.use_slot(0)
	var in_hand: int = town.gun.index
	var swings_before: int = town.gun.swings
	town.gun.quick_melee()
	await get_tree().create_timer(1.2).timeout
	var melee_ok: bool = town.gun.swings == swings_before + 1 and town.gun.index == in_hand
	ok = ok and melee_ok
	print("quick melee: %d swing, back to %s -> %s" % [town.gun.swings - swings_before, town.gun.spec["name"], "ok" if melee_ok else "FAIL"])
	# Modified guns: the parts change its numbers, stay on it when it is left lying, and go with the round.
	town.player.frozen = true
	town.gun.use_slot(1)
	town.loot.take(town.loot.drop("weapon", 0, 45, Vector3(0, 0.06, 40), {"optic": 1, "mag": 3}))
	var fitted_ok: bool = town.gun.index == 0 and town.gun.spec["zoom"] == 4.0 and town.gun.spec["mag"] == 45 and town.gun.ammo[0] == 45
	var spare: int = town.gun.reserve[0]
	town.loot.take(town.loot.drop("weapon", 0, 30, Vector3(0, 0.06, 40)))
	fitted_ok = fitted_ok and town.gun.reserve[0] == spare + 30 and town.gun.spec["mag"] == 45  # a plain one only gives its rounds
	town.loot.take(town.loot.drop("weapon", 0, 30, Vector3(0, 0.06, 40), {"grip": 2}))
	var old: Array = town.loot.drops.filter(func(d: Dictionary) -> bool: return d["kind"] == "weapon" and d["gun"] == 0 and d["parts"] == {"optic": 1, "mag": 3} and d["amount"] == 45)
	fitted_ok = fitted_ok and old.size() == 1 and town.gun.spec["zoom"] == 2.0 and town.gun.spec["mag"] == 30 and town.gun.spec["kick"] < town.gun.Weapons.LIST[0]["kick"]
	var changed := 0
	var all_guns := 0
	for c: Dictionary in town.loot.crates:
		for it: Array in c["items"]:
			if it[0] == "weapon":
				all_guns += 1
				changed += int(not it[3].is_empty())
	fitted_ok = fitted_ok and absf(float(changed) / all_guns - town.loot.MODIFIED) < 0.12
	town.gun.reset_loadout()
	fitted_ok = fitted_ok and town.gun.fitted[0].is_empty()
	ok = ok and fitted_ok
	print("modified guns: taken, kept, swapped and cleared; %d of %d guns in crates are -> %s" % [changed, all_guns, "ok" if fitted_ok else "FAIL"])
	# A bot's magazine: the last round starts a reload, and it is full again after it.
	var loader := town.bots[2]
	for b in town.bots:  # one still standing after the earlier checks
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
	town.player.frozen = false
	var opens_before: int = town.player.chute_opens
	town.player.place(Vector3(-140.0, 220.0, 20.0), Vector3(-140.0, 0.0, 10.0))
	town.player.start_fall()
	var fell := 0.0
	var opened_at := -1.0
	while town.player.drop != "" and fell < 40.0:
		await get_tree().physics_frame
		fell += get_physics_process_delta_time()
		if opened_at < 0.0 and town.player.drop == "chute":
			opened_at = town.player.above
	var fall_ok: bool = town.player.drop == "" and town.player.chute_opens == opens_before + 1 and opened_at > 30.0 and town.player.is_on_floor() and absf(town.player.global_position.y - Island.height(town.player.global_position.x, town.player.global_position.z)) < 1.5
	ok = ok and fall_ok
	print("drop: from 220 m, parachute at %.0f m, down in %.1f s at %s (land there is %.1f m) -> %s" % [opened_at, fell, town.player.global_position, Island.height(town.player.global_position.x, town.player.global_position.z), "ok" if fall_ok else "FAIL"])
	town.player.frozen = true
	# Grenades: deadly in the open, less at the edge, nothing through a wall; bots run from them and throw them.
	await town._new_round()
	town.player.invulnerable = true
	town.player.frozen = true
	town.blasts.scripted = true
	town.player.place(Vector3(3.0, 0.1, 30.0), Vector3(3.0, 1.6, 0.0))
	var stand := [[6, Vector3(3.0, 0.1, 6.0)], [11, Vector3(4.6, 0.1, 4.2)], [7, Vector3(3.0, 0.1, 10.5)], [8, Vector3(-18.6, 0.1, -23.2)]]
	for at: Array in stand:
		town.bots[at[0]].global_position = at[1]
	for i in 4:
		await get_tree().physics_frame
	var told := [0]  # kills the feed was told of
	var tell := func(_head: bool, _metres: float, _by: String) -> void: told[0] += 1
	town.gun.kill_made.connect(tell)
	town.blasts.toss(Vector3(3.0, 0.3, 4.2), Vector3.ZERO, 0.3, town.gun)
	town.blasts.toss(Vector3(-18.6, 0.3, -20.7), Vector3.ZERO, 0.3, town.gun)
	await get_tree().create_timer(0.6).timeout
	town.gun.kill_made.disconnect(tell)
	var blast_ok: bool = town.bots[6].state == "dead" and town.bots[11].state == "dead" and told[0] == 2 and town.bots[7].health > 5.0 and town.bots[7].health < 95.0 and town.bots[8].health == 100.0 and town.gun.stats["hits"] == 0
	print("blast: at 1.8 m %s, at 6.3 m %.0f health left, behind a wall %.0f, %d kills told of" % [town.bots[6].state, town.bots[7].health, town.bots[8].health, told[0]])
	town.bots[7].global_position = Vector3(30.0, 0.1, 30.0)
	var had: int = town.player.grenades
	var pulled: bool = town.blasts.pull()
	await get_tree().create_timer(0.4).timeout
	town.blasts.throw_it()
	await get_tree().create_timer(2.0).timeout
	var flew: float = town.blasts.live[0]["at"].distance_to(town.player.global_position) if town.blasts.live.size() == 1 else 0.0
	await get_tree().create_timer(1.5).timeout
	var throw_ok: bool = pulled and had == 1 and town.player.grenades == 0 and flew > 12.0 and flew < 40.0 and town.blasts.live.is_empty() and not town.player.throwing and not town.blasts.pull()
	print("throw: went %.1f m, %d left, went off %s" % [flew, town.player.grenades, town.blasts.live.is_empty()])
	var skill: Dictionary = BotScript.SKILL
	BotScript.SKILL = skill.duplicate()
	BotScript.SKILL["wary"] = 1.0
	var wary := town.bots[9]
	wary.global_position = Vector3(3.0, 0.1, 4.0)
	wary.passive = false
	for i in 4:
		await get_tree().physics_frame
	town.blasts.toss(Vector3(4.2, 1.0, 5.0), Vector3.ZERO, 3.0, town.gun)
	await get_tree().create_timer(2.6).timeout
	var ran: float = wary.global_position.distance_to(Vector3(4.2, 0.1, 5.0))
	await get_tree().create_timer(0.7).timeout
	var wary_ok: bool = wary.fled == 1 and ran > 5.5 and wary.state != "dead"
	print("bot and grenade: ran to %.1f m from it, %.0f health after" % [ran, wary.health])
	wary.passive = true
	var thrower := town.bots[10]
	thrower.global_position = Vector3(3.0, 0.1, 4.0)
	thrower.grenades = 1
	thrower._toss_wait = 0.0
	thrower.foe = town.player
	for i in 4:
		await get_tree().physics_frame
	var target := Vector3(3.0, 0.1, 22.0)
	var can: bool = thrower._throw_at(target)
	thrower.passive = false
	await get_tree().create_timer(2.6).timeout
	thrower.passive = true
	var missed: float = town.blasts.live[0]["at"].distance_to(target) if town.blasts.live.size() == 1 else INF
	var lob_ok: bool = can and thrower.thrown == 1 and missed < 7.5
	print("bot throw: %s, came down %.1f m from the mark 18 m off" % [can, missed])
	BotScript.SKILL = skill
	town.blasts.clear()
	town.blasts.scripted = false
	var grenades_ok: bool = blast_ok and throw_ok and wary_ok and lob_ok
	ok = ok and grenades_ok
	print("grenades: blast %s, throw %s, bot runs %s, bot throws %s -> %s" % [blast_ok, throw_ok, wary_ok, lob_ok, "ok" if grenades_ok else "FAIL"])
	# Bots find their way: from the plaza, through a door, up a stair, to the first floor.
	await town._new_round()
	town.player.invulnerable = true
	var walker := town.bots[0]
	walker.global_position = Vector3(2.0, 0.1, -12.0)
	walker.face(0.0)
	for i in 3:
		await get_tree().physics_frame
	var upstairs := Vector3(6.0, town.FLOOR_H, -30.0)
	walker.go_to(upstairs)
	waited = 0.0
	while walker.global_position.distance_to(upstairs) > 1.5 and waited < 25.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	var route_ok: bool = walker.global_position.distance_to(upstairs) <= 1.5
	ok = ok and route_ok
	print("bot route: plaza to the first floor in %.1f s, ended at %s -> %s" % [waited, walker.global_position, "ok" if route_ok else "FAIL"])
	# Sound: the bot made footfalls on the way, and hears the player's movement by how loud it is.
	var listener := town.bots[1]
	listener.global_position = Vector3(20.0, 0.1, 20.0)
	for i in 3:
		await get_tree().physics_frame
	town.player.place(Vector3(20.0, 0.1, 32.0), listener.global_position)  # 12 m away
	listener.passive = false
	listener.state = "patrol"
	var before: int = listener.heard
	town._on_player_noise(0.0)  # ducked
	town._on_player_noise(town.player.NOISE_JOG)
	var jog_unheard: bool = listener.heard == before
	town._on_player_noise(town.player.NOISE_SPRINT)
	var sprint_heard: bool = listener.heard == before + 1
	listener.passive = true
	listener.state = "patrol"
	var sound_ok: bool = walker.steps > 8 and jog_unheard and sprint_heard
	ok = ok and sound_ok
	print("sound: bot made %d footfalls on its way up; at 12 m a jog heard %s, a sprint heard %s -> %s" % [walker.steps, not jog_unheard, sprint_heard, "ok" if sound_ok else "FAIL"])
	var stroller := town.bots[2]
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
	var runner := town.bots[1]
	runner.global_position = Vector3(-30.0, 0.1, 20.0)
	runner.face(0.0)
	for i in 3:
		await get_tree().physics_frame
	town.zone.start()
	town.zone.centre = Vector2(10.0, 0.0)
	town.zone.radius = 20.0
	town.zone.next_centre = Vector2(10.0, 0.0)
	town.zone.next_radius = 12.0
	town.zone.running = false  # hold it still for the test; the bot only reads it
	runner.zone = town.zone
	town.zone.set("running", true)
	town.zone.set_process(false)
	runner.passive = false
	var from_far: float = Vector2(runner.global_position.x, runner.global_position.z).distance_to(town.zone.centre)
	await get_tree().create_timer(6.0).timeout
	var now_far: float = Vector2(runner.global_position.x, runner.global_position.z).distance_to(town.zone.centre)
	runner.passive = true
	town.zone.set_process(true)
	var flee_ok: bool = now_far < from_far - 12.0
	ok = ok and flee_ok
	print("bot and circle: from %.0f m out to %.0f m from the centre in 6 s (circle radius 20) -> %s" % [from_far, now_far, "ok" if flee_ok else "FAIL"])
	# The circle: every next circle lies inside the last, it ends at nothing, and being outside costs health.
	town.zone.start()
	var inside_ok := true
	var last_radius: float = town.zone.radius
	var stages_seen := 0
	var seen_stage := -1
	while town.zone.running:
		if town.zone.stage != seen_stage:
			seen_stage = town.zone.stage
			stages_seen += 1
			inside_ok = inside_ok and town.zone.centre.distance_to(town.zone.next_centre) + town.zone.next_radius <= town.zone.radius + 0.01
		town.zone.advance(0.25)
		inside_ok = inside_ok and town.zone.radius <= last_radius + 0.001
		last_radius = town.zone.radius
	town.player.revive()
	town.player.invulnerable = false
	town.player.frozen = true
	var hp: float = town.player.health
	var far_bot: float = town.bots[4].health
	town._run_match(1.0)
	var zone_ok: bool = inside_ok and stages_seen == town.zone.STAGES.size() and town.zone.radius < 0.01 and absf(town.zone.elapsed - town.zone.total()) < 1.0 and town.player.health < hp and town.bots[4].health < far_bot
	ok = ok and zone_ok
	print("zone: %d stages over %.0f s, ends at radius %.1f, a second outside costs the player %.0f and a bot %.0f -> %s" % [stages_seen, town.zone.elapsed, town.zone.radius, hp - town.player.health, far_bot - town.bots[4].health, "ok" if zone_ok else "FAIL"])
	# Settings: a change reaches the game, is saved, and is read back by a fresh menu.
	town.menu.set_value("fov", 75.0)
	town.menu.set_value("sens", 2.0)
	town.menu.set_value("quality", 2)
	var fresh := CanvasLayer.new()
	fresh.set_script(MenuScript)
	fresh.path = town.menu.path
	town.add_child(fresh)
	fresh.load_settings()
	var settings_ok: bool = is_equal_approx(town.player.fov, 75.0) and is_equal_approx(town.player.sens, town.player.BASE_SENS * 2.0) and town.quality == 2 and is_equal_approx(fresh.values["fov"], 75.0) and fresh.values["quality"] == 2
	fresh.queue_free()
	town.menu.set_value("fov", 60.0)
	town.menu.set_value("sens", 1.0)
	town.menu.set_value("quality", 1)
	ok = ok and settings_ok
	print("settings: view angle 75, sensitivity x2, quality 2 reach the game and are read back from the file -> %s" % ("ok" if settings_ok else "FAIL"))
	# Menus: title, a match, pause and back, the result after a win.
	town._scripted = false
	await town._to_title()
	var title_ok: bool = town.mode == "title" and town.menu.screen == "title" and not town.zone.running and town._title_cam.current
	await town._start_match()
	var play_ok: bool = town.mode == "play" and town.menu.screen == "" and town.zone.running and town.player.cam.current and not town.player.frozen
	town._pause()
	var pause_ok: bool = town.mode == "pause" and get_tree().paused and town.menu.screen == "pause"
	town._resume()
	pause_ok = pause_ok and town.mode == "play" and not get_tree().paused and town.menu.screen == ""
	for b in town.bots.duplicate():
		b.burn(1000.0)
	await get_tree().create_timer(2.4).timeout
	var result_ok: bool = town.mode == "over" and town.menu.screen == "result" and town.menu._result["won"] and town.menu._result["place"] == 1
	town._scripted = true
	town.menu.close()
	var menus_ok := title_ok and play_ok and pause_ok and result_ok
	ok = ok and menus_ok
	print("menus: title %s, match %s, pause and back %s, result %s -> %s" % [title_ok, play_ok, pause_ok, result_ok, "ok" if menus_ok else "FAIL"])
	print("SELFTEST %s" % ("PASSED" if ok else "FAILED"))
	get_tree().quit(0 if ok else 1)
