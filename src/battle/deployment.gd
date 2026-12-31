class_name Deployment
extends RefCounted
## Setting up before a battle: what a side can spend, where it may place things, and a plan for whoever does not want to do it.
## During the battle the same rules serve for building defences around a flag. Then `flag` names it.

const BUDGET := 1400.0
const DEPTH := 0.2  ## How far ahead an attacker sets up, as a share of the way between the headquarters.
const BEYOND := 0.1  ## A defender's line runs this much past its outermost point.
const FARTHEST := 0.6  ## The most it can be, which leaves a fifth of the way to the line of the attacker.
const HEAD_START := 120.0  ## Metres along the road at which Auto lines up attackers, so that winding roads favour nobody.
const MOST_DEFENCES := 12
const FIELD := 80.0  ## How far from its flag a side can build during the battle.
const EDGE := 6.0  ## Distance kept from the edge of the map.
const GAP := 0.8  ## Metres between two vehicles.
const NUDGE := 14.0  ## A place this close to the wanted one will do.
const STEP := 6.0  ## Metres between two looks along a route.
const SPOTS := 36  ## Places at which a gun is considered.
const SPOTS_AT_ONCE := 3  ## In one frame of a running battle.
const ATTACK: Array[Array] = [
	["mbt", "mbt", "ifv", "ifv", "scout"], ["heavy", "mbt", "ifv", "ifv", "scout"], ["mbt", "mbt", "mbt", "ifv", "scout"],
	["mbt", "mbt", "ifv", "artillery", "scout"], ["mbt", "ifv", "ifv", "helicopter", "scout"],
]
const DEFEND: Array[Array] = [
	["mbt", "mbt", "ifv", "scout", "gun", "gun", "nest", "traps", "traps"],
	["heavy", "ifv", "ifv", "gun", "gun", "gun", "nest", "traps", "traps"],
]

var _battle: Battle
var _routes := {}
var _asked := false  ## For a road.
var _searches: Array[Dictionary] = []


func _init(battle: Battle) -> void:
	_battle = battle


# --- Money ------------------------------------------------------------------

## What a side may spend. Veterans cost nothing but take the place of ordinary vehicles, so a force does not grow with them.
static func budget(side: String, veterans: Array, rewards := {}) -> float:
	var ordinary: Array[String] = []
	for role: String in ATTACK[0]:
		ordinary.append(of(side, role))
	return BUDGET - _price(ordinary, rewards) + _price(without(ordinary, veterans), rewards)


## The vehicles still to buy when these veterans join: one of the same type less for each of them, or else the cheapest.
static func without(vehicles: Array[String], veterans: Array) -> Array[String]:
	var out: Array[String] = vehicles.duplicate()
	for veteran: Dictionary in veterans:
		if out.is_empty():
			break
		var drop := out[0]
		for id in out:
			if UnitCatalog.UNITS[id].cost < UnitCatalog.UNITS[drop].cost:
				drop = id
		out.erase(veteran.id if veteran.id in out else drop)
	return out


static func _price(ids: Array[String], rewards: Dictionary) -> float:
	return ids.reduce(func(sum: float, id: String) -> float: return sum + Rewards.price(id, rewards), 0.0)


## The vehicle or defence that a side has for a role.
static func of(side: String, role: String) -> String:
	for id: String in UnitCatalog.UNITS:
		if UnitCatalog.UNITS[id].faction == side and UnitCatalog.UNITS[id].role == role:
			return id
	return ""


# --- Ground -----------------------------------------------------------------

## How far the ground of a side reaches: 0 is its own headquarters, 1 that of the enemy.
func reach(side: String) -> float:
	var out := DEPTH
	for point in _held(side):
		out = maxf(out, _share(side, point.position) + BEYOND)
	return minf(out, FARTHEST)


func _share(side: String, at: Vector3) -> float:
	var way := _way(side)
	return Vector2(at.x - _battle.bases[side].x, at.z - _battle.bases[side].z).dot(way) / way.length_squared()


func _way(side: String) -> Vector2:
	var to: Vector3 = _battle.bases[UnitCatalog.opponent(side)] - _battle.bases[side]
	return Vector2(to.x, to.z)


func _held(side: String) -> Array[CapturePoint]:
	return _battle.points.filter(func(point: CapturePoint) -> bool: return point.owner == side)


func owns(side: String, at: Vector3) -> bool:
	return _on_map(at) and _share(side, at) <= reach(side)


