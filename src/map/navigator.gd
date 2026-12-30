class_name Navigator
extends RefCounted
## Weighted grid search. Requests run one at a time on a worker thread and answer on the main thread.

const RUBBLE := 34
const POSITION := 60  ## Ground around a gun position.
const TRAPS := 120  ## Ground full of tank traps. Worth a long way round, but never closed for good.
const BASE_COST := 8.0

var _data: MapData
var _grid := AStarGrid2D.new()
var _queue: Array[Dictionary] = []
var _task := -1
var _current: Dictionary
var _changes: Array[Callable] = []  ## Wait here while a search is running.
var _covered := {}  ## Cells under defences: their cost without them and how many lie there.


func _init(data: MapData) -> void:
	_data = data
	_grid.region = Rect2i(0, 0, data.nav_size, data.nav_size)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for y in data.nav_size:
		var start := 0
		var row := y * data.nav_size
		for x in range(1, data.nav_size + 1):
			if x < data.nav_size and data.costs[row + x] == data.costs[row + start]:
				continue
			var cost := data.costs[row + start]
			var span := Rect2i(start, y, x - start, 1)
			if cost == 0:
				_grid.fill_solid_region(span)
			elif cost != 8:
				_grid.fill_weight_scale_region(span, cost / BASE_COST)
			start = x


## Queue a search. `done` receives a PackedVector3Array, empty when there is no way.
func request(from: Vector3, to: Vector3, done: Callable) -> void:
	_queue.append({"from": from, "to": to, "done": done, "who": done.get_object_id()})


func tick() -> void:
	if _task != -1:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var done: Callable = _current.done
		# Whoever asked may be gone by now. The callable cannot tell: it looks at memory that something else may use already.
		if is_instance_id_valid(_current.who):
			done.call(_current.path)
	for change in _changes:
		change.call()
	_changes.clear()
	if not _queue.is_empty():
		_current = _queue.pop_front()
		_task = WorkerThreadPool.add_task(func() -> void: _current.path = find_path(_current.from, _current.to))


func finish() -> void:
	_queue.clear()
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := nearest_open(_data.cell_of(from))
	var goal := nearest_open(_data.cell_of(to))
	if start.x < 0 or goal.x < 0:
		return PackedVector3Array()
	var cells := _grid.get_id_path(start, goal)
	if cells.is_empty():
		return PackedVector3Array()
	var out := _straighten(cells)
	if goal == _data.cell_of(to):
		out[-1] = _data.on_ground(to)
	return out


## Drop every waypoint that can be skipped without touching a wall or leaving the cheap way.
func _straighten(cells: Array[Vector2i]) -> PackedVector3Array:
	var out := PackedVector3Array([_data.cell_centre(cells[0])])
	var anchor := 0
	var i := 1
	while i < cells.size():
		var reach := i
		var probe := i
		while probe < cells.size() and probe - anchor <= 40 and _clear(cells[anchor], cells[probe], _worst(cells, anchor, probe)):
			reach = probe
			probe += 1 if probe - i < 4 else 4
		out.append(_data.cell_centre(cells[reach]))
		anchor = reach
		i = reach + 1
	return out


func _worst(cells: Array[Vector2i], from: int, to: int) -> int:
	return maxi(maxi(_cost(cells[from]), _cost(cells[to])), _cost(cells[(from + to) / 2])) + 2


func _clear(a: Vector2i, b: Vector2i, limit: int) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for s in range(1, steps):
		var p := Vector2(a).lerp(Vector2(b), float(s) / steps)
		var cost := _cost(Vector2i(p.round()))
		if cost == 0 or cost > limit:
			return false
	return true


func _cost(cell: Vector2i) -> int:
	return _data.costs[cell.y * _data.nav_size + cell.x] if _data.in_grid(cell) else 0


func is_open(p: Vector3) -> bool:
	return _cost(_data.cell_of(p)) > 0


