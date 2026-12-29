class_name CampaignMap
extends Node3D
## Germany as a board of territories with the front line running through it. Drag to move, pinch or scroll to zoom, tap to choose.

signal picked(id: String)

const FILE := "campaign/germany"
const LAND := preload("res://assets/shaders/campaign_land.gdshader")
const SEA := preload("res://assets/shaders/campaign_sea.gdshader")
const TOWN := preload("res://assets/shaders/town.gdshader")
const NEAREST := 105.0
const EDGE := 110.0  ## How far the view may move from the middle of the map.
const SLOP := 8.0

var file: MapFile
var campaign: Campaign
var camera := Camera3D.new()
var chosen := ""
var skirmish := false  ## Every place is open, whatever the front line says.
var left_margin := 0.0  ## Part of the screen that the menu covers.
var spots := {}  ## Place id to its position on the ground.

var _materials := {}
var _heights: PackedByteArray
var _columns: int
var _ids: Image
var _front: FrontLine
var _goal := CameraRig.new()  ## Where the player wants to look; the camera follows.
var _shown := CameraRig.new()
var _moved := false
var _gestures := TouchGestures.new()
var _press := Vector2.INF
var _dragging := false
var _kept: Array[Texture2D] = []


func setup() -> void:
	file = MapFile.open(FILE)
	_heights = file.blob("height")
	_columns = int(file.meta.half) * 2 + 1
	_ids = file.image("ids")
	for place: Dictionary in file.meta.places:
		spots[place.id] = Vector3(place.x, place.y, place.z)
	_publish_globals()
	_build_land()
	_build_sea()
	_build_towns()
	_build_names()
	_front = FrontLine.new()
	add_child(_front)
	camera.fov = CameraRig.FOV
	camera.near = 2.0
	camera.far = 1200.0
	add_child(camera)
	_goal.limit = EDGE * 2.0
	_shown.limit = EDGE * 2.0
	_gestures.panned.connect(_pan)
	_gestures.pinched.connect(_zoom)
	_gestures.tapped.connect(pick)
	get_viewport().size_changed.connect(func() -> void: _moved = false)


## Shows who holds what. The places in `fresh` change hands before the player's eyes.
func present(state: Campaign, fresh: Array[String] = []) -> void:
	campaign = state
	for id: String in file.meta.pieces:
		_paint(id)
	_front.threaten(self, "" if skirmish else campaign.threat)
	_front.draw_front(self, fresh)
	if fresh.is_empty():
		return
	for id in fresh:
		_materials[id].set_shader_parameter("old_tint", _tint(UnitCatalog.opponent(campaign.holder(id))))
	_spread(fresh, 0.0)
	_front.fade_to(self, 1.1)
	await create_tween().tween_method(func(r: float) -> void: _spread(fresh, r), 0.0, 130.0, 2.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished
	_spread(fresh, 1000.0)


## How far the new colour has run from the middle of these places.
func _spread(places: Array[String], reach: float) -> void:
	for id in places:
		_materials[id].set_shader_parameter("wave", reach)


func choose(id: String) -> void:
	chosen = id
	for piece: String in file.meta.pieces:
		_paint(piece)
	_front.point_at(self, id if campaign.can_attack(id) and not skirmish else "")
	if id != "" and not _moved:
		var home := _home()
		_goal.focus = home.focus + Vector3(spots[id].x, 0, spots[id].z) * 0.06
		_goal.distance = home.distance * 0.985


func height(x: float, z: float) -> float:
	var half: float = file.meta.half
	var gx := clampf(x + half, 0.0, _columns - 1.001)
	var gz := clampf(z + half, 0.0, _columns - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var north := lerpf(_sample(ix, iz), _sample(ix + 1, iz), gx - ix)
	var south := lerpf(_sample(ix, iz + 1), _sample(ix + 1, iz + 1), gx - ix)
	return lerpf(north, south, gz - iz)


func _sample(column: int, row: int) -> float:
	return _heights.decode_u16((row * _columns + column) * 2) / 65535.0 * file.meta.top


## The territory at a point of the map, or an empty string at sea.
func piece_at(point: Vector3) -> String:
	var size := Vector2(file.meta.skin[0], file.meta.skin[1])
	var uv := Vector2(point.x, point.z) / (size * 2.0) + Vector2(0.5, 0.5)
	if not Rect2(0, 0, 1, 1).has_point(uv):
		return ""
	var number := int(_ids.get_pixelv(Vector2i(uv * Vector2(_ids.get_size()))).r8)
	return file.meta.pieces[number - 1] if number > 0 else ""


# --- Building ---------------------------------------------------------------

func _publish_globals() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	for pair: Array in [["noise_map", image], ["lamp_near", _plain(Color(0, 1, 0))], ["lamp_far", _plain(Color(0, 1, 0))], ["fog_of_war", _plain(Color.WHITE)]]:
		var texture := ImageTexture.create_from_image(pair[1])
		_kept.append(texture)
		RenderingServer.global_shader_parameter_set(pair[0], texture)


static func _plain(colour: Color) -> Image:
	var out := Image.create(4, 4, false, Image.FORMAT_RGB8)
	out.fill(colour)
	return out


func _build_land() -> void:
	var picture := file.image("skin")
	picture.generate_mipmaps()
	var painted := ImageTexture.create_from_image(picture)
	var format := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	for id: String in file.meta.pieces:
		var material := ShaderMaterial.new()
		material.shader = LAND
		material.set_shader_parameter("skin", painted)
		material.set_shader_parameter("skin_half", Vector2(file.meta.skin[0], file.meta.skin[1]))
		if spots.has(id):
			material.set_shader_parameter("centre", Vector2(spots[id].x, spots[id].z))
		_materials[id] = material
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, file.surface(id), [], {}, format)
		var piece := MeshInstance3D.new()
		piece.mesh = mesh
		piece.material_override = material
		add_child(piece)


func _build_sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400, 1400)
	var sea := MeshInstance3D.new()
	sea.mesh = plane
	sea.material_override = ShaderMaterial.new()
	sea.material_override.shader = SEA
	sea.position.y = -1.6
	add_child(sea)


