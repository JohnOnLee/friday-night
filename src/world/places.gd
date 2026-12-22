extends RefCounted
## What makes each area of the island the place it is named for: the fort's walls, the harbour's crane,
## the hangars' aircraft. Houses and halls come from town.gd; everything here stands around them.
##
## `big` is seen from any distance, `near` only from close by. A shape marked solid is part of the bots'
## walking mesh; `block` stops bodies and shots without it, for small things.

const Kit := preload("res://src/world/mesh_kit.gd")
const Island := preload("res://src/world/island.gd")
const Rooms := preload("res://src/world/rooms.gd")
const WOOD := Color("9a6b42")
const PLANK := Color("a8855c")
const IRON := Color("3d4750")
const STEEL := Color("8b949b")
const PALE := Color("f1ecdf")
const OLIVE := Color("5a6b3c")
const RED := Color("d9534a")
const YELLOW := Color("e2b23a")
const TYRE := Color("2b2b2b")
const GLASS := Color("35566b")
const SANDSTONE := Color("cdb88c")
const GREENS := [Color("4f9a4a"), Color("3f8743"), Color("67a94f"), Color("5a9440")]
const BLOOMS := [Color("d95f9a"), Color("f2d34f"), Color("e2574c"), Color("f4f1ea")]
const PAINTS := [Color("c8553d"), Color("3f8fb0"), Color("d9a441"), Color("5fa36a")]

## How far from its middle each area is built up; huts and hamlets of the open country keep outside it.
const REACH := {"Fort": 66.0, "Harbour": 84.0, "Quarry": 72.0, "Hill Village": 52.0, "Airstrip": 88.0, "Farm": 78.0, "Resort": 66.0, "Palm Grove": 34.0}

## Paved ground, for footsteps: [area on the map], filled as it is laid.
static var paved: Array[Rect2] = []
static var pool := Rect2()  # the resort's: nothing is put down on the water
## Squares of land, one metre each, that something here stands on: the country's trees and rocks keep out.
static var taken := {}


static func dress(name: String, big: Kit, near: Kit) -> void:
	var c := Vector2.ZERO
	for a: Dictionary in Island.AREAS:
		if a["name"] == name:
			c = a["at"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	match name:
		"Fort":
			_fort(big, near, c, rng)
		"Harbour":
			_harbour(big, near, c, rng)
		"Quarry":
			_quarry(big, near, c, rng)
		"Hill Village":
			_village(big, near, c, rng)
		"Airstrip":
			_airstrip(big, near, c, rng)
		"Farm":
			_farm(big, near, c, rng)
		"Resort":
			_resort(big, near, c, rng)
		"Palm Grove":
			_palms(big, near, c, rng)
	for s: Array in big.solids + big.loose + near.solids + near.loose:
		var half: Vector3 = s[1] * 0.5 + Vector3(0.9, 0, 0.9)
		var x := -half.x
		while x < half.x + 0.7:
			var z := -half.z
			while z < half.z + 0.7:
				var p: Vector3 = s[0] * Vector3(minf(x, half.x), 0, minf(z, half.z))
				taken[Vector2i(floori(p.x), floori(p.z))] = true
				z += 0.7
			x += 0.7


# --- shared pieces ------------------------------------------------------------------------

static func _at(p: Vector2, yaw := 0.0, lift := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, Island.height(p.x, p.y) + lift, p.y))


static func _road_gap(p: Vector2) -> float:
	var best := INF
	for road: Array in Island.ROADS:
		for i in road.size() - 1:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, road[i], road[i + 1])))
	return best


## Whether `p` is clear of every house of the area by `gap` metres.
static func _open(name: String, c: Vector2, p: Vector2, gap: float) -> bool:
	for b: Array in Island.BUILDINGS[name]:
		var local := (p - c - Vector2(b[0], b[1])).rotated(float(b[5]))
		if absf(local.x) < float(b[2]) * 0.5 + gap and absf(local.y) < float(b[3]) * 0.5 + gap:
			return false
	return true


## Paves the land's own squares inside `area`, so the paving lies exactly on what is walked on.
static func _pave(k: Kit, area: Rect2, color: Color, rng: RandomNumberGenerator, lift := 0.045) -> void:
	var s: float = Island.CELL
	k.tag = "road"
	var lo := Vector2(roundf((area.position.x - Island.X0) / s) * s + Island.X0, roundf((area.position.y - Island.Z0) / s) * s + Island.Z0)
	var hi := Vector2(roundf((area.end.x - Island.X0) / s) * s + Island.X0, roundf((area.end.y - Island.Z0) / s) * s + Island.Z0)
	var x := lo.x
	while x < hi.x - 0.1:
		var z := lo.y
		while z < hi.y - 0.1:
			var h: Array[float] = [Island.height(x + s, z), Island.height(x + s, z + s), Island.height(x, z + s), Island.height(x, z)]
			var up := Vector3(0, lift, 0)
			if h.max() - h.min() < 0.002:  # level: four slabs, so it reads as paving
				for i in 4:
					var o := Vector3(x + (i % 2) * s * 0.5, h[0], z + (i / 2) * s * 0.5) + up
					k.quad(o, o + Vector3(s * 0.5, 0, 0), o + Vector3(s * 0.5, 0, s * 0.5), o + Vector3(0, 0, s * 0.5), Vector3.UP, color.lightened(rng.randf_range(-0.035, 0.045)))
			else:
				k.quad(Vector3(x + s, h[0], z) + up, Vector3(x + s, h[1], z + s) + up, Vector3(x, h[2], z + s) + up, Vector3(x, h[3], z) + up, Vector3.UP, color.lightened(rng.randf_range(-0.03, 0.04)))
			z += s
		x += s
	k.tag = ""
	paved.append(Rect2(lo, hi - lo))


## A wall in the local XY plane with one round-topped opening, centred on x = 0.
static func arch(k: Kit, width: float, height: float, open_w: float, spring: float, thick: float, color: Color) -> void:
	var r := open_w * 0.5
	var side := (width - open_w) * 0.5
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * (r + side * 0.5), height * 0.5, 0), Vector3(side, height, thick), color, "solid", true)
	var steps := 8
	var f := Vector3(0, 0, thick * 0.5)
	for i in steps:
		var a0 := PI * i / steps
		var a1 := PI * (i + 1) / steps
		var p0 := Vector3(cos(a0) * r, spring + sin(a0) * r, 0)
		var p1 := Vector3(cos(a1) * r, spring + sin(a1) * r, 0)
		for z: float in [-1.0, 1.0]:
			k.quad(p0 + f * z, p1 + f * z, Vector3(p1.x, height, 0) + f * z, Vector3(p0.x, height, 0) + f * z, Vector3(0, 0, z), color)
		var am := (a0 + a1) * 0.5
		k.quad(p0 + f, p1 + f, p1 - f, p0 - f, Vector3(-cos(am), -sin(am), 0), color.darkened(0.14))
	var clear := spring + r * 0.8
	k.solids.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, (clear + height) * 0.5, 0)), Vector3(open_w, height - clear, thick)])


static func _wheel(k: Kit, at: Vector3, r: float, wide: float) -> void:
	k.tube(at - Vector3(wide * 0.5, 0, 0), at + Vector3(wide * 0.5, 0, 0), r, r, 10, TYRE)
	for s: float in [-1.0, 1.0]:
		k.tube(at + Vector3(s * wide * 0.5, 0, 0), at + Vector3(s * (wide * 0.5 + 0.02), 0, 0), r, r * 0.55, 10, TYRE)
		k.tube(at + Vector3(s * (wide * 0.5 + 0.02), 0, 0), at + Vector3(s * (wide * 0.5 + 0.03), 0, 0), r * 0.55, 0.0, 10, STEEL)


## A lorry, its nose toward +z: "flat", "dump" or "tank".
static func truck(k: Kit, xf: Transform3D, paint: Color, load: String) -> void:
	k.xf = xf
	k.box(Vector3(0, 0.75, -0.4), Vector3(1.1, 0.25, 6.2), IRON)
	for z: float in [2.0, -1.4, -2.6]:
		for s: float in [-0.95, 0.95]:
			_wheel(k, Vector3(s, 0.5, z), 0.5, 0.36)
	k.box(Vector3(0, 1.35, 2.15), Vector3(2.2, 1.1, 1.7), paint)
	k.frustum(Vector3(0, 1.9, 2.05), Vector2(2.2, 1.5), Vector2(1.9, 1.1), 0.8, GLASS)
	k.box(Vector3(0, 2.74, 2.05), Vector3(2.0, 0.1, 1.25), paint)
	k.box(Vector3(0, 1.05, 3.05), Vector3(2.2, 0.3, 0.14), IRON)
	for s: float in [-0.8, 0.8]:
		k.box(Vector3(s, 1.35, 3.02), Vector3(0.3, 0.22, 0.06), PALE)
		k.box(Vector3(s * 1.5, 2.1, 2.7), Vector3(0.1, 0.4, 0.2), IRON)
	match load:
		"dump":
			k.frustum(Vector3(0, 1.1, -1.5), Vector2(1.9, 3.6), Vector2(2.4, 4.2), 1.2, paint.darkened(0.08))
			k.frustum(Vector3(0, 2.3, -1.5), Vector2(2.2, 3.9), Vector2(0.8, 1.6), 0.55, Color("d8d2c0"))
		"tank":
			k.tube(Vector3(0, 1.9, -3.5), Vector3(0, 1.9, 0.9), 1.0, 1.0, 10, PALE)
			for z: float in [-3.5, 0.9]:
				k.tube(Vector3(0, 1.9, z), Vector3(0, 1.9, z + signf(z + 1.0) * 0.15), 1.0, 0.0, 10, PALE.darkened(0.08))
			k.box(Vector3(0, 1.9, -1.3), Vector3(2.04, 0.3, 4.0), RED)
			k.box(Vector3(0, 2.95, -1.3), Vector3(0.7, 0.16, 0.7), IRON)
		_:
			k.box(Vector3(0, 1.05, -1.5), Vector3(2.3, 0.16, 4.4), WOOD)
			for s: float in [-1.1, 1.1]:
				k.box(Vector3(s, 1.35, -1.5), Vector3(0.08, 0.45, 4.4), WOOD.darkened(0.12))
			for b: Array in [[-0.5, -0.6, 0.9], [0.5, -1.2, 0.8], [-0.3, -2.4, 1.0]]:
				k.box(Vector3(b[0], 1.13 + b[2] * 0.5, b[1]), Vector3.ONE * float(b[2]), WOOD.lightened(0.12 + 0.1 * float(b[0])))
	k.block(Vector3(0, 1.35, -0.4), Vector3(2.3, 2.7, 6.9))
	k.xf = Transform3D.IDENTITY


static func _tractor(k: Kit, xf: Transform3D) -> void:
	k.xf = xf
	k.box(Vector3(0, 1.05, 0.7), Vector3(0.8, 0.7, 1.9), RED)
	k.box(Vector3(0, 1.0, 1.68), Vector3(0.7, 0.55, 0.05), IRON)
	k.box(Vector3(0, 0.9, -0.7), Vector3(1.1, 0.5, 1.1), RED.darkened(0.15))
	for s: float in [-0.75, 0.75]:
		_wheel(k, Vector3(s * 1.15, 0.8, -0.75), 0.8, 0.42)
		_wheel(k, Vector3(s, 0.45, 1.25), 0.45, 0.28)
		k.box(Vector3(s * 0.7, 1.95, -0.25), Vector3(0.07, 1.1, 0.07), IRON)
		k.box(Vector3(s * 0.7, 1.95, -1.15), Vector3(0.07, 1.1, 0.07), IRON)
	k.box(Vector3(0, 2.53, -0.7), Vector3(1.35, 0.08, 1.3), PALE)
	k.box(Vector3(0, 1.35, -0.85), Vector3(0.5, 0.45, 0.45), IRON)
	k.tube(Vector3(0.28, 1.4, 1.0), Vector3(0.28, 2.1, 1.0), 0.05, 0.05, 5, IRON)
	k.block(Vector3(0, 0.95, 0.1), Vector3(1.9, 1.9, 3.4))
	k.xf = Transform3D.IDENTITY


static func _forklift(k: Kit, xf: Transform3D) -> void:
	k.xf = xf
	k.box(Vector3(0, 0.7, -0.35), Vector3(1.1, 0.8, 1.6), YELLOW)
	k.box(Vector3(0, 0.85, -1.2), Vector3(1.1, 0.7, 0.3), IRON)
	for s: float in [-0.5, 0.5]:
		_wheel(k, Vector3(s, 0.32, 0.35), 0.32, 0.2)
		_wheel(k, Vector3(s, 0.28, -0.9), 0.28, 0.2)
		k.box(Vector3(s, 1.65, 0.3), Vector3(0.07, 1.2, 0.07), IRON)
		k.box(Vector3(s, 1.65, -0.9), Vector3(0.07, 1.2, 0.07), IRON)
		k.box(Vector3(s * 0.6, 1.3, 0.62), Vector3(0.09, 2.4, 0.09), IRON)
		k.box(Vector3(s * 0.55, 0.16, 1.15), Vector3(0.12, 0.05, 1.1), STEEL)
	k.box(Vector3(0, 2.27, -0.3), Vector3(1.1, 0.06, 1.3), IRON)
	k.box(Vector3(0, 1.2, -0.5), Vector3(0.5, 0.4, 0.4), IRON)
	k.block(Vector3(0, 1.1, -0.2), Vector3(1.1, 2.2, 2.0))
	k.xf = Transform3D.IDENTITY


