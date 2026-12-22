extends RefCounted
## The whole island around the town, from `concept/map/m1_island.png`: its land, its coast, its
## roads and the nine other areas as plain shapes in their places. The town at the east end is the
## only finished area; the rest is here to be seen from the air and on the map, and walked over.
##
## North is -z, east is +x, as in the town. Heights are metres above the town's ground.

const Kit := preload("res://src/world/mesh_kit.gd")

const CENTRE := Vector2(-360.0, -20.0)
const HALF := Vector2(470.0, 285.0)  # the island's half-width and half-depth before the coast wobbles
const TOWN := Rect2(-84.0, -96.0, 144.0, 160.0)  # the built town: flat, on its own paving
const PAVED := Rect2(-180.0, -190.0, 240.0, 320.0)  # the slab the town was first built on; the land covers what the town leaves
const CELL := 6.0
const X0 := -876.0
const Z0 := -344.0
const NX := 172  # cells across: to x = 156
const NZ := 108  # cells down: to z = 304
const LAYER := 8  # the terrain's collision layer: the player walks on it, bots and the navmesh ignore it

## name: what the map calls it. at: its middle. rise / reach: a hill of that height fading out over
## that many metres. flat / level: ground levelled to that height within that radius, going back to
## the land around it over `ease` times the radius (1.5 when not said): the quarry needs longer, or its
## sides are too steep for a bot to walk.
const AREAS := [
	{"name": "Town", "at": Vector2(0.0, -4.0)},
	{"name": "Fort", "at": Vector2(-380.0, -20.0), "rise": 30.0, "reach": 200.0, "flat": 62.0, "level": 31.0},
	{"name": "Harbour", "at": Vector2(-300.0, -240.0), "flat": 80.0, "level": 1.6},
	{"name": "Quarry", "at": Vector2(-520.0, -140.0), "rise": 13.0, "reach": 135.0, "flat": 52.0, "level": 3.0, "ease": 2.3},
	{"name": "Hill Village", "at": Vector2(-650.0, -160.0), "rise": 18.0, "reach": 150.0, "flat": 58.0, "level": 17.0},
	{"name": "Airstrip", "at": Vector2(-690.0, 30.0), "flat": 115.0, "level": 5.0},
	{"name": "Farm", "at": Vector2(-590.0, 165.0), "flat": 100.0, "level": 4.0},
	{"name": "Resort", "at": Vector2(-330.0, 200.0), "flat": 85.0, "level": 2.6},
	{"name": "Palm Grove", "at": Vector2(-150.0, 150.0)},
	{"name": "Lighthouse", "at": Vector2(215.0, -150.0)},
]

## The roads, as points to walk between. The map draws the same lines.
const ROADS := [
	[Vector2(-84, -20), Vector2(-180, -45), Vector2(-260, -90), Vector2(-290, -150), Vector2(-300, -205)],
	[Vector2(-300, -205), Vector2(-400, -190), Vector2(-470, -215), Vector2(-560, -205), Vector2(-620, -160)],
	[Vector2(-620, -160), Vector2(-655, -90), Vector2(-640, -20), Vector2(-610, 60), Vector2(-590, 120)],
	[Vector2(-590, 120), Vector2(-500, 150), Vector2(-420, 150), Vector2(-340, 160)],
	[Vector2(-340, 160), Vector2(-250, 110), Vector2(-200, 70), Vector2(-140, 45), Vector2(-84, 30)],
	[Vector2(-260, -90), Vector2(-305, -85), Vector2(-345, -70), Vector2(-372, -42)],
	[Vector2(-470, -215), Vector2(-500, -175), Vector2(-512, -150)],
]

const SAND := Color("ecd9a8")
const GRASS := Color("8fb85f")
const GRASS_DARK := Color("6f9d4f")
const ROCK := Color("9a9483")
const STONE := Color("cfc6ad")
const ROAD := Color("d9c79c")
const FIELDS := [Color("d9b84a"), Color("7fae4f"), Color("4f8a3e"), Color("c9a53e")]


