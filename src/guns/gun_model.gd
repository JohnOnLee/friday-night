extends RefCounted
## The shape of every gun, in one place: the one in the player's hands, in a bot's, and on the ground
## are the same. A gun points along -z with its grip under the origin, in metres.

const Kit := preload("res://src/world/mesh_kit.gd")
const METAL := Color("2f353b")
const DARK := Color("1c1f22")
const EDGE := Color("454d55")  # worn edges and small bright parts
const OLIVE := Color("6b7446")
const TAN := Color("a08a5e")
const WOOD := Color("7a5334")
const BRASS := Color("d9b44a")
const GLASS := Color("3f6fa8")
## Where the two hands go: [on the grip, under the barrel].
const HANDS := {
	"rifle": [Vector3(0, -0.085, 0.075), Vector3(0, -0.05, -0.28)], "pistol": [Vector3(0, -0.08, 0.02), Vector3(-0.02, -0.1, 0.0)],
	"smg": [Vector3(0, -0.08, 0.055), Vector3(0, -0.06, -0.14)], "sniper": [Vector3(0, -0.085, 0.105), Vector3(0, -0.05, -0.2)],
	"shotgun": [Vector3(0, -0.085, 0.085), Vector3(0, -0.06, -0.36)], "lmg": [Vector3(0, -0.09, 0.095), Vector3(0, -0.07, -0.3)],
}

static var _whole := {}


## The gun in one piece, built once and shared by every bot and every gun on the ground.
static func whole(shape: String, looks: Array = []) -> ArrayMesh:
	var name := shape + "+".join(looks)
	if not _whole.has(name):
		var k := Kit.new()
		build(shape, k, k, k, looks)
		_whole[name] = k.commit({"solid": null})
	return _whole[name]


## Where a sight sits on each gun: [height of the top it stands on, how far along].
const TOPS := {"rifle": [0.04, -0.02], "pistol": [0.036, 0.0], "smg": [0.065, -0.05], "shotgun": [0.037, -0.05], "lmg": [0.059, -0.1]}
const DOT_UP := 0.031  # from there to the middle of a dot sight's window


