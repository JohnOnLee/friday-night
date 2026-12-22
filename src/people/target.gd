extends Node3D
## Something to shoot at. A dummy flashes, flinches and drops when its health runs out,
## then stands back up. A steel plate (health 0) only swings and rings.

const Kit := preload("res://src/world/mesh_kit.gd")
const RED := Color("e2553f")
const STEEL := Color("9aa3ad")

var max_health := 100.0
var health := 100.0
var slide := Vector3.ZERO  # a dummy with a slide moves back and forth along it
var slide_seconds := 4.0
var chip_color := RED

var _pivot: Node3D
var _mat: StandardMaterial3D
var _parts: Array[StaticBody3D] = []
var _lean := 0.0  # radians the target is tipped back by hits
var _lean_speed := 0.0
var _down := 0.0  # seconds left lying down
var _fall := 0.0  # 0 standing .. 1 flat
var _flash := 0.0
var _home: Vector3
var _clock := 0.0


func _ready() -> void:
	_home = position
	_pivot = Node3D.new()
	add_child(_pivot)
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 1.0
	_mat.metallic_specular = 0.0
	_mat.emission_enabled = true
	_mat.emission = Color.WHITE
	_mat.emission_energy_multiplier = 0.0
	var k := Kit.new()
	if max_health > 0.0:
		k.box(Vector3(0, 0.45, 0), Vector3(0.42, 0.9, 0.22), RED.darkened(0.15))
		k.box(Vector3(0, 1.22, 0), Vector3(0.52, 0.64, 0.26), RED)
		k.box(Vector3(0, 1.26, 0.135), Vector3(0.24, 0.24, 0.02), Color("f6efe4"))
		k.box(Vector3(0, 1.7, 0), Vector3(0.26, 0.28, 0.26), Color("f4cf7e"))
		_part(Vector3(0, 0.77, 0), Vector3(0.52, 1.54, 0.26), false)
		_part(Vector3(0, 1.7, 0), Vector3(0.26, 0.28, 0.26), true)
	else:
		chip_color = Color(1.0, 0.85, 0.45)
		_pivot.position.y = 2.3  # the plate hangs and swings from the bar
		k.box(Vector3(0, -0.75, 0), Vector3(0.7, 0.7, 0.04), STEEL)
		k.box(Vector3(0, -0.75, 0.025), Vector3(0.3, 0.3, 0.01), Color("d9534a"))
		for s: float in [-0.3, 0.3]:
			k.box(Vector3(s, -0.2, 0), Vector3(0.02, 0.4, 0.02), Color("3d4750"))
		_part(Vector3(0, -0.75, 0), Vector3(0.7, 0.7, 0.06), false)
		var frame := Kit.new()
		for s: float in [-0.55, 0.55]:
			frame.box(Vector3(s, 1.15, 0), Vector3(0.06, 2.3, 0.06), Color("3d4750"))
		frame.box(Vector3(0, 2.3, 0), Vector3(1.2, 0.06, 0.06), Color("3d4750"))
		var fm := MeshInstance3D.new()
		fm.mesh = frame.commit({"solid": _mat})
		add_child(fm)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit({"solid": _mat})
	_pivot.add_child(mi)


func _part(centre: Vector3, size: Vector3, head: bool) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.position = centre
	body.add_child(col)
	body.set_meta("target", self)
	body.set_meta("zone", "head" if head else "body")
	_pivot.add_child(body)
	_parts.append(body)


## Returns what the shot did: "plate", "body", "head" or "kill".
func take_hit(damage: float, from_dir: Vector3, head: bool) -> String:
	_flash = 1.0
	# Tip away from the shooter: the lean is around the target's own X axis.
	var away := signf((global_basis.inverse() * from_dir).z)
	if away == 0.0:
		away = -1.0
	if max_health <= 0.0:
		_lean_speed += away * 5.0
		return "plate"
	_lean_speed += away * (4.5 if head else 3.0)
	health -= damage
	if health > 0.0:
		return "head" if head else "body"
	_down = 2.6
	_lean_speed = away * 9.0
	for p in _parts:
		p.get_child(0).set_deferred("disabled", true)
	return "kill"


func _physics_process(dt: float) -> void:
	if slide != Vector3.ZERO:
		_clock += dt
		position = _home + slide * sin(_clock * TAU / slide_seconds)
	if _down > 0.0:
		_down -= dt
		if _down <= 0.0:
			health = max_health
			_lean = 0.0
			_lean_speed = 0.0
			for p in _parts:
				p.get_child(0).set_deferred("disabled", false)
	# A damped spring pulls the target upright; when down it is held flat instead.
	var rest := (PI * 0.5 * signf(_lean if _lean != 0.0 else -1.0)) if _down > 0.4 else 0.0
	_lean_speed += (rest - _lean) * (60.0 if max_health > 0.0 else 14.0) * dt
	_lean_speed *= exp(-dt * (9.0 if max_health > 0.0 else 1.6))
	_lean = clampf(_lean + _lean_speed * dt, -PI * 0.5, PI * 0.5)
	_pivot.rotation.x = _lean
	_flash = maxf(0.0, _flash - dt * 9.0)
	_mat.emission_energy_multiplier = _flash * 1.4
