extends Node3D
## Loot: crates that open, and the things lying on the ground. Guns are picked up with F;
## ammo, armour plates, medkits and grenades are taken by walking over them.

signal took(text: String)

const Kit := preload("res://src/world/mesh_kit.gd")
const GunModel := preload("res://src/guns/gun_model.gd")
const Sfx := preload("res://src/sfx.gd")
const Weapons := preload("res://src/guns/weapons.gd")
const Keys := preload("res://src/ui/keys.gd")
const Blasts := preload("res://src/guns/blasts.gd")
const REACH := 2.8  # metres from which a crate or a gun can be used
const GRAB := 1.4  # metres from which supplies are taken by walking over them
const COLORS := {"weapon": Color(1.0, 0.55, 0.15), "ammo": Color(1.0, 0.85, 0.3), "plate": Color(0.3, 0.6, 1.0), "medkit": Color(0.35, 0.9, 0.45), "grenade": Color(1.0, 0.3, 0.2), "modified": Color(0.85, 0.45, 1.0)}

var player: CharacterBody3D
var gun: Node3D
var crates: Array[Dictionary] = []  # {node, lid, glow, items, open}
var drops: Array[Dictionary] = []  # {node, kind, gun, amount}
var prompt := ""  # what the use key would do right now; the HUD shows it
var detail := ""  # and what the gun it would pick up was modified with

var _focus: Dictionary = {}
var _mat: StandardMaterial3D
var _glow: StandardMaterial3D
var _beam: StandardMaterial3D
var _sounds := {}
var _spin := 0.0


func setup(p_player: CharacterBody3D, p_gun: Node3D) -> void:
	player = p_player
	gun = p_gun
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 0.9
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color(2.2, 1.9, 0.6)
	_beam = StandardMaterial3D.new()
	_beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam.vertex_color_use_as_albedo = true
	_beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	for s: Array in [["take", Sfx.tones([1320.0, 1980.0], 0.09, 40.0, 0.2), -9.0], ["gun", Sfx.tones([660.0, 990.0], 0.14, 26.0, 0.7), -7.0], ["open", Sfx.thud(0.16, 120.0), -5.0]]:
		var p := AudioStreamPlayer.new()
		p.stream = s[1]
		p.volume_db = s[2]
		p.max_polyphony = 3
		add_child(p)
		_sounds[s[0]] = p


func clear() -> void:
	for c in crates:
		c["node"].queue_free()
	for d in drops:
		d["node"].queue_free()
	crates.clear()
	drops.clear()
	_focus = {}
	prompt = ""


const THIRD_GUN := 0.35  # the share of crates that hold three guns; the rest hold two
const MODIFIED := 0.4  # the share of guns in crates that come modified


## Fills one round's crates. Each holds two or three different guns, with rounds for the first. The
## first crates between them hold every gun the player does not start with, the nearest never the sniper first.
func stock(spots: Array[Vector3]) -> void:
	var guns: Array[int] = []
	for i in Weapons.LIST.size():
		if i != Weapons.START and not Weapons.LIST[i].get("scope", false) and not Weapons.LIST[i].has("melee"):
			guns.append(i)
	guns.shuffle()
	for i in Weapons.LIST.size():
		if Weapons.LIST[i].get("scope", false):
			guns.append(i)
	for i in spots.size():
		var held: Array[int] = [guns[i] if i < guns.size() else _crate_gun()]
		var want := 3 if randf() < THIRD_GUN else 2
		while held.size() < want:
			var g := _crate_gun()
			if not held.has(g):
				held.append(g)
		var items: Array = []
		for g in held:
			var parts := Weapons.any_parts(g) if randf() < MODIFIED else {}
			items.append(["weapon", g, Weapons.tuned(g, parts)["mag"], parts])
		items.append(["ammo", held[0], int(Weapons.LIST[held[0]]["mag"]) * 2])
		for n in (1 if i < guns.size() else 2):
			items.append(_supply())
		add_crate(spots[i], randf() * TAU, items)


func _any_gun() -> int:
	var g := randi() % Weapons.LIST.size()
	while Weapons.LIST[g].has("melee"):
		g = randi() % Weapons.LIST.size()
	return g


