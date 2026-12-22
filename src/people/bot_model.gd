extends RefCounted
## What a bot looks like: a body, legs that bend at the knee, and arms that hold its gun. Every mesh is
## built once and shared by all the bots, so fifty of them cost no more to make than one.
##
## The body stays inside the hit zones set in bot.gd: what is seen is what can be hit. A red hat is what
## marks an enemy from far off, whatever shape it has.

const Kit := preload("res://src/world/mesh_kit.gd")
const GunModel := preload("res://src/guns/gun_model.gd")
const UNIFORM := Color("3b4a5c")
const WEB := Color("2a3441")
const STRAP := Color("56606c")
const SKIN := Color("e0b48c")
const RED := Color("d9534a")
const BOOT := Color("23201e")
const GLOVE := Color("2b2d31")
const PLATE := Color("4d86c4")
const LOOKS := 3
const SHOULDER := Vector3(0, 1.4, 0)  # the arms and the gun turn up and down about this
const GUN_AT := Vector3(0.1, -0.09, -0.36)  # the gun, from the shoulder
const HIP := 0.9
const KNEE := 0.44

static var _made := {}


static func body(look: int) -> ArrayMesh:
	var make := func(k: Kit) -> void:
		k.frustum(Vector3(0, 0.88, 0), Vector2(0.37, 0.24), Vector2(0.38, 0.24), 0.14, UNIFORM.darkened(0.12))  # hips
		k.frustum(Vector3(0, 1.0, 0), Vector2(0.37, 0.23), Vector2(0.47, 0.27), 0.3, UNIFORM)
		k.frustum(Vector3(0, 1.3, 0), Vector2(0.47, 0.27), Vector2(0.42, 0.24), 0.13, UNIFORM)
		k.frustum(Vector3(0, 1.43, 0), Vector2(0.42, 0.24), Vector2(0.2, 0.18), 0.06, UNIFORM.lightened(0.05))
		k.box(Vector3(0, 0.985, 0), Vector3(0.4, 0.05, 0.265), BOOT)  # belt
		k.box(Vector3(0, 0.985, -0.135), Vector3(0.05, 0.04, 0.012), STRAP)
		k.box(Vector3(0.17, 0.95, 0.02), Vector3(0.07, 0.12, 0.13), WEB)
		k.frustum(Vector3(0, 1.08, -0.135), Vector2(0.32, 0.05), Vector2(0.3, 0.04), 0.3, WEB)  # webbing
		for x: float in [-0.1, 0.0, 0.1]:
			k.box(Vector3(x, 1.115, -0.165), Vector3(0.08, 0.12, 0.04), STRAP.darkened(0.2))
			k.box(Vector3(x, 1.165, -0.17), Vector3(0.084, 0.03, 0.044), STRAP)
		for s: float in [-0.13, 0.13]:
			k.box(Vector3(s, 1.4, -0.128), Vector3(0.05, 0.14, 0.02), STRAP)
			k.box(Vector3(s, 1.472, 0.0), Vector3(0.05, 0.02, 0.25), STRAP)
		k.frustum(Vector3(0, 1.04, 0.165), Vector2(0.34, 0.1), Vector2(0.3, 0.08), 0.36, WEB)  # pack
		k.box(Vector3(0, 1.14, 0.225), Vector3(0.24, 0.14, 0.04), WEB.lightened(0.08))
		k.tube(Vector3(-0.17, 1.44, 0.165), Vector3(0.17, 1.44, 0.165), 0.05, 0.05, 7, STRAP)  # a rolled mat on top
		k.tube(Vector3(0, 1.45, 0.005), Vector3(0, 1.57, 0.0), 0.062, 0.058, 8, SKIN.darkened(0.12))  # neck
		# head
		k.frustum(Vector3(0, 1.52, -0.012), Vector2(0.17, 0.19), Vector2(0.235, 0.235), 0.08, SKIN)
		k.frustum(Vector3(0, 1.6, -0.005), Vector2(0.235, 0.235), Vector2(0.24, 0.24), 0.16, SKIN)
		k.box(Vector3(0, 1.635, -0.13), Vector3(0.04, 0.055, 0.03), SKIN.darkened(0.08))
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(0.122 * s, 1.655, 0.01), Vector3(0.018, 0.06, 0.045), SKIN.darkened(0.1))
			if look != 1:
				k.box(Vector3(0.055 * s, 1.675, -0.125), Vector3(0.036, 0.024, 0.008), Color("22262b"))
				k.box(Vector3(0.055 * s, 1.703, -0.126), Vector3(0.05, 0.011, 0.01), Color("4a3527"))
		k.box(Vector3(0, 1.572, -0.112), Vector3(0.07, 0.01, 0.01), Color("9c6450"))
		match look:
			0:  # a cap with a peak
				k.box(Vector3(0, 1.68, 0.06), Vector3(0.246, 0.1, 0.13), Color("4a3527"))
				k.frustum(Vector3(0, 1.735, 0.0), Vector2(0.27, 0.27), Vector2(0.235, 0.235), 0.11, RED)
				k.xf = Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 1.742, -0.175))
				k.box(Vector3.ZERO, Vector3(0.22, 0.016, 0.12), RED.darkened(0.22))
				k.xf = Transform3D.IDENTITY
			1:  # a helmet and goggles
				k.frustum(Vector3(0, 1.7, 0.005), Vector2(0.285, 0.29), Vector2(0.28, 0.285), 0.07, RED)
				k.frustum(Vector3(0, 1.77, 0.005), Vector2(0.28, 0.285), Vector2(0.17, 0.18), 0.085, RED)
				for s: float in [-1.0, 1.0]:
					k.box(Vector3(0.13 * s, 1.67, 0.03), Vector3(0.03, 0.1, 0.1), RED.darkened(0.15))
					k.box(Vector3(0.122 * s, 1.6, -0.02), Vector3(0.012, 0.09, 0.02), WEB)
				k.box(Vector3(0, 1.675, -0.128), Vector3(0.2, 0.06, 0.03), WEB)
				k.box(Vector3(0, 1.675, -0.145), Vector3(0.17, 0.042, 0.006), Color("e0a04a"))
			_:  # a knitted hat and a scarf
				k.frustum(Vector3(0, 1.72, 0.0), Vector2(0.27, 0.27), Vector2(0.268, 0.268), 0.045, RED.lightened(0.12))
				k.frustum(Vector3(0, 1.765, 0.0), Vector2(0.255, 0.255), Vector2(0.15, 0.15), 0.09, RED)
				k.frustum(Vector3(0, 1.485, -0.005), Vector2(0.25, 0.24), Vector2(0.2, 0.21), 0.06, STRAP)
	return _once("body%d" % look, make)


