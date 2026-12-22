extends RefCounted
## What stands in the rooms. Each piece is drawn with its back at z = 0 and its front toward +z, then set
## against a wall. Doors, windows, the foot of the stair and the way between them stay clear, because the
## bots' walking mesh does not know about furniture: they steer round it, as they do round rocks.

const Kit := preload("res://src/world/mesh_kit.gd")
const WOOD := Color("9a6b42")
const DARK := Color("4a3a2e")
const PALE := Color("efe6d6")
const STEEL := Color("8b949b")
const IRON := Color("3d4750")
const GREEN := Color("4f9d4a")
const CLOTH := [Color("3f7f88"), Color("c8693f"), Color("5d8a4c"), Color("8a4f6d"), Color("3f6fa8"), Color("d9a441")]
const BOOKS := [Color("c8553d"), Color("3f8fb0"), Color("d9a441"), Color("5fa36a"), Color("8a6bb0"), Color("efe6d6")]
const T := 0.25  # how thick a house's walls are
## How much wall each piece takes, and how far it stands out.
const WIDE := {
	"sofa": 2.0, "shelf": 1.2, "table": 1.7, "desk": 1.5, "wardrobe": 1.3, "dresser": 1.3, "fridge": 0.8, "stove": 0.7, "goods": 1.8,
	"bunk": 2.1, "guns": 1.8, "locker": 1.2, "rack": 2.6, "bench": 2.0, "boxes": 1.6, "console": 2.0, "plant": 0.6, "bar": 2.4, "cot": 2.1, "map": 1.8,
}