func _on_map(at: Vector3) -> bool:
	return maxf(absf(at.x), absf(at.z)) <= _battle.data.play - EDGE


## The whole ground of a side is in view while it sets up.
func eyes(side: String) -> Array:
	var out := []
	var play := _battle.data.play
	for x in 13:
		for z in 13:
			var at := Vector3(x - 6, 0, z - 6) / 6.0 * play
			if _share(side, at) <= reach(side):
				out.append([at, play * 0.19])
	return out


## The two ends of the line at the edges of the map.
func line(side: String) -> PackedVector2Array:
	var way := _way(side)
	var middle := Vector2(_battle.bases[side].x, _battle.bases[side].z) + way * reach(side)
	var along := way.orthogonal().normalized() * _battle.data.play * 3.0
	var play := _battle.data.play
	var cut := Geometry2D.intersect_polyline_with_polygon([middle - along, middle + along],
		[Vector2(-play, -play), Vector2(play, -play), Vector2(play, play), Vector2(-play, play)])
	return cut[0] if not cut.is_empty() else PackedVector2Array()


## What the player wants to see first: the foremost point to hold, or else the ground between the headquarters and the line.
func front(side: String) -> Vector3:
	var held := _held(side)
	if held.is_empty():
		var base: Vector3 = _battle.bases[side]
		return base.lerp(_battle.bases[UnitCatalog.opponent(side)], reach(side) * 0.5)
	held.sort_custom(func(a: CapturePoint, b: CapturePoint) -> bool: return _share(side, a.position) > _share(side, b.position))
	return held[0].position


## Heading towards the enemy headquarters.
func ahead(side: String, at: Vector3) -> float:
	var to: Vector3 = _battle.bases[UnitCatalog.opponent(side)] - at
	return atan2(-to.x, -to.z)


## Why this cannot be bought and placed here, or an empty text.
func problem(id: String, at: Vector3, facing := INF, ignoring: Array[Unit] = [], flag: CapturePoint = null) -> String:
	var no := closed(UnitCatalog.UNITS[id].faction, flag) if flag else ""
	if no == "":
		no = refusal(id)
	return no if no != "" else obstacle(id, at, facing, ignoring, flag)


## Why a side cannot build around this flag now, or an empty text.
func closed(side: String, flag: CapturePoint) -> String:
	if _battle.mission and _battle.mission.forbids_building(side) != "":
		return _battle.mission.forbids_building(side)
	if not flag.belongs_to(side):
		return "You can build here once this flag is fully yours"
	if _battle.crews(flag)[UnitCatalog.opponent(side)] > 0:
		return "You can build here once the enemy is driven off"
	return ""


## Why this cannot be bought at all, or an empty text.
func refusal(id: String) -> String:
	var def: Dictionary = UnitCatalog.UNITS[id]
	if _battle.mission and _battle.mission.refuses(id) != "":
		return _battle.mission.refuses(id)
	if _battle.sides[def.faction].supply < _battle.sides[def.faction].price(id):
		return "Not enough supply"
	if def.get("fixed", false):
		if defences(def.faction) >= MOST_DEFENCES:
			return "No more defences fit in"
	elif _battle.count(def.faction) >= SideState.UNIT_LIMIT:
		return "No more vehicles fit in"
	return ""


## How many of a kind stand already.
func placed(id: String) -> int:
	return _battle.units.filter(func(unit: Unit) -> bool: return unit.id == id).size()


func defences(side: String) -> int:
	return _battle.units.filter(func(unit: Unit) -> bool: return unit.faction == side and unit.fixed and unit.alive and unit.def.role in UnitCatalog.DEFENCE_HINTS).size()