## A gun worth opening a crate for: not the one every match starts with.
func _crate_gun() -> int:
	var g := _any_gun()
	while g == Weapons.START:
		g = _any_gun()
	return g


func _supply() -> Array:
	var r := randf()
	if r < 0.38:
		var g := _any_gun()
		return ["ammo", g, int(Weapons.LIST[g]["mag"]) * 2]
	return ["plate", 0, 1] if r < 0.66 else ["grenade", 0, 1] if r < 0.85 else ["medkit", 0, 1]


func add_crate(pos: Vector3, yaw: float, items: Array) -> void:
	var node := StaticBody3D.new()
	node.collision_layer = 16  # the player and shots meet a crate; bots and their walking mesh do not
	node.position = pos
	node.rotation.y = yaw
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.5, 0.72, 0.95)
	col.shape = shape
	col.position.y = 0.36
	node.add_child(col)
	node.add_child(_mesh("crate", _mat))
	var lid := Node3D.new()  # hinged along the back edge
	lid.position = Vector3(0, 0.72, -0.5)
	lid.add_child(_mesh("lid", _mat))
	node.add_child(lid)
	var glow := _mesh("glow", _glow)
	node.add_child(glow)
	add_child(node)
	crates.append({"node": node, "lid": lid, "glow": glow, "items": items, "open": false})


func open(crate: Dictionary, by_player := true) -> void:
	if crate["open"]:
		return
	crate["open"] = true
	crate["glow"].visible = false
	if by_player or crate["node"].global_position.distance_to(player.global_position) < 15.0:
		(_sounds["open"] as AudioStreamPlayer).play()
	var node: Node3D = crate["node"]
	var items: Array = crate["items"]
	var guns := items.filter(func(it: Array) -> bool: return it[0] == "weapon")
	var rest := items.filter(func(it: Array) -> bool: return it[0] != "weapon")
	var wants: Array = []
	for row: Array in [[guns, 0.9, 1.15], [rest, 0.75, 1.9]]:  # the guns in front of the crate, the rest a step beyond
		for i in row[0].size():
			wants.append([row[0][i], node.global_transform * Vector3((i - (row[0].size() - 1) * 0.5) * float(row[1]), 0, row[2])])
	scatter(wants, node.global_position)


## Puts things on the ground round `from`, each [[kind, gun, amount, and what a gun was modified with], the place it would like]. A place in
## a wall, behind one or in the air is no good: it takes the nearest free one instead, so that
## everything can be picked up.
func scatter(wants: Array, from: Vector3) -> void:
	var taken: Array[Vector3] = []
	for w: Array in wants:
		var at := _free_place(w[1], from, taken)
		taken.append(at)
		drop(w[0][0], w[0][1], w[0][2], at, w[0][3] if w[0].size() > 3 else {})


func _free_place(want: Vector3, from: Vector3, taken: Array[Vector3]) -> Vector3:
	var places: Array[Vector3] = []
	for ring: float in [0.0, 0.7, 1.15, 1.5, 1.9, 2.3]:
		for i in (1 if ring == 0.0 else 12):
			places.append(from + Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0)) * ring)
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(want) < b.distance_squared_to(want))
	places.push_front(want)
	var space := get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.28
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1 | 16 | 32
	q.exclude = [player.get_rid()]
	for p in places:
		if taken.any(func(t: Vector3) -> bool: return Vector2(t.x - p.x, t.z - p.z).length() < 0.6):
			continue
		var down := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p - Vector3(0, 1.2, 0), 1, [player.get_rid()])
		var ground := space.intersect_ray(down)
		if ground.is_empty() or ground["normal"].y < 0.6:
			continue
		var at: Vector3 = ground["position"]
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.45, 0))
		if not space.intersect_shape(q, 1).is_empty():
			continue
		var over := from + Vector3(0, 1.0, 0)  # over the crate itself, but not through a wall
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(over, at + Vector3(0, 0.6, 0), 1, [player.get_rid()])).is_empty():
			return at
	return from + Vector3(0, 0.6 if taken.is_empty() else 0.9, 0)  # nowhere at all: on top