## A light aircraft on its wheels, its nose toward +z.
static func plane(k: Kit, xf: Transform3D, paint: Color) -> void:
	k.xf = xf
	var body := PALE
	k.tube(Vector3(0, 1.55, 1.2), Vector3(0, 1.45, 2.9), 0.72, 0.5, 10, body)
	k.tube(Vector3(0, 1.45, 2.9), Vector3(0, 1.45, 3.15), 0.5, 0.18, 10, paint)
	k.tube(Vector3(0, 1.55, 1.2), Vector3(0, 1.6, -1.2), 0.72, 0.68, 10, body)
	k.tube(Vector3(0, 1.6, -1.2), Vector3(0, 1.75, -5.2), 0.68, 0.16, 10, body)
	k.box(Vector3(0, 1.55, -1.0), Vector3(1.46, 0.16, 4.4), paint)
	k.frustum(Vector3(0, 2.0, 0.45), Vector2(1.2, 2.3), Vector2(0.95, 1.4), 0.55, GLASS)
	k.box(Vector3(0, 2.62, 0.3), Vector3(11.0, 0.16, 1.5), body)  # a wing over the cabin
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 5.0, 2.63, 0.3), Vector3(1.0, 0.18, 1.52), paint)
		k.tube(Vector3(s * 0.6, 1.2, 0.5), Vector3(s * 2.9, 2.56, 0.4), 0.05, 0.05, 5, IRON)
		k.tube(Vector3(s * 0.4, 1.0, 0.4), Vector3(s * 1.1, 0.4, 0.4), 0.06, 0.06, 5, IRON)
		_wheel(k, Vector3(s * 1.15, 0.34, 0.4), 0.34, 0.2)
	k.tube(Vector3(0, 1.1, 2.4), Vector3(0, 0.3, 2.6), 0.05, 0.05, 5, IRON)
	_wheel(k, Vector3(0, 0.28, 2.6), 0.28, 0.16)
	k.box(Vector3(0, 1.85, -4.8), Vector3(3.6, 0.1, 0.9), body)
	k.frustum(Vector3(0, 1.8, -4.7), Vector2(0.12, 1.3), Vector2(0.1, 0.7), 1.5, paint)
	for turn: float in [0.5, 0.5 + PI]:
		var keep := k.xf
		k.xf = keep * Transform3D(Basis(Vector3(0, 0, 1), turn), Vector3(0, 1.45, 3.1))
		k.box(Vector3(0, 0.55, 0), Vector3(0.14, 1.1, 0.05), IRON)
		k.xf = keep
	k.block(Vector3(0, 1.4, -0.9), Vector3(1.4, 1.9, 8.0))
	k.xf = Transform3D.IDENTITY


## A boat afloat, its bow toward +z. `long` metres, with a wheelhouse, and a mast when it is a fishing boat.
static func boat(k: Kit, at: Vector3, yaw: float, long: float, paint: Color, fishing := true) -> void:
	k.xf = Transform3D(Basis(Vector3.UP, yaw), at)
	var w := long * 0.15
	# Half-widths and heights of the hull from stern to bow: [along, width at the rail, width at the keel, rail height]
	var ribs := [[-0.5, 0.86, 0.6, 1.0], [-0.2, 1.0, 0.72, 0.95], [0.15, 0.96, 0.6, 1.05], [0.36, 0.6, 0.26, 1.3], [0.5, 0.04, 0.02, 1.6]]
	for i in ribs.size() - 1:
		var a: Array = ribs[i]
		var b: Array = ribs[i + 1]
		for s: float in [-1.0, 1.0]:
			var al := Vector3(s * a[1] * w, a[3], a[0] * long)
			var bl := Vector3(s * b[1] * w, b[3], b[0] * long)
			var ak := Vector3(s * a[2] * w, -0.9, a[0] * long)
			var bk := Vector3(s * b[2] * w, -0.9, b[0] * long)
			var am := ak.lerp(al, 0.72)
			var bm := bk.lerp(bl, 0.72)
			k.quad(ak, bk, bm, am, Vector3(s, 0, 0.1), paint)
			k.quad(am, bm, bl, al, Vector3(s, 0, 0.1), PALE)
			k.quad(al, bl, bl - Vector3(s * 0.12, 0.35, 0), al - Vector3(s * 0.12, 0.35, 0), Vector3(-s, 0, 0), PALE.darkened(0.1))
		k.quad(Vector3(-a[1] * w, a[3] - 0.35, a[0] * long), Vector3(a[1] * w, a[3] - 0.35, a[0] * long), Vector3(b[1] * w, b[3] - 0.35, b[0] * long), Vector3(-b[1] * w, b[3] - 0.35, b[0] * long), Vector3.UP, PLANK)
	k.quad(Vector3(-0.6 * w, -0.9, -0.5 * long), Vector3(0.6 * w, -0.9, -0.5 * long), Vector3(0.86 * w, 1.0, -0.5 * long), Vector3(-0.86 * w, 1.0, -0.5 * long), Vector3.FORWARD, paint.darkened(0.1))
	var house := Vector3(0, 0.6, 0.02 * long if fishing else -0.05 * long)
	k.box(house + Vector3(0, 0.85, 0), Vector3(w * 1.15, 1.7, long * 0.2), PALE)
	k.box(house + Vector3(0, 1.2, 0), Vector3(w * 1.17, 0.5, long * 0.17), GLASS)
	k.box(house + Vector3(0, 1.2, 0.02 * long), Vector3(w * 0.9, 0.5, long * 0.17), GLASS)
	k.box(house + Vector3(0, 1.76, 0), Vector3(w * 1.35, 0.12, long * 0.25), paint)
	if fishing:
		k.tube(Vector3(0, 0.6, -0.16 * long), Vector3(0, 5.4, -0.16 * long), 0.09, 0.06, 5, WOOD)
		k.tube(Vector3(0, 1.6, -0.16 * long), Vector3(0, 3.6, -0.46 * long), 0.06, 0.05, 5, WOOD)
		k.tube(Vector3(0, 5.3, -0.16 * long), Vector3(0, 1.6, 0.48 * long), 0.015, 0.015, 3, TYRE)
		for i in 3:
			k.box(Vector3((i - 1) * w * 0.5, 0.85, -0.36 * long), Vector3(0.6, 0.35, 0.8), PAINTS[(i + int(long)) % 4])
	k.block(Vector3(0, 0.1, -0.06 * long), Vector3(w * 1.9, 1.8, long * 0.86))
	k.block(house + Vector3(0, 0.85, 0), Vector3(w * 1.15, 1.7, long * 0.2))
	k.xf = Transform3D.IDENTITY


static func _bollard(k: Kit, at: Vector3) -> void:
	k.tube(at, at + Vector3(0, 0.42, 0), 0.16, 0.14, 7, IRON)
	k.tube(at + Vector3(0, 0.4, 0), at + Vector3(0, 0.54, 0), 0.24, 0.2, 7, IRON)
	k.box(at + Vector3(0, 0.54, 0), Vector3(0.28, 0.02, 0.28), IRON)


## A shipping container, ribbed along its sides, its doors toward +x.
static func _container(k: Kit, xf: Transform3D, paint: Color) -> void:
	k.xf = xf
	k.box(Vector3(0, 1.3, 0), Vector3(5.9, 2.5, 2.36), paint, "solid", true)
	for s: float in [-1.0, 1.0]:
		for i in 13:
			k.box(Vector3(-2.7 + i * 0.45, 1.3, s * 1.2), Vector3(0.2, 2.2, 0.07), paint.darkened(0.08))
		for y: float in [0.08, 2.52]:
			k.box(Vector3(0, y, s * 1.19), Vector3(6.0, 0.16, 0.14), paint.darkened(0.2))
		for x: float in [-2.95, 2.95]:
			k.box(Vector3(x, 1.3, s * 1.18), Vector3(0.14, 2.6, 0.16), paint.darkened(0.2))
		k.box(Vector3(2.97, 1.3, s * 0.56), Vector3(0.05, 2.2, 1.0), paint.lightened(0.06))
		k.box(Vector3(3.02, 1.3, s * 0.24), Vector3(0.04, 2.2, 0.05), STEEL)
		k.box(Vector3(3.02, 1.3, s * 0.82), Vector3(0.04, 2.2, 0.05), STEEL)
	k.box(Vector3(-0.9, 1.7, 1.25), Vector3(1.5, 0.5, 0.02), PALE)
	k.xf = Transform3D.IDENTITY


## Goods on a pallet.
static func _stack(k: Kit, xf: Transform3D, rng: RandomNumberGenerator) -> void:
	k.xf = xf
	k.box(Vector3(0, 0.08, 0), Vector3(1.5, 0.16, 1.2), WOOD.darkened(0.25))
	var c := WOOD.lightened(rng.randf_range(0.0, 0.2))
	for b: Array in [[-0.36, 0.52, 0.0, 0.7], [0.38, 0.5, 0.05, 0.66], [-0.1, 1.15, 0.0, 0.62]]:
		k.box(Vector3(b[0], b[1], b[2]), Vector3.ONE * float(b[3]), c)
		k.box(Vector3(b[0], b[1], b[2]), Vector3(b[3] + 0.03, 0.09, b[3] + 0.03), c.darkened(0.2))
	k.block(Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 1.0))
	k.xf = Transform3D.IDENTITY


static func _drum(k: Kit, at: Vector3, paint: Color) -> void:
	k.tube(at, at + Vector3(0, 0.95, 0), 0.32, 0.32, 9, paint)
	k.tube(at + Vector3(0, 0.95, 0), at + Vector3(0, 0.951, 0), 0.32, 0.0, 9, paint.darkened(0.25))
	for y: float in [0.3, 0.62]:
		k.tube(at + Vector3(0, y, 0), at + Vector3(0, y + 0.04, 0), 0.34, 0.34, 9, paint.darkened(0.15))
	k.block(at + Vector3(0, 0.47, 0), Vector3(0.6, 0.95, 0.6))


## Sandbags in a low wall, `n` long, two or three high.
static func _sandbags(k: Kit, xf: Transform3D, n: int, high := 3) -> void:
	k.xf = xf
	for row in high:
		for i in n - (row % 2):
			k.box(Vector3((i - (n - 1) * 0.5 + (row % 2) * 0.5) * 0.72, 0.16 + row * 0.29, 0), Vector3(0.7, 0.28, 0.46), Color("c9b483").darkened(0.05 * ((i + row) % 3)))
	k.block(Vector3(0, high * 0.145, 0), Vector3(n * 0.72, high * 0.29, 0.46))
	k.xf = Transform3D.IDENTITY


static func _tent(k: Kit, xf: Transform3D, w: float, long: float, h: float, cloth: Color) -> void:
	k.xf = xf
	for s: float in [-1.0, 1.0]:
		k.quad(Vector3(s * w * 0.5, 0, -long * 0.5), Vector3(s * w * 0.5, 0, long * 0.5), Vector3(0, h, long * 0.5), Vector3(0, h, -long * 0.5), Vector3(s, 0.6, 0), cloth if s > 0.0 else cloth.darkened(0.08), "solid", true)
	k.quad(Vector3(-w * 0.5, 0, -long * 0.5), Vector3(w * 0.5, 0, -long * 0.5), Vector3(0, h, -long * 0.5), Vector3(0, h, -long * 0.5), Vector3.FORWARD, cloth.darkened(0.15), "solid", true)
	k.quad(Vector3(-w * 0.5, 0, long * 0.5), Vector3(-w * 0.18, 0, long * 0.5), Vector3(0, h, long * 0.5), Vector3(0, h, long * 0.5), Vector3.BACK, cloth.darkened(0.12), "solid", true)
	k.quad(Vector3(w * 0.18, 0, long * 0.5), Vector3(w * 0.5, 0, long * 0.5), Vector3(0, h, long * 0.5), Vector3(0, h, long * 0.5), Vector3.BACK, cloth.darkened(0.12), "solid", true)
	for z: float in [-1.0, 1.0]:
		k.box(Vector3(0, h * 0.5, z * long * 0.49), Vector3(0.07, h, 0.07), WOOD)
	k.block(Vector3(0, h * 0.35, 0), Vector3(w * 0.7, h * 0.7, long))
	k.xf = Transform3D.IDENTITY


## A low wall of masonry from `a` to `b`, following the ground and leaving every road open.
static func _low_wall(k: Kit, a: Vector2, b: Vector2, h: float, color: Color, rng: RandomNumberGenerator) -> void:
	var n := maxi(1, int(a.distance_to(b) / 3.0))
	var yaw := atan2(-(b.y - a.y), b.x - a.x)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		if _road_gap(p) < 5.0:
			continue
		var long := a.distance_to(b) / n
		k.xf = _at(p, yaw)
		k.box(Vector3(0, h * 0.5 - 0.6, 0), Vector3(long, h + 1.2, 0.5), color.lightened(rng.randf_range(-0.05, 0.05)), "solid", true)
		k.box(Vector3(0, h + 0.05, 0), Vector3(long + 0.02, 0.14, 0.66), color.lightened(0.1))
	k.xf = Transform3D.IDENTITY


## Posts and wire from `a` to `b`: to be seen through, but not walked through.
static func _wire(k: Kit, a: Vector2, b: Vector2) -> void:
	var n := maxi(1, int(a.distance_to(b) / 4.0))
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		if _road_gap((p + q) * 0.5) < 6.0:
			continue
		var from := _at(p).origin
		var to := _at(q).origin
		k.box(from + Vector3(0, 0.9, 0), Vector3(0.1, 2.4, 0.1), STEEL)
		k.box(to + Vector3(0, 0.9, 0), Vector3(0.1, 2.4, 0.1), STEEL)
		for y: float in [0.3, 0.75, 1.2, 1.65, 2.05]:
			k.tube(from + Vector3(0, y, 0), to + Vector3(0, y, 0), 0.02, 0.02, 3, STEEL.darkened(0.2))


## A bush of flowers or a bed of them.
static func _blooms(k: Kit, at: Vector3, size: float, bloom: Color, rng: RandomNumberGenerator) -> void:
	k.frustum(at - Vector3(0, 0.15, 0), Vector2(size, size), Vector2(size * 0.55, size * 0.55), size * 0.5 + 0.15, GREENS[rng.randi() % 4])
	for i in 7:
		var a := rng.randf() * TAU
		var r := size * rng.randf_range(0.12, 0.36)
		k.box(at + Vector3(cos(a) * r, size * (0.56 - r / size * 0.45), sin(a) * r), Vector3.ONE * 0.14, bloom)


static func _cypress(k: Kit, p: Vector2, tall: float) -> void:
	var foot := _at(p, 0.0, -0.3).origin
	k.tube(foot, foot + Vector3(0, 1.2, 0), 0.2, 0.2, 5, WOOD.darkened(0.2))
	k.tube(foot + Vector3(0, 0.9, 0), foot + Vector3(0, tall * 0.4, 0), 0.5, 0.95, 7, Color("3f7a45"))
	k.tube(foot + Vector3(0, tall * 0.4, 0), foot + Vector3(0, tall, 0), 0.95, 0.0, 7, Color("478650"))
	k.block(foot + Vector3(0, 1.5, 0), Vector3(0.5, 3.0, 0.5))


