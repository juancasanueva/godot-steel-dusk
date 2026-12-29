class_name MapWorld
extends Node3D
## Builds everything visible on the map from a MapFile, a few pieces per frame.

signal progressed(fraction: float)
signal finished

const TREE_KINDS: Array[String] = ["tree_round", "tree_oval", "tree_cone", "bush"]
const GROUND := preload("res://assets/shaders/ground.gdshader")
const BUILDING := preload("res://assets/shaders/building.gdshader")
const WATER := preload("res://assets/shaders/water.gdshader")
const PROP := preload("res://assets/shaders/prop.gdshader")
const PROPS := preload("res://assets/props/props.glb")
const NAME_COLOUR := Color(0.93, 0.88, 1.0, 0.62)
const FRAME_BUDGET_USEC := 14000

var file: MapFile
var data: MapData
var props: PropField
var damage: BuildingDamage
var wind := 0.9  ## Speed of the wind turbines.

var _materials := {}
var _turbines: Array[Node3D] = []
var _names: Array[Label3D] = []
var _name_colour := NAME_COLOUR


func load_map(map_file: MapFile, map_data: MapData) -> void:
	file = map_file
	data = map_data
	_make_materials()
	_publish_globals()
	damage = BuildingDamage.new(data)
	props = PropField.new()
	props.name = "Props"
	add_child(props)
	props.setup(PROPS, PROP)
	await _build_chunks()
	await _build_props()
	_build_turbines()
	_build_street_names()
	finished.emit()


func _make_materials() -> void:
	for pair: Array in [["g", GROUND], ["b", BUILDING], ["w", WATER]]:
		var material := ShaderMaterial.new()
		material.shader = pair[1]
		_materials[pair[0]] = material


func _publish_globals() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	RenderingServer.global_shader_parameter_set("noise_map", _keep(ImageTexture.create_from_image(image)))
	var lamps := file.image("light_in")
	data.keep_lamps(lamps)
	RenderingServer.global_shader_parameter_set("lamp_near", _keep(ImageTexture.create_from_image(lamps)))
	RenderingServer.global_shader_parameter_set("lamp_far", _keep(ImageTexture.create_from_image(file.image("light_out"))))
	RenderingServer.global_shader_parameter_set("map_play", data.play)
	RenderingServer.global_shader_parameter_set("map_half", data.half)
	var clear := Image.create(4, 4, false, Image.FORMAT_R8)
	clear.fill(Color.WHITE)
	RenderingServer.global_shader_parameter_set("fog_of_war", _keep(ImageTexture.create_from_image(clear)))


var _kept: Array[Texture2D] = []


## Global shader parameters do not hold references, so the textures must be kept alive here.
func _keep(texture: Texture2D) -> Texture2D:
	_kept.append(texture)
	return texture


func _build_chunks() -> void:
	var chunks: Array = file.meta.chunks
	var jobs: Array[Dictionary] = []
	for index in chunks.size():
		for part: String in _materials:
			if file.has("%d%s/pos" % [index, part]):
				jobs.append({"name": "%d%s" % [index, part], "part": part, "near": int(chunks[index][3]) == 1})
	var results: Array[Array] = []
	results.resize(jobs.size())
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: results[i] = file.surface(jobs[i].name), jobs.size())
	var format := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	while not WorkerThreadPool.is_group_task_completed(task):
		progressed.emit(0.5 * WorkerThreadPool.get_group_processed_element_count(task) / jobs.size())
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(task)
	var started := Time.get_ticks_usec()
	for i in jobs.size():
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, results[i], [], {}, format)
		results[i] = []
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = _materials[jobs[i].part]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if jobs[i].part == "b" and jobs[i].near \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		if Time.get_ticks_usec() - started > FRAME_BUDGET_USEC:
			progressed.emit(0.5 + 0.35 * i / jobs.size())
			await get_tree().process_frame
			started = Time.get_ticks_usec()


func _build_props() -> void:
	var names := file.names_with("p/")
	for i in names.size():
		var parts := names[i].split("/")
		props.add_tile(parts[1], int(parts[2]) == 1, file.blob(names[i]).to_float32_array())
		if i % 24 == 23:
			progressed.emit(0.85 + 0.15 * i / names.size())
			await get_tree().process_frame


func _build_turbines() -> void:
	for at: Array in file.meta.turbines:
		var tower := MeshInstance3D.new()
		tower.mesh = props.mesh_of("turbine")
		tower.material_override = props.material_of("turbine")
		tower.position = data.on_ground(Vector3(at[0], 0, at[1]))
		tower.rotation.y = 0.7
		var rotor := MeshInstance3D.new()
		rotor.mesh = props.mesh_of("turbine_rotor")
		rotor.material_override = tower.material_override
		rotor.position = Vector3(0, 79.4, -4.2)
		tower.add_child(rotor)
		add_child(tower)
		_turbines.append(rotor)


## Names painted flat on the road, like on a printed map.
func _build_street_names() -> void:
	for street: Dictionary in file.meta.streets:
		var text := Label3D.new()
		text.text = street.name
		text.font = preload("res://assets/fonts/BarlowSemiCondensed-SemiBold.ttf")
		text.font_size = 48
		text.outline_size = 0
		text.pixel_size = street.size / 48.0
		text.modulate = NAME_COLOUR
		text.double_sided = false
		var at := data.on_ground(Vector3(street.x, 0, street.z))
		var up := data.normal(street.x, street.z)
		var along := Vector3(cos(street.heading), 0, -sin(street.heading)).slide(up).normalized()
		text.transform = Transform3D(Basis(along, up.cross(along), up), at + up * 0.45)
		text.visibility_range_end = 620.0
		text.visibility_range_end_margin = 60.0
		text.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(text)
		_names.append(text)


## Painted names dim at night and turn dark where snow covers the road. `air` is the light, `cover` the snow.
func tint_names(air: Color, cover: float) -> void:
	var lit := NAME_COLOUR * Color(minf(air.r, 1.0), minf(air.g, 1.0), minf(air.b, 1.0))
	var colour := lit.lerp(Color(lit.r * 0.28, lit.g * 0.26, lit.b * 0.40, 0.80), smoothstep(0.25, 0.55, cover))
	if absf(colour.get_luminance() - _name_colour.get_luminance()) < 0.012:
		return
	_name_colour = colour
	for text in _names:
		text.modulate = colour


func _process(delta: float) -> void:
	for rotor in _turbines:
		rotor.rotate_z(delta * wind)
