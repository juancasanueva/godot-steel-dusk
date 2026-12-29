class_name Downpour
extends MultiMeshInstance3D
## Rain or snow around the camera, drawn in one call. The shader places the drops; this only moves the box along.

const SPEED := {"rain": 62.0, "snow": 6.5}
const LEAN := {"rain": 26.0, "snow": 17.0}  ## Metres per second that a gale adds sideways.
const COUNTS: Array[int] = [1500, 3600, 7000]  ## By graphics quality.
const WIND := Vector3(0.93, 0, 0.36)

var _material := ShaderMaterial.new()
var _kind: String
var _moved := Vector3.ZERO
var _fallen := Vector3.ZERO
var _middle := Vector3.INF
var _quality := -1


func setup(kind: String) -> void:
	_kind = kind
	_material.shader = preload("res://assets/shaders/falling.gdshader")
	_material.set_shader_parameter("flakes", kind == "snow")
	_material.render_priority = 2
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	multimesh.mesh = quad
	visible = false


func set_quality(quality: int) -> void:
	if quality == _quality:
		return
	_quality = quality
	multimesh.instance_count = COUNTS[quality]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))


## `amount` and `gale` run from 0 to 1, `distance` is how far the camera is from the ground it looks at.
func fall(amount: float, gale: float, delta: float, camera: Transform3D, distance: float) -> void:
	visible = amount > 0.01
	if not visible:
		_middle = Vector3.INF
		return
	var box := clampf(distance * 0.9, 45.0, 420.0)
	var middle := camera.origin - camera.basis.z * box * 0.52
	var velocity: Vector3 = Vector3.DOWN * SPEED[_kind] + WIND * LEAN[_kind] * (0.12 + gale)
	# Drops seem to fall slower the further away they are, so the pace on the screen stays the same.
	velocity *= 0.45 + box / 260.0
	if _middle != Vector3.INF:
		_moved = (_moved + (middle - _middle) / box).posmod(1.0)
		_fallen = (_fallen + velocity * delta / box).posmod(1000.0)
	_middle = middle
	for pair: Array in [["amount", amount], ["box", box], ["middle", middle], ["moved", _moved], ["fallen", _fallen], ["way", velocity.normalized()], ["gust", gale]]:
		_material.set_shader_parameter(pair[0], pair[1])
