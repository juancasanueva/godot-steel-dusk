class_name PropField
extends Node3D
## Instanced trees, cars, lamps and bales with three detail levels. Vehicles can flatten them.

const STRIDE := 16
const GRID := 12.0
## Distance bands for detail levels 0, 1 and 2, in metres from the tile centre.
const BANDS := {"tree": [190.0, 520.0, 4200.0], "bush": [170.0, 420.0], "car": [230.0, 620.0], "lamp": [430.0], "mast": [1100.0], "bale": [520.0]}
const FALLS := {"tree_round": true, "tree_oval": true, "tree_cone": true, "lamp": true, "mast": true}
const REACH := {"tree_round": 0.6, "tree_oval": 0.6, "tree_cone": 0.6, "bush": 0.9, "lamp": 0.4, "mast": 0.5, "bale": 1.0,
	"car_hatch": 1.6, "car_sedan": 1.7, "car_van": 1.9}

var detail := 1.0

var _meshes := {}
var _materials := {}
var _tiles: Array[Dictionary] = []
var _buckets := {}
var _falling: Array[Dictionary] = []
var _flattened := PackedFloat32Array()  ## Four numbers for each: where it stood and which way it was pushed, x and z.


func setup(library: PackedScene, shader: Shader) -> void:
	var scene := library.instantiate()
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(node.name)] = (node as MeshInstance3D).mesh
	scene.free()
	for kind: String in ["tree", "solid"]:
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("sway", 1.0 if kind == "tree" else 0.0)
		material.set_shader_parameter("lamp_gain", 3.4 if kind == "tree" else 2.2)
		_materials[kind] = material


func mesh_of(kind: String) -> Mesh:
	return _meshes[kind]


func material_of(kind: String) -> Material:
	return _materials["tree" if kind.begins_with("tree") or kind == "bush" else "solid"]


func add_tile(kind: String, near: bool, buffer: PackedFloat32Array) -> void:
	var count := buffer.size() / STRIDE
	var family := kind.get_slice("_", 0)
	var bands: Array = BANDS[family]
	var levels: Array[MultiMesh] = []
	for level in bands.size():
		var mesh_name := kind if level == 0 else "%s_%d" % [kind, level]
		if not _meshes.has(mesh_name) or (not near and level == 0 and bands.size() > 1):
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = _meshes[mesh_name]
		multi.instance_count = count
		multi.buffer = buffer
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.material_override = material_of(kind)
		node.visibility_range_begin = 0.0 if level == 0 or not near and level == 1 else float(bands[level - 1])
		node.visibility_range_end = float(bands[level])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near and level < 2 and kind != "bush" \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		levels.append(multi)
	if near:
		_register(kind, buffer, count, levels)


func _register(kind: String, buffer: PackedFloat32Array, count: int, levels: Array[MultiMesh]) -> void:
	var tile := _tiles.size()
	_tiles.append({"kind": kind, "levels": levels})
	for i in count:
		var x := buffer[i * STRIDE + 3]
		var z := buffer[i * STRIDE + 11]
		var key := Vector2i(int(floorf(x / GRID)), int(floorf(z / GRID)))
		if not _buckets.has(key):
			_buckets[key] = []
		_buckets[key].append([x, z, tile, i])


## Knock over whatever stands within `radius`. Returns the kinds that were hit, with their positions.
func crush(at: Vector3, radius: float, heading: Vector3) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var low := Vector2i(int(floorf((at.x - radius - 2.0) / GRID)), int(floorf((at.z - radius - 2.0) / GRID)))
	var high := Vector2i(int(floorf((at.x + radius + 2.0) / GRID)), int(floorf((at.z + radius + 2.0) / GRID)))
	for kz in range(low.y, high.y + 1):
		for kx in range(low.x, high.x + 1):
			var bucket: Array = _buckets.get(Vector2i(kx, kz), [])
			for n in range(bucket.size() - 1, -1, -1):
				var item: Array = bucket[n]
				var kind: String = _tiles[item[2]].kind
				var dx: float = item[0] - at.x
				var dz: float = item[1] - at.z
				var limit := radius + float(REACH[kind])
				if dx * dx + dz * dz > limit * limit:
					continue
				bucket.remove_at(n)
				var push := Vector3(dx, 0, dz).normalized() * 0.4 + heading
				_topple(item[2], item[3], kind, push)
				_flattened.append_array([item[0], item[1], push.x, push.z])
				hits.append({"kind": kind, "position": Vector3(item[0], at.y, item[1])})
	return hits


func to_save() -> PackedFloat32Array:
	return _flattened.duplicate()


## Flattens at once whatever had been flattened when the battle was stored.
func from_save(saved: PackedFloat32Array) -> void:
	_flattened = saved.duplicate()
	for n in range(0, saved.size(), 4):
		var bucket: Array = _buckets.get(Vector2i(int(floorf(saved[n] / GRID)), int(floorf(saved[n + 1] / GRID))), [])
		for i in bucket.size():
			var item: Array = bucket[i]
			if item[0] == saved[n] and item[1] == saved[n + 1]:
				bucket.remove_at(i)
				_topple(item[2], item[3], _tiles[item[2]].kind, Vector3(saved[n + 2], 0, saved[n + 3]))
				_falling.back().time = 1.0
				break


func _topple(tile: int, index: int, kind: String, push: Vector3) -> void:
	var levels: Array[MultiMesh] = _tiles[tile].levels
	var start := levels[0].get_instance_transform(index)
	var axis := Vector3.UP.cross(push).normalized() if push.length() > 0.05 else Vector3.RIGHT
	_falling.append({"levels": levels, "index": index, "start": start, "axis": axis, "time": 0.0, "falls": FALLS.has(kind),
		"tint": levels[0].get_instance_custom_data(index), "lamp": kind == "lamp" or kind == "mast", "tree": kind.begins_with("tree")})


func _process(delta: float) -> void:
	for n in range(_falling.size() - 1, -1, -1):
		var f := _falling[n]
		f.time += delta * (1.5 if f.falls else 5.0)
		var t := minf(f.time, 1.0)
		var start: Transform3D = f.start
		var now := start
		if f.falls:
			now.basis = Basis(f.axis, t * t * 1.5) * start.basis
			now.origin = start.origin + Vector3.UP * 0.15 * t
			if f.tree:
				# The crown breaks on the ground instead of lying there like a barrel.
				var flat := smoothstep(0.55, 1.0, t)
				now.basis = Basis.from_scale(Vector3(1.0 + 0.2 * flat, 1.0 - 0.62 * flat, 1.0 + 0.2 * flat)) * now.basis
		else:
			now.basis = start.basis.scaled(Vector3(1.0 + 0.12 * t, 1.0 - 0.66 * t, 1.0 + 0.08 * t))
		for multi: MultiMesh in f.levels:
			multi.set_instance_transform(f.index, now)
			if f.lamp:
				multi.set_instance_custom_data(f.index, Color(1, 1, 1, 1.0 - t))
			elif f.tree or not f.falls:
				var tint: Color = f.tint
				multi.set_instance_custom_data(f.index, tint * (1.0 - (0.3 if f.tree else 0.45) * t))
		if t >= 1.0:
			_falling.remove_at(n)
