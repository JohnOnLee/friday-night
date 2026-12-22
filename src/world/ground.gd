extends RefCounted
## What is underfoot, and whether there is a roof overhead: footsteps and gunshots sound by it.

const Island := preload("res://src/world/island.gd")
const SURFACES := ["sand", "grass", "dirt", "stone", "wood"]
const WORLD := 1

static var vaults := {}  # each way over, by its navigation link: how high the thing in the way stands
static var doors: Array = []  # doorways of houses that stand askew: [one side, the other]
static var stairs: Array = []  # the same houses' stairs, too narrow for it when askew: four corners each
static var paved: Array[Rect2] = []  # the paved yards of the areas
static var houses: Array = []  # every building's footprint: [middle, width, depth, yaw]


static func in_house(p: Vector3) -> bool:
	for b: Array in houses:
		var off: Vector3 = p - b[0]
		if absf(off.x) > 16.0 or absf(off.z) > 16.0:
			continue
		var local := off.rotated(Vector3.UP, -float(b[3]))
		if absf(local.x) < float(b[1]) * 0.5 and absf(local.z) < float(b[2]) * 0.5:
			return true
	return false


## Whether somebody standing at `p` has a ceiling close over them.
static func roofed(p: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, 5.0, 0), WORLD)
	for hit in 2:  # the player is on the same layer as the scenery: look past them
		var got := space.intersect_ray(q)
		if got.is_empty():
			return false
		if not got["collider"] is CharacterBody3D:
			return true
		q.exclude = [got["rid"]]
	return false


## One of SURFACES, for feet at `p`.
static func surface(p: Vector3, space: PhysicsDirectSpaceState3D) -> String:
	if in_house(p):
		return "wood" if roofed(p, space) else "stone"  # boards on every floor, stone on the roof
	var here := Vector2(p.x, p.z)
	if p.x > 59.5 and p.x < 90.0 and p.y < 0.6:
		return "sand"  # the town's beach, past the sea wall
	if Island.TOWN.has_point(here):
		return "stone"
	var land := Island.height(p.x, p.z)
	if p.y > land + 0.6:
		return "stone"  # on a quay, a wall, a pier
	for r in paved:
		if r.has_point(here):
			return "stone"
	for road: Array in Island.ROADS:
		for i in road.size() - 1:
			if here.distance_to(Geometry2D.get_closest_point_to_segment(here, road[i], road[i + 1])) < 2.7:
				return "dirt"
	for b: Array in houses:
		if absf(p.x - b[0].x) < float(b[1]) * 0.5 + 3.5 and absf(p.z - b[0].z) < float(b[2]) * 0.5 + 3.5:
			return "stone"  # the paving round a house
	var tint := Island.tint(p.x, p.z, land, Island.steep(p.x, p.z))
	if tint == Island.SAND:
		return "sand"
	return "stone" if tint == Island.ROCK or tint == Island.STONE else "grass"


