class_name VehicleView
extends Node3D
## The visible part of a unit: model, turret, gun recoil, scrolling tracks and team paint.

const SHADER := preload("res://assets/shaders/vehicle.gdshader")

static var _material: ShaderMaterial

var turret: Node3D
var gun: Node3D
var muzzle: Node3D
var exhaust: Node3D
var meshes: Array[MeshInstance3D] = []
var turret_yaw := 0.0
var gun_pitch := 0.0

var _rotors: Array[Array] = []  ## Node, axis and speed in radians per second.
var _hardpoints: Array[Node3D] = []
var _next_hardpoint := 0
var _tracks: Array[MeshInstance3D] = []
var _scroll: Array[float] = [0.0, 0.0]
var _recoil := 0.0
var _gun_rest := Vector3.ZERO
var _flash := 0.0
var _height := 0.0


static func load_scene(id: String) -> PackedScene:
	return load("res://assets/vehicles/%s.glb" % UnitCatalog.model_of(id))


func setup(id: String, colour: Color, factor: float) -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	var model := load_scene(id).instantiate() as Node3D
	model.scale = Vector3.ONE * factor
	add_child(model)
	turret = model.find_child("Turret", true, false)
	gun = model.find_child("Gun", true, false)
	muzzle = model.find_child("Muzzle", true, false)
	exhaust = model.find_child("Exhaust", true, false)
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		node.material_override = _material
		node.set_instance_shader_parameter("team", colour)
		meshes.append(node)
		if String(node.name).begins_with("Track"):
			_tracks.append(node)
	if gun:
		_gun_rest = gun.position
	for spec: Array in [["Rotor", Vector3.UP, 19.0], ["RotorLower", Vector3.UP, -19.0], ["RotorTail", Vector3.RIGHT, 31.0]]:
		var rotor := model.find_child(spec[0], true, false) as Node3D
		if rotor:
			_rotors.append([rotor, spec[1], spec[2]])
			if spec[1] == Vector3.UP:
				rotor.add_child(_blur(rotor))
	for side: String in ["HardpointL", "HardpointR"]:
		var point := model.find_child(side, true, false) as Node3D
		if point:
			_hardpoints.append(point)


## A faint disc that stands in for motion blur.
func _blur(rotor: Node3D) -> MeshInstance3D:
	var disc := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	var reach := 6.0
	if rotor is MeshInstance3D:
		var box := (rotor as MeshInstance3D).get_aabb()
		reach = Vector2(box.size.x, box.size.z).length() * 0.5
	shape.top_radius = reach
	shape.bottom_radius = reach
	shape.height = 0.02
	shape.radial_segments = 28
	disc.mesh = shape
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.62, 0.56, 0.72, 0.13)
	disc.material_override = material
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return disc


## Missiles leave from the stub wings in turn; vehicles without them use the muzzle.
func launch_position() -> Vector3:
	if _hardpoints.is_empty():
		return muzzle_position()
	_next_hardpoint = (_next_hardpoint + 1) % _hardpoints.size()
	return _hardpoints[_next_hardpoint].global_position


func paint(parameter: String, value: Variant) -> void:
	for mesh in meshes:
		if is_instance_valid(mesh):
			mesh.set_instance_shader_parameter(parameter, value)


## Of the whole model above the ground, in metres.
func height() -> float:
	if _height == 0.0:
		for mesh in meshes:
			var box := mesh.get_aabb()
			var node: Node3D = mesh
			while node != self:
				box = node.transform * box
				node = node.get_parent_node_3d()
			_height = maxf(_height, box.end.y)
	return _height


func muzzle_position() -> Vector3:
	return muzzle.global_position if muzzle else global_position + Vector3.UP * 3.0


func kick(amount: float) -> void:
	_recoil = amount


func hit_flash() -> void:
	_flash = 1.0


func animate(delta: float, left_speed: float, right_speed: float) -> void:
	for rotor in _rotors:
		rotor[0].rotate_object_local(rotor[1], rotor[2] * delta)
	if turret:
		turret.rotation.y = turret_yaw
	if gun:
		gun.rotation.x = gun_pitch
		_recoil = move_toward(_recoil, 0.0, delta * maxf(_recoil * 3.2, 0.25))
		gun.position = _gun_rest + Basis(Vector3.RIGHT, gun_pitch) * Vector3(0, 0, _recoil)
	for i in _tracks.size():
		_scroll[i % 2] = fposmod(_scroll[i % 2] + (left_speed if i == 0 else right_speed) * delta, 42.0)
		_tracks[i].set_instance_shader_parameter("scroll", _scroll[i % 2])
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 6.0, 0.0)
		paint("flash", _flash)