## Posts with beams across, vines over them when `vines` is set.
static func _shade(k: Kit, xf: Transform3D, w: float, d: float, vines: bool, rng: RandomNumberGenerator) -> void:
	k.xf = xf
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var post := Vector3(x * w * 0.5, 0, z * d * 0.5)
			k.box(post + Vector3(0, 1.2, 0), Vector3(0.18, 2.8, 0.18), WOOD)
			k.block(post + Vector3(0, 1.3, 0), Vector3(0.22, 2.6, 0.22))
		k.box(Vector3(0, 2.62, x * d * 0.5), Vector3(w + 0.7, 0.16, 0.16), WOOD.darkened(0.1))
	var n := int(w / 0.55)
	for i in n + 1:
		k.box(Vector3(-w * 0.5 + i * w / n, 2.76, 0), Vector3(0.1, 0.12, d + 0.9), WOOD.lightened(0.08))
	if vines:
		for i in int(w * d * 0.55):
			var p := Vector3(rng.randf_range(-0.5, 0.5) * w, 2.88, rng.randf_range(-0.5, 0.5) * d)
			k.frustum(p, Vector2(1.0, 0.9), Vector2(0.5, 0.4), 0.24, GREENS[rng.randi() % 4])
			if i % 4 == 0:
				k.box(p + Vector3(0.3, 0.2, 0.2), Vector3.ONE * 0.16, BLOOMS[0])
	k.xf = Transform3D.IDENTITY


static func _lounger(k: Kit, xf: Transform3D, cloth: Color) -> void:
	k.xf = xf
	k.box(Vector3(0, 0.34, 0.3), Vector3(0.7, 0.1, 1.3), cloth)
	k.xf = xf * Transform3D(Basis(Vector3.RIGHT, 0.65), Vector3(0, 0.56, -0.62))
	k.box(Vector3.ZERO, Vector3(0.7, 0.1, 0.8), cloth)
	k.xf = xf
	for x: float in [-0.3, 0.3]:
		for z: float in [-0.5, 0.8]:
			k.box(Vector3(x, 0.12, z), Vector3(0.07, 0.4, 0.07), WOOD)
	k.block(Vector3(0, 0.25, 0.05), Vector3(0.7, 0.5, 1.8))
	k.xf = Transform3D.IDENTITY


static func _parasol(k: Kit, at: Vector3, cloth: Color) -> void:
	k.tube(at - Vector3(0, 0.3, 0), at + Vector3(0, 2.7, 0), 0.05, 0.05, 5, WOOD)
	for i in 8:
		var a0 := TAU * i / 8.0
		var a1 := TAU * (i + 1) / 8.0
		var p0 := at + Vector3(cos(a0) * 1.7, 2.15, sin(a0) * 1.7)
		var p1 := at + Vector3(cos(a1) * 1.7, 2.15, sin(a1) * 1.7)
		k.quad(p0, p1, at + Vector3(0, 2.75, 0), at + Vector3(0, 2.75, 0), Vector3((p0 + p1).x * 0.0 + cos(a0), 1.5, sin(a0)), cloth if i % 2 == 0 else PALE, "solid", true)


# --- halls: sheds, hangars, a barn, a church ------------------------------------------------

## A roof over a hall: `line` is its outline across the front, from left to right.
static func hall_roof(k: Kit, base: Transform3D, d: float, line: Array, eaves: float, color: Color, wall: Color) -> void:
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var mid := (a + b) * 0.5
		k.xf = base * Transform3D(Basis(Vector3(0, 0, 1), atan2(b.y - a.y, b.x - a.x)), Vector3(mid.x, mid.y, 0))
		var long := a.distance_to(b)
		k.box(Vector3(0, 0.06, 0), Vector3(long + 0.12, 0.16, d + 1.0), color.lightened(0.025 * (i % 2)), "solid", true)
		for n in int(d / 1.5) + 1:
			k.box(Vector3(0, 0.17, -d * 0.5 + n * d / int(d / 1.5)), Vector3(long + 0.05, 0.07, 0.12), color.darkened(0.1))
		k.xf = base
		for s: float in [-1.0, 1.0]:  # the wall between the eaves and the roof
			var z := s * (d * 0.5 - 0.125)
			k.quad(Vector3(a.x, eaves - 0.4, z), Vector3(b.x, eaves - 0.4, z), Vector3(b.x, b.y, z), Vector3(a.x, a.y, z), Vector3(0, 0, s), wall, "solid", true)
	k.xf = base
	var low: float = line[0].y
	var high := low
	for p: Vector2 in line:
		high = maxf(high, p.y)
	var w: float = line[-1].x - line[0].x
	for s: float in [-1.0, 1.0]:
		k.solids.append([base * Transform3D(Basis.IDENTITY, Vector3(0, eaves + (high - eaves) * 0.3, s * (d * 0.5 - 0.125))), Vector3(w * 0.55, (high - eaves) * 0.6, 0.25)])
	for n in 3:  # beams across, and a post up to the ridge
		var z := (n - 1) * d * 0.3
		k.box(Vector3(0, eaves - 0.1, z), Vector3(w - 0.4, 0.18, 0.16), IRON if line.size() > 5 else WOOD.darkened(0.2))
		k.box(Vector3(0, (eaves + high) * 0.5, z), Vector3(0.14, high - eaves, 0.14), IRON if line.size() > 5 else WOOD.darkened(0.2))
	k.xf = Transform3D.IDENTITY


## What stands in a hall `w` by `d`: the lane from the great door to the back stays open.
static func hall_inside(k: Kit, base: Transform3D, w: float, d: float, kind: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(base.origin.round())) + 9
	var hx := w * 0.5 - 0.25
	var hz := d * 0.5 - 0.25
	var y := 0.08
	var cloth: Color = PAINTS[rng.randi() % 4]
	if kind == "church":
		for row in 4:
			for s: float in [-1.0, 1.0]:
				k.xf = base * Transform3D(Basis.IDENTITY, Vector3(s * w * 0.23, y, hz - 3.4 - row * 1.35))
				k.box(Vector3(0, 0.45, 0), Vector3(w * 0.28, 0.07, 0.4), WOOD)
				k.box(Vector3(0, 0.72, 0.2), Vector3(w * 0.28, 0.5, 0.06), WOOD.darkened(0.1))
				for x: float in [-1.0, 1.0]:
					k.box(Vector3(x * w * 0.13, 0.4, 0.02), Vector3(0.07, 0.8, 0.46), WOOD.darkened(0.2))
				k.block(Vector3(0, 0.45, 0.05), Vector3(w * 0.28, 0.9, 0.45))
		k.xf = base
		k.box(Vector3(0, y + 0.01, 0.6), Vector3(1.3, 0.02, d - 3.0), RED.darkened(0.15))
		k.box(Vector3(-0.6, y + 0.5, -hz + 1.6), Vector3(1.9, 1.0, 0.7), PALE)
		k.box(Vector3(-0.6, y + 1.03, -hz + 1.6), Vector3(2.1, 0.08, 0.9), Color("fbf7ee"))
		k.block(Vector3(-0.6, y + 0.5, -hz + 1.6), Vector3(1.9, 1.0, 0.7))
		k.box(Vector3(-0.6, 2.9, -hz + 0.05), Vector3(0.16, 1.7, 0.08), WOOD.darkened(0.25))
		k.box(Vector3(-0.6, 3.2, -hz + 0.05), Vector3(0.95, 0.16, 0.08), WOOD.darkened(0.25))
		k.xf = Transform3D.IDENTITY
		return
	# Along both side walls, between the two windows; and in the corners at the back.
	var names := {"dock": ["rack", "boxes"], "hangar": ["bench", "locker", "rack"], "barn": ["boxes", "bench"]}[kind] as Array
	for s: float in [-1.0, 1.0]:
		Rooms._line(k, base, y, s * hx, -s * PI * 0.5, -d * 0.25 + 1.1, d * 0.25 - 1.1, names, cloth, rng)
		var from := w * 0.2 + 1.2
		if hx - 0.2 - from > 1.4:
			Rooms._piece(k, base, Vector3(s * (from + hx - 0.2) * 0.5, y, -hz), 0.0, "rack" if kind != "barn" else "boxes", minf(hx - 0.2 - from, 4.4), cloth, rng)
	match kind:
		"dock":
			for spot: Vector2 in [Vector2(-0.3, -0.12), Vector2(-0.3, 0.14), Vector2(0.31, 0.12)]:
				Rooms._piece(k, base, Vector3(spot.x * w, y, spot.y * d), rng.randf_range(-0.2, 0.2), "pallet", 1.3, cloth, rng)
			_forklift(k, base * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.3 * w, y, -0.14 * d)))
		"hangar":
			plane(k, base * Transform3D(Basis(Vector3.UP, 0.12), Vector3(-0.2 * w, y, 0.5)), PAINTS[rng.randi() % 4])
			for i in 5:
				_drum(k, base * Vector3(hx - 1.0 - (i % 3) * 0.75, y, hz - 1.2 - (i / 3) * 0.75), PAINTS[i % 2])
			Rooms._piece(k, base, Vector3(0.3 * w, y, -0.05 * d), 0.3, "pallet", 1.3, cloth, rng)
		"barn":
			var straw := Color("d9b34a")
			for b: Array in [[-0.36, -0.2, 0.0], [-0.36, -0.2, 1.0], [-0.36, -0.03, 0.0], [0.36, -0.2, 0.0], [0.36, -0.2, 1.0], [0.22, -0.24, 0.0]]:
				k.xf = base * Transform3D(Basis.IDENTITY, Vector3(b[0] * w, y + 0.45 + b[2] * 0.9, b[1] * d))
				k.box(Vector3.ZERO, Vector3(1.7, 0.88, 1.0), straw.darkened(rng.randf_range(0.0, 0.14)))
				for x: float in [-0.45, 0.45]:
					k.box(Vector3(x, 0, 0), Vector3(0.05, 0.9, 1.02), WOOD.darkened(0.2))
				k.block(Vector3.ZERO, Vector3(1.7, 0.9, 1.0))
			for i in 7:  # loose straw
				k.xf = base * Transform3D(Basis(Vector3.UP, i * 1.1), Vector3(rng.randf_range(-0.3, 0.3) * w, y + 0.01, rng.randf_range(-0.3, 0.3) * d))
				k.box(Vector3.ZERO, Vector3(1.0, 0.03, 0.6), straw.lightened(0.05))
	k.xf = Transform3D.IDENTITY


# --- the fort -------------------------------------------------------------------------------

## A rampart from `a` to `b`, leaning back on its `out` side, with a walk along the top behind battlements.
static func _rampart(k: Kit, a: Vector2, b: Vector2, out: Vector2, y: float, rng: RandomNumberGenerator) -> void:
	var stone := SANDSTONE
	var long := a.distance_to(b)
	var mid := (a + b) * 0.5
	k.xf = Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3(mid.x, y, mid.y))  # +z is outward
	k.box(Vector3(0, 3.5, 0), Vector3(long, 7.0, 3.0), stone, "solid", true)
	var x := long * 0.5
	k.quad(Vector3(-x, -2.5, 3.3), Vector3(x, -2.5, 3.3), Vector3(x, 6.4, 1.5), Vector3(-x, 6.4, 1.5), Vector3(0, 0.2, 1), stone.darkened(0.04))
	for s: float in [-1.0, 1.0]:
		k.quad(Vector3(s * x, -2.5, 1.4), Vector3(s * x, -2.5, 3.3), Vector3(s * x, 6.4, 1.5), Vector3(s * x, 6.4, 1.4), Vector3(s, 0, 0), stone.darkened(0.1))
	k.box(Vector3(0, 6.5, 1.55), Vector3(long, 0.3, 0.5), stone.lightened(0.1))
	k.box(Vector3(0, 7.45, 1.25), Vector3(long, 0.9, 0.5), stone.lightened(0.04), "solid", true)
	var n := int(long / 2.6)
	for i in n:
		k.box(Vector3(-x + (i + 0.5) * long / n, 8.2, 1.25), Vector3(1.4, 0.75, 0.52), stone.lightened(0.08), "solid", true)
	for i in int(long / 7.0):  # arrow slits
		var at := -x + (i + 0.5) * long / int(long / 7.0)
		k.box(Vector3(at, 4.2, 1.93), Vector3(0.24, 1.5, 0.3), Color("4b4030"))
		k.box(Vector3(at, 3.2, -1.51), Vector3(0.5, 0.9, 0.04), Color("4b4030"))
	for i in int(long / 1.6):  # stones that stand out from the face
		var h := rng.randf_range(0.2, 5.8)
		var face := 1.5 + (6.4 - h) / 8.9 * 1.8
		var tint := stone.lightened(rng.randf_range(-0.12, 0.08))
		k.box(Vector3(rng.randf_range(-x + 0.6, x - 0.6), h, face - 0.12), Vector3(rng.randf_range(0.6, 1.2), 0.42, 0.34), tint)
		k.box(Vector3(rng.randf_range(-x + 0.6, x - 0.6), rng.randf_range(0.3, 6.4), -1.5), Vector3(rng.randf_range(0.6, 1.2), 0.42, 0.08), tint)
	k.xf = Transform3D.IDENTITY


## Steps up to a walk `h` metres high, climbing toward +z over `run` metres, `w` wide, with a landing at the top.
static func _steps(k: Kit, xf: Transform3D, w: float, h: float, run: float, color: Color) -> void:
	k.xf = xf
	var n := int(h / 0.32)
	for i in n:
		var top := (i + 1) * h / n
		k.box(Vector3(0, top * 0.5 - 0.2, (i + 0.5) * run / n), Vector3(w, top + 0.4, run / n + 0.01), color.lightened(0.03 * (i % 2)))
	var pitch := atan2(h, run)
	k.solids.append([xf * Transform3D(Basis(Vector3.RIGHT, -pitch), Vector3(0, h * 0.5, run * 0.5) - Vector3(0, cos(pitch), -sin(pitch)) * 0.15), Vector3(w, 0.3, Vector2(run, h).length())])
	for i in range(1, 4):  # solid under the steps
		k.solids.append([xf * Transform3D(Basis.IDENTITY, Vector3(0, (h * i / 4.0 - 0.3) * 0.5, run * (i + 0.5) / 4.0)), Vector3(w, h * i / 4.0 - 0.3, run / 4.0)])
	k.box(Vector3(0, h * 0.5 - 0.2, run + 1.2), Vector3(w, h + 0.4, 2.4), color, "solid", false)
	k.solids.append([xf * Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, run + 1.2)), Vector3(w, h, 2.4)])
	k.xf = Transform3D.IDENTITY


