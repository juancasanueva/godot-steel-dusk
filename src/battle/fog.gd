class_name FogOfWar
extends RefCounted
## Paints what the player's side can see into a small texture that every world shader reads.

const SIZE := 192
const INTERVAL := 0.12

var _image: Image
var _texture: ImageTexture
var _brushes := {}
var _play: float
var _wait := 0.0


func _init(play: float) -> void:
	_play = play
	_image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	_image.fill(Color(0, 0, 0, 1))
	_texture = ImageTexture.create_from_image(_image)
	RenderingServer.global_shader_parameter_set("fog_of_war", _texture)


func _brush(radius: float) -> Image:
	var pixels := int(ceilf(radius / _play * SIZE / 2.0))
	if not _brushes.has(pixels):
		var image := Image.create(pixels * 2, pixels * 2, false, Image.FORMAT_RGBA8)
		for y in pixels * 2:
			for x in pixels * 2:
				var d := Vector2(x + 0.5 - pixels, y + 0.5 - pixels).length() / pixels
				image.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, 0.72, d)))
		_brushes[pixels] = image
	return _brushes[pixels]


## `eyes` holds [position, radius] pairs.
func tick(delta: float, eyes: Array) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = INTERVAL
	_image.fill(Color(0, 0, 0, 1))
	for eye: Array in eyes:
		var brush := _brush(eye[1])
		var half := brush.get_width() / 2
		var at := Vector2i(int((eye[0].x + _play) / (2.0 * _play) * SIZE) - half, int((eye[0].z + _play) / (2.0 * _play) * SIZE) - half)
		_image.blend_rect(brush, Rect2i(Vector2i.ZERO, brush.get_size()), at)
	_texture.update(_image)


func reveal_all() -> void:
	_image.fill(Color.WHITE)
	_texture.update(_image)