## What a modified gun has on it: "dot", "x4", "grip" and "mag" from weapons.gd.
static func _fit(shape: String, k: Kit, mg: Kit, looks: Array) -> void:
	if "dot" in looks:
		var y := float(TOPS[shape][0])
		var z := float(TOPS[shape][1])
		k.box(Vector3(0, y + 0.004, z), Vector3(0.03, 0.01, 0.05), DARK)
		for side: float in [-0.0195, 0.0195]:
			k.box(Vector3(side, y + DOT_UP, z), Vector3(0.003, 0.046, 0.026), DARK)
		for up: float in [0.009, 0.055]:
			k.box(Vector3(0, y + up, z), Vector3(0.042, 0.004, 0.026), DARK)
		k.box(Vector3(0.0235, y + 0.014, z + 0.004), Vector3(0.006, 0.014, 0.016), Color("c23b32"))
	if "x4" in looks:
		var y := float(TOPS[shape][0]) + 0.034
		var z := float(TOPS[shape][1]) + 0.02
		for m: float in [-0.03, 0.03]:
			k.box(Vector3(0, y - 0.022, z + m), Vector3(0.02, 0.026, 0.016), METAL)
			k.tube(Vector3(0, y, z + m - 0.007), Vector3(0, y, z + m + 0.007), 0.0225, 0.0225, 10, METAL)
		k.tube(Vector3(0, y, z - 0.06), Vector3(0, y, z + 0.06), 0.0195, 0.0195, 10, OLIVE.darkened(0.35))
		k.tube(Vector3(0, y, z - 0.1), Vector3(0, y, z - 0.06), 0.027, 0.0195, 10, DARK)
		k.tube(Vector3(0, y, z + 0.06), Vector3(0, y, z + 0.085), 0.0195, 0.024, 10, DARK)
		k.tube(Vector3(0, y, z - 0.101), Vector3(0, y, z - 0.098), 0.0, 0.026, 10, GLASS)
		k.tube(Vector3(0, y, z + 0.083), Vector3(0, y, z + 0.086), 0.023, 0.0, 10, GLASS.darkened(0.5))
		k.tube(Vector3(0, y + 0.017, z), Vector3(0, y + 0.032, z), 0.01, 0.009, 8, METAL)
	if "grip" in looks:
		var at: Vector3 = GRIPS[shape]
		k.box(at + Vector3(0, -0.004, 0), Vector3(0.03, 0.01, 0.05), METAL)
		k.prism(at + Vector3(0, -0.05, 0), Vector3(0.03, 0.085, 0.032), 0.008, DARK)
		for i in 3:
			k.box(at + Vector3(0, -0.032 - i * 0.018, 0), Vector3(0.033, 0.006, 0.035), METAL)
	if "mag" in looks:  # the same magazine carried on further, banded in tan
		match shape:
			"rifle":
				mg.xf = Transform3D(Basis(Vector3.RIGHT, 0.46), Vector3(0, -0.21, -0.106))
				mg.box(Vector3.ZERO, Vector3(0.03, 0.08, 0.058), DARK)
				mg.box(Vector3(0, -0.034, 0), Vector3(0.036, 0.014, 0.064), TAN)
			"pistol":
				mg.box(Vector3(0, -0.155, 0.033), Vector3(0.027, 0.045, 0.046), DARK)
				mg.box(Vector3(0, -0.179, 0.034), Vector3(0.032, 0.01, 0.052), TAN)
			"smg":
				mg.box(Vector3(0, -0.255, -0.1), Vector3(0.027, 0.075, 0.041), DARK)
				mg.box(Vector3(0, -0.294, -0.1), Vector3(0.034, 0.012, 0.048), TAN)
			"sniper":
				mg.box(Vector3(0, -0.112, -0.04), Vector3(0.029, 0.045, 0.071), DARK)
				mg.box(Vector3(0, -0.137, -0.04), Vector3(0.034, 0.01, 0.076), TAN)
			"shotgun":
				k.tube(Vector3(0, -0.022, -0.61), Vector3(0, -0.022, -0.74), 0.0145, 0.0145, 8, METAL)
				k.tube(Vector3(0, -0.022, -0.735), Vector3(0, -0.022, -0.755), 0.018, 0.014, 8, TAN)
			"lmg":
				mg.prism(Vector3(-0.012, -0.19, -0.08), Vector3(0.096, 0.07, 0.132), 0.012, Color("4d5632"))
				mg.box(Vector3(-0.012, -0.165, -0.08), Vector3(0.1, 0.012, 0.136), TAN)
	k.xf = Transform3D.IDENTITY
	mg.xf = Transform3D.IDENTITY


## Where an upright grip hangs, and so where the left hand goes when there is one.
const GRIPS := {"rifle": Vector3(0, -0.033, -0.3), "smg": Vector3(0, -0.075, -0.165), "lmg": Vector3(0, -0.033, -0.33)}


static func hands(shape: String, looks: Array) -> Array:
	return [HANDS[shape][0], GRIPS[shape] + Vector3(0, -0.05, 0.004)] if "grip" in looks else HANDS[shape]