## Every floor of a house `w` by `d`, standing at `base`. `kind` says what the building is for.
static func furnish(k: Kit, base: Transform3D, w: float, d: float, floors: int, floor_h: float, kind: String) -> void:
	var rng := RandomNumberGenerator.new()  # its own chance, so that no other thing on the island moves
	rng.seed = hash(Vector3i(base.origin.round())) + 5
	var hx := w * 0.5 - T
	var hz := d * 0.5 - T
	for f in floors:
		var y := f * floor_h + (0.08 if f == 0 else 0.0)
		var stair := -1.0 if f % 2 == 0 else 1.0
		var cloth: Color = CLOTH[rng.randi() % CLOTH.size()]
		var use := _use(kind, f)
		# Along the side wall away from the stair, from the back corner to the window. Upstairs that side
		# has the hole the last stair came up through, so things stand with their backs to its rail.
		var side := -stair
		var from := -hz + 0.12
		var to := -hz + 0.8 * (d - 2.0 * T) - 1.0
		var wall_x := side * hx
		if f > 0:
			wall_x = side * (hx - 1.82)
			from = -hz + 2.1
			to = -hz + 5.0
			if w < 9.5:
				to = from  # no room to pass
			_piece(k, base, Vector3(side * (hx - 0.75), y, -hz + 0.02), 0.0, "wardrobe" if use == "bedroom" else "boxes", 1.3, cloth, rng)
		_line(k, base, y, wall_x, -side * PI * 0.5, from, to, _along(use, w, rng), cloth, rng)
		# Against the back wall, between its two openings.
		var gap := w * 0.4 - (1.35 if f == 0 else 1.2)
		var at := Vector3(-0.075 if f == 0 else 0.0, y, -hz)
		match use:
			"kitchen":
				_piece(k, base, at, 0.0, "counter", clampf(gap - 0.5, 0.9, 4.2), cloth, rng)
			"bedroom", "guest":
				_piece(k, base, at, 0.0, "bed", 1.55 if gap > 2.1 else 1.0, cloth, rng)
				if gap > 3.0:
					for s: float in [-1.0, 1.0]:
						_piece(k, base, at + Vector3(s * 1.15, 0, 0), 0.0, "stand", 0.5, cloth, rng)
			"shop":
				_piece(k, base, at, 0.0, "goods", clampf(gap - 0.5, 0.9, 4.4), cloth, rng)
			"barracks":
				_piece(k, base, at, 0.0, "locker", clampf(gap - 0.5, 0.9, 3.6), cloth, rng)
			"armoury":
				_piece(k, base, at, 0.0, "guns", clampf(gap - 0.5, 0.9, 3.0), cloth, rng)
			"store":
				_piece(k, base, at, 0.0, "rack", clampf(gap - 0.5, 0.9, 5.2), cloth, rng)
			"lobby", "bar":
				_piece(k, base, at, 0.0, "bar", clampf(gap - 0.5, 0.9, 4.0), cloth, rng)
			"tower":
				_piece(k, base, at, 0.0, "console", clampf(gap - 0.4, 0.9, 3.0), cloth, rng)
			_:
				_piece(k, base, at, 0.0, "shelf", clampf(gap - 0.5, 0.9, 2.4), cloth, rng)
		# The front wall, between the door and each window: something low and shallow.
		if w >= 11.0:
			for s: float in [-1.0, 1.0]:
				_piece(k, base, Vector3(s * (0.15 * w + 0.075), y, hz), PI, "chest" if use in ["store", "barracks", "armoury", "tower"] else ["low", "plant", "low"][rng.randi() % 3], minf(0.3 * w - 2.2, 1.6), cloth, rng)
		# The middle: a rug to cross, and in a big room something to go round.
		if use in ["kitchen", "bedroom", "guest", "lobby", "living"]:
			var rug := Vector2(minf(w * 0.32, 3.4), minf(d * 0.26, 2.4))
			var mid := Vector3(0.0 if f == 0 else -side * 0.1 * w, y + 0.012, 0.1 * d)
			k.xf = base
			k.box(mid, Vector3(rug.x, 0.02, rug.y), cloth.darkened(0.12))
			k.box(mid + Vector3(0, 0.008, 0), Vector3(rug.x - 0.3, 0.02, rug.y - 0.3), cloth.lightened(0.18))
			k.box(mid + Vector3(0, 0.016, 0), Vector3(rug.x - 0.7, 0.02, rug.y - 0.7), cloth)
		if w >= 14.0 and d >= 10.0 and f == 0:
			var big := Vector3(0.3 * w, y, 0.0)
			if use == "store":
				for spot: Vector2 in ([Vector2(0.29, -0.08), Vector2(0.27, 0.16), Vector2(-0.2, 0.2)] if w > 17.0 else [Vector2(0.27, 0.0)]):
					_piece(k, base, Vector3(spot.x * w, y, spot.y * d), rng.randf_range(-0.15, 0.15), "pallet", 1.3, cloth, rng)
			elif use == "barracks" or use == "lobby":
				_piece(k, base, big, PI * 0.5, "long table", 2.4, cloth, rng)
			else:
				_piece(k, base, big, PI * 0.5, "dining", 1.5, cloth, rng)
		if w >= 18.0 and use == "lobby":  # two sofas face to face, away from the stair's foot and the window
			var seats := Vector3(-0.27 * w, y, 0.13 * d)
			_piece(k, base, seats + Vector3(0, 0, 1.9), PI, "sofa", 2.0, cloth, rng)
			_piece(k, base, seats - Vector3(0, 0, 1.9), 0.0, "sofa", 2.0, cloth, rng)
			k.xf = base * Transform3D(Basis.IDENTITY, seats)
			k.box(Vector3(0, 0.02, 0), Vector3(3.0, 0.02, 2.4), cloth.lightened(0.18))
			k.box(Vector3(0, 0.4, 0), Vector3(1.2, 0.07, 0.6), WOOD)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * 0.45, 0.19, 0), Vector3(0.08, 0.36, 0.5), DARK)
			k.block(Vector3(0, 0.22, 0), Vector3(1.2, 0.44, 0.6))
		elif w >= 18.0 and use == "guest":  # more beds, each with a screen at its head
			for s: float in [-1.0, 1.0]:
				var head := Vector3(s * 0.26 * w, y, -0.04 * d)
				k.xf = base * Transform3D(Basis.IDENTITY, head - Vector3(0, 0, 0.06))
				k.box(Vector3(0, 0.8, 0), Vector3(3.0, 1.6, 0.08), PALE)
				for e: float in [-1.5, 0.0, 1.5]:
					k.box(Vector3(e, 0.82, 0), Vector3(0.09, 1.68, 0.13), WOOD)
				k.block(Vector3(0, 0.8, 0), Vector3(3.0, 1.6, 0.12))
				_piece(k, base, head, 0.0, "bed", 1.55, cloth, rng)
				for e: float in [-1.15, 1.15]:
					_piece(k, base, head + Vector3(e, 0, 0), 0.0, "stand", 0.5, cloth, rng)
		# On the walls, over what stands there.
		if use in ["kitchen", "bedroom", "guest", "lobby", "living", "shop"]:
			k.xf = base * Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * hx, y + 1.95, from + 1.4)) if f == 0 else base * Transform3D(Basis.IDENTITY, Vector3(0, y + 2.2, -hz))
			_picture(k, rng)
			if f == 0:
				k.xf = base * Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * hx, y + 2.05, from + 2.7))
				_picture(k, rng)
	k.xf = Transform3D.IDENTITY


## What a floor of each kind of building is used for.
static func _use(kind: String, f: int) -> String:
	match kind:
		"home":
			return ["kitchen", "bedroom", "living"][mini(f, 2)]
		"shop":
			return ["shop", "bedroom", "living"][mini(f, 2)]
		"hotel":
			return "lobby" if f == 0 else "guest"
		"barracks":
			return "barracks"
		"tower":
			return ["office", "office", "tower"][mini(f, 2)]
		"hut":
			return "bar"
	return kind if f == 0 else "office"