static func _fort(big: Kit, near: Kit, c: Vector2, rng: RandomNumberGenerator) -> void:
	var stone := SANDSTONE
	var y := 31.0
	var k := big
	_pave(k, Rect2(c.x - 42, c.y - 40, 84, 80), Color("cdbb94"), rng)
	# south wall with the gate the road comes up to, north wall with a second one, and the long sides
	_rampart(k, c + Vector2(-39, 42), c + Vector2(-7, 42), Vector2(0, 1), y, rng)
	_rampart(k, c + Vector2(7, 42), c + Vector2(39, 42), Vector2(0, 1), y, rng)
	_rampart(k, c + Vector2(-39, -42), c + Vector2(20, -42), Vector2(0, -1), y, rng)
	_rampart(k, c + Vector2(34, -42), c + Vector2(39, -42), Vector2(0, -1), y, rng)
	_rampart(k, c + Vector2(-44, -38), c + Vector2(-44, 38), Vector2(-1, 0), y, rng)
	_rampart(k, c + Vector2(44, -38), c + Vector2(44, 38), Vector2(1, 0), y, rng)
	for gate: Array in [[0.0, 42.0], [27.0, -42.0]]:
		k.xf = Transform3D(Basis.IDENTITY, Vector3(c.x + gate[0], y - 0.05, c.y + gate[1]))
		arch(k, 14.2, 9.0, 7.0, 3.3, 4.4, stone.lightened(0.03))
		k.box(Vector3(0, 9.15, 0), Vector3(14.8, 0.35, 5.0), stone.lightened(0.12))
		for i in 6:
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(-6.0 + i * 2.4, 9.75, s * 2.2), Vector3(1.3, 0.9, 0.5), stone.lightened(0.08))
		for s: float in [-1.0, 1.0]:
			var out := signf(gate[1])
			k.box(Vector3(s * 5.4, 4.2, out * 2.5), Vector3(1.6, 8.6, 0.8), stone.darkened(0.05))  # buttresses, a lantern on each
			k.box(Vector3(s * 5.4, 3.3, out * 3.05), Vector3(0.34, 0.5, 0.34), Color.WHITE, "lamp")
			k.box(Vector3(s * 3.3, 1.75, -out * 3.6), Vector3(0.16, 3.4, 2.6), WOOD.darkened(0.25), "solid", true)  # the doors, swung open
			for h: float in [0.6, 1.8, 3.0]:
				k.box(Vector3(s * 3.2, h, -out * 3.6), Vector3(0.06, 0.16, 2.6), IRON)
	k.xf = Transform3D.IDENTITY
	for n in 4:  # corner towers
		var p := c + Vector2(-44 if n % 2 == 0 else 44, -42 if n < 2 else 42)
		var foot := Vector3(p.x, y, p.y)
		k.tube(foot - Vector3(0, 6.0, 0), foot + Vector3(0, 10.0, 0), 8.0, 5.9, 10, stone.darkened(0.03))
		k.tube(foot + Vector3(0, 9.6, 0), foot + Vector3(0, 10.4, 0), 5.95, 6.7, 10, stone.lightened(0.08))
		k.tube(foot + Vector3(0, 10.4, 0), foot + Vector3(0, 11.3, 0), 6.7, 6.7, 10, stone.lightened(0.04))
		k.tube(foot + Vector3(0, 11.3, 0), foot + Vector3(0, 11.301, 0), 6.7, 0.0, 10, stone.darkened(0.08))
		for i in 10:
			k.xf = Transform3D(Basis(Vector3.UP, TAU * (i + 0.5) / 10.0), foot)
			k.box(Vector3(0, 11.75, 6.1), Vector3(2.0, 0.95, 0.6), stone.lightened(0.08))
			if i % 3 == 0:
				k.box(Vector3(0, 5.5, 6.45), Vector3(0.26, 1.6, 0.4), Color("4b4030"))
		k.xf = Transform3D.IDENTITY
		k.box(foot + Vector3(0, 3.0, 0), Vector3(8.6, 14.0, 8.6), stone, "solid", true)  # what stops a body, inside the round tower
	# the keep
	var keep := Vector3(c.x + 8, y, c.y - 14)
	k.box(keep + Vector3(0, 12.0, 0), Vector3(9, 24, 9), stone, "solid", true)
	k.frustum(keep - Vector3(0, 0.5, 0), Vector2(11.0, 11.0), Vector2(9.0, 9.0), 4.5, stone.darkened(0.05))
	for h: float in [8.0, 15.5]:
		k.box(keep + Vector3(0, h, 0), Vector3(9.4, 0.4, 9.4), stone.lightened(0.1))
	k.frustum(keep + Vector3(0, 22.0, 0), Vector2(9.0, 9.0), Vector2(10.8, 10.8), 1.6, stone.lightened(0.05))
	k.box(keep + Vector3(0, 24.0, 0), Vector3(10.8, 0.8, 10.8), stone.lightened(0.08))
	for face in 4:
		k.xf = Transform3D(Basis(Vector3.UP, face * PI * 0.5), keep)
		for i in 5:
			k.box(Vector3(-4.6 + i * 2.3, 25.0, 5.1), Vector3(1.3, 1.3, 0.6), stone.lightened(0.1))
		for h: float in [6.0, 11.8, 19.0]:
			k.box(Vector3(0, h, 4.52), Vector3(0.7, 1.7, 0.1), Color("4b4030"))
			k.box(Vector3(0, h - 0.95, 4.6), Vector3(1.1, 0.2, 0.3), stone.lightened(0.12))
		for s: float in [-1.0, 1.0]:
			for q in 9:
				k.box(Vector3(s * 4.2, 5.2 + q * 1.9, 4.5), Vector3(0.9 if q % 2 == 0 else 0.6, 0.8, 0.12), stone.lightened(0.14))
	k.xf = Transform3D(Basis.IDENTITY, keep)
	k.box(Vector3(0, 1.5, 5.4), Vector3(2.0, 3.2, 0.3), WOOD.darkened(0.25))
	k.box(Vector3(0, 3.3, 5.3), Vector3(2.8, 0.5, 0.5), stone.lightened(0.12))
	k.tube(Vector3(0, 24.0, 0), Vector3(0, 33.0, 0), 0.12, 0.08, 6, IRON)
	for i in 4:  # the flag, in a wind
		k.quad(Vector3(i * 0.9, 32.7, sin(i * 1.2) * 0.25), Vector3((i + 1) * 0.9, 32.6, sin((i + 1) * 1.2) * 0.25), Vector3((i + 1) * 0.9, 30.7, sin((i + 1) * 1.2) * 0.25), Vector3(i * 0.9, 30.7, sin(i * 1.2) * 0.25), Vector3(0, 0, 1), RED.lightened(0.06 * (i % 2)), "solid", true)
	k.xf = Transform3D.IDENTITY
	# steps up to the walks on the west and east walls
	_steps(k, Transform3D(Basis(Vector3.UP, PI), Vector3(c.x - 41.4, y, c.y + 27.0)), 2.2, 7.0, 12.0, stone.lightened(0.06))
	_steps(k, Transform3D(Basis.IDENTITY, Vector3(c.x + 41.4, y, c.y - 6.0)), 2.2, 7.0, 12.0, stone.lightened(0.06))
	# a covered walk along the inside of the north wall
	for i in 8:
		k.xf = Transform3D(Basis.IDENTITY, Vector3(c.x - 35.5 + i * 5.0, y, c.y - 36.2))
		arch(k, 5.0, 4.5, 3.6, 2.2, 0.7, stone.lightened(0.05))
	k.xf = Transform3D(Basis.IDENTITY, Vector3(c.x - 18.0, y, c.y - 38.2))
	k.box(Vector3(0, 4.62, 0.1), Vector3(40.6, 0.24, 5.0), stone.lightened(0.12), "solid", true)
	k.xf = Transform3D.IDENTITY
	# the yard
	k = near
	k.xf = Transform3D(Basis.IDENTITY, Vector3(c.x - 6, y, c.y + 6))
	for i in 8:  # the well
		var keep_xf := k.xf
		k.xf = keep_xf * Transform3D(Basis(Vector3.UP, TAU * i / 8.0), Vector3.ZERO)
		k.box(Vector3(0, 0.45, 1.25), Vector3(1.1, 1.1, 0.34), stone.darkened(0.06 * (i % 2)))
		k.xf = keep_xf
	k.box(Vector3(0, 0.5, 0), Vector3(2.0, 0.06, 2.0), Color("2f6f86"))
	for s: float in [-1.35, 1.35]:
		k.box(Vector3(s, 1.4, 0), Vector3(0.18, 2.8, 0.18), WOOD)
	k.tube(Vector3(-1.35, 2.2, 0), Vector3(1.35, 2.2, 0), 0.11, 0.11, 7, WOOD.darkened(0.15))
	for s: float in [-1.0, 1.0]:
		k.quad(Vector3(-1.9, 2.5, s * 1.3), Vector3(1.9, 2.5, s * 1.3), Vector3(1.9, 3.3, 0), Vector3(-1.9, 3.3, 0), Vector3(0, 1, s), Color("b9583f"), "solid", true)
	k.solids.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)), Vector3(2.8, 1.0, 2.8)])
	k.xf = Transform3D.IDENTITY
	for gun: Array in [[-13.0, 34.0, 0.0], [13.0, 34.0, 0.0], [-36.0, -6.0, -1.5708], [36.0, 26.0, 1.5708]]:  # old cannon
		k.xf = _at(c + Vector2(gun[0], gun[1]), gun[2])
		k.box(Vector3(0, 0.55, -0.4), Vector3(0.75, 0.4, 2.0), WOOD.darkened(0.15))
		for z: float in [-1.0, 0.3]:
			for s: float in [-0.5, 0.5]:
				_wheel(k, Vector3(s, 0.32, z), 0.32, 0.14)
		k.tube(Vector3(0, 0.95, -1.4), Vector3(0, 1.15, 1.4), 0.32, 0.2, 9, IRON)
		k.tube(Vector3(0, 1.14, 1.3), Vector3(0, 1.16, 1.55), 0.26, 0.26, 9, IRON)
		k.tube(Vector3(0, 1.16, 1.55), Vector3(0, 1.16, 1.551), 0.26, 0.0, 9, TYRE)
		k.block(Vector3(0, 0.65, 0), Vector3(1.1, 1.3, 2.9))
		for i in 6:
			k.tube(Vector3(1.0 + (i % 3) * 0.26, 0.0, -0.9 + (i / 3) * 0.26), Vector3(1.0 + (i % 3) * 0.26, 0.24, -0.9 + (i / 3) * 0.26), 0.13, 0.09, 6, IRON)
	_tent(k, _at(c + Vector2(2, 24), 1.2), 4.4, 5.6, 2.7, OLIVE)
	_tent(k, _at(c + Vector2(-8, 27), 0.3), 4.4, 5.6, 2.7, OLIVE.lightened(0.08))
	_shade(k, _at(c + Vector2(32, 4), PI * 0.5), 7.0, 4.0, false, rng)
	truck(k, _at(c + Vector2(17, 3), 0.5), OLIVE, "flat")
	for s: Array in [[-3.5, 34.0, 0.0], [9.0, 14.0, 0.4], [-22.0, 4.0, 1.3], [26.0, -31.0, 0.2], [-32.0, 32.0, 0.8]]:
		_sandbags(k, _at(c + Vector2(s[0], s[1]), s[2]), 6)
	for s: Array in [[30.0, 6.0], [33.5, 2.5], [-31.0, -20.0], [16.0, 33.5], [-14.0, 6.0], [-33.0, -36.5]]:
		_stack(k, _at(c + Vector2(s[0], s[1]), rng.randf() * TAU), rng)
	for i in 6:
		_drum(k, _at(c + Vector2(36.0 - (i % 3) * 0.72, 13.0 + (i / 3) * 0.72)).origin, OLIVE if i % 2 == 0 else RED)
	for i in 14:  # fallen stone under the north-west tower
		var p := c + Vector2(-36.0 + rng.randf_range(-2.5, 4.0), -32.0 + rng.randf_range(-2.0, 3.0))
		k.xf = _at(p, rng.randf() * TAU, -0.1)
		var size := rng.randf_range(0.4, 1.2)
		k.frustum(Vector3.ZERO, Vector2(size, size * 0.8), Vector2(size * 0.7, size * 0.6), size * 0.7, stone.lightened(rng.randf_range(-0.1, 0.08)))
	k.xf = Transform3D.IDENTITY


# --- the harbour ----------------------------------------------------------------------------