## Adds the gun to `k`, its magazine to `mg`, and the part that moves on each shot to `ac`. `looks`: what it was
## modified with.
static func build(shape: String, k: Kit, mg: Kit, ac: Kit, looks: Array = []) -> void:
	_fit(shape, k, mg, looks)
	match shape:
		"rifle":
			k.prism(Vector3(0, 0.006, -0.02), Vector3(0.05, 0.062, 0.32), 0.012, METAL)
			k.box(Vector3(0, -0.032, 0.02), Vector3(0.042, 0.03, 0.2), DARK)
			k.box(Vector3(0, -0.04, -0.072), Vector3(0.044, 0.045, 0.076), METAL)  # the magazine well
			k.box(Vector3(0.0255, 0.01, -0.02), Vector3(0.004, 0.026, 0.07), DARK)  # the ejection port
			k.box(Vector3(0.0265, -0.007, -0.02), Vector3(0.005, 0.005, 0.074), EDGE)
			k.tube(Vector3(0.026, 0.004, 0.05), Vector3(0.036, 0.004, 0.062), 0.007, 0.007, 6, EDGE)
			k.box(Vector3(-0.024, -0.026, 0.06), Vector3(0.006, 0.007, 0.024), EDGE)  # the selector
			ac.box(Vector3(-0.028, 0.02, 0.06), Vector3(0.008, 0.012, 0.03), DARK)  # the charging handle
			_rail(k, 0.036, -0.1, 0.12)
			k.prism(Vector3(0, -0.004, -0.3), Vector3(0.05, 0.058, 0.24), 0.015, OLIVE)
			for z: float in [-0.385, -0.335, -0.285, -0.235]:  # vents along the handguard
				for side: float in [-0.0245, 0.0245]:
					k.box(Vector3(side, -0.002, z), Vector3(0.004, 0.016, 0.034), DARK)
			_rail(k, 0.026, -0.41, -0.19)
			k.box(Vector3(0, -0.004, -0.424), Vector3(0.052, 0.06, 0.012), DARK)
			k.tube(Vector3(0, 0.005, -0.42), Vector3(0, 0.005, -0.59), 0.011, 0.011, 8, METAL)
			k.box(Vector3(0, 0.012, -0.47), Vector3(0.022, 0.032, 0.03), DARK)  # the gas block
			_muzzle(k, 0.005, -0.59, 0.05, 0.016)
			k.tube(Vector3(0, 0.002, 0.13), Vector3(0, 0.002, 0.2), 0.019, 0.019, 8, DARK)
			k.xf = Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(0, -0.014, 0.245))
			k.prism(Vector3.ZERO, Vector3(0.04, 0.075, 0.13), 0.01, OLIVE)
			k.xf = Transform3D.IDENTITY
			k.box(Vector3(0, -0.055, 0.215), Vector3(0.026, 0.02, 0.09), OLIVE.darkened(0.2))
			k.box(Vector3(0, -0.032, 0.314), Vector3(0.04, 0.084, 0.014), DARK)
			# A window sight: aiming puts the centre of the window on the centre of the view.
			if not "x4" in looks:
				k.box(Vector3(0, 0.044, -0.02), Vector3(0.034, 0.012, 0.07), DARK)
				for side: float in [-0.0195, 0.0195]:
					k.box(Vector3(side, 0.075, -0.02), Vector3(0.003, 0.05, 0.024), DARK)
				k.box(Vector3(0, 0.1015, -0.02), Vector3(0.042, 0.004, 0.024), DARK)
				k.tube(Vector3(0.017, 0.044, -0.03), Vector3(0.025, 0.044, -0.03), 0.007, 0.007, 6, EDGE)
			k.box(Vector3(0, 0.038, -0.4), Vector3(0.007, 0.03, 0.007), DARK)
			for part: Array in [[0.1, -0.082, -0.066, 0.075], [0.3, -0.144, -0.079, 0.07]]:  # a curved magazine
				mg.xf = Transform3D(Basis(Vector3.RIGHT, part[0]), Vector3(0, part[1], part[2]))
				mg.box(Vector3.ZERO, Vector3(0.028, part[3], 0.056), DARK)
				for z: float in [-0.012, 0.012]:
					mg.box(Vector3(0, 0, z), Vector3(0.032, part[3] * 0.8, 0.006), METAL)
			mg.box(Vector3(0, -0.038, 0), Vector3(0.034, 0.01, 0.062), METAL)
			mg.xf = Transform3D.IDENTITY
			_grip(k, Vector3(0, -0.08, 0.07), DARK)
			_guard(k, 0.0, -0.047)
		"pistol":
			ac.prism(Vector3(0, 0.012, -0.08), Vector3(0.032, 0.045, 0.22), 0.007, METAL)
			for z: float in [0.0, 0.009, 0.018, 0.027, -0.165, -0.156]:  # grooves on the slide
				ac.box(Vector3(0, 0.01, z), Vector3(0.0335, 0.028, 0.004), DARK)
			ac.box(Vector3(0.0155, 0.022, -0.09), Vector3(0.004, 0.018, 0.05), EDGE)  # the port, with the barrel showing
			k.box(Vector3(0, -0.017, -0.07), Vector3(0.028, 0.02, 0.18), DARK)
			k.box(Vector3(0, -0.03, -0.12), Vector3(0.022, 0.008, 0.07), DARK)
			k.tube(Vector3(0, 0.012, -0.16), Vector3(0, 0.012, -0.195), 0.0085, 0.0085, 8, EDGE)  # the barrel the slide leaves behind
			k.box(Vector3(-0.016, -0.012, -0.01), Vector3(0.004, 0.006, 0.03), EDGE)
			ac.box(Vector3(0, 0.04, -0.18), Vector3(0.005, 0.012, 0.006), Color("e8e2d0"))
			for side: float in [-0.009, 0.009]:
				ac.box(Vector3(side, 0.04, 0.02), Vector3(0.006, 0.012, 0.006), DARK)
			mg.box(Vector3(0, -0.128, 0.027), Vector3(0.028, 0.014, 0.05), METAL)  # the magazine's foot under the grip
			k.xf = Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, -0.075, 0.015))
			k.prism(Vector3.ZERO, Vector3(0.032, 0.11, 0.05), 0.006, DARK)
			for side: float in [-0.0155, 0.0155]:
				k.box(Vector3(side, -0.005, 0.0), Vector3(0.004, 0.07, 0.034), WOOD)
			k.xf = Transform3D.IDENTITY
			_guard(k, -0.055, -0.027)
		"sniper":
			k.prism(Vector3(0, -0.004, -0.04), Vector3(0.05, 0.064, 0.36), 0.014, OLIVE)
			k.prism(Vector3(0, 0.022, 0.03), Vector3(0.036, 0.034, 0.2), 0.01, METAL)  # the action
			k.box(Vector3(0.018, 0.024, 0.02), Vector3(0.004, 0.018, 0.07), DARK)
			k.tube(Vector3(0, 0.018, -0.08), Vector3(0, 0.01, -0.36), 0.017, 0.013, 8, METAL)
			k.tube(Vector3(0, 0.01, -0.36), Vector3(0, 0.005, -0.76), 0.013, 0.01, 8, METAL)
			_muzzle(k, 0.005, -0.745, 0.065, 0.018)
			k.xf = Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(0, -0.02, 0.28))
			k.prism(Vector3.ZERO, Vector3(0.042, 0.08, 0.24), 0.012, OLIVE)
			k.prism(Vector3(0, 0.05, -0.01), Vector3(0.036, 0.022, 0.13), 0.007, OLIVE.darkened(0.18))  # a cheek rest
			k.xf = Transform3D.IDENTITY
			k.box(Vector3(0, -0.026, 0.405), Vector3(0.044, 0.1, 0.016), DARK)
			k.tube(Vector3(0, 0.075, -0.13), Vector3(0, 0.075, 0.07), 0.015, 0.015, 10, DARK)  # the scope
			k.tube(Vector3(0, 0.075, -0.17), Vector3(0, 0.075, -0.13), 0.027, 0.015, 10, DARK)
			k.tube(Vector3(0, 0.075, -0.25), Vector3(0, 0.075, -0.17), 0.027, 0.027, 10, DARK)
			k.tube(Vector3(0, 0.075, 0.07), Vector3(0, 0.075, 0.12), 0.015, 0.022, 10, DARK)
			k.tube(Vector3(0, 0.075, 0.118), Vector3(0, 0.075, 0.121), 0.022, 0.0, 10, GLASS.darkened(0.55))  # the eyepiece, which faces the player
			k.tube(Vector3(0, 0.075, -0.246), Vector3(0, 0.075, -0.243), 0.0, 0.026, 10, GLASS)
			k.tube(Vector3(0, 0.088, -0.03), Vector3(0, 0.104, -0.03), 0.011, 0.01, 8, METAL)
			k.tube(Vector3(0.013, 0.075, -0.03), Vector3(0.03, 0.075, -0.03), 0.011, 0.01, 8, METAL)
			for z: float in [-0.1, 0.05]:
				k.box(Vector3(0, 0.05, z), Vector3(0.018, 0.026, 0.022), METAL)
				k.box(Vector3(0, 0.075, z), Vector3(0.034, 0.034, 0.014), METAL)
			mg.box(Vector3(0, -0.06, -0.04), Vector3(0.028, 0.055, 0.07), DARK)
			mg.box(Vector3(0, -0.09, -0.04), Vector3(0.032, 0.008, 0.074), METAL)
			ac.tube(Vector3(0.022, 0.022, 0.085), Vector3(0.056, 0.002, 0.09), 0.0055, 0.0055, 6, EDGE)  # the bolt and its knob
			ac.prism(Vector3(0.062, -0.002, 0.091), Vector3(0.02, 0.02, 0.02), 0.006, DARK)
			for side: float in [-1.0, 1.0]:  # the bipod, folded forward
				k.tube(Vector3(side * 0.016, -0.036, -0.2), Vector3(side * 0.024, -0.03, -0.4), 0.0055, 0.0055, 5, DARK)
				k.box(Vector3(side * 0.024, -0.03, -0.405), Vector3(0.014, 0.014, 0.02), DARK)
			_grip(k, Vector3(0, -0.08, 0.1), OLIVE.darkened(0.15))
			_guard(k, 0.03, -0.036)
		"knife":
			k.box(Vector3(0, 0.05, -0.15), Vector3(0.01, 0.045, 0.2), Color("c9ced4"))
			k.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.05, -0.25))
			k.frustum(Vector3.ZERO, Vector2(0.01, 0.045), Vector2(0.004, 0.006), 0.06, Color("c9ced4"))  # the point
			k.xf = Transform3D.IDENTITY
			k.box(Vector3(0, 0.032, -0.16), Vector3(0.0065, 0.014, 0.22), Color("eef2f5"))  # the edge
			k.box(Vector3(0, 0.056, -0.14), Vector3(0.0125, 0.007, 0.14), Color("8f979f"))
			for i in 4:  # teeth along the back
				k.box(Vector3(0, 0.074, -0.075 - i * 0.016), Vector3(0.008, 0.008, 0.008), Color("8f979f"))
			k.prism(Vector3(0, 0.045, -0.04), Vector3(0.028, 0.076, 0.014), 0.006, EDGE)
			k.prism(Vector3(0, 0.045, 0.035), Vector3(0.028, 0.036, 0.13), 0.008, DARK)
			for i in 5:
				k.prism(Vector3(0, 0.045, -0.015 + i * 0.024), Vector3(0.031, 0.039, 0.007), 0.008, METAL)
			k.box(Vector3(0, 0.045, 0.105), Vector3(0.032, 0.042, 0.014), EDGE)
		"shotgun":
			k.prism(Vector3(0, 0.0, -0.02), Vector3(0.05, 0.074, 0.26), 0.012, METAL)
			k.box(Vector3(0.0255, 0.01, -0.02), Vector3(0.004, 0.03, 0.08), DARK)  # where the shell comes out
			k.box(Vector3(0, -0.037, -0.03), Vector3(0.03, 0.005, 0.09), DARK)
			k.tube(Vector3(0, 0.012, -0.14), Vector3(0, 0.012, -0.69), 0.015, 0.015, 8, METAL)
			k.tube(Vector3(0, 0.012, -0.685), Vector3(0, 0.012, -0.7), 0.018, 0.018, 8, DARK)
			for i in 9:  # the rib over the barrel
				k.box(Vector3(0, 0.029, -0.18 - i * 0.055), Vector3(0.007, 0.008, 0.03), DARK)
			k.tube(Vector3(0, -0.022, -0.14), Vector3(0, -0.022, -0.6), 0.0135, 0.0135, 8, DARK)
			k.tube(Vector3(0, -0.022, -0.6), Vector3(0, -0.022, -0.62), 0.016, 0.012, 8, EDGE)
			k.box(Vector3(0, -0.004, -0.57), Vector3(0.036, 0.05, 0.016), DARK)
			ac.prism(Vector3(0, -0.024, -0.36), Vector3(0.05, 0.048, 0.17), 0.013, WOOD)  # the pump
			for i in 6:
				ac.box(Vector3(0, -0.024, -0.3 - i * 0.024), Vector3(0.052, 0.024, 0.007), WOOD.darkened(0.3))
			k.xf = Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, -0.022, 0.235))
			k.prism(Vector3.ZERO, Vector3(0.04, 0.084, 0.25), 0.012, WOOD)
			k.xf = Transform3D.IDENTITY
			k.box(Vector3(0, -0.036, 0.364), Vector3(0.042, 0.1, 0.014), DARK)
			for i in 4:  # spare shells on the side
				k.tube(Vector3(-0.034, -0.022, -0.07 + i * 0.024), Vector3(-0.034, 0.018, -0.07 + i * 0.024), 0.009, 0.009, 6, Color("c23b32"))
				k.tube(Vector3(-0.034, -0.03, -0.07 + i * 0.024), Vector3(-0.034, -0.022, -0.07 + i * 0.024), 0.0095, 0.0095, 6, BRASS)
			k.box(Vector3(0, 0.04, -0.66), Vector3(0.008, 0.016, 0.008), BRASS)  # a brass bead for a sight
			_grip(k, Vector3(0, -0.08, 0.08), WOOD)
			_guard(k, 0.01, -0.037)
		"lmg":
			k.prism(Vector3(0, 0, -0.04), Vector3(0.06, 0.09, 0.4), 0.012, METAL)
			k.box(Vector3(0.0305, 0.004, -0.09), Vector3(0.004, 0.034, 0.09), DARK)
			k.box(Vector3(0, -0.03, 0.02), Vector3(0.063, 0.008, 0.26), EDGE)
			k.prism(Vector3(0, -0.002, -0.34), Vector3(0.052, 0.062, 0.22), 0.015, OLIVE)
			for z: float in [-0.42, -0.37, -0.32, -0.27]:
				for side: float in [-0.0255, 0.0255]:
					k.box(Vector3(side, 0.0, z), Vector3(0.004, 0.022, 0.03), DARK)
			k.tube(Vector3(0, 0.005, -0.44), Vector3(0, 0.005, -0.7), 0.0145, 0.013, 8, METAL)
			for i in 5:  # cooling rings
				k.tube(Vector3(0, 0.005, -0.485 - i * 0.026), Vector3(0, 0.005, -0.495 - i * 0.026), 0.019, 0.019, 8, DARK)
			_muzzle(k, 0.005, -0.69, 0.055, 0.019)
			k.xf = Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(0, -0.018, 0.26))
			k.prism(Vector3.ZERO, Vector3(0.046, 0.095, 0.2), 0.013, OLIVE)
			k.xf = Transform3D.IDENTITY
			k.box(Vector3(0, -0.024, 0.366), Vector3(0.048, 0.112, 0.016), DARK)
			mg.prism(Vector3(-0.012, -0.105, -0.08), Vector3(0.094, 0.11, 0.13), 0.012, Color("4d5632"))  # the belt box
			mg.box(Vector3(-0.012, -0.075, -0.08), Vector3(0.098, 0.012, 0.134), Color("3c4427"))
			mg.box(Vector3(-0.012, -0.11, -0.147), Vector3(0.05, 0.05, 0.004), Color("e0b53a"))
			for i in 5:  # the belt climbing into the feed
				mg.xf = Transform3D(Basis(Vector3.FORWARD, 0.9 - i * 0.2), Vector3(-0.055 + i * 0.006, -0.045 + i * 0.016, -0.08))
				mg.box(Vector3.ZERO, Vector3(0.022, 0.009, 0.05), BRASS)
			mg.xf = Transform3D.IDENTITY
			ac.box(Vector3(0.033, 0.01, 0.02), Vector3(0.008, 0.012, 0.03), EDGE)
			k.prism(Vector3(0, 0.05, -0.1), Vector3(0.052, 0.018, 0.2), 0.006, DARK)  # the feed cover
			if not "x4" in looks:
				k.box(Vector3(0, 0.085, 0.0), Vector3(0.013, 0.013, 0.16), DARK)  # the carry handle
				for z: float in [-0.07, 0.07]:
					k.box(Vector3(0, 0.07, z), Vector3(0.012, 0.03, 0.012), DARK)
			for side: float in [-0.03, 0.03]:  # the bipod, folded under the barrel
				k.tube(Vector3(side * 0.4, -0.03, -0.46), Vector3(side, -0.045, -0.66), 0.006, 0.006, 5, DARK)
				k.box(Vector3(side, -0.046, -0.665), Vector3(0.018, 0.012, 0.02), DARK)
			k.box(Vector3(0, 0.05, -0.42), Vector3(0.008, 0.03, 0.008), DARK)
			for side: float in [-0.017, 0.017]:
				k.box(Vector3(side, 0.068, 0.12), Vector3(0.004, 0.036, 0.012), DARK)
			_grip(k, Vector3(0, -0.085, 0.09), DARK)
			_guard(k, 0.02, -0.045)
		"smg":
			k.prism(Vector3(0, 0, -0.05), Vector3(0.048, 0.07, 0.26), 0.012, METAL)
			k.box(Vector3(0, -0.04, -0.1), Vector3(0.036, 0.04, 0.052), DARK)  # the magazine well
			k.box(Vector3(0.0245, 0.01, -0.03), Vector3(0.004, 0.022, 0.06), DARK)  # the ejection port
			for i in 4:
				for side: float in [-0.024, 0.024]:
					k.box(Vector3(side, 0.004, -0.115 - i * 0.017), Vector3(0.003, 0.03, 0.007), DARK)
			k.box(Vector3(0, 0.038, 0.04), Vector3(0.012, 0.014, 0.012), DARK)  # rear sight
			k.tube(Vector3(0, 0.005, -0.18), Vector3(0, 0.005, -0.23), 0.012, 0.012, 8, METAL)
			k.tube(Vector3(0, 0.005, -0.22), Vector3(0, 0.005, -0.32), 0.019, 0.019, 8, DARK)  # a short, fat muzzle
			k.tube(Vector3(0, 0.005, -0.318), Vector3(0, 0.005, -0.322), 0.019, 0.007, 8, METAL)
			mg.box(Vector3(0, -0.125, -0.1), Vector3(0.026, 0.18, 0.04), DARK)
			for y: float in [-0.09, -0.125, -0.16]:
				mg.box(Vector3(0, y, -0.1), Vector3(0.029, 0.01, 0.03), METAL)
			mg.box(Vector3(0, -0.217, -0.1), Vector3(0.032, 0.01, 0.046), METAL)
			ac.box(Vector3(-0.027, 0.012, 0.0), Vector3(0.008, 0.012, 0.03), EDGE)  # the bolt handle
			for y: float in [0.012, -0.022]:  # a wire stock
				k.tube(Vector3(0, y, 0.08), Vector3(0, y - 0.004, 0.225), 0.0065, 0.0065, 5, EDGE)
			k.box(Vector3(0, -0.02, 0.228), Vector3(0.03, 0.09, 0.012), DARK)
			k.prism(Vector3(0, 0.05, -0.05), Vector3(0.026, 0.03, 0.1), 0.008, DARK)
			k.box(Vector3(0, 0.05, -0.101), Vector3(0.016, 0.018, 0.004), GLASS)
			_grip(k, Vector3(0, -0.075, 0.05), DARK)
			_guard(k, -0.02, -0.035)
			k.prism(Vector3(0, -0.055, -0.165), Vector3(0.03, 0.05, 0.026), 0.006, DARK)  # a stub to hold


