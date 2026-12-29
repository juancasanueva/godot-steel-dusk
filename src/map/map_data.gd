class_name MapData
extends RefCounted
## Queryable battlefield: ground height, navigation costs and buildings. No scene nodes.

enum Building { X, Z, GROUND, TOP, RADIUS, AREA }

const BUILDING_FIELDS := 6

var meta: Dictionary
var half: float
var play: float
var nav_size: int
var nav_cell: float
var costs: PackedByteArray
var building_ids: PackedByteArray
var buildings: PackedFloat32Array

var _lamps: Image
var _heights: PackedFloat32Array
var _step: float
var _columns: int


static func from_file(file: MapFile) -> MapData:
	var data := MapData.new()
	data.setup(file.meta, file.blob("height").to_float32_array(), file.blob("nav"), file.blob("ids"),
		file.blob("buildings").to_float32_array())
	return data


func setup(header: Dictionary, heights: PackedFloat32Array, nav: PackedByteArray, ids: PackedByteArray,
		table: PackedFloat32Array) -> void:
	meta = header
	half = header.half
	play = header.play
	nav_size = int(header.nav_size)
	nav_cell = header.nav_cell
	_step = header.height_step
	_heights = heights
	_columns = int(roundf(sqrt(heights.size())))
	costs = nav
	building_ids = ids
	buildings = table


func height(x: float, z: float) -> float:
	var gx := clampf((x + half) / _step, 0.0, _columns - 1.001)
	var gz := clampf((z + half) / _step, 0.0, _columns - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var row := iz * _columns + ix
	return lerpf(lerpf(_heights[row], _heights[row + 1], fx),
		lerpf(_heights[row + _columns], _heights[row + _columns + 1], fx), fz)


func normal(x: float, z: float) -> Vector3:
	var e := 2.0
	return Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()


## Keeps a small copy of the street light, for vehicles that are seen in it at night.
func keep_lamps(light: Image) -> void:
	_lamps = light.duplicate()
	if _lamps.get_width() > 512:
		_lamps.resize(512, 512, Image.INTERPOLATE_BILINEAR)


## Street light that falls on this place, 0 to 1.
func lamp_at(p: Vector3) -> float:
	if _lamps == null or absf(p.x) >= play or absf(p.z) >= play:
		return 0.0
	var size := _lamps.get_width()
	return _lamps.get_pixel(int((p.x / play + 1.0) * 0.5 * size), int((p.z / play + 1.0) * 0.5 * size)).r


func on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, height(p.x, p.z), p.z)


## Where a ray meets the ground, or Vector3.INF when it never does.
func raycast(from: Vector3, direction: Vector3, reach := 4000.0) -> Vector3:
	var travelled := 0.0
	var previous := from
	while travelled < reach:
		var gap := previous.y - height(previous.x, previous.z)
		var advance := clampf(gap * 0.6, 0.5, 60.0)
		var next := previous + direction * advance
		if next.y <= height(next.x, next.z):
			for i in 12:
				var middle := (previous + next) * 0.5
				if middle.y > height(middle.x, middle.z):
					previous = middle
				else:
					next = middle
			return on_ground(next)
		previous = next
		travelled += advance
	return Vector3.INF


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floorf((p.x + play) / nav_cell)), int(floorf((p.z + play) / nav_cell)))


func cell_centre(cell: Vector2i) -> Vector3:
	var x := -play + (cell.x + 0.5) * nav_cell
	var z := -play + (cell.y + 0.5) * nav_cell
	return Vector3(x, height(x, z), z)


func in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < nav_size and cell.y < nav_size


func cost_at(p: Vector3) -> int:
	var cell := cell_of(p)
	return costs[cell.y * nav_size + cell.x] if in_grid(cell) else 0


## Building id at a position, or 0.
func building_at(p: Vector3) -> int:
	var cell := cell_of(p)
	return building_ids.decode_u16((cell.y * nav_size + cell.x) * 2) if in_grid(cell) else 0


func building_value(id: int, field: Building) -> float:
	return buildings[id * BUILDING_FIELDS + field]


func building_count() -> int:
	return buildings.size() / BUILDING_FIELDS


## First standing building between two points, or 0. Points are at gun and target height.
func building_between(from: Vector3, to: Vector3, ignore: Dictionary) -> int:
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	var steps := int(ceilf(flat / (nav_cell * 0.8)))
	for i in range(1, steps):
		var p := from.lerp(to, float(i) / steps)
		var id := building_at(p)
		if id > 0 and not ignore.has(id) and p.y < building_value(id, Building.GROUND) + building_value(id, Building.TOP):
			return id
	return 0


## Whether the ground rises above the straight line between two points.
func hill_between(from: Vector3, to: Vector3) -> bool:
	var steps := int(ceilf(Vector2(to.x - from.x, to.z - from.z).length() / _step))
	for i in range(1, steps):
		var p := from.lerp(to, float(i) / steps)
		if height(p.x, p.z) > p.y:
			return true
	return false
