class_name BuildArea
extends MeshInstance3D
## The ground around a flag on which its owner can build: a ring and a faint pattern that follow the terrain.

const RINGS := 14
const SPOKES := 72
const HEIGHT := 0.35


func setup(data: MapData, at: Vector3, radius: float, colour: Color) -> void:
	position = at
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS + 1:
		for spoke in SPOKES + 1:
			var out := Vector2.from_angle(TAU * spoke / SPOKES) * ring / RINGS
			tool.set_uv(out * 0.5 + Vector2.ONE * 0.5)
			var spot := Vector2(at.x, at.z) + out * radius
			tool.add_vertex(Vector3(spot.x, data.height(spot.x, spot.y) + HEIGHT, spot.y) - at)
	for ring in RINGS:
		for spoke in SPOKES:
			var a := ring * (SPOKES + 1) + spoke
			var b := a + SPOKES + 1
			for corner: int in [a, b, b + 1, a, b + 1, a + 1]:
				tool.add_index(corner)
	mesh = tool.commit()
	material_override = Fx.ground_mark()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_instance_shader_parameter("style", 6.0)
	set_instance_shader_parameter("colour", colour)