## How far inland a point is, in metres; negative out at sea.
static func shore(x: float, z: float) -> float:
	var p := (Vector2(x, z) - CENTRE) / HALF
	var ang := atan2(p.y, p.x)
	var d := p.length() / (1.0 + 0.07 * sin(ang * 5.0 + 1.0) + 0.04 * sin(ang * 9.0 + 2.5) + 0.025 * sin(ang * 17.0))
	return maxf((1.0 - d) * 300.0, 30.0 - _outside(PAVED, x, z))  # the town's slab is land whatever the oval says


static func _outside(r: Rect2, x: float, z: float) -> float:
	return Vector2(maxf(maxf(r.position.x - x, x - r.end.x), 0.0), maxf(maxf(r.position.y - z, z - r.end.y), 0.0)).length()


static func _outside_town(x: float, z: float) -> float:
	return _outside(TOWN, x, z)


static func _roll(x: float, z: float) -> float:
	return sin(x * 0.021 + 0.7) * cos(z * 0.027 + 1.9) * 0.5 + sin(x * 0.047 + z * 0.039) * 0.3 + 0.5


## Level ground under whatever is built: [middle, radius, height]. Houses on a slope otherwise float
## at one end and are buried at the other.
static var pads: Array = []
static var _pads_ready := false


static func add_pad(at: Vector2, radius: float) -> void:
	pads.append([at, radius, _ground(at.x, at.y)])


## The land as it is drawn and walked on: the grid of heights, read the way its triangles lie. Before
## the land is built, and off its edge, the shape it is built from.
static var _grid := PackedFloat32Array()


static func height(x: float, z: float) -> float:
	if not _grid.is_empty():
		var u := (x - X0) / CELL
		var v := (z - Z0) / CELL
		if u >= 0.0 and v >= 0.0 and u < NX and v < NZ:
			var i := int(u)
			var j := int(v)
			u -= i
			v -= j
			var h00 := _grid[j * (NX + 1) + i]
			var h10 := _grid[j * (NX + 1) + i + 1]
			var h01 := _grid[(j + 1) * (NX + 1) + i]
			var h11 := _grid[(j + 1) * (NX + 1) + i + 1]
			if u + v <= 1.0:
				return h00 + u * (h10 - h00) + v * (h01 - h00)
			return h11 + (1.0 - u) * (h01 - h11) + (1.0 - v) * (h10 - h11)
	return _shape(x, z)


## How steep the land is at a point: metres of rise for each metre along.
static func steep(x: float, z: float) -> float:
	return Vector2(height(x + 1.0, z) - height(x - 1.0, z), height(x, z + 1.0) - height(x, z - 1.0)).length() * 0.5


static func _shape(x: float, z: float) -> float:
	if not _pads_ready:
		_pads_ready = true
		for a: Dictionary in AREAS:
			if BUILDINGS.has(a["name"]):
				var first := pads.size()
				for b: Array in BUILDINGS[a["name"]]:
					add_pad(a["at"] + Vector2(b[0], b[1]), maxf(b[2], b[3]) * 0.75 + 5.0)
				# Houses that stand close on nearly level ground share one height, or each one's
				# yard would cut a step into its neighbour's.
				var hs: Array = pads.slice(first).map(func(pad: Array) -> float: return pad[2])
				if hs.max() - hs.min() < 1.5:
					var mean: float = hs.reduce(func(sum: float, h: float) -> float: return sum + h, 0.0) / hs.size()
					for n in range(first, pads.size()):
						pads[n][2] = mean
	var h := _ground(x, z)
	var here := Vector2(x, z)
	for pad: Array in pads:
		var d: float = here.distance_to(pad[0])
		if d < float(pad[1]) + 9.0:
			h = lerpf(h, pad[2], 1.0 - smoothstep(float(pad[1]), float(pad[1]) + 9.0, d))
	return h


static func _ground(x: float, z: float) -> float:
	if x > 56.0 and z > PAVED.position.y and z < PAVED.end.y:  # the town's own beach and sea
		return -6.0
	var s := shore(x, z)
	if s <= 0.0:
		return maxf(-6.0, s * 0.12)
	var h := smoothstep(0.0, 45.0, s) * 2.2 + _roll(x, z) * 7.0 * smoothstep(25.0, 140.0, s)
	var here := Vector2(x, z)
	for a: Dictionary in AREAS:
		if a.has("rise"):
			h += float(a["rise"]) * (1.0 - smoothstep(float(a["reach"]) * 0.25, float(a["reach"]), here.distance_to(a["at"])))
	for a: Dictionary in AREAS:
		if a.has("flat"):
			var f: float = a["flat"]
			h = lerpf(h, a["level"], 1.0 - smoothstep(f, f * float(a.get("ease", 1.5)), here.distance_to(a["at"])))
	h *= smoothstep(0.0, 18.0, s) * 0.6 + 0.4  # every coast comes down to the water
	var out := _outside_town(x, z)
	if out <= 0.0:
		return -0.6  # under the town's own ground
	return lerpf(0.3, maxf(h, 0.3), smoothstep(0.0, 70.0, out))  # over the old slab, up from the town's edge