static func _harbour(big: Kit, near: Kit, c: Vector2, rng: RandomNumberGenerator) -> void:
	var deck := Color("b9b3a4")
	var k := big
	var top := 1.7
	k.box(Vector3(c.x, 0.1, c.y - 42), Vector3(150, 3.2, 26), deck, "solid", true)  # the quay, its wall going down into the shore
	_pave(k, Rect2(c.x - 72, c.y - 30, 144, 72), Color("b3ac9d"), rng)
	paved.append(Rect2(c.x - 75, c.y - 55, 150, 26))
	for px: float in [-52.0, 30.0]:
		k.box(Vector3(c.x + px, 1.0, c.y - 92), Vector3(7, 1.4, 76), PLANK.darkened(0.1), "solid", true)
		for i in 38:
			k.box(Vector3(c.x + px, 1.72, c.y - 55.2 - i * 2.0), Vector3(7.1, 0.05, 1.9), PLANK.lightened(rng.randf_range(-0.06, 0.08)))
		for pz in 10:  # piles, and something to tie up to
			for s: float in [-1.0, 1.0]:
				var foot := Vector3(c.x + px + s * 3.4, -5.0, c.y - 58 - pz * 7.8)
				k.tube(foot, foot + Vector3(0, 7.5, 0), 0.3, 0.27, 6, Color("6b5a44"))
	# the crane
	var crane := Vector3(c.x - 8, top, c.y - 44)
	for leg: Vector2 in [Vector2(-4, -4), Vector2(4, -4), Vector2(-4, 4), Vector2(4, 4)]:
		k.tube(crane + Vector3(leg.x, 0, leg.y), crane + Vector3(leg.x * 0.5, 15, leg.y * 0.5), 0.42, 0.34, 6, YELLOW)
		k.box(crane + Vector3(leg.x, 0.35, leg.y), Vector3(1.5, 0.8, 1.9), IRON, "solid", true)
	for h: Array in [[5.0, 3.35], [10.0, 2.65]]:
		for face in 4:
			k.xf = Transform3D(Basis(Vector3.UP, face * PI * 0.5), crane)
			var r: float = h[1]
			k.tube(Vector3(-r, h[0], r), Vector3(r, h[0], r), 0.16, 0.16, 5, YELLOW.darkened(0.08))
			k.tube(Vector3(-r, h[0], r), Vector3(r * 0.8, h[0] + 4.6, r * 0.8), 0.11, 0.11, 4, YELLOW.darkened(0.12))
	k.xf = Transform3D(Basis(Vector3.UP, 0.5), crane)
	k.tube(Vector3(0, 15, 0), Vector3(0, 16.2, 0), 2.6, 2.6, 12, IRON)
	k.box(Vector3(0, 17.8, 0.8), Vector3(4.4, 3.2, 6.4), YELLOW)
	k.box(Vector3(0, 17.6, 4.7), Vector3(4.0, 2.4, 1.6), Color("8f8a7e"))  # the counterweight
	k.box(Vector3(1.4, 17.4, -3.2), Vector3(1.7, 2.0, 1.8), YELLOW.lightened(0.1))
	k.box(Vector3(1.4, 17.7, -3.3), Vector3(1.75, 1.0, 1.7), GLASS)
	k.box(Vector3(0, 19.5, 0.8), Vector3(4.7, 0.2, 6.7), YELLOW.darkened(0.2))
	var root := Vector3(0, 18.4, -2.0)
	var tip := Vector3(0, 31.0, -25.0)
	for o: Vector2 in [Vector2(-0.8, 0), Vector2(0.8, 0), Vector2(0, 1.3)]:  # the boom, a lattice of three
		k.tube(root + Vector3(o.x, o.y, 0), tip + Vector3(o.x * 0.3, o.y * 0.3, 0), 0.14, 0.1, 5, YELLOW)
	for i in 12:
		var a := root.lerp(tip, i / 12.0)
		var b := root.lerp(tip, (i + 1) / 12.0)
		var wa := lerpf(0.8, 0.24, i / 12.0)
		var wb := lerpf(0.8, 0.24, (i + 1) / 12.0)
		for s: float in [-1.0, 1.0]:
			k.tube(a + Vector3(s * wa, 0, 0), b + Vector3(0, wb * 1.6, 0), 0.05, 0.05, 3, YELLOW.darkened(0.1))
			k.tube(a + Vector3(0, wa * 1.6, 0), b + Vector3(s * wb, 0, 0), 0.05, 0.05, 3, YELLOW.darkened(0.1))
	k.tube(Vector3(0, 19.6, 3.0), tip + Vector3(0, 0.3, 0), 0.04, 0.04, 3, TYRE)
	k.tube(tip, Vector3(0, 9.6, -25.0), 0.04, 0.04, 3, TYRE)
	k.box(Vector3(0, 9.2, -25.0), Vector3(0.6, 0.9, 0.5), YELLOW)
	k.tube(Vector3(0, 8.8, -25.0), Vector3(0, 8.1, -25.0), 0.1, 0.16, 5, IRON)
	k.xf = Transform3D.IDENTITY
	for b: Array in [[-59.0, -98.0, 0.0, 14.0, 0, true], [-45.0, -82.0, PI, 11.0, 1, true], [-45.0, -112.0, 0.1, 9.0, 2, false], [36.5, -84.0, PI, 13.0, 1, true], [23.0, -104.0, 0.0, 15.0, 0, true], [36.5, -112.0, 0.0, 9.0, 3, false], [23.0, -82.0, 0.0, 10.0, 3, true]]:
		boat(k, Vector3(c.x + b[0], -1.15, c.y + b[1]), b[2], b[3], PAINTS[b[4]], b[5])
	for i in 8:
		_container(k, Transform3D(Basis.IDENTITY, Vector3(c.x + 41.0 + (i % 4) * 7.4, top + (i / 4) * 2.62, c.y - 38.5)), PAINTS[(i * 3) % 4])
	_container(k, Transform3D(Basis(Vector3.UP, 0.25), Vector3(c.x - 62, top, c.y - 38)), PAINTS[1])
	_container(k, Transform3D(Basis(Vector3.UP, 1.4), Vector3(c.x - 54, top, c.y - 35)), PAINTS[2])
	# two arms of rock that shelter the boats, a light at the end of each
	for arm: Array in [[Vector2(-74, -50), Vector2(-88, -110), Vector2(-42, -150), RED], [Vector2(74, -50), Vector2(80, -112), Vector2(18, -152), Color("5fa36a")]]:
		var from: Vector2 = arm[0]
		var bend: Vector2 = arm[1]
		var end: Vector2 = arm[2]
		for i in 26:
			var t := i / 25.0
			var p := c + from.lerp(bend, t).lerp(bend.lerp(end, t), t)
			for n in 3:
				var o := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
				var size := rng.randf_range(3.0, 5.0)
				k.xf = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x + o.x, -5.0, p.y + o.y))
				k.frustum(Vector3.ZERO, Vector2(size * 1.5, size * 1.4), Vector2(size * 0.6, size * 0.55), rng.randf_range(4.6, 6.0), Color("a9a59a").lightened(rng.randf_range(-0.1, 0.06)))
			k.xf = Transform3D(Basis.IDENTITY, Vector3(p.x, 0.0, p.y))
			k.block(Vector3(0, -1.6, 0), Vector3(6.0, 4.4, 6.0))
		k.xf = Transform3D(Basis.IDENTITY, Vector3(c.x + end.x, 0.4, c.y + end.y))
		k.tube(Vector3.ZERO, Vector3(0, 5.0, 0), 0.9, 0.6, 8, PALE)
		k.tube(Vector3(0, 2.0, 0), Vector3(0, 3.4, 0), 0.8, 0.72, 8, arm[3])
		k.box(Vector3(0, 5.4, 0), Vector3(0.8, 0.8, 0.8), Color.WHITE, "lamp")
		k.tube(Vector3(0, 5.8, 0), Vector3(0, 6.5, 0), 0.8, 0.0, 8, arm[3])
		k.xf = Transform3D.IDENTITY
	k = near
	for i in 15:  # along the quay's edge
		var x := -70.0 + i * 10.0
		if absf(x + 52.0) < 5.0 or absf(x - 30.0) < 5.0:
			continue
		_bollard(k, Vector3(c.x + x, top, c.y - 54.2))
		k.tube(Vector3(c.x + x + 4.0, 0.6, c.y - 55.35), Vector3(c.x + x + 4.0, 0.6, c.y - 55.0), 0.6, 0.6, 9, TYRE)  # a tyre for a fender
	k.box(Vector3(c.x, top + 0.03, c.y - 52.6), Vector3(146, 0.02, 0.2), YELLOW)
	for s: float in [-5.6, 5.6]:  # the crane's rails
		k.box(Vector3(c.x, top + 0.04, c.y - 44.0 + s * 0.72), Vector3(120, 0.06, 0.12), IRON)
	for i in 9:  # bays painted on the yard
		var p := c + Vector2(-20.0 + i * 3.4, -17.0)
		k.box(Vector3(p.x, 1.65, p.y), Vector3(0.14, 0.02, 6.0), PALE)
	truck(k, _at(c + Vector2(-17.0, -15.5), PI), PAINTS[1], "flat")
	truck(k, _at(c + Vector2(4.4, -16.0), 0.1), YELLOW, "flat")
	_forklift(k, Transform3D(Basis(Vector3.UP, 2.4), Vector3(c.x + 22, top, c.y - 36)))
	for s: Array in [[14.0, -36.0], [16.4, -37.0], [-24.0, -35.0], [-26.5, -36.5], [-40.0, -40.0], [66.0, -46.0]]:
		_stack(k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(c.x + s[0], top, c.y + s[1])), rng)
	for s: Array in [[-44.0, -14.0], [44.0, -14.0], [28.0, 10.0], [-14.0, 26.0], [48.0, 26.0], [-46.0, 30.0]]:
		if _open("Harbour", c, c + Vector2(s[0], s[1]), 2.0):
			_stack(k, _at(c + Vector2(s[0], s[1]), rng.randf() * TAU), rng)
	for i in 5:  # lobster pots and nets by the west pier
		k.xf = Transform3D(Basis(Vector3.UP, 0.2 * i), Vector3(c.x - 45.0 + (i % 3) * 1.1, top + 0.3 + (i / 3) * 0.6, c.y - 50.5))
		k.box(Vector3.ZERO, Vector3(0.95, 0.55, 0.6), Color("7a8f6a") if i % 2 == 0 else WOOD)
		k.box(Vector3.ZERO, Vector3(1.0, 0.08, 0.64), WOOD.darkened(0.2))
	k.xf = Transform3D.IDENTITY
	k.mound(Vector3(c.x - 40.5, top, c.y - 50.0), 1.5, 0.7, 7, 2, Color("4f8f8a"), rng)
	for i in 6:
		_drum(k, Vector3(c.x + 10.0 + (i % 3) * 0.72, top, c.y - 33.0 + (i / 3) * 0.72), PAINTS[(i / 2) % 4])
	_low_wall(k, c + Vector2(-66, 41), c + Vector2(66, 41), 1.1, Color("cbbf9f"), rng)
	var way := 0.0  # where the road comes in
	for x in range(-60, 61):
		if _road_gap(c + Vector2(x, 41.0)) < _road_gap(c + Vector2(way, 41.0)):
			way = x
	for s: float in [-1.0, 1.0]:  # gateposts
		k.xf = _at(c + Vector2(way + s * 5.6, 41.0))
		k.box(Vector3(0, 1.2, 0), Vector3(1.0, 3.4, 1.0), Color("cbbf9f"), "solid", true)
		k.box(Vector3(0, 3.0, 0), Vector3(1.3, 0.25, 1.3), PALE)
	k.xf = Transform3D.IDENTITY


# --- the quarry -----------------------------------------------------------------------------