static func _along(use: String, w: float, rng: RandomNumberGenerator) -> Array:
	var all: Array
	match use:
		"kitchen":
			all = ["fridge", "table", "sofa", "shelf", "plant"] if rng.randf() < 0.5 else ["shelf", "sofa", "plant", "table"]
		"living":
			all = ["shelf", "sofa", "plant", "desk"]
		"bedroom", "guest":
			all = ["dresser", "desk"]
		"shop":
			all = ["goods", "goods", "boxes", "goods"]
		"barracks":
			all = ["locker", "bunk", "bunk", "bunk"] if w < 14.0 else ["bunk", "bunk", "bunk", "locker"]
		"armoury":
			all = ["guns", "bench", "locker", "boxes"]
		"store":
			all = ["rack", "rack", "boxes", "rack", "boxes"]
		"workshop":
			all = ["bench", "locker", "boxes", "rack"]
		"office", "tower":
			all = ["shelf", "desk", "map", "locker"]
		"lobby":
			all = ["plant", "sofa", "sofa", "plant", "shelf"]
		"bar":
			all = ["boxes", "table", "plant"]
	return all


## Sets pieces side by side along a wall from `from` to `to`, as many as fit, spread evenly.
static func _line(k: Kit, base: Transform3D, y: float, x: float, yaw: float, from: float, to: float, names: Array, cloth: Color, rng: RandomNumberGenerator) -> void:
	var fits: Array = []
	var used := 0.0
	for name: String in names:
		if used + float(WIDE[name]) + 0.12 <= to - from:
			fits.append(name)
			used += float(WIDE[name]) + 0.12
	if fits.is_empty():
		return
	var spare := (to - from - used) / fits.size()
	var z := from
	for name: String in fits:
		var wide: float = WIDE[name]
		_piece(k, base, Vector3(x, y, z + wide * 0.5), yaw, name, wide, cloth, rng)
		z += wide + 0.12 + minf(spare, 0.7)


static func _picture(k: Kit, rng: RandomNumberGenerator) -> void:
	var size := Vector2(rng.randf_range(0.6, 0.95), rng.randf_range(0.45, 0.65))
	k.box(Vector3(0, 0, 0.02), Vector3(size.x, size.y, 0.04), DARK)
	k.box(Vector3(0, 0, 0.045), Vector3(size.x - 0.1, size.y - 0.1, 0.01), Color("a9cbe6"))
	k.box(Vector3(0, -size.y * 0.2, 0.052), Vector3(size.x - 0.1, size.y * 0.32, 0.01), Color("3f8fa8"))
	k.box(Vector3(size.x * 0.2, size.y * 0.05, 0.056), Vector3(size.x * 0.22, size.y * 0.24, 0.01), PALE)


