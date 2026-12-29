class_name FrontLine
extends Node3D
## The glowing line between the two sides, the vehicles that face each other across it, and the arrow of the next attack.

const LINE := preload("res://assets/shaders/front_line.gdshader")
const ARROW := preload("res://assets/shaders/attack_arrow.gdshader")
const WIDTH := 4.2  ## Half the width of the glowing band.
const LIFT := 0.9
const GAP := 8.5  ## Distance of the vehicles from the line.
const SPACING := 34.0
const MOST := 9

var _line: Node3D
var _old: Node3D  ## The line that is melting away.
var _fade: Tween
var _arrow: MeshInstance3D
var _threat: MeshInstance3D  ## The arrow of the counter-attack.
var _views: Array[VehicleView] = []


## The places in `still` have just changed hands and are drawn as they were before.
func draw_front(map: CampaignMap, still: Array[String] = []) -> void:
	_end_fade()
	if _line:
		_line.queue_free()
	_line = _build(map, still)
	add_child(_line)


## Lets the present line melt into the one that follows from the campaign now.
func fade_to(map: CampaignMap, wait: float) -> void:
	_end_fade()
	var old := _line
	_old = old
	var next := _build(map, [])
	add_child(next)
	_line = next
	_show(next, 0.0)
	_fade = create_tween()
	_fade.tween_interval(wait)
	_fade.tween_method(func(v: float) -> void: _show(old, v), 1.0, 0.0, 0.6)
	_fade.tween_callback(old.queue_free)
	_fade.tween_method(func(v: float) -> void: _show(next, v), 0.0, 1.0, 0.9)


func _end_fade() -> void:
	if _fade:
		_fade.kill()
		_fade = null
	if is_instance_valid(_old):
		_old.queue_free()
	_old = null


func _show(line: Node3D, share: float) -> void:
	for child in line.get_children():
		if child is MeshInstance3D:
			(child.material_override as ShaderMaterial).set_shader_parameter("shown", share)
		elif child is VehicleView:
			child.visible = share > 0.02
			child.scale = Vector3.ONE * maxf(share, 0.02)


func _build(map: CampaignMap, still: Array[String]) -> Node3D:
	var root := Node3D.new()
	var holder := func(id: String) -> String: return UnitCatalog.opponent(map.campaign.holder(id)) if id in still else map.campaign.holder(id)
	var material := ShaderMaterial.new()
	material.shader = LINE
	material.set_shader_parameter("nato", UnitCatalog.FACTION_COLOURS.nato)
	material.set_shader_parameter("russia", UnitCatalog.FACTION_COLOURS.russia)
	var posts: Array[Array] = []
	for border: Dictionary in map.file.meta.borders:
		var one: String = holder.call(border.a)
		var two: String = holder.call(border.b)
		if one == "" or two == "" or one == two:
			continue
		var points := map.file.blob(border.blob).to_vector3_array()
		if one == "russia":
			points.reverse()
		points = _smooth(points)
		var strip := MeshInstance3D.new()
		strip.mesh = _ribbon(map, points)
		strip.material_override = material
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(strip)
		_collect_posts(map, points, posts)
	_place_vehicles(map, root, posts)
	return root


## Rounds off the small steps of the district borders.
static func _smooth(points: PackedVector3Array) -> PackedVector3Array:
	for pass_ in 5:
		var next := points.duplicate()
		for i in range(1, points.size() - 1):
			next[i] = points[i] * 0.5 + (points[i - 1] + points[i + 1]) * 0.25
		points = next
	return points


static func _left(points: PackedVector3Array, i: int) -> Vector3:
	var ahead := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
	return Vector3(ahead.z, 0, -ahead.x).normalized()


## A flat band along the points. Each side follows the ground, so hills do not swallow it.
static func _ribbon(map: CampaignMap, points: PackedVector3Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var along := 0.0
	for i in points.size():
		if i > 0:
			along += points[i].distance_to(points[i - 1])
		var left := _left(points, i)
		var level := points[i].y
		for k: float in [-1.0, 1.0]:
			var side := points[i] + left * WIDTH * k
			level = maxf(level, map.height(side.x, side.z))
		for k: float in [1.0, -1.0]:
			var at := points[i] + left * WIDTH * k
			tool.set_uv(Vector2(along, 0.0 if k > 0.0 else 1.0))
			tool.add_vertex(Vector3(at.x, maxf(map.height(at.x, at.z), level - 0.8) + LIFT, at.z))
	return tool.commit()


## Spots along the line where two vehicles can face each other.
static func _collect_posts(map: CampaignMap, points: PackedVector3Array, posts: Array[Array]) -> void:
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i].distance_to(points[i - 1])
	var count := int(length / SPACING)
	var done := 0
	var along := 0.0
	for i in range(1, points.size() - 1):
		along += points[i].distance_to(points[i - 1])
		if done >= count or along < (done + 0.5) * length / count:
			continue
		done += 1
		var left := _left(points, i)
		if [points[i] + left * GAP, points[i] - left * GAP].all(func(at: Vector3) -> bool: return _is_free(map, at, posts)):
			posts.append([points[i], left])