static func _quarry(big: Kit, near: Kit, c: Vector2, rng: RandomNumberGenerator) -> void:
	var pale := Color("d6cfbd")
	var k := big
	for ring in 3:  # cut steps around the pit
		var r := 40.0 + ring * 9.0
		for n in 9:
			if n == 4:  # a second way in, on the far side from the road
				continue
			var a := 0.5 + n * 0.5
			var top := 4.0 + ring * 4.4
			k.xf = Transform3D(Basis(Vector3.UP, -a), Vector3(c.x + cos(a) * r, 0.0, c.y + sin(a) * r))
			k.solids.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, top * 0.5, 0)), Vector3(9.0, top, 22.0)])
			for part in 5:  # as cut: blocks of their own height and depth, in layers
				var z := -8.8 + part * 4.4
				var back := rng.randf_range(0.0, 0.7)
				var tone := pale.darkened(0.05 * ring + rng.randf_range(0.0, 0.09))
				var full := top - rng.randf_range(0.0, 0.3)
				k.box(Vector3(back * 0.5, full * 0.5, z), Vector3(9.0 - back, full, 4.36), tone)
				var face: Vector3 = k.xf * Vector3(-4.5 + back, 0, z)
				for band in int(full / 1.9):
					if 1.4 + band * 1.9 > Island.height(face.x, face.z) + 0.3:
						k.box(Vector3(-4.42 + back, 1.5 + band * 1.9, z), Vector3(0.3, 0.09, 4.4), tone.darkened(0.16))
				if rng.randf() < 0.4:  # drill marks down the face
					for m in 4:
						k.box(Vector3(-4.52 + back, full - 1.0, z - 1.5 + m), Vector3(0.05, 1.7, 0.09), tone.darkened(0.2))
	k.xf = Transform3D.IDENTITY
	# the digger
	k.xf = _at(c + Vector2(-8, 6), 0.0)
	for s: float in [-1.35, 1.35]:
		k.box(Vector3(s, 0.5, 0), Vector3(0.7, 0.9, 4.6), TYRE)
		for i in 9:
			k.box(Vector3(s, 0.98, -2.0 + i * 0.5), Vector3(0.76, 0.06, 0.2), IRON)
		for z: float in [-1.8, 1.8]:
			k.tube(Vector3(s - 0.38, 0.5, z), Vector3(s + 0.38, 0.5, z), 0.36, 0.36, 8, IRON)
	k.box(Vector3(0, 1.1, 0), Vector3(1.8, 0.3, 1.8), IRON)
	k.box(Vector3(0, 1.95, 0.7), Vector3(2.9, 1.4, 3.4), YELLOW)
	k.box(Vector3(0, 1.8, 2.5), Vector3(2.7, 1.2, 0.5), IRON)
	k.box(Vector3(-0.85, 2.6, -1.1), Vector3(1.2, 2.0, 1.5), YELLOW.darkened(0.06))
	k.box(Vector3(-0.85, 2.85, -1.15), Vector3(1.24, 1.1, 1.45), GLASS)
	for joint: Array in [[Vector3(0.6, 2.2, -0.9), Vector3(0.6, 5.4, -4.2), 0.34], [Vector3(0.6, 5.5, -4.1), Vector3(0.6, 2.6, -7.0), 0.26]]:
		k.tube(joint[0], joint[1], joint[2], joint[2] * 0.75, 4, YELLOW)
	k.tube(Vector3(0.6, 2.0, -1.4), Vector3(0.6, 4.2, -3.1), 0.1, 0.07, 6, STEEL)
	k.tube(Vector3(0.6, 5.7, -3.2), Vector3(0.6, 4.7, -5.2), 0.09, 0.07, 6, STEEL)
	k.frustum(Vector3(0.6, 1.4, -6.7), Vector2(0.9, 0.7), Vector2(1.4, 1.5), 1.2, IRON)
	for t in 4:
		k.box(Vector3(0.05 + t * 0.36, 1.4, -7.25), Vector3(0.13, 0.4, 0.13), STEEL)
	k.solids.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0.3)), Vector3(3.4, 3.2, 5.0)])
	# the belt that carries the stone up and out
	var low := Vector3(c.x + 11.5, 3.1, c.y + 22)
	var high := Vector3(c.x + 44.5, 14.2, c.y + 22)
	k.xf = Transform3D(Basis(Vector3(0, 0, 1), atan2(high.y - low.y, high.x - low.x)), (low + high) * 0.5)
	var long := low.distance_to(high)
	k.box(Vector3.ZERO, Vector3(long, 0.14, 1.5), TYRE)
	for s: float in [-0.95, 0.95]:
		k.box(Vector3(0, -0.15, s), Vector3(long, 0.5, 0.16), Color("b98a3a"))
		k.box(Vector3(0, 1.0, s * 1.25), Vector3(long, 0.07, 0.07), IRON)
		for i in 12:
			k.box(Vector3(-long * 0.5 + (i + 0.5) * long / 12.0, 0.45, s * 1.25), Vector3(0.07, 1.1, 0.07), IRON)
	for i in 11:
		var size := rng.randf_range(0.4, 0.8)
		k.box(Vector3(-long * 0.46 + i * long * 0.092, 0.05 + size * 0.45, rng.randf_range(-0.3, 0.3)), Vector3(size, size * 0.9, size), pale.darkened(rng.randf_range(0.0, 0.12)))
	k.xf = Transform3D.IDENTITY
	for i in 4:
		var foot := low.lerp(high, 0.24 + i * 0.2)
		for s: float in [-1.0, 1.0]:
			k.tube(Vector3(foot.x, 2.2, foot.z + s * 1.7), foot + Vector3(0, -0.3, s * 0.9), 0.16, 0.13, 5, IRON)
			k.tube(Vector3(foot.x, 2.8, foot.z + s * 1.65), foot + Vector3(0, -1.0, -s * 0.9), 0.07, 0.07, 4, IRON)
	k.frustum(low + Vector3(-1.2, -0.6, 0), Vector2(1.6, 1.6), Vector2(3.6, 3.6), 2.0, Color("b98a3a"))
	k.block(low + Vector3(-1.2, 0.2, 0), Vector3(2.8, 1.8, 2.8))
	for i in 5:  # cut stone waiting to go
		var p := c + Vector2(-22.0 + i * 9.0, -18.0)
		if _road_gap(p) < 5.5:
			continue
		k.xf = _at(p)
		k.solids.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0)), Vector3(5.0, 2.8, 5.0)])
		for x in 2:
			for z in 2:
				for h in 2:
					k.box(Vector3(-1.25 + x * 2.5, 0.66 + h * 1.4, -1.25 + z * 2.5), Vector3(2.44, 1.36, 2.44), Color("f1ecdf").darkened(rng.randf_range(0.0, 0.08)))
	k = near
	for s: Array in [[-26.0, 4.0], [-28.0, -4.0], [20.0, 12.0], [2.0, 27.0], [26.0, -10.0]]:
		k.xf = _at(c + Vector2(s[0], s[1]), rng.randf() * TAU)
		var size := rng.randf_range(1.3, 1.9)
		k.box(Vector3(0, size * 0.4, 0), Vector3(size * 1.3, size * 0.9, size), Color("f1ecdf").darkened(0.05), "solid", true)
	k.xf = Transform3D.IDENTITY
	for s: Array in [[10.0, 27.0, 3.2, 1.7], [15.0, 30.0, 2.6, 1.3], [-20.0, 26.0, 3.0, 1.6], [30.0, 4.0, 2.4, 1.2]]:  # gravel
		var p := _at(c + Vector2(s[0], s[1])).origin
		k.mound(p - Vector3(0, 0.1, 0), s[2], s[3], 9, 3, pale.darkened(0.06), rng)
		k.block(p + Vector3(0, float(s[3]) * 0.35, 0), Vector3(s[2], float(s[3]) * 0.7, s[2]))
	truck(k, _at(c + Vector2(-19, -4), 0.7), YELLOW, "dump")
	truck(k, _at(c + Vector2(26, -20), 1.9), YELLOW, "dump")
	for s: Array in [[-25.0, 14.0], [24.0, 26.0], [18.0, -14.0]]:  # floodlights on masts
		k.xf = _at(c + Vector2(s[0], s[1]))
		k.tube(Vector3(0, -0.3, 0), Vector3(0, 7.0, 0), 0.1, 0.07, 6, IRON)
		k.box(Vector3(0, 7.0, 0), Vector3(1.9, 0.12, 0.12), IRON)
		for x: float in [-0.7, 0.0, 0.7]:
			k.box(Vector3(x, 7.25, 0.08), Vector3(0.45, 0.4, 0.25), Color.WHITE, "lamp")
		k.block(Vector3(0, 1.5, 0), Vector3(0.3, 3.0, 0.3))
	for i in 5:
		_drum(k, _at(c + Vector2(-3.0 + (i % 3) * 0.72, -9.5 + (i / 3) * 0.72)).origin, YELLOW if i % 2 == 0 else IRON)
	for i in 7:  # cones by the way in
		k.xf = _at(c + Vector2(6.0 + i * 1.6, 15.0 + (i % 2) * 0.3))
		k.box(Vector3(0, 0.03, 0), Vector3(0.42, 0.06, 0.42), TYRE)
		k.tube(Vector3(0, 0.04, 0), Vector3(0, 0.62, 0), 0.16, 0.03, 7, Color("f08a2e"))
		k.tube(Vector3(0, 0.26, 0), Vector3(0, 0.38, 0), 0.115, 0.09, 7, PALE)
	k.xf = Transform3D.IDENTITY


# --- the hill village -----------------------------------------------------------------------

static func _village(big: Kit, near: Kit, c: Vector2, rng: RandomNumberGenerator) -> void:
	var stone := Color("cfc2a4")
	var k := big
	_pave(k, Rect2(c.x - 18, c.y - 18, 36, 36), Color("d0c0a0"), rng)
	# the bell tower beside the church
	k.xf = _at(c + Vector2(-7.6, -2.0))
	k.box(Vector3(0, 5.4, 0), Vector3(3.4, 11.4, 3.4), PALE, "solid", true)
	k.box(Vector3(0, 0.3, 0), Vector3(3.8, 1.2, 3.8), stone)
	k.box(Vector3(0, 8.0, 0), Vector3(3.7, 0.3, 3.7), stone)
	k.box(Vector3(0, 11.2, 0), Vector3(3.9, 0.35, 3.9), stone)
	for x: float in [-1.4, 1.4]:
		for z: float in [-1.4, 1.4]:
			k.box(Vector3(x, 12.6, z), Vector3(0.6, 2.6, 0.6), PALE)
	k.tube(Vector3(0, 12.2, 0), Vector3(0, 13.3, 0), 0.75, 0.35, 9, Color("b98a3a"))
	k.box(Vector3(0, 14.0, 0), Vector3(3.8, 0.3, 3.8), stone)
	k.frustum(Vector3(0, 14.1, 0), Vector2(3.9, 3.9), Vector2(0.1, 0.1), 2.8, Color("c8553d"))
	k.box(Vector3(0, 17.4, 0), Vector3(0.12, 1.3, 0.12), IRON)
	k.box(Vector3(0, 17.6, 0), Vector3(0.7, 0.12, 0.12), IRON)
	for face in 4:
		var keep := k.xf
		k.xf = keep * Transform3D(Basis(Vector3.UP, face * PI * 0.5), Vector3.ZERO)
		k.box(Vector3(0, 9.6, 1.72), Vector3(1.3, 1.3, 0.06), Color("fbf7ee"))
		k.box(Vector3(0, 9.75, 1.77), Vector3(0.08, 0.5, 0.03), IRON)
		k.box(Vector3(0.18, 9.6, 1.77), Vector3(0.4, 0.08, 0.03), IRON)
		k.box(Vector3(0, 4.6, 1.72), Vector3(0.6, 1.3, 0.06), GLASS)
		k.xf = keep
	k.xf = Transform3D.IDENTITY
	k = near
	for s: Array in [[15.5, 9.0, 0.0], [-14.5, 11.0, 0.8], [-12.0, -14.0, 0.2]]:
		if _open("Hill Village", c, c + Vector2(s[0], s[1]), 1.5):
			_shade(k, _at(c + Vector2(s[0], s[1]), s[2]), 4.4, 3.2, true, rng)
	for n in 26:  # flower beds and pots along the edge of the square
		var a := TAU * n / 26.0
		var p := c + Vector2(cos(a), sin(a)) * rng.randf_range(17.5, 19.5)
		if _open("Hill Village", c, p, 0.8) and _road_gap(p) > 3.6:
			_blooms(k, _at(p).origin, rng.randf_range(0.8, 1.3), BLOOMS[rng.randi() % 4], rng)
	for n in 60:
		var a := rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * rng.randf_range(20.0, 46.0)
		if n < 24 and _open("Hill Village", c, p, 4.4) and _road_gap(p) > 5.0:
			_cypress(k, p, rng.randf_range(5.0, 8.0))
	for w: Array in [[Vector2(-40, 12), Vector2(-34, 30)], [Vector2(8, 41), Vector2(30, 36)], [Vector2(-42, -26), Vector2(-28, -38)], [Vector2(32, -34), Vector2(42, -20)], [Vector2(-30, 38), Vector2(-12, 43)]]:
		_low_wall(k, c + w[0], c + w[1], 1.1, stone, rng)
	# washing between two houses
	for line: Array in [[Vector2(10.0, 24.5), Vector2(4.5, 26.5)], [Vector2(-24.0, 8.5), Vector2(-23.0, 14.0)]]:
		var a3 := _at(c + line[0], 0.0, 2.4).origin
		var b3 := _at(c + line[1], 0.0, 2.4).origin
		for e: Vector3 in [a3, b3]:
			k.box(e - Vector3(0, 1.3, 0), Vector3(0.09, 2.7, 0.09), WOOD)
		k.tube(a3, b3, 0.015, 0.015, 3, TYRE)
		for i in 5:
			var p := a3.lerp(b3, (i + 0.6) / 5.4)
			var along := (b3 - a3).normalized() * 0.32
			k.quad(p - along, p + along, p + along - Vector3(0, 0.75, 0), p - along - Vector3(0, 0.75, 0), along.cross(Vector3.UP), [PALE, PAINTS[1], BLOOMS[0], PAINTS[2], PALE][i], "solid", true)
	k.xf = _at(c + Vector2(9.0, 12.5))  # the well in the square
	k.tube(Vector3(0, -0.2, 0), Vector3(0, 0.85, 0), 1.0, 1.0, 9, stone)
	k.tube(Vector3(0, 0.85, 0), Vector3(0, 0.86, 0), 1.0, 0.0, 9, Color("2f6f86"))
	for s: float in [-0.95, 0.95]:
		k.box(Vector3(s, 1.2, 0), Vector3(0.13, 2.4, 0.13), WOOD)
	k.frustum(Vector3(0, 2.4, 0), Vector2(2.7, 1.7), Vector2(2.4, 0.1), 0.6, Color("c8553d"))
	k.block(Vector3(0, 0.45, 0), Vector3(1.8, 0.9, 1.8))
	k.xf = Transform3D.IDENTITY


# --- the airstrip ---------------------------------------------------------------------------

