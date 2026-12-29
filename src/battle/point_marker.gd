class_name PointMarker
extends Node3D
## Flag and ground ring of a capture point or a headquarters.

const FLAG := preload("res://assets/shaders/flag.gdshader")

var _ring: MeshInstance3D
var _flag: MeshInstance3D
var _raised := 0.0


func setup(data: MapData, at: Vector3, radius: float) -> void:
	position = data.on_ground(at)
	_ring = Fx.make_ring(1, radius, Color(0.9, 0.86, 0.95))
	_ring.position.y = 0.5
	add_child(_ring)
	var up := data.normal(at.x, at.z)
	var right := Vector3.RIGHT.slide(up).normalized()
	_ring.basis = Basis(right * radius, up, right.cross(up) * radius)
	var pole := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.16
	mesh.bottom_radius = 0.26
	mesh.height = 17.0
	mesh.radial_segments = 8
	pole.mesh = mesh
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.86, 0.82, 0.90)
	pole.material_override = metal
	pole.position.y = 8.5
	add_child(pole)
	_flag = MeshInstance3D.new()
	var cloth := PlaneMesh.new()
	cloth.size = Vector2(7.2, 4.4)
	cloth.subdivide_width = 14
	cloth.subdivide_depth = 3
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.center_offset = Vector3(3.6, 0, 0)
	_flag.mesh = cloth
	var material := ShaderMaterial.new()
	material.shader = FLAG
	_flag.material_override = material
	add_child(_flag)
	show_state("", "", 0.0)


func show_state(owner_side: String, taking: String, progress: float) -> void:
	var neutral := Color(0.86, 0.82, 0.92)
	var side := owner_side if owner_side != "" else taking
	var colour: Color = UnitCatalog.FACTION_COLOURS.get(side, neutral)
	_ring.set_instance_shader_parameter("colour", colour)
	_ring.set_instance_shader_parameter("rival", neutral)
	_ring.set_instance_shader_parameter("progress", progress)
	_flag.set_instance_shader_parameter("side", {"nato": 1.0, "russia": 2.0}.get(side, 0.0))
	_raised = progress if side != "" else 0.0
	_flag.position.y = lerpf(4.0, 14.4, _raised)
