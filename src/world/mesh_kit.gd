extends RefCounted
## Builds merged, flat-shaded, vertex-coloured meshes from simple shapes, so a whole
## district draws in a handful of calls instead of one call per box.

var xf := Transform3D.IDENTITY  # applied to everything added next
var offset := Vector3.ZERO  # and then moved by this, for a whole model put inside another
var solids: Array = []  # [Transform3D, Vector3]: boxes to collide with
var loose: Array = []  # the same, for small things the bots' walking mesh leaves out: they steer round them
var _tools := {}
var tag := ""  # "road" marks flat pieces laid on the land, for the audit

## With `audit` on, every shape added to any kit is also kept here in world space, so the game can
## work out which ones hang in the air or lie under the ground: [kind, four low corners, four high corners].
static var audit := false
static var pieces: Array = []


func _tool(surface: String) -> SurfaceTool:
	if not _tools.has(surface):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[surface] = st
	return _tools[surface]


## A quad through a-b-c-d in loop order, facing `outward`.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, color: Color, surface := "solid", two_sided := false) -> void:
	a = xf * a + offset
	b = xf * b + offset
	c = xf * c + offset
	d = xf * d + offset
	var n := (b - a).cross(d - a)
	if n.dot(xf.basis * outward) < 0.0:
		var t := b
		b = d
		d = t
		n = -n
	n = n.normalized()
	if audit and tag == "road":
		pieces.append([2, PackedVector3Array([a, b, c, d]), PackedVector3Array()])
	var st := _tool(surface)
	st.set_color(color)
	st.set_normal(n)
	for v: Vector3 in [a, c, b, a, d, c]:
		st.add_vertex(v)
	if two_sided:
		st.set_normal(-n)
		for v: Vector3 in [a, b, c, a, c, d]:
			st.add_vertex(v)


## A box whose top can differ in size from its bottom. `base` is the centre of the bottom face.
func frustum(base: Vector3, bottom: Vector2, top: Vector2, h: float, color: Color, surface := "solid", solid := false) -> void:
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		lo.append(base + Vector3(s.x * bottom.x * 0.5, 0, s.y * bottom.y * 0.5))
		hi.append(base + Vector3(s.x * top.x * 0.5, h, s.y * top.y * 0.5))
	var centre := base + Vector3(0, h * 0.5, 0)
	if audit:
		pieces.append([0, PackedVector3Array([xf * lo[0], xf * lo[1], xf * lo[2], xf * lo[3]]), PackedVector3Array([xf * hi[0], xf * hi[1], xf * hi[2], xf * hi[3]])])
	for i in 4:
		var j := (i + 1) % 4
		var mid := (lo[i] + lo[j] + hi[i] + hi[j]) * 0.25
		quad(lo[i], lo[j], hi[j], hi[i], mid - centre, color, surface)
	quad(hi[0], hi[1], hi[2], hi[3], Vector3.UP, color, surface)
	quad(lo[0], lo[1], lo[2], lo[3], Vector3.DOWN, color, surface)
	if solid:
		solids.append([xf * Transform3D(Basis.IDENTITY, centre), Vector3(maxf(bottom.x, top.x), h, maxf(bottom.y, top.y))])


func box(centre: Vector3, size: Vector3, color: Color, surface := "solid", solid := false) -> void:
	var s := Vector2(size.x, size.z)
	frustum(centre - Vector3(0, size.y * 0.5, 0), s, s, size.y, color, surface, solid)


## A box along z with its four long edges cut off by `cut`, for anything that should not look like a brick.
func prism(centre: Vector3, size: Vector3, cut: float, color: Color, surface := "solid") -> void:
	var x := size.x * 0.5
	var y := size.y * 0.5
	var ring: Array[Vector3] = [Vector3(x, y - cut, 0), Vector3(x - cut, y, 0), Vector3(cut - x, y, 0), Vector3(-x, y - cut, 0), Vector3(-x, cut - y, 0), Vector3(cut - x, -y, 0), Vector3(x - cut, -y, 0), Vector3(x, cut - y, 0)]
	var far := Vector3(0, 0, size.z * 0.5)
	for i in 8:
		var p := centre + ring[i]
		var q := centre + ring[(i + 1) % 8]
		quad(p - far, q - far, q + far, p + far, ring[i] + ring[(i + 1) % 8], color, surface)
	for end: float in [-1.0, 1.0]:
		var o := centre + far * end
		quad(o + ring[0], o + ring[1], o + ring[2], o + ring[3], far * end, color, surface)
		quad(o + ring[0], o + ring[3], o + ring[4], o + ring[7], far * end, color, surface)
		quad(o + ring[7], o + ring[4], o + ring[5], o + ring[6], far * end, color, surface)


## A tapered round tube from `a` to `b`.
func tube(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, color: Color, surface := "solid") -> void:
	var axis := (b - a).normalized()
	if audit:
		var low := xf * (a if (xf * a).y <= (xf * b).y else b)
		var high := xf * (b if (xf * a).y <= (xf * b).y else a)
		pieces.append([1, PackedVector3Array([low, low, low, low]), PackedVector3Array([high, high, high, high])])
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		quad(a + d0 * r0, a + d1 * r0, b + d1 * r1, b + d0 * r1, d0 + d1, color, surface)


## A low-poly dome with slightly uneven facets, for hills and headlands.
func mound(centre: Vector3, radius: float, h: float, sides: int, rings: int, color: Color, rng: RandomNumberGenerator) -> void:
	var grid: Array = []
	for j in rings + 1:
		var row: Array[Vector3] = []
		var phi := PI * 0.5 * j / rings
		for i in sides:
			var a := TAU * i / sides
			var wobble := 1.0 + rng.randf_range(-0.14, 0.14) * float(j > 0 and j < rings)
			row.append(centre + Vector3(cos(a) * cos(phi) * radius * wobble, sin(phi) * h * wobble, sin(a) * cos(phi) * radius * wobble))
		grid.append(row)
	for j in rings:
		for i in sides:
			var i2 := (i + 1) % sides
			var p: Vector3 = grid[j][i]
			var shade := color.lightened(rng.randf_range(-0.05, 0.07))
			quad(p, grid[j][i2], grid[j + 1][i2], grid[j + 1][i], p - centre + Vector3(0, radius * 0.3, 0), shade)


## One mesh with a surface per material name used so far.
func commit(materials: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for surface: String in _tools:
		var st: SurfaceTool = _tools[surface]
		st.set_material(materials[surface])
		st.commit(mesh)
	return mesh


## A box that stops bodies and shots, but is not part of the walking mesh.
func block(centre: Vector3, size: Vector3) -> void:
	loose.append([xf * Transform3D(Basis.IDENTITY, centre), size])


## One static body holding every loose box, on the layer of rocks and trunks.
func make_loose() -> StaticBody3D:
	var body := make_body(loose)
	body.collision_layer = 32
	return body


## One static body holding every solid box.
func make_body(boxes := solids) -> StaticBody3D:
	var body := StaticBody3D.new()
	for s: Array in boxes:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = s[1]
		col.shape = shape
		col.transform = s[0]
		body.add_child(col)
	return body