## One piece, `w` wide, with its back at `at`.
static func _piece(k: Kit, base: Transform3D, at: Vector3, yaw: float, name: String, w: float, cloth: Color, rng: RandomNumberGenerator) -> void:
	k.xf = base * Transform3D(Basis(Vector3.UP, yaw), at)
	var h := w * 0.5
	match name:
		"sofa":
			k.box(Vector3(0, 0.24, 0.46), Vector3(w, 0.3, 0.8), cloth.darkened(0.15))
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * (h - 0.1), 0.42, 0.46), Vector3(0.2, 0.5, 0.82), cloth)
				k.box(Vector3(s * (h - 0.2) * 0.5, 0.45, 0.52), Vector3(h - 0.24, 0.14, 0.62), cloth.lightened(0.08))
				k.box(Vector3(s * (h - 0.42), 0.6, 0.36), Vector3(0.34, 0.3, 0.14), PALE)
				k.box(Vector3(s * (h - 0.12), 0.05, 0.75), Vector3(0.08, 0.1, 0.08), DARK)
			k.box(Vector3(0, 0.6, 0.15), Vector3(w, 0.56, 0.22), cloth)
			k.block(Vector3(0, 0.42, 0.45), Vector3(w, 0.84, 0.84))
		"shelf":
			_shelf(k, w, 1.95, 0.34, 5, WOOD.darkened(0.15))
			for row in 4:
				var x := -h + 0.09
				while x < h - 0.14:
					var thick := rng.randf_range(0.04, 0.09)
					if rng.randf() < 0.82:
						var tall := rng.randf_range(0.2, 0.32)
						k.box(Vector3(x + thick * 0.5, 0.1 + row * 0.46 + tall * 0.5, 0.2), Vector3(thick, tall, 0.2), BOOKS[rng.randi() % BOOKS.size()])
					x += thick + 0.012
		"goods":
			_shelf(k, w, 1.9, 0.42, 4, PALE.darkened(0.12))
			for row in 3:
				var n := maxi(2, int(w / 0.42))
				var hue: Color = BOOKS[(row * 2 + rng.randi()) % BOOKS.size()]
				for i in n:
					var x := -h + (i + 0.5) * w / n
					if (i + row) % 3 == 0:
						k.box(Vector3(x, 0.25 + row * 0.6, 0.23), Vector3(0.3, 0.28, 0.3), WOOD.lightened(0.15))
						k.box(Vector3(x, 0.4 + row * 0.6, 0.23), Vector3(0.26, 0.06, 0.26), [Color("f08a2e"), Color("d8423a"), Color("7ab648")][i % 3])
					else:
						for jar: float in [-0.09, 0.09]:
							k.box(Vector3(x + jar, 0.23 + row * 0.6, 0.24), Vector3(0.14, 0.24, 0.2), hue.lightened(0.1 * (i % 2)))
			k.block(Vector3(0, 0.95, 0.21), Vector3(w, 1.9, 0.42))
		"rack":
			_shelf(k, w, 2.3, 0.75, 4, Color("d9722e"))
			for row in 3:
				var n := maxi(1, int(w / 0.85))
				for i in n:
					if rng.randf() < 0.85:
						var size := rng.randf_range(0.42, 0.62)
						k.box(Vector3(-h + (i + 0.5) * w / n, 0.1 + row * 0.73 + size * 0.45, 0.38), Vector3(size + 0.1, size * 0.9, 0.55), [WOOD.lightened(0.15), Color("5a6b3c"), Color("b98a5e")][rng.randi() % 3])
			k.block(Vector3(0, 1.15, 0.38), Vector3(w, 2.3, 0.75))
		"table":  # the short way out from the wall, a chair at each end
			_table(k, Vector3(0, 0, 0.42), Vector2(0.95, 0.74), WOOD.lightened(0.1))
			for s: float in [-1.0, 1.0]:
				_chair(k, Vector3(s * 0.62, 0, 0.42), s * PI * 0.5, cloth)
			_bowl(k, Vector3(0, 0.78, 0.4))
			k.block(Vector3(0, 0.4, 0.42), Vector3(1.6, 0.8, 0.74))
		"dining":
			_table(k, Vector3.ZERO, Vector2(1.7, 0.95), WOOD.lightened(0.1))
			for s: float in [-1.0, 1.0]:
				for x: float in [-0.42, 0.42]:
					_chair(k, Vector3(x, 0, s * 0.62), 0.0 if s > 0.0 else PI, cloth)
			_bowl(k, Vector3(0, 0.78, 0))
			k.block(Vector3(0, 0.4, 0), Vector3(1.7, 0.8, 1.5))
		"long table":
			_table(k, Vector3.ZERO, Vector2(2.4, 0.85), WOOD)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(0, 0.44, s * 0.75), Vector3(2.2, 0.07, 0.3), WOOD.darkened(0.12))
				for x: float in [-0.9, 0.9]:
					k.box(Vector3(x, 0.21, s * 0.75), Vector3(0.08, 0.42, 0.26), WOOD.darkened(0.25))
			for i in 4:
				k.box(Vector3(-0.9 + i * 0.6, 0.79, 0.2 if i % 2 == 0 else -0.2), Vector3(0.22, 0.03, 0.22), PALE)
				k.box(Vector3(-0.7 + i * 0.5, 0.83, 0.0), Vector3(0.09, 0.12, 0.09), STEEL)
			k.block(Vector3(0, 0.4, 0), Vector3(2.4, 0.8, 1.7))
		"counter":  # a kitchen
			var front := PALE if rng.randf() < 0.5 else cloth.lightened(0.25)
			k.box(Vector3(0, 0.44, 0.27), Vector3(w, 0.88, 0.52), front)
			k.box(Vector3(0, 0.06, 0.29), Vector3(w, 0.1, 0.5), DARK)
			k.box(Vector3(0, 0.91, 0.28), Vector3(w + 0.04, 0.06, 0.58), DARK.lightened(0.1))
			var doors := maxi(2, int(w / 0.5))
			for i in doors:
				k.box(Vector3(-h + (i + 0.5) * w / doors, 0.46, 0.535), Vector3(w / doors - 0.05, 0.66, 0.02), front.darkened(0.08))
				k.box(Vector3(-h + (i + 0.5) * w / doors, 0.72, 0.555), Vector3(0.14, 0.025, 0.025), IRON)
			if w > 1.3:
				k.box(Vector3(-h + 0.35, 0.945, 0.28), Vector3(0.5, 0.015, 0.44), IRON)  # the hob, a pot on it
				k.tube(Vector3(-h + 0.35, 0.95, 0.28), Vector3(-h + 0.35, 1.1, 0.28), 0.12, 0.13, 8, STEEL)
				k.box(Vector3(-h + 0.35, 1.105, 0.28), Vector3(0.2, 0.02, 0.2), STEEL.darkened(0.2))
			k.box(Vector3(h - 0.35, 0.945, 0.28), Vector3(0.46, 0.012, 0.36), STEEL)  # the sink and its tap
			k.box(Vector3(h - 0.35, 0.95, 0.28), Vector3(0.38, 0.012, 0.28), STEEL.darkened(0.35))
			k.box(Vector3(h - 0.35, 1.06, 0.08), Vector3(0.03, 0.24, 0.03), STEEL)
			k.box(Vector3(h - 0.35, 1.18, 0.15), Vector3(0.03, 0.03, 0.16), STEEL)
			k.box(Vector3(0, 1.85, 0.17), Vector3(w * 0.9, 0.6, 0.32), front)
			for i in doors:
				k.box(Vector3((-h + (i + 0.5) * w / doors) * 0.9, 1.85, 0.335), Vector3(w * 0.9 / doors - 0.05, 0.52, 0.015), front.darkened(0.08))
			k.block(Vector3(0, 0.47, 0.28), Vector3(w, 0.94, 0.56))
		"fridge":
			k.box(Vector3(0, 0.9, 0.33), Vector3(0.7, 1.8, 0.62), PALE)
			k.box(Vector3(0, 1.25, 0.65), Vector3(0.66, 0.02, 0.02), STEEL)
			for y: float in [0.95, 1.5]:
				k.box(Vector3(-0.26, y, 0.66), Vector3(0.03, 0.34, 0.04), STEEL)
			k.block(Vector3(0, 0.9, 0.33), Vector3(0.7, 1.8, 0.64))
		"bed":
			k.box(Vector3(0, 0.6, 0.05), Vector3(w + 0.08, 1.05, 0.08), WOOD.darkened(0.15))
			k.box(Vector3(0, 0.2, 1.05), Vector3(w, 0.24, 1.95), WOOD)
			k.box(Vector3(0, 0.4, 1.05), Vector3(w - 0.06, 0.2, 1.9), PALE)
			k.box(Vector3(0, 0.45, 1.36), Vector3(w + 0.02, 0.18, 1.32), cloth)
			k.box(Vector3(0, 0.55, 0.78), Vector3(w + 0.02, 0.03, 0.22), cloth.lightened(0.3))
			for s: float in ([-0.25, 0.25] if w > 1.3 else [0.0]):
				k.box(Vector3(s * w, 0.55, 0.36), Vector3(0.56, 0.14, 0.34), Color("fbf7ee"))
			k.block(Vector3(0, 0.3, 1.02), Vector3(w, 0.6, 2.0))
		"stand":
			k.box(Vector3(0, 0.26, 0.24), Vector3(0.46, 0.52, 0.42), WOOD.darkened(0.08))
			k.box(Vector3(0, 0.36, 0.455), Vector3(0.36, 0.16, 0.02), WOOD.lightened(0.1))
			k.tube(Vector3(0, 0.52, 0.22), Vector3(0, 0.72, 0.22), 0.03, 0.03, 5, IRON)
			k.frustum(Vector3(0, 0.7, 0.22), Vector2(0.26, 0.26), Vector2(0.15, 0.15), 0.2, Color("f6dfa8"))
			k.block(Vector3(0, 0.26, 0.24), Vector3(0.46, 0.52, 0.42))
		"wardrobe":
			k.box(Vector3(0, 1.0, 0.3), Vector3(w, 2.0, 0.56), WOOD)
			k.box(Vector3(0, 2.03, 0.31), Vector3(w + 0.1, 0.07, 0.64), WOOD.darkened(0.2))
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * w * 0.245, 1.05, 0.59), Vector3(w * 0.45, 1.7, 0.03), WOOD.lightened(0.1))
				k.box(Vector3(s * 0.07, 1.05, 0.62), Vector3(0.03, 0.18, 0.04), IRON)
			k.block(Vector3(0, 1.0, 0.3), Vector3(w, 2.0, 0.58))
		"dresser":
			k.box(Vector3(0, 0.42, 0.24), Vector3(w, 0.84, 0.44), WOOD.lightened(0.06))
			for row in 3:
				k.box(Vector3(0, 0.2 + row * 0.25, 0.47), Vector3(w - 0.1, 0.2, 0.02), WOOD.lightened(0.16))
				k.box(Vector3(0, 0.2 + row * 0.25, 0.49), Vector3(0.2, 0.03, 0.03), IRON)
			k.box(Vector3(0.1, 0.92, 0.26), Vector3(0.34, 0.14, 0.2), cloth)
			k.block(Vector3(0, 0.42, 0.24), Vector3(w, 0.84, 0.46))
		"desk":
			_table(k, Vector3(0, 0, 0.35), Vector2(w - 0.1, 0.62), WOOD)
			k.box(Vector3(h - 0.32, 0.45, 0.36), Vector3(0.4, 0.5, 0.52), WOOD.darkened(0.1))
			k.box(Vector3(-0.2, 1.0, 0.22), Vector3(0.52, 0.36, 0.05), IRON)  # a screen, papers, a cup
			k.box(Vector3(-0.2, 1.0, 0.25), Vector3(0.46, 0.3, 0.01), Color("7fc4d6"))
			k.box(Vector3(-0.2, 0.8, 0.22), Vector3(0.18, 0.06, 0.14), IRON)
			k.box(Vector3(0.35, 0.785, 0.4), Vector3(0.24, 0.02, 0.32), Color("fbf7ee"))
			_chair(k, Vector3(-0.15, 0, 0.78), 0.0, cloth)
			k.block(Vector3(0, 0.4, 0.42), Vector3(w - 0.1, 0.8, 0.8))
		"low":
			k.box(Vector3(0, 0.32, 0.18), Vector3(w, 0.6, 0.32), WOOD.darkened(0.05))
			k.box(Vector3(0, 0.64, 0.18), Vector3(w + 0.06, 0.05, 0.36), WOOD.darkened(0.25))
			k.box(Vector3(-w * 0.25, 0.76, 0.18), Vector3(0.14, 0.2, 0.14), cloth)
			k.box(Vector3(w * 0.2, 0.7, 0.18), Vector3(0.3, 0.08, 0.2), PALE)
			k.block(Vector3(0, 0.33, 0.18), Vector3(w, 0.66, 0.34))
		"plant":
			k.frustum(Vector3(0, 0, 0.26), Vector2(0.26, 0.26), Vector2(0.38, 0.38), 0.4, Color("c8693f"))
			k.box(Vector3(0, 0.39, 0.26), Vector3(0.32, 0.03, 0.32), DARK)
			for i in 7:
				var a := TAU * i / 7.0
				var out := Vector3(cos(a), 0, sin(a))
				var tip := Vector3(0, 0.95 + 0.16 * (i % 3), 0.26) + out * 0.2
				var lean := Vector3(-sin(a), 0, cos(a)) * 0.07
				k.quad(Vector3(0, 0.4, 0.26) - lean * 0.4, Vector3(0, 0.4, 0.26) + lean * 0.4, tip + lean, tip - lean, out + Vector3.UP * 0.3, GREEN.darkened(0.05 * (i % 3)), "solid", true)
		"bunk":
			for x: float in [-h + 0.05, h - 0.05]:
				for z: float in [0.06, 0.86]:
					k.box(Vector3(x, 0.9, z), Vector3(0.07, 1.8, 0.07), IRON)
			for y: float in [0.42, 1.3]:
				k.box(Vector3(0, y, 0.46), Vector3(w - 0.08, 0.07, 0.8), IRON)
				k.box(Vector3(0, y + 0.1, 0.46), Vector3(w - 0.16, 0.14, 0.74), Color("5a6b3c"))
				k.box(Vector3(-h + 0.32, y + 0.2, 0.46), Vector3(0.36, 0.1, 0.5), PALE)
			k.block(Vector3(0, 0.9, 0.46), Vector3(w, 1.8, 0.88))
		"locker":
			var n := maxi(2, int(w / 0.45))
			for i in n:
				var x := -h + (i + 0.5) * w / n
				k.box(Vector3(x, 0.95, 0.24), Vector3(w / n - 0.03, 1.9, 0.44), Color("6f7f86") if i % 2 == 0 else Color("63737b"))
				k.box(Vector3(x, 1.55, 0.465), Vector3(w / n * 0.55, 0.16, 0.01), IRON)
				k.box(Vector3(x + w / n * 0.28, 1.0, 0.475), Vector3(0.03, 0.14, 0.03), PALE)
			k.block(Vector3(0, 0.95, 0.24), Vector3(w, 1.9, 0.46))
		"guns":
			k.box(Vector3(0, 1.1, 0.04), Vector3(w, 1.5, 0.08), WOOD.darkened(0.2))
			k.box(Vector3(0, 0.28, 0.2), Vector3(w, 0.5, 0.36), Color("5a6b3c"))
			var n := int(w / 0.28)
			for i in n:
				var x := -h + (i + 0.5) * w / n
				k.box(Vector3(x, 0.78, 0.16), Vector3(0.05, 0.34, 0.09), WOOD if i % 2 == 0 else Color("3c4427"))
				k.box(Vector3(x, 1.1, 0.15), Vector3(0.05, 0.36, 0.07), IRON)
				k.box(Vector3(x, 1.5, 0.15), Vector3(0.025, 0.46, 0.025), IRON.darkened(0.2))
				k.box(Vector3(x, 1.02, 0.21), Vector3(0.035, 0.05, 0.12), IRON)
			k.box(Vector3(0, 1.4, 0.12), Vector3(w, 0.05, 0.1), WOOD)
			k.block(Vector3(0, 0.95, 0.19), Vector3(w, 1.9, 0.38))
		"bench":
			k.box(Vector3(0, 0.88, 0.33), Vector3(w, 0.08, 0.64), WOOD)
			for x: float in [-h + 0.1, h - 0.1]:
				k.box(Vector3(x, 0.43, 0.33), Vector3(0.1, 0.86, 0.56), WOOD.darkened(0.2))
			k.box(Vector3(0, 0.24, 0.33), Vector3(w - 0.2, 0.05, 0.5), WOOD.darkened(0.1))
			k.box(Vector3(0, 1.55, 0.03), Vector3(w, 0.8, 0.05), WOOD.lightened(0.1))  # a board with tools hung on it
			for i in 6:
				k.box(Vector3(-h + 0.25 + i * (w - 0.5) / 5.0, 1.6 - 0.05 * (i % 2), 0.075), Vector3(0.05, 0.3 + 0.06 * (i % 3), 0.03), STEEL if i % 2 == 0 else Color("c8553d"))
			k.box(Vector3(h - 0.35, 1.0, 0.4), Vector3(0.24, 0.18, 0.3), Color("3f6fa8"))  # a vice
			k.box(Vector3(-0.3, 0.98, 0.33), Vector3(0.44, 0.14, 0.24), Color("c8553d"))
			k.block(Vector3(0, 0.46, 0.33), Vector3(w, 0.92, 0.66))
		"boxes":
			for b: Array in [[-0.3, 0.3, 0.36, 0.6], [0.36, 0.27, 0.33, 0.54], [-0.22, 0.8, 0.34, 0.42]]:
				var c := WOOD.lightened(0.05 + 0.12 * rng.randf())
				k.box(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[3] if b[1] < 0.5 else 0.4, b[3]), c)
				k.box(Vector3(b[0], b[1], b[2]), Vector3(b[3] + 0.02, 0.07, b[3] + 0.02), c.darkened(0.2))
			k.block(Vector3(0, 0.3, 0.34), Vector3(1.24, 0.6, 0.6))
		"chest":
			k.box(Vector3(0, 0.22, 0.24), Vector3(w * 0.9, 0.4, 0.42), Color("5a6b3c"))
			k.box(Vector3(0, 0.45, 0.24), Vector3(w * 0.9 + 0.04, 0.08, 0.46), Color("4a5832"))
			for s: float in [-0.3, 0.3]:
				k.box(Vector3(s * w, 0.38, 0.47), Vector3(0.08, 0.12, 0.03), STEEL)
			k.block(Vector3(0, 0.25, 0.24), Vector3(w * 0.9, 0.5, 0.44))
		"pallet":
			k.box(Vector3(0, 0.06, 0), Vector3(1.3, 0.12, 1.1), WOOD.darkened(0.25))
			var mark: Color = [Color("b98a5e"), Color("5a6b3c"), Color("3f8fb0")][rng.randi() % 3]
			for y in 2:
				for x: float in [-0.31, 0.31]:
					k.box(Vector3(x, 0.4 + y * 0.52, 0), Vector3(0.6, 0.5, 1.0), mark.lightened(rng.randf_range(0.0, 0.12)))
			k.box(Vector3(0, 0.64, 0), Vector3(1.24, 0.06, 1.02), PALE)
			k.block(Vector3(0, 0.6, 0), Vector3(1.3, 1.2, 1.1))
		"bar":
			k.box(Vector3(0, 0.5, 0.95), Vector3(w, 1.0, 0.45), WOOD)
			k.box(Vector3(0, 1.03, 0.97), Vector3(w + 0.1, 0.07, 0.6), WOOD.darkened(0.3))
			for i in maxi(2, int(w / 0.5)):
				k.box(Vector3(-h + (i + 0.5) * w / maxi(2, int(w / 0.5)), 0.5, 1.185), Vector3(0.36, 0.7, 0.02), WOOD.lightened(0.12))
			for y: float in [1.35, 1.8]:  # bottles, or keys, on the wall behind
				k.box(Vector3(0, y, 0.12), Vector3(w * 0.9, 0.05, 0.24), WOOD.darkened(0.2))
				for i in int(w / 0.22):
					k.box(Vector3(-h * 0.88 + (i + 0.5) * w * 0.88 / int(w / 0.22), y + 0.14, 0.12), Vector3(0.08, 0.24, 0.08), BOOKS[(i + int(y * 3.0)) % BOOKS.size()])
			k.box(Vector3(h - 0.35, 1.14, 0.95), Vector3(0.3, 0.16, 0.24), IRON)
			k.block(Vector3(0, 0.53, 0.95), Vector3(w, 1.06, 0.5))
		"console":
			k.box(Vector3(0, 0.4, 0.4), Vector3(w, 0.8, 0.6), Color("5f7076"))
			k.box(Vector3(0, 0.84, 0.42), Vector3(w + 0.04, 0.06, 0.7), IRON)
			for i in maxi(2, int(w / 0.6)):
				var x := -h + (i + 0.5) * w / maxi(2, int(w / 0.6))
				k.box(Vector3(x, 1.12, 0.22), Vector3(0.48, 0.42, 0.06), IRON)
				k.box(Vector3(x, 1.12, 0.255), Vector3(0.42, 0.34, 0.01), Color("5fd0b0") if i % 2 == 0 else Color("7fc4d6"))
				for b in 3:
					k.box(Vector3(x - 0.12 + b * 0.12, 0.885, 0.6), Vector3(0.06, 0.03, 0.06), [Color("d9534a"), Color("f2d34f"), Color("5fa36a")][b])
			k.block(Vector3(0, 0.5, 0.4), Vector3(w, 1.0, 0.66))
		"map":
			k.box(Vector3(0, 1.5, 0.03), Vector3(w, 1.1, 0.05), WOOD.darkened(0.2))
			k.box(Vector3(0, 1.5, 0.06), Vector3(w - 0.12, 0.98, 0.01), Color("7fc4d6"))
			k.box(Vector3(0.05, 1.5, 0.068), Vector3(w * 0.6, 0.5, 0.01), Color("9bbf58"))
			k.box(Vector3(-0.2, 1.42, 0.075), Vector3(w * 0.3, 0.28, 0.01), Color("d9c79c"))
			for pin: Vector2 in [Vector2(-0.3, 1.5), Vector2(0.25, 1.62), Vector2(0.1, 1.35)]:
				k.box(Vector3(pin.x, pin.y, 0.085), Vector3(0.05, 0.05, 0.03), Color("d9534a"))
			k.box(Vector3(0, 0.4, 0.2), Vector3(w * 0.8, 0.8, 0.36), WOOD.darkened(0.05))
			k.block(Vector3(0, 0.4, 0.2), Vector3(w * 0.8, 0.8, 0.38))
	k.xf = Transform3D.IDENTITY