## Every bigger town is a handful of blocks, more and taller ones the more people live there.
func _build_towns() -> void:
	var rows := file.blob("towns").to_float32_array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var places: Array[Transform3D] = []
	for i in rows.size() / 4:
		var at := Vector3(rows[i * 4], 0, rows[i * 4 + 2])
		var people := rows[i * 4 + 3]
		var count := clampi(int(pow(people / 25000.0, 0.62) * 1.4), 1, 34)
		var reach := 0.35 + 0.36 * sqrt(count)
		for k in count:
			var angle := rng.randf() * TAU
			var away := sqrt(rng.randf()) * reach
			var spot := at + Vector3(cos(angle), 0, sin(angle)) * away
			var tall := rng.randf_range(0.45, 0.95) * (1.0 + 1.9 * (1.0 - away / reach) * minf(people / 900000.0, 1.0))
			var size := Vector3(rng.randf_range(0.42, 0.78), tall + 0.5, rng.randf_range(0.42, 0.78))
			spot.y = height(spot.x, spot.z) + size.y * 0.5 - 0.5
			places.append(Transform3D(Basis(Vector3.UP, rng.randf() * PI).scaled_local(size), spot))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = BoxMesh.new()
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		many.set_instance_custom_data(i, Color(rng.randf(), 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = TOWN
	add_child(node)


func _build_names() -> void:
	for land: Dictionary in file.meta.lands:
		var label := Label3D.new()
		label.text = land.name
		label.font = UiStyle.BOLD
		label.font_size = 96
		label.pixel_size = 0.050
		label.outline_size = 0
		label.modulate = Color(0.86, 0.80, 1.0, 0.34)
		label.no_depth_test = true
		label.shaded = false
		label.rotation.x = -PI / 2
		label.position = Vector3(land.x, 0, land.z)
		label.position.y = height(land.x, land.z) + 2.2
		add_child(label)


func _tint(holder: String) -> Color:
	return UnitCatalog.FACTION_COLOURS.get(holder, Color(0.42, 0.38, 0.52))


func _paint(id: String) -> void:
	var material: ShaderMaterial = _materials[id]
	var holder := campaign.holder(id)
	material.set_shader_parameter("tint", _tint(holder))
	material.set_shader_parameter("old_tint", _tint(holder))
	material.set_shader_parameter("strength", 1.0 if spots.has(id) else 0.8 if holder != "" else 0.25)
	material.set_shader_parameter("open_", 1.0 if campaign.can_attack(id) and not skirmish else 0.0)
	material.set_shader_parameter("chosen", 1.0 if id == chosen and id != "" else 0.0)


# --- View -------------------------------------------------------------------

## The view that shows all of Germany in the part of the screen beside the menu.
func _home() -> CameraRig:
	var home := CameraRig.new()
	var view := get_viewport().get_visible_rect().size
	var bounds: Array = file.meta.bounds
	var free := Rect2(left_margin, 0, view.x - left_margin, view.y).grow_individual(-14, -34, -20, -30)
	home.limit = EDGE * 2.0
	home.screen = view
	home.distance = 300.0
	for step in 10:
		var seen := Rect2(home.project(Vector3(bounds[0], 0, bounds[1])), Vector2.ZERO)
		for corner: Vector2 in [Vector2(bounds[2], bounds[1]), Vector2(bounds[0], bounds[3]), Vector2(bounds[2], bounds[3])]:
			seen = seen.expand(home.project(Vector3(corner.x, 0, corner.y)))
		home.distance = clampf(home.distance * maxf(seen.size.x / free.size.x, seen.size.y / free.size.y), NEAREST, CameraRig.FARTHEST)
		home.pan(seen.get_center(), free.get_center())
	return home


func _process(delta: float) -> void:
	if campaign == null or not is_visible_in_tree():
		return
	_gestures.tick(Time.get_ticks_msec() / 1000.0)
	var view := get_viewport().get_visible_rect().size
	_goal.screen = view
	if not _moved and chosen == "":
		_reset_view()
	_goal.distance = clampf(_goal.distance, NEAREST, _home().distance * 1.12)
	var weight := 1.0 - exp(-delta * 7.0)
	_shown.focus = _shown.focus.lerp(_goal.focus, weight)
	_shown.distance = lerpf(_shown.distance, _goal.distance, weight)
	camera.global_transform = _shown.transform()


func _reset_view() -> void:
	var home := _home()
	_goal.focus = home.focus
	_goal.distance = home.distance


## Puts the camera in place at once, for the moment the curtain opens.
func settle() -> void:
	_moved = false
	var id := chosen
	_reset_view()
	if id != "":
		choose(id)
	_shown.focus = _goal.focus
	_shown.distance = _goal.distance * 1.18
	camera.global_transform = _shown.transform()


func _unhandled_input(event: InputEvent) -> void:
	if campaign == null or not is_visible_in_tree():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if event is InputEventScreenTouch:
		if event.canceled:
			_gestures.cancel()
		elif event.pressed:
			_gestures.press(event.index, event.position, now)
		else:
			_gestures.lift(event.index, event.position, now)
	elif event is InputEventScreenDrag:
		_gestures.drag(event.index, event.position)
	elif event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom(event.position, 1.13)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom(event.position, 1.0 / 1.13)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press = event.position
			elif _press != Vector2.INF:
				if not _dragging:
					pick(event.position)
				_press = Vector2.INF
				_dragging = false
	elif event is InputEventMouseMotion and _press != Vector2.INF:
		if _dragging or event.position.distance_to(_press) > SLOP:
			_pan(event.position - event.relative if _dragging else _press, event.position)
			_dragging = true
	elif event is InputEventMagnifyGesture:
		_zoom(event.position, event.factor)
	elif event is InputEventPanGesture:
		_pan(event.position, event.position - event.delta * 14.0)


func _pan(from: Vector2, to: Vector2) -> void:
	_moved = true
	_goal.pan(from, to)
	_goal.focus = _goal.focus.clamp(Vector3(-EDGE * 1.5, 0, -EDGE), Vector3(EDGE, 0, EDGE))


func _zoom(at: Vector2, factor: float) -> void:
	_moved = true
	_goal.zoom(at, factor)
	_goal.distance = clampf(_goal.distance, NEAREST, _home().distance * 1.12)


## Markers are easier to hit than land, so the nearest one within a finger's width wins.
func pick(at: Vector2) -> void:
	var best := ""
	var nearest := 38.0
	for id: String in spots:
		var gap := screen_of(id).distance_to(at)
		if gap < nearest:
			nearest = gap
			best = id
	if best == "":
		var from := camera.project_ray_origin(at)
		var way := camera.project_ray_normal(at)
		best = piece_at(from + way * ((2.0 - from.y) / minf(way.y, -0.05)))
	if spots.has(best):
		picked.emit(best)


func screen_of(id: String) -> Vector2:
	return camera.unproject_position(spots[id] + Vector3.UP * 5.0)