## Teeth of a mounting rail between two places along the top.
static func _rail(k: Kit, y: float, from: float, to: float) -> void:
	k.box(Vector3(0, y - 0.002, (from + to) * 0.5), Vector3(0.018, 0.006, to - from), DARK)
	var n := int((to - from) / 0.02)
	for i in n:
		k.box(Vector3(0, y + 0.002, from + 0.01 + i * 0.02), Vector3(0.022, 0.005, 0.01), DARK)


static func _grip(k: Kit, at: Vector3, color: Color) -> void:
	k.xf = Transform3D(Basis(Vector3.RIGHT, -0.3), at)
	k.prism(Vector3.ZERO, Vector3(0.034, 0.1, 0.045), 0.007, color)
	k.box(Vector3(0, -0.05, 0.002), Vector3(0.037, 0.008, 0.05), color.darkened(0.25))
	k.xf = Transform3D.IDENTITY


## The trigger and the loop round it. `z` is the middle, `y` the underside it hangs from.
static func _guard(k: Kit, z: float, y: float) -> void:
	k.box(Vector3(0, y - 0.034, z), Vector3(0.01, 0.004, 0.066), METAL)
	k.box(Vector3(0, y - 0.017, z - 0.032), Vector3(0.01, 0.036, 0.004), METAL)
	k.xf = Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, y - 0.013, z + 0.004))
	k.box(Vector3.ZERO, Vector3(0.006, 0.026, 0.006), EDGE)
	k.xf = Transform3D.IDENTITY