static func _shelf(k: Kit, w: float, h: float, deep: float, boards: int, c: Color) -> void:
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * (w * 0.5 - 0.025), h * 0.5, deep * 0.5), Vector3(0.05, h, deep), c)
	for i in boards:
		k.box(Vector3(0, 0.08 + i * (h - 0.1) / (boards - 1), deep * 0.5), Vector3(w - 0.08, 0.04, deep), c.lightened(0.08))
	k.box(Vector3(0, h * 0.5, 0.015), Vector3(w, h, 0.03), c.darkened(0.2))
	if deep < 0.4:
		k.block(Vector3(0, h * 0.5, deep * 0.5), Vector3(w, h, deep))


static func _table(k: Kit, at: Vector3, size: Vector2, c: Color) -> void:
	k.box(at + Vector3(0, 0.74, 0), Vector3(size.x, 0.06, size.y), c)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(at + Vector3(sx * (size.x * 0.5 - 0.07), 0.36, sz * (size.y * 0.5 - 0.07)), Vector3(0.08, 0.72, 0.08), c.darkened(0.15))


## A chair facing away from +z: `yaw` turns its back toward +z of the frame.
static func _chair(k: Kit, at: Vector3, yaw: float, c: Color) -> void:
	var keep := k.xf
	k.xf = keep * Transform3D(Basis(Vector3.UP, yaw), at)
	k.box(Vector3(0, 0.45, 0), Vector3(0.42, 0.06, 0.42), c)
	k.box(Vector3(0, 0.75, 0.19), Vector3(0.42, 0.3, 0.05), c)
	for sx: float in [-0.17, 0.17]:
		k.box(Vector3(sx, 0.22, -0.16), Vector3(0.05, 0.44, 0.05), WOOD.darkened(0.2))
		k.box(Vector3(sx, 0.45, 0.19), Vector3(0.05, 0.88, 0.05), WOOD.darkened(0.2))
	k.xf = keep


static func _bowl(k: Kit, at: Vector3) -> void:
	k.frustum(at, Vector2(0.14, 0.14), Vector2(0.32, 0.32), 0.09, Color("3f8fb0"))
	for o: Vector2 in [Vector2(-0.06, 0.02), Vector2(0.06, 0.05), Vector2(0.01, -0.07)]:
		k.box(at + Vector3(o.x, 0.12, o.y), Vector3(0.1, 0.1, 0.1), Color("f08a2e"))
