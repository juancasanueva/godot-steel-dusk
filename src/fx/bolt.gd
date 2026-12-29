class_name Bolt
extends MeshInstance3D
## A flash of lightning from the clouds to a place on the map. Removes itself.

const HEIGHT := 260.0
const TIME := 0.34

var _age := 0.0
var _material := StandardMaterial3D.new()


func strike(at: Vector3, from: Vector3, rng: RandomNumberGenerator) -> void:
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	_material.disable_fog = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := at + Vector3(rng.randf_range(-60, 60), HEIGHT, rng.randf_range(-60, 60))
	var trunk := _path(top, at, 18, 13.0, rng)
	_ribbon(tool, trunk, from, 1.5)
	for i in 4:
		var start := trunk[rng.randi_range(3, 13)]
		var end := start + Vector3(rng.randf_range(-70, 70), rng.randf_range(-90, -35), rng.randf_range(-70, 70))
		_ribbon(tool, _path(start, end, 8, 7.0, rng), from, 0.7)
	mesh = tool.commit()
	material_override = _material


static func _path(from: Vector3, to: Vector3, steps: int, jag: float, rng: RandomNumberGenerator) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in steps + 1:
		var stray := jag * sin(PI * i / steps)
		out.append(from.lerp(to, float(i) / steps) + Vector3(rng.randf_range(-stray, stray), rng.randf_range(-stray, stray) * 0.3, rng.randf_range(-stray, stray)))
	return out


## A thin bright band inside a wide faint one, both turned to the camera.
static func _ribbon(tool: SurfaceTool, path: PackedVector3Array, eye: Vector3, width: float) -> void:
	for band: Array in [[width * 4.5, Color(0.10, 0.12, 0.26)], [width, Color(1.0, 1.0, 1.25) * 1.6]]:
		for i in path.size() - 1:
			var along := path[i + 1] - path[i]
			var side: Vector3 = along.cross(eye - path[i]).normalized() * float(band[0]) * 0.5
			var corners: Array[Vector3] = [path[i] - side, path[i] + side, path[i + 1] + side, path[i + 1] - side]
			tool.set_color(band[1])
			for n: int in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(corners[n])


func _process(delta: float) -> void:
	_age += delta
	# Flares up twice, like the real thing.
	var light := maxf(1.0 - _age / 0.12, 0.0) + maxf(1.0 - absf(_age - 0.20) / 0.10, 0.0) * 0.7
	_material.albedo_color = Color(light, light, light)
	if _age > TIME:
		queue_free()