## Why nothing of this kind can stand here, or an empty text.
func obstacle(id: String, at: Vector3, facing := INF, ignoring: Array[Unit] = [], flag: CapturePoint = null) -> String:
	var def: Dictionary = UnitCatalog.UNITS[id]
	var side: String = def.faction
	if flag:
		if not _on_map(at) or Vector2(at.x - flag.position.x, at.z - flag.position.z).length() > FIELD:
			return "Build closer to the flag"
	elif not owns(side, at):
		return "Stay on your side of the line"
	var air: bool = def.get("air", false)
	if not air:
		for point in _battle.points:
			if point.owner != side and Vector2(at.x - point.position.x, at.z - point.position.z).length() < CapturePoint.RADIUS:
				return "Control points have to be taken in battle"
	if facing == INF:
		facing = ahead(side, at)
	var shape := outline(def, at, facing, GAP * 0.5)
	if not air:
		var spots := [Vector2(at.x, at.z)]
		for corner in shape:
			# Walls and rows of traps may touch a house, vehicles may not.
			spots.append(corner.lerp(spots[0], 0.5 if def.get("inert", false) else 0.25))
		if spots.any(func(p: Vector2) -> bool: return _battle.data.cost_at(Vector3(p.x, 0, p.y)) == 0):
			return "There is no room here"
		if def.get("fixed", false) and _battle.mission and _battle.mission.blocks(def, at):
			return "The convoy needs this road"
	for other in _battle.units + _battle.wrecks():
		if other.airborne == air and not ignoring.has(other) and _battle.sees(side, other) and Vector2(other.position.x - at.x, other.position.z - at.z).length() < 30.0 \
				and not Geometry2D.intersect_polygons(shape, outline(other.def, other.position, other.heading, GAP * 0.5)).is_empty():
			return "There is no room here"
	return ""