## Which area a point belongs to, by its nearest middle within `within` metres; "" for open country.
static func area_at(x: float, z: float, within := 130.0) -> String:
	var best := ""
	var best_d := within
	for a: Dictionary in AREAS:
		var d := Vector2(x, z).distance_to(a["at"])
		if d < best_d:
			best_d = d
			best = a["name"]
	return best


## The ground's colour at a point.
static func tint(x: float, z: float, h: float, steep: float) -> Color:
	if h < 1.2:
		return SAND
	var here := Vector2(x, z)
	if here.distance_to(AREAS[3]["at"]) < 58.0:
		return STONE
	if steep > 0.5:
		return ROCK
	if here.distance_to(AREAS[6]["at"]) < 96.0:  # fields in strips
		var u := (x + 590.0) * 0.94 + (z - 165.0) * 0.34
		var v := (z - 165.0) * 0.94 - (x + 590.0) * 0.34
		return FIELDS[posmod(int(floor(u / 34.0)) * 3 + int(floor(v / 46.0)), FIELDS.size())]
	if here.distance_to(AREAS[8]["at"]) < 120.0:
		return GRASS_DARK
	if here.distance_to(AREAS[5]["at"]) < 110.0:
		return GRASS.lightened(0.12)
	return GRASS.lerp(GRASS_DARK, clampf(_roll(x * 1.7, z * 1.7), 0.0, 1.0) * 0.6)