static func _airstrip(big: Kit, near: Kit, c: Vector2, rng: RandomNumberGenerator) -> void:
	var k := big
	_pave(k, Rect2(c.x + 4, c.y - 56, 26, 78), Color("8d8f8f"), rng, 0.1)  # higher: the land bends under it
	_pave(k, Rect2(c.x + 22, c.y + 50, 22, 22), Color("8d8f8f"), rng, 0.1)  # higher: the land bends under it
	var lane := Transform3D(Basis(Vector3.UP, 0.42), Vector3(c.x - 22, 5.12, c.y))
	k.xf = lane
	k.box(Vector3.ZERO, Vector3(18.0, 0.2, 200.0), Color("56595c"))
	for s: float in [-8.4, 8.4]:
		k.box(Vector3(s, 0.115, 0), Vector3(0.3, 0.03, 196.0), Color.WHITE)
	for i in 9:
		k.box(Vector3(0, 0.12, -80.0 + i * 20.0), Vector3(0.7, 0.05, 8.0), Color.WHITE)
	for end: float in [-94.0, 94.0]:
		for stripe in 7:
			k.box(Vector3(-6.6 + stripe * 2.2, 0.12, end), Vector3(1.2, 0.05, 8.0), Color.WHITE)
		for mark in 6:  # where tyres have touched down
			k.box(Vector3(-3.0 + mark * 1.2, 0.108, end - signf(end) * rng.randf_range(18.0, 30.0)), Vector3(0.35, 0.02, rng.randf_range(6.0, 14.0)), Color("45484b"))
	k.xf = Transform3D.IDENTITY
	for i in 3:  # fuel tanks inside a low wall
		var foot := Vector3(c.x + 60.0, 3.0, c.y - 60.0 + i * 12.0)
		k.tube(foot, foot + Vector3(0, 8.0, 0), 4.5, 4.5, 14, Color("e9e4d8"))
		k.tube(foot + Vector3(0, 8.0, 0), foot + Vector3(0, 9.2, 0), 4.5, 0.4, 14, Color("d8d2c4"))
		for h: float in [3.4, 5.6, 7.7]:
			k.tube(foot + Vector3(0, h, 0), foot + Vector3(0, h + 0.18, 0), 4.58, 4.58, 14, STEEL)
		k.tube(foot + Vector3(0, 6.2, 0), foot + Vector3(0, 7.1, 0), 4.56, 4.56, 14, RED if i == 1 else YELLOW)
		for rung in 9:
			k.box(foot + Vector3(-4.75, 1.8 + rung * 0.7, 0), Vector3(0.08, 0.06, 0.6), IRON)
		for s: float in [-0.3, 0.3]:
			k.box(foot + Vector3(-4.75, 4.6, s), Vector3(0.08, 7.0, 0.08), IRON)
		k.solids.append([Transform3D(Basis.IDENTITY, foot + Vector3(0, 4.0, 0)), Vector3(7.4, 8.0, 7.4)])
		if i < 2:
			k.tube(foot + Vector3(-3.0, 2.2, 4.0), foot + Vector3(-3.0, 2.2, 8.0), 0.16, 0.16, 6, YELLOW)
	plane(k, _at(c + Vector2(15.0, 25.0), 2.6), RED)
	plane(k, _at(c + Vector2(14.0, -20.0), -1.2), PAINTS[1])
	k = near
	k.xf = lane
	for i in 11:  # lights along the runway
		for s: float in [-9.6, 9.6]:
			var p := k.xf * Vector3(s, 0, -95.0 + i * 19.0)
			var y := Island.height(p.x, p.z)
			k.box(Vector3(s, y - 5.12 + 0.12, -95.0 + i * 19.0), Vector3(0.24, 0.34, 0.24), YELLOW)
			k.box(Vector3(s, y - 5.12 + 0.36, -95.0 + i * 19.0), Vector3(0.18, 0.16, 0.18), Color.WHITE, "lamp")
	k.xf = _at(c + Vector2(6, 62))  # the windsock
	k.tube(Vector3(0, -0.3, 0), Vector3(0, 6.5, 0), 0.08, 0.06, 6, PALE)
	for i in 5:
		k.tube(Vector3(0.1 + i * 0.6, 6.3 - i * 0.07, 0), Vector3(0.7 + i * 0.6, 6.23 - i * 0.07, 0), 0.42 - i * 0.05, 0.37 - i * 0.05, 8, Color("f08a2e") if i % 2 == 0 else PALE)
	k.xf = Transform3D.IDENTITY
	truck(k, _at(c + Vector2(20, -8), 0.2), PALE, "tank")
	truck(k, _at(c + Vector2(48, 62), 1.8), OLIVE, "flat")
	for s: Array in [[24.0, 20.0], [23.0, -25.0], [21.5, -27.0], [44.0, 52.0], [25.5, 52.0]]:
		if _open("Airstrip", c, c + Vector2(s[0], s[1]), 1.6):
			_stack(k, _at(c + Vector2(s[0], s[1]), rng.randf() * TAU), rng)
	for i in 8:
		_drum(k, _at(c + Vector2(24.0 + (i % 4) * 0.72, -52.5 + (i / 4) * 0.72)).origin, PAINTS[i % 2])
	_container(k, _at(c + Vector2(62, 14), 0.3), PAINTS[0])
	_container(k, _at(c + Vector2(64, 19), 0.1), PAINTS[3])
	for s: Array in [[8.0, 4.0, 1.2], [9.0, 40.0, -0.4], [26.0, 40.0, 0.2]]:
		_sandbags(k, _at(c + Vector2(s[0], s[1]), s[2]), 5)
	for f: Array in [[Vector2(78, -76), Vector2(78, 60)], [Vector2(78, -76), Vector2(20, -84)], [Vector2(78, 60), Vector2(24, 84)]]:
		_wire(k, c + f[0], c + f[1])
	for s: Array in [[7.0, -48.0], [7.0, 18.0], [28.0, 48.0]]:
		k.xf = _at(c + Vector2(s[0], s[1]))
		k.tube(Vector3(0, -0.3, 0), Vector3(0, 8.0, 0), 0.11, 0.08, 6, STEEL)
		for x: float in [-0.5, 0.5]:
			k.box(Vector3(x, 8.1, 0), Vector3(0.6, 0.4, 0.3), Color.WHITE, "lamp")
		k.block(Vector3(0, 1.5, 0), Vector3(0.3, 3.0, 0.3))
	k.xf = Transform3D.IDENTITY


## The glass room on the roof of the control tower: `y` is the height of the roof it stands on.
static func tower_cab(k: Kit, base: Transform3D, w: float, d: float, y: float) -> void:
	k.xf = base
	var hx := w * 0.5 - 0.25
	var hz := d * 0.5 - 0.25
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.box(Vector3(x * hx, y + 1.7, z * hz), Vector3(0.3, 3.4, 0.3), IRON)
		k.box(Vector3(x * hx, y + 1.95, 0), Vector3(0.08, 0.08, d - 0.5), IRON)
		k.box(Vector3(0, y + 1.95, x * hz), Vector3(w - 0.5, 0.08, 0.08), IRON)
	k.frustum(Vector3(0, y + 2.9, 0), Vector2(w + 0.2, d + 0.2), Vector2(w + 1.6, d + 1.6), 0.5, Color("2f7f86"), "solid", true)
	k.box(Vector3(0, y + 3.5, 0), Vector3(w + 1.7, 0.2, d + 1.7), PALE)
	k.tube(Vector3(1.5, y + 3.5, 1.5), Vector3(1.5, y + 7.0, 1.5), 0.06, 0.04, 5, IRON)
	k.tube(Vector3(-1.4, y + 3.6, -1.0), Vector3(-1.4, y + 4.6, -1.0), 0.14, 0.14, 6, IRON)
	k.box(Vector3(-1.4, y + 4.9, -1.0), Vector3(2.6, 0.7, 0.25), Color("f08a2e"))
	k.box(Vector3(1.5, y + 7.05, 1.5), Vector3(0.24, 0.24, 0.24), Color.WHITE, "lamp")
	k.xf = Transform3D.IDENTITY


# --- the farm -------------------------------------------------------------------------------

static func _farm(big: Kit, near: Kit, c: Vector2, rng: RandomNumberGenerator) -> void:
	var k := big
	for i in 2:
		var s := _at(c + Vector2(22.0 + i * 7.0, -14.0), 0.0, -0.3).origin
		k.tube(s, s + Vector3(0, 12, 0), 3.0, 3.0, 14, Color("d8d4c8"))
		k.tube(s + Vector3(0, 12, 0), s + Vector3(0, 14, 0), 3.15, 0.4, 14, Color("9aa3a8"))
		for h in 9:
			k.tube(s + Vector3(0, 1.2 + h * 1.3, 0), s + Vector3(0, 1.32 + h * 1.3, 0), 3.06, 3.06, 14, STEEL)
		for side: float in [-0.3, 0.3]:
			k.box(s + Vector3(side, 6.4, 3.12), Vector3(0.08, 11.6, 0.08), IRON)
		for rung in 16:
			k.box(s + Vector3(0, 0.9 + rung * 0.7, 3.12), Vector3(0.6, 0.06, 0.06), IRON)
		k.solids.append([Transform3D(Basis.IDENTITY, s + Vector3(0, 6.0, 0)), Vector3(5.0, 12.0, 5.0)])
	# the wind pump
	k.xf = _at(c + Vector2(-34, -20), 0.0, -0.2)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.tube(Vector3(x * 1.3, 0, z * 1.3), Vector3(x * 0.2, 10, z * 0.2), 0.1, 0.07, 5, IRON)
	for h: Array in [[2.6, 1.02], [5.2, 0.73], [7.8, 0.44]]:
		for face in 4:
			var keep := k.xf
			k.xf = keep * Transform3D(Basis(Vector3.UP, face * PI * 0.5), Vector3.ZERO)
			k.box(Vector3(0, h[0], h[1]), Vector3(float(h[1]) * 2.0, 0.07, 0.07), IRON)
			k.xf = keep
	var hub := k.xf * Transform3D(Basis.IDENTITY, Vector3(0, 10.1, 0.5))
	for blade in 12:
		k.xf = hub * Transform3D(Basis(Vector3(0, 0, 1), TAU * blade / 12.0), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 1.3, 0))
		k.frustum(Vector3(0, -0.8, 0), Vector2(0.22, 0.04), Vector2(0.55, 0.04), 1.7, PALE if blade % 3 != 0 else RED)
	k.xf = hub
	k.box(Vector3(0, 0, -1.6), Vector3(0.06, 0.06, 2.4), IRON)
	k.box(Vector3(0, 0.1, -2.9), Vector3(0.05, 1.0, 1.2), RED)
	# the water tower
	k.xf = _at(c + Vector2(42, 0), 0.0, -0.2)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.tube(Vector3(x * 1.7, 0, z * 1.7), Vector3(x * 1.3, 6.2, z * 1.3), 0.16, 0.14, 5, WOOD)
	for face in 4:
		var keep := k.xf
		k.xf = keep * Transform3D(Basis(Vector3.UP, face * PI * 0.5), Vector3.ZERO)
		k.tube(Vector3(-1.6, 1.2, 1.6), Vector3(1.4, 5.6, 1.35), 0.07, 0.07, 4, WOOD.darkened(0.15))
		k.tube(Vector3(1.6, 1.2, 1.6), Vector3(-1.4, 5.6, 1.35), 0.07, 0.07, 4, WOOD.darkened(0.15))
		k.xf = keep
	k.box(Vector3(0, 6.3, 0), Vector3(4.2, 0.2, 4.2), WOOD)
	k.tube(Vector3(0, 6.4, 0), Vector3(0, 9.4, 0), 1.9, 1.75, 11, PLANK)
	for h: float in [6.9, 7.9, 8.9]:
		k.tube(Vector3(0, h, 0), Vector3(0, h + 0.1, 0), 1.93, 1.92, 11, IRON)
	k.tube(Vector3(0, 9.4, 0), Vector3(0, 10.7, 0), 2.2, 0.0, 11, Color("b9583f"))
	k.solids.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, 3.0, 0)), Vector3(3.6, 6.0, 3.6)])
	k.xf = Transform3D.IDENTITY
	k = near
	for field: Array in [[Vector2(12, -66), Vector2(56, -36), Color("d9b34a"), 0.85], [Vector2(-62, -64), Vector2(-12, -38), Color("6ba34a"), 0.5], [Vector2(48, 14), Vector2(78, 44), Color("d9b34a"), 0.85]]:
		var a: Vector2 = c + field[0]
		var b: Vector2 = c + field[1]
		var z := a.y + 1.2
		while z < b.y - 1.0:
			var x := a.x + 3.0
			while x < b.x - 2.0:
				var p := Vector2(x, z)
				if _road_gap(p) > 5.0 and _open("Farm", c, p, 5.0) and Island.steep(p.x, p.y) < 0.12:
					var crop: Color = field[2]
					k.xf = _at(p)
					if float(field[3]) > 0.7:
						k.frustum(Vector3(0, -0.2, 0), Vector2(5.9, 0.9), Vector2(5.9, 1.15), 0.85, crop.darkened(0.12))
						k.frustum(Vector3(0, 0.65, 0), Vector2(5.9, 1.15), Vector2(5.9, 0.5), 0.35, crop.lightened(rng.randf_range(0.0, 0.1)))
					else:
						k.frustum(Vector3(0, -0.2, 0), Vector2(5.9, 1.3), Vector2(5.9, 0.9), 0.32, Color("8a6a48"))
						for i in 6:
							k.frustum(Vector3(-2.5 + i, 0.1, 0), Vector2(0.75, 0.75), Vector2(0.3, 0.3), 0.5, crop.lightened(rng.randf_range(-0.06, 0.1)))
				x += 6.0
			z += 1.9
	k.xf = Transform3D.IDENTITY
	_tractor(k, _at(c + Vector2(-4, 14), 0.9))
	k.xf = _at(c + Vector2(-6.4, 11.4), 0.9)  # its trailer
	k.box(Vector3(0, 0.75, -0.8), Vector3(1.7, 0.14, 2.8), WOOD)
	for s: float in [-0.85, 0.85]:
		k.box(Vector3(s, 1.02, -0.8), Vector3(0.07, 0.4, 2.8), WOOD.darkened(0.1))
		_wheel(k, Vector3(s, 0.42, -0.9), 0.42, 0.24)
	k.box(Vector3(0, 1.15, -0.8), Vector3(1.4, 0.7, 2.2), Color("d9b34a"))
	k.block(Vector3(0, 0.8, -0.8), Vector3(1.8, 1.5, 2.8))
	for s: Array in [[14.0, 10.0, 0.4], [16.2, 11.0, 0.5], [15.2, 13.0, 1.9], [-28.0, 4.0, 0.9], [-30.5, 5.5, 1.1]]:  # round bales
		if not _open("Farm", c, c + Vector2(s[0], s[1]), 1.2):
			continue
		k.xf = _at(c + Vector2(s[0], s[1]), s[2], 0.75)
		k.tube(Vector3(-0.7, 0, 0), Vector3(0.7, 0, 0), 0.85, 0.85, 11, Color("d9b34a"))
		for e: float in [-1.0, 1.0]:
			k.tube(Vector3(e * 0.7, 0, 0), Vector3(e * 0.72, 0, 0), 0.85, 0.0, 11, Color("c79f3c"))
		k.block(Vector3.ZERO, Vector3(1.4, 1.5, 1.5))
	k.xf = Transform3D.IDENTITY
	var pen: Array = [Vector2(-52, -6), Vector2(-34, -6), Vector2(-34, 8), Vector2(-52, 8)]  # a paddock
	for i in 4:
		var a: Vector2 = c + pen[i]
		var b: Vector2 = c + pen[(i + 1) % 4]
		var n := int(a.distance_to(b) / 3.0)
		for s in n:
			if i == 1 and s == 2:
				continue  # the gate
			var p := _at(a.lerp(b, float(s) / n)).origin
			var q := _at(a.lerp(b, float(s + 1) / n)).origin
			for e: Vector3 in [p, q]:
				k.box(e + Vector3(0, 0.45, 0), Vector3(0.16, 1.5, 0.16), WOOD)
			for h: float in [0.45, 0.95]:
				k.tube(p + Vector3(0, h, 0), q + Vector3(0, h, 0), 0.05, 0.05, 4, WOOD.lightened(0.1))
			k.xf = Transform3D(Basis(Vector3.UP, atan2(-(q.z - p.z), q.x - p.x)), (p + q) * 0.5)
			k.block(Vector3(0, 0.5, 0), Vector3(p.distance_to(q), 1.0, 0.12))
			k.xf = Transform3D.IDENTITY
	k.xf = _at(c + Vector2(-44, 0), 0.3)
	k.box(Vector3(0, 0.25, 0), Vector3(2.2, 0.6, 0.8), STEEL)
	k.box(Vector3(0, 0.5, 0), Vector3(2.0, 0.12, 0.6), Color("4fb6d6"))
	k.block(Vector3(0, 0.3, 0), Vector3(2.2, 0.6, 0.8))
	k.xf = Transform3D.IDENTITY
	for i in 5:
		var p := c + Vector2(-10.0 + i * 3.2, -31.0)
		if _open("Farm", c, p, 4.0):
			_cypress(k, p, rng.randf_range(6.0, 8.0))