## The nearest closed crate to `p` within `reach` metres on the same floor, or an empty one.
func closed_near(p: Vector3, reach: float) -> Dictionary:
	var best := {}
	for c in crates:
		var d: float = (c["node"] as Node3D).position.distance_to(p)
		if not c["open"] and d < reach and absf(c["node"].position.y - p.y) < 1.5:
			best = c
			reach = d
	return best


## A bot opens a crate. It takes one plate, one medkit, one grenade, and a gun if `wants_gun`; the rest is left
## lying there. Returns what it took.
func bot_open(crate: Dictionary, wants_gun: bool) -> Array:
	var took_them: Array = []
	for kind: String in (["plate", "medkit", "grenade", "weapon"] if wants_gun else ["plate", "medkit", "grenade"]):
		for it: Array in crate["items"]:
			if it[0] == kind:
				took_them.append(it)
				crate["items"].erase(it)
				break
	open(crate, false)
	return took_them


func drop(kind: String, gun_i: int, amount: int, at: Vector3, parts := {}) -> Dictionary:
	var node := Node3D.new()
	var mi := _mesh(kind, _mat)
	if kind == "weapon":  # the very gun that will be in the hand, a little larger so that it can be told from afar
		mi.mesh = GunModel.whole(Weapons.LIST[gun_i]["shape"], parts.values().map(func(p: int) -> String: return Weapons.PARTS[p]["look"]))
		mi.scale = Vector3.ONE * (1.7 if Weapons.LIST[gun_i]["shape"] == "pistol" else 1.25)
	elif kind == "grenade":
		mi.mesh = Blasts.shape()
		mi.scale = Vector3.ONE * 2.6
	mi.position.y = 0.45
	node.add_child(mi)
	node.add_child(_mesh("beam_" + ("modified" if not parts.is_empty() else kind), _beam))  # a faint column of light, so loot can be spotted from across the plaza
	node.position = Vector3(at.x, at.y, at.z)
	add_child(node)
	var d := {"node": node, "spin": mi, "kind": kind, "gun": gun_i, "amount": amount, "parts": parts}
	drops.append(d)
	return d


## Picks up a gun from the ground. If both hands are full, the gun in hand is left in its place.
func take(d: Dictionary) -> void:
	var at: Vector3 = d["node"].global_position
	var swapped: Array = gun.give_weapon(d["gun"], d["amount"], d["parts"])
	(_sounds["gun"] as AudioStreamPlayer).play()
	took.emit(Weapons.title(d["gun"], d["parts"]) + ("   " + Weapons.listed(d["parts"]) if not d["parts"].is_empty() else ""))
	_remove(d)
	if not swapped.is_empty():
		drop("weapon", swapped[0], swapped[1], at, swapped[2])


func _remove(d: Dictionary) -> void:
	d["node"].queue_free()
	drops.erase(d)


static var _made := {}  # each mesh is built once and shared by everything that looks the same


