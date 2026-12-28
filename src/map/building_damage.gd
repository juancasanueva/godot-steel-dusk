class_name BuildingDamage
extends RefCounted
## Health and collapse state of every building. The state lives in a texture that the building shader reads.

const SIZE := 256

var collapsed := {}

var _data: MapData
var _image: Image
var _texture: ImageTexture
var _health := {}
var _falling := {}
var _dirty := true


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


func tick(delta: float) -> void:
	for id: int in _falling.keys():
		_falling[id] += delta / 1.7
		var pixel := _image.get_pixel(id & 255, id >> 8)
		pixel.r = minf(_falling[id], 1.0)
		_image.set_pixel(id & 255, id >> 8, pixel)
		_dirty = true
		if _falling[id] >= 1.0:
			_falling.erase(id)
	if _dirty:
		_dirty = false
		_texture.update(_image)