## The plate over the chest and back, shown only while it still stops rounds.
static func vest() -> ArrayMesh:
	return _once("vest", func(k: Kit) -> void:
		k.frustum(Vector3(0, 1.19, -0.17), Vector2(0.34, 0.07), Vector2(0.28, 0.06), 0.23, PLATE)
		k.box(Vector3(0, 1.31, -0.208), Vector3(0.18, 0.08, 0.012), Color("a9cbe6"))
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(0.13 * s, 1.475, -0.01), Vector3(0.075, 0.035, 0.27), PLATE.darkened(0.15))
			k.box(Vector3(0.215 * s, 1.2, 0.0), Vector3(0.045, 0.16, 0.24), PLATE.darkened(0.25)))


static func thigh() -> ArrayMesh:
	return _once("thigh", func(k: Kit) -> void:
		var cloth := UNIFORM.darkened(0.2)
		k.frustum(Vector3(0, -KNEE, 0), Vector2(0.135, 0.15), Vector2(0.185, 0.21), KNEE + 0.02, cloth)
		k.box(Vector3(0, -0.21, 0.0), Vector3(0.186, 0.11, 0.13), cloth.lightened(0.07)))  # a pocket


static func shin() -> ArrayMesh:
	return _once("shin", func(k: Kit) -> void:
		var cloth := UNIFORM.darkened(0.2)
		k.frustum(Vector3(0, -0.36, 0.005), Vector2(0.115, 0.13), Vector2(0.137, 0.155), 0.38, cloth)
		k.prism(Vector3(0, 0.0, -0.075), Vector3(0.11, 0.11, 0.04), 0.03, WEB)  # knee pad
		k.box(Vector3(0, -0.34, 0.005), Vector3(0.135, 0.13, 0.15), BOOT)
		k.frustum(Vector3(0, -0.44, -0.035), Vector2(0.135, 0.26), Vector2(0.125, 0.2), 0.075, BOOT)
		k.box(Vector3(0, -0.45, -0.035), Vector3(0.145, 0.022, 0.275), BOOT.lightened(0.12)))


## Both arms and the gun of that shape in their hands, about the shoulder.
static func arms(shape: String) -> ArrayMesh:
	return _once("arms_" + shape, func(k: Kit) -> void:
		var hands: Array = GunModel.HANDS[shape]
		var grip: Vector3 = GUN_AT + hands[0]
		var hold: Vector3 = hands[1]
		hold.z = maxf(hold.z, -0.17)  # no further out than its arm is long
		hold += GUN_AT
		_arm(k, Vector3(0.265, -0.005, 0.0), Vector3(0.325, -0.235, -0.06), grip, false)
		_arm(k, Vector3(-0.265, -0.005, 0.0), Vector3(-0.285, -0.22, -0.2), hold, true)
		k.offset = GUN_AT
		GunModel.build(shape, k, k, k)
		k.offset = Vector3.ZERO)


static func _arm(k: Kit, shoulder: Vector3, elbow: Vector3, at: Vector3, under: bool) -> void:
	k.tube(shoulder + Vector3(0, 0.055, 0), shoulder.lerp(elbow, 0.25), 0.05, 0.08, 7, UNIFORM.lightened(0.05))
	k.tube(shoulder.lerp(elbow, 0.2), elbow, 0.078, 0.058, 7, UNIFORM.lightened(0.05))
	k.tube(elbow - (elbow - shoulder).normalized() * 0.05, elbow + (elbow - shoulder).normalized() * 0.025, 0.066, 0.045, 7, WEB)  # elbow pad
	GunModel.hand(k, at, elbow, under, GLOVE, UNIFORM.lightened(0.08), 0.043, 0.055)


static func _once(name: String, make: Callable) -> ArrayMesh:
	if not _made.has(name):
		var k := Kit.new()
		make.call(k)
		_made[name] = k.commit({"solid": null})
	return _made[name]