## A slotted brake on the end of the barrel, `long` metres on from `z`.
static func _muzzle(k: Kit, y: float, z: float, long: float, r: float) -> void:
	k.tube(Vector3(0, y, z), Vector3(0, y, z - long * 0.96), r, r, 8, DARK)
	for i in 2:
		var at := z - long * (0.35 + i * 0.3)
		k.box(Vector3(0, y, at), Vector3(r * 2.04, r * 0.7, long * 0.13), EDGE)
	k.tube(Vector3(0, y, z - long * 0.95), Vector3(0, y, z - long), r, r * 0.45, 8, METAL)


## A gloved hand round something at `at`, the back of it up when `under` is false, palm up when it is
## true, with a cuff and a sleeve running back to `elbow`.
static func hand(k: Kit, at: Vector3, elbow: Vector3, under: bool, glove: Color, sleeve: Color, wrist := 0.038, arm := 0.055) -> void:
	var seam := glove.lightened(0.12)
	if under:
		k.prism(at + Vector3(0, -0.012, 0), Vector3(0.074, 0.03, 0.092), 0.01, glove)
		for i in 4:  # fingers up the far side, the thumb up the near one
			k.box(at + Vector3(0.036, 0.012, -0.034 + i * 0.0225), Vector3(0.017, 0.04, 0.019), glove if i % 2 == 0 else seam)
		k.box(at + Vector3(-0.036, 0.014, -0.012), Vector3(0.017, 0.044, 0.026), glove)
		k.box(at + Vector3(0, -0.028, 0.004), Vector3(0.05, 0.006, 0.05), seam)
	else:
		k.prism(at + Vector3(0.004, 0.002, 0.014), Vector3(0.062, 0.086, 0.05), 0.012, glove)
		for i in 3:  # fingers round the front of the grip
			k.box(at + Vector3(0.0, 0.014 - i * 0.022, -0.026), Vector3(0.056, 0.019, 0.028), glove if i % 2 == 0 else seam)
		k.box(at + Vector3(-0.028, 0.034, -0.004), Vector3(0.016, 0.018, 0.05), seam)  # the thumb, along the frame
		k.box(at + Vector3(0.024, 0.044, -0.034), Vector3(0.013, 0.014, 0.052), glove)  # and the finger by the trigger
	var from := at + Vector3(0, -0.012, 0.045)
	var way := (elbow - from).normalized()
	k.tube(from - way * 0.02, from + way * 0.05, wrist * 0.86, wrist * 0.95, 8, glove.lightened(0.06))
	k.tube(from + way * 0.045, from + way * 0.065, wrist * 1.12, wrist * 1.12, 8, sleeve.darkened(0.3))
	k.tube(from + way * 0.06, elbow, wrist, arm, 8, sleeve)
