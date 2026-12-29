class_name BuildingDamage
extends RefCounted
## Health and collapse state of every building. The state lives in a texture that the building shader reads.

const SIZE := 256
const TALL := 38.0  ## Lower roofs only hide things when the camera is close.

var collapsed := {}

var _data: MapData
var _image: Image
var _texture: ImageTexture
var _health := {}
var _falling := {}
var _dirty := true
var _cut := {}  ## Building id to visible share, for buildings that stand between the camera and the action.


func _init(data: MapData) -> void:
	_data = data
	_image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBAF)
	for id in range(1, data.building_count()):
		_image.set_pixel(id & 255, id >> 8, Color(0, 0, data.building_value(id, MapData.Building.GROUND), 1))
	_texture = ImageTexture.create_from_image(_image)
	RenderingServer.global_shader_parameter_set("building_state", _texture)


static func full_health(area: float, top: float) -> float:
	return clampf(180.0 + area * 0.55 + top * 9.0, 240.0, 2600.0)


func health_of(id: int) -> float:
	return _health.get(id, _full(id))


func _full(id: int) -> float:
	return full_health(_data.building_value(id, MapData.Building.AREA), _data.building_value(id, MapData.Building.TOP))


## Returns true when this hit brings the building down.
func hit(id: int, amount: float) -> bool:
	if id <= 0 or id >= _data.building_count() or collapsed.has(id):
		return false
	var left := health_of(id) - amount
	_health[id] = left
	var pixel := _image.get_pixel(id & 255, id >> 8)
	pixel.g = clampf(1.0 - left / _full(id), 0.0, 1.0)
	_image.set_pixel(id & 255, id >> 8, pixel)
	_dirty = true
	if left > 0.0:
		return false
	collapsed[id] = true
	_falling[id] = 0.0
	return true


## Health left of every building that was hit.
func to_save() -> Dictionary:
	return _health.duplicate()


func from_save(saved: Dictionary) -> void:
	_health = saved.duplicate()
	for id: int in _health:
		var pixel := _image.get_pixel(id & 255, id >> 8)
		pixel.g = clampf(1.0 - _health[id] / _full(id), 0.0, 1.0)
		if _health[id] <= 0.0:
			collapsed[id] = true
			pixel.r = 1.0
		_image.set_pixel(id & 255, id >> 8, pixel)
	_dirty = true


func tick(delta: float) -> void:
	for id: int in _falling.keys():
		_falling[id] += delta / 1.7
		var pixel := _image.get_pixel(id & 255, id >> 8)
		pixel.r = minf(_falling[id], 1.0)
		_image.set_pixel(id & 255, id >> 8, pixel)
		_dirty = true
		if _falling[id] >= 1.0:
			_falling.erase(id)
	_tick_cuts(delta)
	if _dirty:
		_dirty = false
		_texture.update(_image)


## Tall buildings on the way from the camera to what it looks at, and any building around the camera itself.
func cut_away(camera: Vector3, focus: Vector3) -> void:
	var wanted := {}
	var limit := clampf(remap(camera.distance_to(focus), 90.0, 220.0, 5.0, TALL), 5.0, TALL)
	for i in 28:
		var p := camera.lerp(focus, i / 28.0)
		var id := _data.building_at(p)
		if id == 0 or collapsed.has(id):
			continue
		var top := _data.building_value(id, MapData.Building.TOP)
		if (top > limit or i < 8) and p.y < _data.building_value(id, MapData.Building.GROUND) + top + 3.0:
			wanted[id] = true
	for id: int in _cut:
		_cut[id].wanted = wanted.has(id)
	for id: int in wanted:
		if not _cut.has(id):
			_cut[id] = {"share": 1.0, "wanted": true}


func _tick_cuts(delta: float) -> void:
	for id: int in _cut.keys():
		var entry: Dictionary = _cut[id]
		var goal := 0.0 if entry.wanted else 1.0
		if entry.share == goal:
			if not entry.wanted:
				_cut.erase(id)
			continue
		entry.share = move_toward(entry.share, goal, delta * 3.2)
		var pixel := _image.get_pixel(id & 255, id >> 8)
		pixel.a = entry.share
		_image.set_pixel(id & 255, id >> 8, pixel)
		_dirty = true