# --- the resort -----------------------------------------------------------------------------

static func _resort(big: Kit, near: Kit, c: Vector2, rng: RandomNumberGenerator) -> void:
	var tile := Color("f1e6d2")
	var y := 2.6
	var k := big
	_pave(k, Rect2(c.x - 30, c.y - 24, 60, 48), tile, rng)
	# the pool: a raised rim to sit on, and water just under it
	pool = Rect2(c.x - 15.0, c.y - 5.5, 30.0, 15.0)
	k.xf = Transform3D(Basis.IDENTITY, Vector3(c.x, y, c.y + 2))
	k.box(Vector3(0, 0.14, 0), Vector3(28, 0.3, 13), Color("4fc3e0"))
	for n in 9:  # light lying on the water
		k.box(Vector3(rng.randf_range(-11, 11), 0.295, rng.randf_range(-5, 5)), Vector3(rng.randf_range(1.5, 4.0), 0.012, 0.16), Color("a5e6f2"))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0, 0.2, s * 7.0), Vector3(30, 0.5, 1.0), PALE, "solid", true)
		k.box(Vector3(s * 14.5, 0.2, 0), Vector3(1.0, 0.5, 13), PALE, "solid", true)
		k.box(Vector3(0, 0.3, s * 6.47), Vector3(28, 0.18, 0.08), Color("3f8fb0"))
		k.box(Vector3(s * 13.96, 0.3, 0), Vector3(0.08, 0.18, 13), Color("3f8fb0"))
	k.xf = Transform3D.IDENTITY
	# the pier, from the beach out over the water
	k.box(Vector3(c.x + 10, 0.7, c.y + 95), Vector3(3.4, 1.4, 46), PLANK.darkened(0.12), "solid", true)
	k.box(Vector3(c.x + 10, 0.7, c.y + 120), Vector3(10.0, 1.4, 7.0), PLANK.darkened(0.12), "solid", true)
	for i in range(1, 22):
		k.box(Vector3(c.x + 10, 1.42, c.y + 73.2 + i * 2.0), Vector3(3.5, 0.05, 1.85), PLANK.lightened(rng.randf_range(-0.05, 0.09)))
	for i in 5:
		k.box(Vector3(c.x + 5.9 + i * 2.05, 1.42, c.y + 120), Vector3(1.9, 0.05, 7.1), PLANK.lightened(rng.randf_range(-0.05, 0.09)))
	for i in 7:
		for s: float in [-1.0, 1.0]:
			var foot := Vector3(c.x + 10 + s * 1.8, -5.0, c.y + 78 + i * 6.0)
			k.tube(foot, foot + Vector3(0, 7.4, 0), 0.17, 0.15, 6, WOOD.darkened(0.2))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.tube(Vector3(c.x + 10 + x * 3.6, -5.0, c.y + 120 + z * 2.6), Vector3(c.x + 10 + x * 3.6, 4.2, c.y + 120 + z * 2.6), 0.15, 0.13, 6, WOOD.darkened(0.2))
	k.frustum(Vector3(c.x + 10, 4.0, c.y + 120), Vector2(9.4, 7.4), Vector2(1.0, 0.6), 2.2, Color("c9a868"))
	boat(k, Vector3(c.x + 14.6, -1.2, c.y + 104), 0.0, 8.0, PAINTS[1], false)
	boat(k, Vector3(c.x + 5.6, -1.2, c.y + 98), PI, 7.0, PAINTS[0], false)
	k = near
	for i in 8:  # round the pool
		var x := -12.6 + i * 3.6
		for s: float in [-1.0, 1.0]:
			_lounger(k, Transform3D(Basis(Vector3.UP, PI if s > 0.0 else 0.0), Vector3(c.x + x, y + 0.04, c.y + 2 + s * 9.6)), [PALE, PAINTS[1].lightened(0.3)][i % 2])
		if i % 2 == 0:
			_parasol(k, Vector3(c.x + x + 1.8, y, c.y + 2 + 10.2), PAINTS[(i / 2) % 4])
			_parasol(k, Vector3(c.x + x + 1.8, y, c.y + 2 - 10.2), PAINTS[(i / 2 + 1) % 4])
	for i in 10:  # and on the beach
		var p := _at(c + Vector2(-31.5 + i * 7.0, 34.0 + (i % 2) * 7.0)).origin
		_parasol(k, p, PAINTS[i % 4])
		_lounger(k, Transform3D(Basis(Vector3.UP, 0.1 * (i % 3)), p + Vector3(1.0, 0, 0.3)), PALE)
	for i in 3:  # shaded daybeds
		var xf := _at(c + Vector2(24.0 + i * 8.0, 47.0), 0.0)
		_shade(k, xf, 3.0, 3.0, false, rng)
		k.xf = xf
		k.box(Vector3(0, 0.3, 0), Vector3(2.3, 0.4, 2.2), WOOD)
		k.box(Vector3(0, 0.58, 0), Vector3(2.2, 0.2, 2.1), PALE)
		for s: float in [-0.6, 0.6]:
			k.box(Vector3(s, 0.76, -0.7), Vector3(0.7, 0.2, 0.4), PAINTS[1])
		for s: float in [-1.0, 1.0]:
			k.quad(Vector3(s * 1.45, 2.55, -1.4), Vector3(s * 1.45, 2.55, -0.7), Vector3(s * 1.45, 0.2, -0.9), Vector3(s * 1.45, 0.2, -1.4), Vector3(s, 0, 0), Color("fbf7ee"), "solid", true)
		k.block(Vector3(0, 0.35, 0), Vector3(2.3, 0.7, 2.2))
	k.xf = _at(c + Vector2(-12, 50), 0.0)  # the beach bar
	k.box(Vector3(0, 0.5, 1.4), Vector3(5.6, 1.2, 0.6), WOOD)
	k.box(Vector3(0, 1.13, 1.5), Vector3(6.0, 0.1, 1.0), WOOD.darkened(0.25))
	k.box(Vector3(0, 0.9, -1.4), Vector3(5.0, 2.0, 0.5), WOOD.darkened(0.1))
	for i in 12:
		k.box(Vector3(-2.2 + i * 0.4, 2.05, -1.4), Vector3(0.12, 0.34, 0.12), PAINTS[i % 4])
	for x: float in [-3.0, 3.0]:
		for z: float in [-1.8, 1.8]:
			k.tube(Vector3(x, -0.3, z), Vector3(x, 2.8, z), 0.1, 0.1, 6, WOOD.darkened(0.15))
	k.frustum(Vector3(0, 2.7, 0), Vector2(8.0, 5.6), Vector2(4.5, 0.5), 1.7, Color("c9a868"))
	k.frustum(Vector3(0, 2.5, 0), Vector2(8.2, 5.8), Vector2(8.0, 5.6), 0.25, Color("b08f52"))
	for i in 5:
		k.tube(Vector3(-2.2 + i * 1.1, 0, 2.6), Vector3(-2.2 + i * 1.1, 0.72, 2.6), 0.06, 0.06, 5, WOOD)
		k.tube(Vector3(-2.2 + i * 1.1, 0.72, 2.6), Vector3(-2.2 + i * 1.1, 0.8, 2.6), 0.22, 0.22, 8, PAINTS[0])
		k.tube(Vector3(-2.2 + i * 1.1, 0.8, 2.6), Vector3(-2.2 + i * 1.1, 0.801, 2.6), 0.22, 0.0, 8, PAINTS[0])
	k.block(Vector3(0, 0.6, 1.45), Vector3(5.8, 1.2, 0.8))
	k.block(Vector3(0, 0.9, -1.4), Vector3(5.0, 2.0, 0.5))
	k.xf = _at(c + Vector2(-34, 52), 0.3)  # a net on the sand
	for s: float in [-4.0, 4.0]:
		k.box(Vector3(s, 1.1, 0), Vector3(0.12, 2.8, 0.12), WOOD)
	for i in 5:
		k.box(Vector3(0, 1.5 + i * 0.22, 0), Vector3(8.0, 0.03, 0.03), PALE)
	for i in 20:
		k.box(Vector3(-3.8 + i * 0.4, 1.94, 0), Vector3(0.03, 0.9, 0.03), PALE)
	k.xf = Transform3D.IDENTITY
	for n in 24:
		var p := c + Vector2(-28.0 + (n % 12) * 5.1, -22.6 if n < 12 else 23.2)
		if _open("Resort", c, p, 1.0):
			_blooms(k, _at(p).origin, rng.randf_range(0.9, 1.4), BLOOMS[rng.randi() % 4], rng)
	truck(k, _at(c + Vector2(42, -30), 0.0), PALE, "flat")


# --- the palm forest ------------------------------------------------------------------------

static func _palms(_big: Kit, near: Kit, c: Vector2, rng: RandomNumberGenerator) -> void:
	var stone := Color("cfc6ad")
	var k := near
	for a: Array in [[16.0, -6.0, 0.4, 5.2], [22.0, -8.4, 0.4, 4.2], [-22.0, 22.0, -0.7, 4.6]]:  # what is left of a temple
		k.xf = _at(c + Vector2(a[0], a[1]), a[2], -0.4)
		arch(k, 5.6, a[3], 2.9, 2.2, 0.9, stone.lightened(rng.randf_range(-0.05, 0.05)))
		k.box(Vector3(rng.randf_range(-1.5, 1.5), float(a[3]) + 0.2, 0), Vector3(2.2, 0.5, 1.1), stone.darkened(0.06))
	for a: Array in [[12.0, 2.0, 0.4, 5.0, 1.5], [27.0, -4.0, 1.97, 6.0, 2.2], [-27.0, 16.0, 0.87, 5.0, 1.3], [-16.0, 28.0, -0.7, 4.0, 1.7]]:
		k.xf = _at(c + Vector2(a[0], a[1]), a[2], -0.8)
		for part in 4:
			var h: float = float(a[4]) + rng.randf_range(-0.4, 0.5) + 0.8
			k.box(Vector3((part - 1.5) * float(a[3]) / 4.0, h * 0.5, 0), Vector3(float(a[3]) / 4.0, h, 0.7), stone.lightened(rng.randf_range(-0.08, 0.06)), "solid", true)
	for a: Array in [[14.0, 6.0, 3.6], [18.0, 8.5, 1.4], [22.0, 5.0, 2.6], [-20.0, 14.0, 3.2], [-24.0, 26.0, 1.0]]:  # columns
		var foot := _at(c + Vector2(a[0], a[1]), 0.0, -0.3).origin
		k.box(foot + Vector3(0, 0.35, 0), Vector3(1.3, 0.7, 1.3), stone.darkened(0.08))
		k.tube(foot + Vector3(0, 0.6, 0), foot + Vector3(0, a[2], 0), 0.45, 0.4, 9, stone)
		if float(a[2]) > 3.0:
			k.box(foot + Vector3(0, float(a[2]) + 0.15, 0), Vector3(1.2, 0.35, 1.2), stone.lightened(0.05))
		else:
			k.tube(foot + Vector3(0, a[2], 0), foot + Vector3(0, float(a[2]) + 0.01, 0), 0.4, 0.0, 9, stone.darkened(0.1))
		k.block(foot + Vector3(0, float(a[2]) * 0.5, 0), Vector3(0.9, a[2], 0.9))
	# a camp in the clearing
	_tent(k, _at(c + Vector2(4, 14), 2.2, -0.05), 3.4, 4.2, 2.2, PAINTS[2])
	_tent(k, _at(c + Vector2(-2, 20), 1.2, -0.05), 3.4, 4.2, 2.2, OLIVE)
	k.xf = _at(c + Vector2(4.5, 20))
	for i in 7:
		var a := TAU * i / 7.0
		k.box(Vector3(cos(a) * 0.7, 0.08, sin(a) * 0.7), Vector3(0.34, 0.4, 0.34), Color("8f8a7e"))
	for i in 3:
		k.tube(Vector3(cos(i * 2.1) * 0.5, 0.05, sin(i * 2.1) * 0.5), Vector3(-cos(i * 2.1) * 0.2, 0.5, -sin(i * 2.1) * 0.2), 0.09, 0.07, 5, WOOD.darkened(0.45))
	for a: Array in [[7.4, 21.0, 0.2], [4.0, 23.0, 1.7]]:  # logs to sit on
		k.xf = _at(c + Vector2(a[0], a[1]), a[2], 0.18)
		k.tube(Vector3(0, 0, -1.1), Vector3(0, 0, 1.1), 0.26, 0.24, 8, WOOD.darkened(0.1))
		k.block(Vector3.ZERO, Vector3(0.5, 0.5, 2.2))
	k.xf = Transform3D.IDENTITY
	_stack(k, _at(c + Vector2(9, 15), 0.5), rng)
	_stack(k, _at(c + Vector2(-5, 16), 1.4), rng)
	truck(k, _at(c + Vector2(-7, -14), 0.9), OLIVE, "flat")
	for n in 40:  # ferns under the palms
		var a := rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * rng.randf_range(8.0, 50.0)
		if not _open("Palm Grove", c, p, 2.0) or Island.shore(p.x, p.y) < 12.0 or _road_gap(p) < 4.0:
			continue
		var foot := _at(p).origin
		for i in 6:
			var b := TAU * i / 6.0 + rng.randf()
			var out := Vector3(cos(b), 0, sin(b))
			var side := Vector3(-sin(b), 0, cos(b)) * 0.16
			var knee := foot + out * 0.5 + Vector3(0, 0.6, 0)
			k.quad(foot - side * 0.3, foot + side * 0.3, knee + side, knee - side, Vector3.UP, GREENS[i % 4], "solid", true)
			k.quad(knee - side, knee + side, foot + out * 1.1 + Vector3(0, 0.35, 0) + side * 0.1, foot + out * 1.1 + Vector3(0, 0.35, 0) - side * 0.1, Vector3.UP, GREENS[i % 4].lightened(0.08), "solid", true)