func _mesh(name: String, mat: Material) -> MeshInstance3D:
	if name != "weapon" and name != "grenade" and not _made.has(name):
		var k := Kit.new()
		_shape(name, k)
		_made[name] = k.commit({"solid": null})
	var mi := MeshInstance3D.new()
	mi.mesh = _made.get(name)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _shape(name: String, k: Kit) -> void:
	var olive := Color("6f7a3a")
	var steel := Color("4a5257")
	var gold := Color("e0b53a")
	match name:
		"crate":
			k.box(Vector3(0, 0.37, 0), Vector3(1.44, 0.7, 0.89), olive)
			for y: float in [0.04, 0.68]:  # a frame round the foot and the rim
				for z: float in [-0.45, 0.45]:
					k.box(Vector3(0, y, z), Vector3(1.5, 0.08, 0.05), olive.darkened(0.25))
				for x: float in [-0.725, 0.725]:
					k.box(Vector3(x, y, 0), Vector3(0.05, 0.08, 0.95), olive.darkened(0.25))
			for x: float in [-0.71, 0.71]:
				for z: float in [-0.435, 0.435]:
					k.box(Vector3(x, 0.36, z), Vector3(0.08, 0.72, 0.08), steel)
				var out := signf(x)
				for z: float in [-0.13, 0.13]:  # a rope handle at each end
					k.box(Vector3(x + out * 0.03, 0.42, z), Vector3(0.05, 0.05, 0.04), steel)
				k.tube(Vector3(x + out * 0.05, 0.4, -0.13), Vector3(x + out * 0.065, 0.36, 0.0), 0.016, 0.016, 5, Color("c9ad78"))
				k.tube(Vector3(x + out * 0.065, 0.36, 0.0), Vector3(x + out * 0.05, 0.4, 0.13), 0.016, 0.016, 5, Color("c9ad78"))
			for s: float in [-0.42, 0.42]:
				for z: float in [-0.455, 0.455]:
					k.box(Vector3(s, 0.36, z), Vector3(0.14, 0.72, 0.03), gold)
				k.box(Vector3(s, 0.66, 0.475), Vector3(0.09, 0.11, 0.03), steel)  # latches
			for i in 3:  # a mark sprayed on the front
				k.box(Vector3(-0.2 + i * 0.075, 0.2, 0.447), Vector3(0.045, 0.1, 0.006), Color("ece4cc"))
			k.box(Vector3(0, 0.722, 0), Vector3(1.32, 0.008, 0.8), Color("20241a"))  # dark inside, once it is open
			for i in 7:  # straw on top of whatever was in it
				k.xf = Transform3D(Basis(Vector3.UP, i * 1.3), Vector3(-0.5 + i * 0.165, 0.73, 0.12 * sin(i * 2.1)))
				k.box(Vector3.ZERO, Vector3(0.24, 0.012, 0.05), Color("b89d5c").darkened(0.1 * (i % 3)))
			k.xf = Transform3D.IDENTITY
		"lid":
			k.box(Vector3(0, 0.05, 0.5), Vector3(1.52, 0.1, 0.97), olive.darkened(0.12))
			k.box(Vector3(0, 0.108, 0.5), Vector3(1.3, 0.03, 0.75), olive.darkened(0.02))
			k.box(Vector3(0, -0.003, 0.5), Vector3(1.36, 0.008, 0.83), Color("3a4022"))
			for s: float in [-0.42, 0.42]:
				k.box(Vector3(s, 0.066, 0.5), Vector3(0.14, 0.13, 0.99), gold)
				k.tube(Vector3(s - 0.09, 0.0, 0.0), Vector3(s + 0.09, 0.0, 0.0), 0.026, 0.026, 6, steel)  # hinges
			for x: float in [-0.71, 0.71]:
				for z: float in [0.05, 0.95]:
					k.box(Vector3(x, 0.055, z), Vector3(0.12, 0.12, 0.1), steel)
		"glow":
			k.box(Vector3(0, 0.5, 0.465), Vector3(0.24, 0.22, 0.05), Color("8f8f8f"))
			k.box(Vector3(0, 0.5, 0.475), Vector3(0.18, 0.16, 0.06), Color.WHITE)
		"ammo":
			k.box(Vector3(0, -0.02, 0), Vector3(0.3, 0.17, 0.17), Color("5c6630"))
			k.box(Vector3(0, 0.062, 0), Vector3(0.315, 0.02, 0.185), Color("444c24"))
			k.box(Vector3(0, -0.02, 0.0), Vector3(0.12, 0.09, 0.176), gold)
			for x in 6:  # a row of rounds standing in it
				for z: float in [-0.04, 0.04]:
					var at := Vector3(-0.115 + x * 0.046, 0.07, z)
					k.tube(at, at + Vector3(0, 0.065, 0), 0.016, 0.016, 6, Color("d9a531"))
					k.tube(at + Vector3(0, 0.065, 0), at + Vector3(0, 0.1, 0), 0.014, 0.002, 6, Color("b5653a"))
		"plate":
			var blue := Color("3f6fa8")
			k.frustum(Vector3(0, -0.22, 0), Vector2(0.24, 0.05), Vector2(0.36, 0.06), 0.12, blue)
			k.box(Vector3(0, 0.0, 0), Vector3(0.36, 0.2, 0.06), blue)
			k.frustum(Vector3(0, 0.1, 0), Vector2(0.36, 0.06), Vector2(0.24, 0.05), 0.12, blue)
			for z: float in [-0.035, 0.035]:
				k.box(Vector3(0, 0.01, z), Vector3(0.24, 0.26, 0.014), Color("a9cbe6"))
				k.box(Vector3(0, 0.01, z * 1.2), Vector3(0.06, 0.18, 0.012), blue.darkened(0.2))
				k.box(Vector3(0, 0.045, z * 1.2), Vector3(0.16, 0.055, 0.012), blue.darkened(0.2))
		"medkit":
			var white := Color("f6efe4")
			var red := Color("d9534a")
			k.prism(Vector3(0, -0.01, 0), Vector3(0.36, 0.25, 0.15), 0.035, white)
			k.box(Vector3(0, 0.045, 0), Vector3(0.368, 0.014, 0.156), red.darkened(0.1))
			for x: float in [-0.06, 0.06]:
				k.box(Vector3(x, 0.135, 0), Vector3(0.02, 0.05, 0.03), red.darkened(0.25))
			k.box(Vector3(0, 0.165, 0), Vector3(0.14, 0.022, 0.035), red.darkened(0.25))
			for z: float in [-0.078, 0.078]:
				k.box(Vector3(0, -0.02, z), Vector3(0.16, 0.05, 0.01), red)
				k.box(Vector3(0, -0.02, z), Vector3(0.05, 0.16, 0.01), red)
		_:  # "beam_" and the kind
			k.box(Vector3(0, 1.0, 0), Vector3(0.03, 1.7, 0.03), COLORS[name.trim_prefix("beam_")] * 0.5)