## Builds the land, the areas and the collision under `parent`.
static func build(parent: Node3D, materials: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var heights := PackedFloat32Array()
	heights.resize((NX + 1) * (NZ + 1))
	for j in NZ + 1:
		for i in NX + 1:
			heights[j * (NX + 1) + i] = _shape(X0 + i * CELL, Z0 + j * CELL)
	_grid = heights
	# The land in twelve pieces and each area on its own, so what is behind the camera is not drawn.
	var pieces := {}
	for j in NZ:
		for i in NX:
			var h00 := heights[j * (NX + 1) + i]
			var h10 := heights[j * (NX + 1) + i + 1]
			var h01 := heights[(j + 1) * (NX + 1) + i]
			var h11 := heights[(j + 1) * (NX + 1) + i + 1]
			var top := maxf(maxf(h00, h10), maxf(h01, h11))
			if top < -1.4:  # under the sea
				continue
			var x := X0 + i * CELL
			var z := Z0 + j * CELL
			if top <= -0.59 and _outside_town(x + CELL * 0.5, z + CELL * 0.5) <= 0.0:  # under the town
				continue
			var steep := (maxf(maxf(h00, h10), maxf(h01, h11)) - minf(minf(h00, h10), minf(h01, h11))) / CELL
			var c := tint(x + CELL * 0.5, z + CELL * 0.5, (h00 + h10 + h01 + h11) * 0.25, steep).lightened(rng.randf_range(-0.03, 0.04))
			var piece := Vector2i(i / 43, j / 36)
			if not pieces.has(piece):
				pieces[piece] = Kit.new()
			# Corners in this order so the two triangles split the way the collision's do: what is seen is what is stood on.
			(pieces[piece] as Kit).quad(Vector3(x + CELL, h10, z), Vector3(x + CELL, h11, z + CELL), Vector3(x, h01, z + CELL), Vector3(x, h00, z), Vector3.UP, c)
	for piece: Vector2i in pieces:
		_show(parent, pieces[piece], materials)
	var ways := Kit.new()
	_roads(ways)
	_show(parent, ways, materials)
	for wood in 2:
		var k := Kit.new()
		_trees(k, rng, wood == 0)
		_show(parent, k, materials)

	var body := StaticBody3D.new()
	body.collision_layer = 1 | LAYER  # scenery like any other: bots, shots and the walking mesh all meet it
	body.collision_mask = 0
	var shape := HeightMapShape3D.new()
	shape.map_width = NX + 1
	shape.map_depth = NZ + 1
	shape.map_data = heights
	var col := CollisionShape3D.new()
	col.shape = shape
	col.scale = Vector3(CELL, 1.0, CELL)
	col.position = Vector3(X0 + NX * CELL * 0.5, 0.0, Z0 + NZ * CELL * 0.5)
	body.add_child(col)
	parent.add_child(body)


static func _show(parent: Node3D, k: Kit, materials: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(materials)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if not k.solids.is_empty():
		parent.add_child(k.make_body())


static func _at(x: float, z: float, lift := 0.0) -> Vector3:
	return Vector3(x, height(x, z) + lift, z)


static func _roads(k: Kit) -> void:
	k.tag = "road"
	for road: Array in ROADS:
		for n in road.size() - 1:
			var a: Vector2 = road[n]
			var b: Vector2 = road[n + 1]
			var steps := maxi(1, int(a.distance_to(b) / 0.75))
			var side := Vector2(-(b.y - a.y), b.x - a.x).normalized() * 0.65
			for s in steps:
				var p: Vector2 = a.lerp(b, float(s) / steps)
				var q: Vector2 = a.lerp(b, float(s + 1) / steps)
				for lane: int in [-4, -3, -2, -1, 0, 1, 2, 3]:  # eight strips across, so the road bends with a slope that runs across it
					var p0: Vector2 = p + side * lane
					var p1: Vector2 = p + side * (lane + 1)
					var q0: Vector2 = q + side * lane
					var q1: Vector2 = q + side * (lane + 1)
					k.quad(_at(p0.x, p0.y, 0.14), _at(q0.x, q0.y, 0.14), _at(q1.x, q1.y, 0.14), _at(p1.x, p1.y, 0.14), Vector3.UP, ROAD)


## Palms thick in the south-east, cypresses scattered over the rest.
static func _trees(k: Kit, rng: RandomNumberGenerator, palms: bool) -> void:
	var c: Vector2 = AREAS[8]["at"]
	var placed := 0
	for attempt in (600 if palms else 0):
		if placed >= 170:
			break
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 135.0
		var x := c.x + cos(a) * r * 1.25
		var z := c.y + sin(a) * r
		if shore(x, z) < 10.0 or _outside_town(x, z) < 14.0:
			continue
		placed += 1
		var foot := _at(x, z, -0.3)
		var lean := Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
		var tall := rng.randf_range(7.0, 11.0)
		var head := foot + lean + Vector3(0, tall, 0)
		k.tube(foot, head, 0.32, 0.2, 4, Color("9c7a54"))
		var green := Color("3f8f4a").lightened(rng.randf_range(-0.06, 0.1))
		k.xf = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), head)
		k.frustum(Vector3(0, -0.9, 0), Vector2(7.0, 1.6), Vector2(1.2, 0.5), 1.4, green)
		k.frustum(Vector3(0, -0.9, 0), Vector2(1.6, 7.0), Vector2(0.5, 1.2), 1.4, green)
		k.xf = Transform3D.IDENTITY
	placed = 0
	for attempt in (0 if palms else 900):
		if placed >= 150:
			break
		var x := rng.randf_range(X0 + 40.0, -190.0)
		var z := rng.randf_range(Z0 + 30.0, Z0 + NZ * CELL - 30.0)
		if shore(x, z) < 25.0 or area_at(x, z, 100.0) != "":
			continue
		placed += 1
		var foot := _at(x, z, -0.3)
		var tall := rng.randf_range(6.0, 10.0)
		k.tube(foot, foot + Vector3(0, 1.2, 0), 0.25, 0.25, 4, Color("6b5a44"))
		k.tube(foot + Vector3(0, 1.0, 0), foot + Vector3(0, tall, 0), 1.7, 0.0, 6, Color("3f7a45").lightened(rng.randf_range(-0.05, 0.08)))


