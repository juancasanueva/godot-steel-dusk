class_name SetupLine
extends MeshInstance3D
## The line up to which a side may set up: a glowing band on the ground with a faint curtain above it.

const STEP := 4.0
const DASH := 3  ## Out of every 4 steps.
const WIDE := 1.1
const TALL := 7.0


func setup(data: MapData, ends: PackedVector2Array, colour: Color) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var way := ends[1] - ends[0]
	var steps := int(way.length() / STEP)
	var across := way.orthogonal().normalized() * WIDE
	for i in steps:
		var a := ends[0] + way * i / steps
		var b := ends[0] + way * (i + 1) / steps
		if i % 4 < DASH:
			_quad(tool, [_on(data, a - across), _on(data, a + across), _on(data, b + across), _on(data, b - across)], Color(colour.lightened(0.35), 0.95), 0.95)
		_quad(tool, [_on(data, a), _on(data, a) + Vector3.UP * TALL, _on(data, b) + Vector3.UP * TALL, _on(data, b)], colour, 0.0, 0.30)
	mesh = tool.commit()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_fog = true
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _on(data: MapData, at: Vector2) -> Vector3:
	return Vector3(at.x, data.height(at.x, at.y) + 0.7, at.y)


## Corners 0 and 3 are the lower ones.
func _quad(tool: SurfaceTool, corners: Array[Vector3], colour: Color, upper: float, lower := -1.0) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		tool.set_color(Color(colour, upper if k in [1, 2] or lower < 0.0 else lower))
		tool.add_vertex(corners[k])