## The ground something stands on, seen from above.
static func outline(def: Dictionary, at: Vector3, facing: float, margin := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := corner * (Vector2(def.width, def.length) * 0.5 * UnitCatalog.SCALE + Vector2.ONE * margin)
		out.append(Vector2(at.x, at.z) + p.rotated(-facing))
	return out


## The nearest place where this can stand, or Vector3.INF.
func fit(id: String, at: Vector3, facing := INF, ignoring: Array[Unit] = [], within := NUDGE, flag: CapturePoint = null) -> Vector3:
	var ring := 0.0
	while ring <= within:
		var spots := maxi(int(TAU * ring / 2.5), 1)
		for n in spots:
			var p := at + Vector3.RIGHT.rotated(Vector3.UP, TAU * n / spots) * ring
			if obstacle(id, p, facing, ignoring, flag) == "":
				return _battle.data.on_ground(p)
		ring += 2.0
	return Vector3.INF


# --- Placing ----------------------------------------------------------------

## Buys something. Returns null when that is not possible, see problem(). Around a flag it still has to be built then.
func place(id: String, at: Vector3, facing := INF, flag: CapturePoint = null) -> Unit:
	var def: Dictionary = UnitCatalog.UNITS[id]
	if facing == INF:
		facing = ahead(def.faction, at)
	if problem(id, at, facing, [], flag) != "":
		return null
	_battle.sides[def.faction].spend(_battle.sides[def.faction].price(id))
	var unit := _battle.spawn(id, at, facing)
	if flag:
		_battle.build(unit)
	return unit


## Vehicles with a rank are veterans, who always come along.
func take_back(unit: Unit) -> bool:
	if unit.rank > 0:
		return false
	_battle.sides[unit.faction].supply += _battle.sides[unit.faction].price(unit.id)
	_battle.remove(unit)
	return true


## Moves a group, whose vehicles then stand side by side. Nothing moves when there is no room for all of them.
func shift(units: Array[Unit], to: Vector3) -> bool:
	var before := units.map(func(unit: Unit) -> Vector3: return unit.position)
	var spots := _battle.navigator.formation(to, units.size(), 14.0) if units.size() > 1 else PackedVector3Array([to])
	var waiting := units.duplicate()
	for i in units.size():
		var spot := fit(units[i].id, spots[i], units[i].heading, waiting)
		if spot == Vector3.INF:
			for k in units.size():
				units[k].stand(before[k], units[k].heading)
			return false
		units[i].stand(spot, units[i].heading)
		waiting.erase(units[i])
	return true


## Steps aside when there is no room to turn on the spot, or turns further when that does not help either.
func turn(unit: Unit, angle: float, flag: CapturePoint = null) -> void:
	for i in range(1, ceili(TAU / absf(angle)) + 1):
		var facing := wrapf(unit.heading + angle * i, -PI, PI)
		var spot := fit(unit.id, unit.position, facing, [unit] as Array[Unit], STEP, flag)
		if spot != Vector3.INF:
			unit.stand(spot, facing)
			return


func clear(side: String) -> void:
	for unit: Unit in _own(side):
		take_back(unit)


func _own(side: String) -> Array[Unit]:
	return _battle.units.filter(func(unit: Unit) -> bool: return unit.faction == side)


## Everything as it stands, for repeat().
func plan(side: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for unit in _own(side):
		out.append({"id": unit.id, "at": _battle.data.on_ground(unit.position), "heading": unit.heading, "veteran": unit.rank > 0})
	return out


## Sets up like the last time, as far as the budget and the veterans of today allow it.
func repeat(side: String, old: Array[Dictionary]) -> void:
	clear(side)
	var veterans := _own(side)
	for entry in old:
		if not entry.veteran:
			place(entry.id, entry.at, entry.heading)
			continue
		for unit in veterans:
			if unit.id == entry.id:
				unit.stand(entry.at, entry.heading)
				veterans.erase(unit)
				break


# --- Plans ------------------------------------------------------------------

## Sets up a side: vehicles along the ways to the nearest points, and defences around the points it holds.
func auto(side: String) -> void:
	clear(side)
	_routes.clear()
	var held := _to_hold(side)
	var plans := ATTACK if held.is_empty() else DEFEND
	if _battle.mission and _battle.mission.side == side and not _battle.mission.plans().is_empty():
		plans = _battle.mission.plans()
	var vehicles: Array[String] = []
	var works: Array[String] = []
	for role: String in plans.pick_random():
		(works if role in UnitCatalog.DEFENCE_HINTS else vehicles).append(of(side, role))
	held.sort_custom(func(a: CapturePoint, b: CapturePoint) -> bool: return _share(side, a.position) > _share(side, b.position))
	for id in works:
		_dig_in(id, side, held[placed(id) % held.size()])
	var veterans := _own(side).filter(func(unit: Unit) -> bool: return not unit.fixed)
	var force := []
	force.append_array(veterans)
	force.append_array(without(vehicles, veterans.map(func(unit: Unit) -> Dictionary: return {"id": unit.id})))
	var goals := _goals(side, held)
	for n in force.size():
		_line_up(force[n], side, goals[n % goals.size()])


## The points to set up around. In a mission only some of them matter.
func _to_hold(side: String) -> Array[CapturePoint]:
	if _battle.mission and _battle.mission.side == side:
		return _battle.mission.holds()
	return _held(side)


## Where the vehicles are heading: the points that can be taken first, or the ones to hold.
func _goals(side: String, held: Array[CapturePoint]) -> Array[Vector3]:
	var points := held if not held.is_empty() else _battle.points
	var out: Array[Vector3] = []
	for point in points:
		out.append(point.position)
	var base: Vector3 = _battle.bases[side]
	out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(base) < b.distance_squared_to(base))
	return out.slice(0, 3)


## `what` is a veteran who is there already or the id of a vehicle to buy.
func _line_up(what: Variant, side: String, goal: Vector3) -> void:
	var id: String = what.id if what is Unit else what
	var route := _route(_battle.bases[side], goal)
	var back := 0.45 if UnitCatalog.UNITS[id].role in ["artillery", "sam", "helicopter"] else 1.0
	var most := route.size() if not _held(side).is_empty() else mini(route.size(), int(HEAD_START / STEP))
	var last := 0
	while last < most and owns(side, route[last]):
		last += 1
	for i in range(int((last - 2) * back), 0, -1):
		var to := route[mini(i + 2, route.size() - 1)] - route[i - 1]
		if _settle(what, id, route[i], atan2(-to.x, -to.z), 0.0):
			return
	_settle(what, id, _battle.bases[side], ahead(side, _battle.bases[side]), 120.0)


func _settle(what: Variant, id: String, at: Vector3, facing: float, within: float, flag: CapturePoint = null) -> bool:
	var ignoring: Array[Unit] = []
	if what is Unit:
		ignoring.append(what)
	var spot := fit(id, at, facing, ignoring, within, flag)
	if spot == Vector3.INF:
		return false
	if what is Unit:
		what.stand(spot, facing)
		return true
	return place(id, spot, facing, flag) != null


## Places along the way from one place to another, STEP metres apart.
func _route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var key := [from, to]
	if not _routes.has(key):
		_routes[key] = paced(_battle.navigator.find_path(from, to))
	return _routes[key]


## The same path with a place every STEP metres.
static func paced(path: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array(path.slice(0, 1))
	var next := STEP
	for i in range(1, path.size()):
		var length := path[i - 1].distance_to(path[i])
		while next <= length:
			out.append(path[i - 1].lerp(path[i], next / length))
			next += STEP
		next -= length
	return out


## Puts something at a flag before the battle, free of charge: defences where they see the most, vehicles around it. Returns null when there is no room.
func station(id: String, side: String, flag: CapturePoint) -> Unit:
	var at := flag.position + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(12.0, 36.0)
	var facing := ahead(side, at)
	if UnitCatalog.UNITS[id].get("fixed", false):
		var search := _search(id, side, flag, flag)
		for spot: Vector3 in search.spots:
			_rate(search, spot)
		if search.best != Vector3.INF:
			at = search.best
			facing = search.heading
	var spot := fit(id, at, facing, [], FIELD * 0.5, flag)
	return _battle.spawn(id, spot, facing) if spot != Vector3.INF else null


## Whether dig_in() knows the road the enemy takes to a flag. If not, the search for it starts and soon answers.
func knows_road(side: String, flag: CapturePoint) -> bool:
	var key := [_battle.bases[UnitCatalog.opponent(side)], flag.position]
	if not _routes.has(key) and not _asked:
		_asked = true
		_battle.navigator.request(key[0], key[1], func(path: PackedVector3Array) -> void:
			_asked = false
			_routes[key] = paced(path))
	return _routes.has(key)


## The road of a side to a flag, seen from the flag, or nothing as long as the search for it goes on.
func road(side: String, flag: CapturePoint) -> PackedVector3Array:
	var rival := UnitCatalog.opponent(side)
	return _way_to(rival, flag) if knows_road(rival, flag) else PackedVector3Array()


## Builds something around a flag during the battle. The search for a good place takes a few frames, see tick().
func dig_in(id: String, side: String, flag: CapturePoint) -> void:
	if UnitCatalog.UNITS[id].get("inert", false):
		_lay_across(id, side, flag, flag)
	else:
		_searches.append(_search(id, side, flag, flag))


func searching() -> bool:
	return not _searches.is_empty()


func tick() -> void:
	if searching() and _look(_searches[0], SPOTS_AT_ONCE):
		_searches.pop_front()


## Guns go where they see most of the way the enemy has to take, traps lie across it.
func _dig_in(id: String, side: String, point: CapturePoint, flag: CapturePoint = null) -> void:
	if UnitCatalog.UNITS[id].get("inert", false):
		_lay_across(id, side, point, flag)
	else:
		_look(_search(id, side, point, flag), SPOTS)


func _way_to(side: String, point: CapturePoint) -> PackedVector3Array:
	var route := _route(_battle.bases[UnitCatalog.opponent(side)], point.position).duplicate()
	route.reverse()
	return route


func _lay_across(id: String, side: String, point: CapturePoint, flag: CapturePoint) -> void:
	var route := _way_to(side, point)
	for i in range(int(90.0 / STEP), int(40.0 / STEP), -1):
		if i + 1 < route.size():
			var to := route[i + 1] - route[i - 1]
			if _settle(id, id, route[i], atan2(-to.x, -to.z), 4.0, flag):
				return


## The search for the best place for a gun, see _look().
func _search(id: String, side: String, point: CapturePoint, flag: CapturePoint) -> Dictionary:
	return {"id": id, "side": side, "flag": flag, "route": _way_to(side, point), "spots": _battle.navigator.formation(point.position, SPOTS, 13.0),
		"next": 0, "best": Vector3.INF, "heading": 0.0, "score": 0.0}


## Looks at some more places and builds at the best one after the last. Returns whether the search is over.
func _look(search: Dictionary, count: int) -> bool:
	for n in count:
		if search.next >= search.spots.size():
			break
		_rate(search, search.spots[search.next])
		search.next += 1
	if search.next < search.spots.size():
		return false
	if search.best != Vector3.INF:
		_settle(search.id, search.id, search.best, search.heading, NUDGE, search.flag)
	return true


func _rate(search: Dictionary, spot: Vector3) -> void:
	if obstacle(search.id, spot, INF, [], search.flag) != "":
		return
	var route: PackedVector3Array = search.route
	var reach: float = UnitCatalog.UNITS[search.id].weapons[0].range
	var seen := Vector3.ZERO
	var score := randf() * 1.5
	for i in range(int(30.0 / STEP), mini(int(reach / STEP), route.size()), 2):
		if route[i].distance_to(spot) < reach and _battle.in_view(spot + Vector3.UP * 3.0, route[i] + Vector3.UP * 2.5):
			seen += (route[i] - spot).normalized()
			score += 1.0
	for unit in _own(search.side):
		if unit.fixed and unit.position.distance_to(spot) < 30.0:
			score -= 3.0
	if score > search.score:
		search.score = score
		search.best = spot
		search.heading = atan2(-seen.x, -seen.z) if seen.length() > 0.1 else ahead(search.side, spot)