## The island seen from straight above, for the map: one pixel every `step` metres.
static func chart(step := 3.4) -> ImageTexture:
	var w := int(NX * CELL / step)
	var d := int(NZ * CELL / step)
	var img := Image.create(w, d, false, Image.FORMAT_RGB8)
	for j in d:
		for i in w:
			var x := X0 + (i + 0.5) * step
			var z := Z0 + (j + 0.5) * step
			var h := height(x, z)
			var c: Color
			if x > 86.0 and z > PAVED.position.y and z < PAVED.end.y:
				c = Color(0.07, 0.2, 0.26)
			elif x > 56.0 and z > PAVED.position.y and z < PAVED.end.y:
				c = Color(0.36, 0.33, 0.24)
			elif h < -1.25:
				c = Color(0.07, 0.2, 0.26).lerp(Color(0.1, 0.28, 0.33), clampf(1.0 + shore(x, z) / 40.0, 0.0, 1.0))
			elif _outside_town(x, z) <= 0.0:
				c = Color(0.2, 0.2, 0.18)
			else:
				var lit := clampf(0.5 + (h - height(x - 3.0, z - 3.0)) * 0.22, 0.25, 0.8)  # light from the north-west gives the hills shape
				c = tint(x, z, h, 0.0) * lit * 0.85
			img.set_pixel(i, j, c)
	return ImageTexture.create_from_image(img)


## The real buildings of each area, for whoever has the town's house builders: per area, a list of
## [east of the middle, south of it, wide, deep, floors, turn, can it be entered, what it is for].
## A "dock", "hangar", "barn" or "church" is one high hall with a great door; the rest are houses.
const BUILDINGS := {
	"Fort": [[-18, -14, 16, 11, 2, 0.0, true, "barracks"], [24, -18, 12, 10, 1, 0.0, true, "armoury"], [-24, 18, 12, 9, 1, 1.5708, true, "barracks"], [20, 18, 10, 10, 3, -1.5708, false, ""]],
	"Harbour": [[-60, 6, 20, 12, 1, 0.0, true, "dock"], [-30, 28, 20, 12, 1, 0.0, true, "store"], [0, 6, 20, 12, 1, 0.0, true, "dock"], [30, 28, 18, 12, 2, 0.0, true, "store"], [58, 6, 12, 10, 2, 0.0, false, ""]],
	"Quarry": [[8, -4, 10, 8, 1, 0.5, true, "workshop"], [-14, 14, 8, 7, 1, -0.4, true, "office"]],
	"Hill Village": [[24, 0, 10, 9, 2, -1.5708, true, "home"], [17, 20, 9, 8, 1, -2.3, false, ""], [-2, 30, 10, 9, 2, 3.1416, true, "home"], [-22, 22, 9, 8, 1, 2.3, true, "shop"], [-30, 0, 10, 9, 2, 1.5708, true, "home"], [-20, -22, 9, 8, 2, 0.8, false, ""], [2, -30, 10, 9, 1, 0.0, true, "home"], [22, -22, 9, 8, 2, -0.8, true, "home"], [44, 14, 9, 8, 1, -1.5708, true, "home"], [-44, -12, 9, 8, 1, 1.5708, false, ""], [0, -3, 8, 13, 1, 0.0, true, "church"]],
	"Airstrip": [[40, -40, 22, 16, 1, -1.5708, true, "hangar"], [40, 6, 22, 16, 1, -1.5708, true, "hangar"], [32, 62, 8, 8, 3, 0.0, true, "tower"], [66, 30, 10, 8, 1, 0.0, false, ""]],
	"Farm": [[6, -4, 16, 11, 1, 0.34, true, "barn"], [-18, 14, 10, 9, 2, 0.34, true, "home"], [30, 18, 9, 7, 1, 0.34, false, ""]],
	"Resort": [[-22, -34, 20, 14, 3, 0.0, true, "hotel"], [0, -34, 20, 14, 3, 0.0, true, "hotel"], [22, -34, 20, 14, 2, 0.0, true, "hotel"], [-66, 34, 8, 7, 1, 3.1416, true, "hut"], [-54, 34, 8, 7, 1, 3.1416, true, "hut"], [-42, 34, 8, 7, 1, 3.1416, true, "hut"]],
	"Palm Grove": [[-10, 0, 9, 8, 1, 0.8, true, "home"], [34, -30, 8, 7, 1, 2.0, true, "home"]],
}
const HALLS := ["dock", "hangar", "barn", "church"]
