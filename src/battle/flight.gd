class_name Flight
extends RefCounted
## Moves a helicopter: flies straight over low roofs, swings around towers and leans into its turns.

const CRUISE := 27.0  ## Height above ground.
const CLEARANCE := 9.0  ## Height kept above roofs.
const TALL := 62.0  ## Buildings above this are flown around.
const CLIMB := 24.0
const PUSH := 15.0  ## Acceleration.
const ARRIVED := 3.0
const EDGE := 6.0  ## Distance kept from the edge of the map.
const FEELERS: Array[float] = [6.0, 16.0, 28.0, 42.0, 58.0, 74.0]
const BENDS: Array[float] = [0.0, 0.3, 0.6, 0.9, 1.25, 1.6, 2.0]

var position: Vector3
var velocity := Vector3.ZERO
var goal: Vector3:  ## Always inside the area that can be reached.
	set(to):
		var limit := _data.play - EDGE
		goal = Vector3(clampf(to.x, -limit, limit), to.y, clampf(to.z, -limit, limit))
var heading: float
var lean := Vector2.ZERO  ## Roll and pitch in radians.
var face := Vector3.INF  ## Look here instead of along the way.
var hold := false  ## Hover even when the goal is not reached.

var _data: MapData
var _side := 1.0
var _wander := randf() * TAU


func _init(data: MapData, at: Vector3, facing: float) -> void:
	_data = data
	position = data.on_ground(at)
	goal = position
	heading = facing


func to_save() -> Dictionary:
	return {"position": position, "velocity": velocity, "goal": goal, "lean": lean}


func from_save(saved: Dictionary) -> void:
	for key: String in saved:
		set(key, saved[key])


func travelling() -> bool:
	return Vector2(goal.x - position.x, goal.z - position.z).length() > ARRIVED


func tick(delta: float, top_speed: float, collapsed: Dictionary) -> void:
	var to := Vector3(goal.x - position.x, 0, goal.z - position.z)
	var distance := to.length()
	var wish := Vector3.ZERO
	if distance > ARRIVED * 0.6 and not hold:
		wish = _clear_way(to / distance, distance, collapsed) * minf(top_speed, 1.5 + distance * 0.75)
	elif hold:
		_wander += delta * 0.35
		wish = Vector3(cos(_wander), 0, sin(_wander)) * 3.2
	var floor_ := _floor_ahead(position, wish, collapsed)
	var lift := clampf((floor_ - position.y) * 1.6, -CLIMB * 0.5, CLIMB)
	# Slow down when the roof ahead is higher than we are.
	if position.y < floor_ - CLEARANCE * 0.5:
		wish *= clampf(1.0 - (floor_ - position.y - CLEARANCE * 0.5) / 26.0, 0.0, 1.0)
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wish, PUSH * delta * (1.8 if wish.length() < 1.0 else 1.0))
	var gained := (flat - Vector3(velocity.x, 0, velocity.z)) / maxf(delta, 0.001)
	velocity = Vector3(flat.x, move_toward(velocity.y, lift, 40.0 * delta), flat.z)
	var next := position + velocity * delta
	var limit := _data.play - EDGE
	next.x = clampf(next.x, -limit, limit)
	next.z = clampf(next.z, -limit, limit)
	if next.y < roof(next, collapsed) + 4.0 and next.y >= _data.height(next.x, next.z) + 4.0:
		next = Vector3(position.x, position.y + CLIMB * delta, position.z)
		velocity = Vector3(0, CLIMB, 0)
	position = next
	_turn(delta, flat, gained)


func _turn(delta: float, flat: Vector3, gained: Vector3) -> void:
	var look := face - position if face != Vector3.INF else flat
	if Vector2(look.x, look.z).length() > 1.5:
		var diff := wrapf(atan2(-look.x, -look.z) - heading, -PI, PI)
		heading = wrapf(heading + clampf(diff * 2.6, -1.9, 1.9) * delta, -PI, PI)
	var ahead := Vector3(-sin(heading), 0, -cos(heading))
	var right := ahead.cross(Vector3.UP)
	var wanted := Vector2(-gained.dot(right) * 0.022, -gained.dot(ahead) * 0.018 - flat.dot(ahead) * 0.006)
	lean = lean.lerp(wanted.clamp(Vector2(-0.45, -0.4), Vector2(0.45, 0.4)), 1.0 - exp(-delta * 3.5))


## Height of whatever stands here: ground or roof.
func roof(p: Vector3, collapsed: Dictionary) -> float:
	var ground := _data.height(p.x, p.z)
	var id := _data.building_at(p)
	if id == 0 or collapsed.has(id):
		return ground
	return maxf(ground, _data.building_value(id, MapData.Building.GROUND) + _data.building_value(id, MapData.Building.TOP))


func _tall(p: Vector3, collapsed: Dictionary) -> bool:
	var id := _data.building_at(p)
	return id > 0 and not collapsed.has(id) and _data.building_value(id, MapData.Building.TOP) > TALL


func _floor_ahead(from: Vector3, way: Vector3, collapsed: Dictionary) -> float:
	var top := _data.height(from.x, from.z) + CRUISE
	var ahead := way.normalized()
	var across := ahead.cross(Vector3.UP) * 5.0
	for reach: float in [0.0, 6.0, 12.0, 20.0, 30.0, 40.0]:
		for side: float in [-1.0, 0.0, 1.0]:
			var p := from + ahead * reach + across * side
			if not _tall(p, collapsed):
				top = maxf(top, roof(p, collapsed) + CLEARANCE)
	return top


## The wanted direction, bent just enough to miss every tower.
func _clear_way(ahead: Vector3, distance: float, collapsed: Dictionary) -> Vector3:
	for bend in BENDS:
		for side: float in [_side, -_side]:
			var way := ahead.rotated(Vector3.UP, bend * side)
			if _free(way, distance, collapsed):
				if bend > 0.0:
					_side = side
				return way
	return ahead.rotated(Vector3.UP, PI * 0.8 * _side)


func _free(way: Vector3, distance: float, collapsed: Dictionary) -> bool:
	var across := way.cross(Vector3.UP) * 9.0
	for reach in FEELERS:
		if reach > distance + 8.0:
			break
		for side: float in [-1.0, 0.0, 1.0]:
			if _tall(position + way * reach + across * side, collapsed):
				return false
	return true