## Closest passable cell, searching outward in rings.
func nearest_open(cell: Vector2i, limit := 60) -> Vector2i:
	cell = cell.clamp(Vector2i.ZERO, Vector2i.ONE * (_data.nav_size - 1))
	if _cost(cell) > 0:
		return cell
	for ring in range(1, limit):
		var best := Vector2i(-1, -1)
		var best_distance := INF
		for d in range(-ring, ring + 1):
			for candidate: Vector2i in [cell + Vector2i(d, -ring), cell + Vector2i(d, ring), cell + Vector2i(-ring, d), cell + Vector2i(ring, d)]:
				var distance := Vector2(candidate - cell).length()
				if distance < best_distance and _cost(candidate) > 0:
					best = candidate
					best_distance = distance
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## Open parking spots around a point, nearest first.
func formation(centre: Vector3, count: int, spacing: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var origin := _data.cell_centre(nearest_open(_data.cell_of(centre)))
	if is_open(centre):
		origin = centre
	var ring := 0
	while out.size() < count and ring < 14:
		var slots := 1 if ring == 0 else ring * 6
		for k in slots:
			var angle := TAU * k / slots + ring * 0.4
			var p := origin + Vector3(cos(angle), 0, sin(angle)) * ring * spacing
			if out.size() < count and is_open(p):
				out.append(_data.on_ground(p))
		ring += 1
	while out.size() < count:
		out.append(_data.on_ground(origin))
	return out


func _change(action: Callable) -> void:
	if _task == -1:
		action.call()
	else:
		_changes.append(action)


## Makes vehicles avoid a defence. `size` is its width and length.
func cover(at: Vector3, heading: float, size: Vector2, cost: int) -> void:
	_change(_cover_now.bind(at, heading, size, cost, true))


## Undoes cover() with the same values.
func uncover(at: Vector3, heading: float, size: Vector2, cost: int) -> void:
	_change(_cover_now.bind(at, heading, size, cost, false))


func _cover_now(at: Vector3, heading: float, size: Vector2, cost: int, on: bool) -> void:
	var reach := int(size.length() * 0.5 / _data.nav_cell) + 2
	var middle := _data.cell_of(at)
	for y in range(middle.y - reach, middle.y + reach + 1):
		for x in range(middle.x - reach, middle.x + reach + 1):
			var cell := Vector2i(x, y)
			var away := (_data.cell_centre(cell) - at).rotated(Vector3.UP, -heading)
			if _cost(cell) == 0 or absf(away.x) > (size.x + _data.nav_cell) * 0.5 or absf(away.z) > (size.y + _data.nav_cell) * 0.5:
				continue
			var under: Array = _covered.get_or_add(cell, [_cost(cell), 0])
			under[1] += 1 if on else -1
			_weigh(cell, maxi(_cost(cell), cost) if on else _cost(cell) if under[1] > 0 else under[0])
			if under[1] <= 0:
				_covered.erase(cell)


func _weigh(cell: Vector2i, cost: int) -> void:
	_data.costs[cell.y * _data.nav_size + cell.x] = cost
	_grid.set_point_weight_scale(cell, cost / BASE_COST)


## Rubble can be driven over, slowly.
func open_building(id: int) -> void:
	_change(_open_now.bind(id))


func _open_now(id: int) -> void:
	var centre := _data.cell_of(Vector3(_data.building_value(id, MapData.Building.X), 0, _data.building_value(id, MapData.Building.Z)))
	var reach := int(_data.building_value(id, MapData.Building.RADIUS) * 2.6 / _data.nav_cell) + 3
	for y in range(maxi(centre.y - reach, 0), mini(centre.y + reach + 1, _data.nav_size)):
		for x in range(maxi(centre.x - reach, 0), mini(centre.x + reach + 1, _data.nav_size)):
			if _cost(Vector2i(x, y)) > 0:
				continue
			var mine := false
			var other := false
			for n: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var cell := Vector2i(x, y) + n
				if _data.in_grid(cell):
					var owner := _data.building_ids.decode_u16((cell.y * _data.nav_size + cell.x) * 2)
					mine = mine or owner == id
					other = other or (owner != 0 and owner != id)
			if mine and not other:
				_grid.set_point_solid(Vector2i(x, y), false)
				_weigh(Vector2i(x, y), RUBBLE)