func _process(dt: float) -> void:
	_spin += dt
	for c in crates:
		var lid: Node3D = c["lid"]
		lid.rotation.x = move_toward(lid.rotation.x, -1.9 if c["open"] else 0.0, dt * 7.0)
	var here := player.global_position
	var cam: Camera3D = player.cam
	var ahead := -cam.global_basis.z
	var best := REACH
	_focus = {}
	prompt = ""
	detail = ""
	for d in drops.duplicate():
		var node: Node3D = d["node"]
		(d["spin"] as Node3D).rotation.y = _spin * 1.6
		(d["spin"] as Node3D).position.y = 0.45 + sin(_spin * 2.2 + node.position.x) * 0.05
		var gap := Vector2(node.position.x - here.x, node.position.z - here.z).length()
		if d["kind"] == "weapon":
			if gap < best and ahead.dot((node.position + Vector3(0, 0.45, 0) - cam.global_position).normalized()) > 0.5:
				best = gap
				_focus = d
				prompt = tr("Pick up %s") % Weapons.title(d["gun"], d["parts"])
				detail = Weapons.listed(d["parts"])
		elif gap < GRAB and player.health > 0.0:
			_grab(d)
	for c in crates:
		var node: Node3D = c["node"]
		var gap := Vector2(node.position.x - here.x, node.position.z - here.z).length()
		if not c["open"] and gap < best and ahead.dot((node.position + Vector3(0, 0.4, 0) - cam.global_position).normalized()) > 0.5:
			best = gap
			_focus = c
			prompt = tr("Open crate")
			detail = ""


## Supplies taken by walking over them. What cannot be carried stays on the ground.
func _grab(d: Dictionary) -> void:
	match d["kind"]:
		"ammo":
			gun.add_ammo(d["gun"], d["amount"])
			took.emit(tr("%s ammo +%d") % [tr(Weapons.LIST[d["gun"]]["name"]), d["amount"]])
		"plate":
			if player.plates >= player.PLATES_MAX:
				return
			player.plates += 1
			took.emit(tr("Plate +1"))
		"medkit":
			if player.medkits >= player.MEDKITS_MAX:
				return
			player.medkits += 1
			took.emit(tr("Medkit +1"))
		"grenade":
			if player.grenades >= player.GRENADES_MAX:
				return
			player.grenades += 1
			took.emit(tr("Grenade +1"))
	(_sounds["take"] as AudioStreamPlayer).play()
	_remove(d)


func _unhandled_input(e: InputEvent) -> void:
	if Keys.hit(e, "use") and not _focus.is_empty() and not player.frozen:
		if _focus.has("items"):
			open(_focus)
		else:
			take(_focus)