static func _is_free(map: CampaignMap, at: Vector3, posts: Array[Array]) -> bool:
	if map.piece_at(at) == "":
		return false
	for spot: Vector3 in map.spots.values():
		if Vector2(spot.x - at.x, spot.z - at.z).length() < 11.0:
			return false
	return posts.all(func(post: Array) -> bool: return post[0].distance_to(at) > 20.0)


func _place_vehicles(map: CampaignMap, root: Node3D, posts: Array[Array]) -> void:
	_views.clear()
	var every := maxi(1, ceili(posts.size() / float(MOST)))
	var number := 0
	for i in range(0, posts.size(), every):
		for faction: String in ["nato", "russia"]:
			var team := UnitCatalog.roster(faction)
			var id: String = team[[2, 3, 1, 6][number % 4]]
			var away: Vector3 = posts[i][1] * (1.0 if faction == "nato" else -1.0)
			var at: Vector3 = posts[i][0] + away * GAP
			var view := VehicleView.new()
			root.add_child(view)
			view.setup(id, UnitCatalog.FACTION_COLOURS[faction], 1.15)
			for part: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
				if part.mesh is CylinderMesh:
					part.visible = false  # The blurred rotor disc is too heavy at this scale.
			at.y = map.height(at.x, at.z) + (6.5 if UnitCatalog.UNITS[id].get("air", false) else 0.15)
			view.position = at
			view.rotation.y = atan2(away.x, away.z) + 0.16 * sin(i * 3.7)
			_views.append(view)
		number += 1


func _process(delta: float) -> void:
	for view in _views:
		if is_instance_valid(view):
			view.animate(delta, 0.0, 0.0)


## Draws the arrow from the nearest friendly ground to a place, or removes it when the place is empty.
func point_at(map: CampaignMap, id: String) -> void:
	if _arrow:
		_arrow.queue_free()
	_arrow = _arrow_to(map, id, UiStyle.AMBER)


## The same for the place that the enemy marches on.
func threaten(map: CampaignMap, id: String) -> void:
	if _threat:
		_threat.queue_free()
	_threat = _arrow_to(map, id, UnitCatalog.FACTION_COLOURS[UnitCatalog.opponent(map.campaign.side)].lightened(0.15))


func _arrow_to(map: CampaignMap, id: String, colour: Color) -> MeshInstance3D:
	if id == "":
		return null
	var goal: Vector3 = map.spots[id]
	var gate := Vector3.INF
	var best := INF
	for border: Dictionary in map.file.meta.borders:
		if not id in [border.a, border.b] or not map.campaign.is_front(border.a, border.b):
			continue
		var points := map.file.blob(border.blob).to_vector3_array()
		var middle := points[points.size() / 2]
		var score := middle.distance_to(goal) - points.size() * 0.35
		if score < best:
			best = score
			gate = middle
	if gate == Vector3.INF:
		return null
	var way := Vector3(goal.x - gate.x, 0, goal.z - gate.z)
	var from := gate - way.normalized() * 24.0
	var to := goal - way.normalized() * 7.5
	from.y = map.height(from.x, from.z) + 1.5
	to.y = map.height(to.x, to.z) + 1.8
	var arrow := MeshInstance3D.new()
	arrow.mesh = _arrow_mesh(from, to)
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = ARROW
	material.set_shader_parameter("colour", colour)
	material.set_shader_parameter("reach", from.distance_to(to))
	arrow.material_override = material
	add_child(arrow)
	arrow.create_tween().tween_method(func(v: float) -> void: material.set_shader_parameter("shown", v), 0.0, 1.0, 0.35)
	return arrow


## A band that leaps over the front in an arc and ends in a point.
static func _arrow_mesh(from: Vector3, to: Vector3) -> ArrayMesh:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var side := Vector3(flat.z, 0, -flat.x).normalized()
	var bend := (from + to) * 0.5 + side * flat.length() * 0.16 + Vector3.UP * (7.0 + flat.length() * 0.16)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 36
	var length := from.distance_to(to)
	var neck := 1.0 - 7.5 / maxf(length, 12.0)
	var widths: Array[Vector2] = []  # Position along the curve and half width.
	for i in steps + 1:
		widths.append(Vector2(neck * i / steps, lerpf(1.5, 2.3, float(i) / steps)))
	widths.append(Vector2(neck, 4.8))
	widths.append(Vector2(1.0, 0.02))
	for entry in widths:
		var t := entry.x
		var at := from.lerp(bend, t).lerp(bend.lerp(to, t), t)
		var ahead := (bend - from).lerp(to - bend, t)
		var across := Vector3(ahead.z, 0, -ahead.x).normalized() * entry.y
		for k: float in [1.0, -1.0]:
			tool.set_uv(Vector2(t * length, 0.5 - 0.5 * k))
			tool.add_vertex(at + across * k)
	return tool.commit()