## Finds where a bot can climb over what stands in its way - a window sill, a low wall, a barrier - and
## adds each as a link in the walking mesh. It looks across every outer edge of the mesh, a little each
## frame, so it can run while the menu is up. Returns how many it found.
static func add_vaults(parent: Node3D, mesh: NavigationMesh) -> int:
	vaults.clear()
	var space := parent.get_world_3d().direct_space_state
	var points := mesh.get_vertices()
	var edges := {}  # an edge only one polygon has is an outer edge
	for i in mesh.get_polygon_count():
		var poly := mesh.get_polygon(i)
		for n in poly.size():
			var a := poly[n]
			var b := poly[(n + 1) % poly.size()]
			var key := Vector2i(mini(a, b), maxi(a, b))
			edges[key] = -1 if edges.has(key) else i
	var body := SphereShape3D.new()
	body.radius = 0.3
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = body
	fit.collision_mask = WORLD
	var taken := {}
	var links := []
	var done := 0
	for key: Vector2i in edges:
		if edges[key] < 0:
			continue
		var a := points[key.x]
		var b := points[key.y]
		var along := Vector3(b.x - a.x, 0, b.z - a.z)
		var length := along.length()
		if length < 0.3:
			continue
		var out := along.cross(Vector3.UP) / length
		var poly := mesh.get_polygon(edges[key])
		var middle := Vector3.ZERO
		for v in poly:
			middle += points[v] / poly.size()
		if out.dot(a - middle) < 0.0:
			out = -out
		var count := maxi(1, int(length / 0.4))
		for n in count:
			done += 1
			if done % 500 == 0:
				await parent.get_tree().process_frame
			var from := a.lerp(b, (n + 0.5) / count) - out * 0.1
			var cell := Vector3i((from / 0.9).round())
			if taken.has(cell):
				continue
			var way := _way_over(space, fit, from, out)
			if way.is_empty():
				continue
			for x in [-1, 0, 1]:  # one every couple of metres is plenty
				for z in [-1, 0, 1]:
					taken[cell + Vector3i(x, 0, z)] = true
					taken[Vector3i((way["to"] / 0.9).round()) + Vector3i(x, 0, z)] = true  # it goes both ways
			var link := NavigationLink3D.new()
			link.start_position = way["from"]
			link.end_position = way["to"]
			link.navigation_layers = 2  # so a route can be asked for without them
			link.enter_cost = 5.5  # climbing takes a moment: a door as near is the better way
			links.append([link, way["top"]])
	for s: Array in stairs:
		var strip := NavigationMesh.new()
		strip.cell_size = mesh.cell_size
		strip.cell_height = mesh.cell_height
		strip.vertices = PackedVector3Array(s)
		strip.add_polygon(PackedInt32Array([0, 1, 2, 3]))
		var region := NavigationRegion3D.new()
		region.navigation_mesh = strip
		parent.add_child(region)
	for d: Array in doors:  # the mesh loses narrow doors and stairs that stand askew to its squares
		var link := NavigationLink3D.new()
		link.start_position = d[0]
		link.end_position = d[1]
		parent.add_child(link)
	for l: Array in links:  # all at once: every change makes the walking map put itself together again
		parent.add_child(l[0])
		vaults[l[0].get_rid()] = l[1]
	return links.size()


## Over what stands in front of `from`, looking along `out`: where to, and how high. Empty when there is
## nothing there, or it is too high, too deep, or has no level ground behind it.
static func _way_over(space: PhysicsDirectSpaceState3D, fit: PhysicsShapeQueryParameters3D, from: Vector3, out: Vector3) -> Dictionary:
	var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.5, 0), from - Vector3(0, 0.8, 0), WORLD))
	if under.is_empty():
		return {}
	from.y = under["position"].y
	var face := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.4, 0), from + Vector3(0, 0.4, 0) + out * 1.1, WORLD))
	if face.is_empty() or absf(face["normal"].y) > 0.4 or -out.dot(face["normal"]) < 0.9:
		return {}
	var in_at: Vector3 = face["position"] + out * 0.08
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(in_at.x, from.y + 1.25, in_at.z), Vector3(in_at.x, from.y + 0.4, in_at.z), WORLD))
	if top.is_empty() or top["position"].y - from.y > 1.15:
		return {}
	for deep: float in [0.9, 1.3, 1.7]:
		var to: Vector3 = face["position"] + out * deep
		var land := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(to.x, from.y + 1.2, to.z), Vector3(to.x, from.y - 0.8, to.z), WORLD))
		if land.is_empty() or land["normal"].y < 0.8 or absf(land["position"].y - from.y) > 0.45 or land["position"].y < -0.2:
			continue
		to.y = land["position"].y
		fit.transform = Transform3D(Basis.IDENTITY, to + Vector3(0, 0.5, 0))
		if not space.intersect_shape(fit, 1).is_empty():
			continue
		# A ducked body has to pass over the top the whole way.
		var high: float = top["position"].y + 0.36
		fit.transform = Transform3D(Basis.IDENTITY, Vector3(from.x, high, from.z))
		fit.motion = Vector3(to.x - from.x, 0, to.z - from.z)
		var got := space.cast_motion(fit)
		var clear: bool = got[0] >= 1.0 and space.intersect_shape(fit, 1).is_empty()
		fit.motion = Vector3.ZERO
		if clear:
			return {"from": from, "to": to, "top": float(top["position"].y)}
	return {}
