class_name Commander
extends RefCounted
## Plays one side: buys vehicles, sends groups to points, digs in at its flags, calls support and pulls damaged vehicles back.
## The highest level is played by Ace, which attacks in another way.

## `supports` and `missiles` are the chances that it uses a target for a strike when it thinks. It even saves up for missiles.
const LEVELS := [
	{"think": 4.0, "income": 0.75, "retreat": false, "supports": 0.15, "missiles": 0.02, "digs": 0.1},
	{"think": 2.4, "income": 1.0, "retreat": true, "supports": 0.5, "missiles": 0.25, "digs": 0.2},
	{"think": 1.4, "income": 1.6, "retreat": true, "supports": 1.0, "missiles": 0.9, "digs": 0.45},
]
const MIX := {"scout": 1.0, "ifv": 3.0, "mbt": 5.0, "heavy": 2.6, "artillery": 1.6, "sam": 0.35, "helicopter": 1.8}
const WORKS := ["gun", "gun", "gun", "nest", "traps"]  ## One of these at random when it digs in.
const WORKS_AT_A_FLAG := 3
const WORTH_A_MISSILE := 210.0  ## Supply that it should destroy at least.
const MAY_LEAVE := 0.4  ## What a vehicle counts as a target of a missile. Guns and nests cannot drive away.
const ENOUGH_VEHICLES := 6  ## Below that, it builds no defences.
const WORTH_A_BRIDGE := 500.0  ## Metres that it goes out of its way for the goal of a mission.
const ESCORTS := 3  ## Vehicles that stay with its convoy.
const VANGUARD := 12  ## How far they drive ahead of it, in places of the road.
const RAID := 300.0  ## Vehicles this close to a truck of the enemy go for it.
const PRIZE := 3.0  ## How much more a truck is worth to a helicopter than it costs.
const A_FEW_VEHICLES := 3  ## Below that, it does not save up for missiles either: every bit of supply goes into vehicles.

var _battle: Battle
var side: String
var _level: Dictionary
var _wait := 2.0
var _saving := ""
var _aim: Unit  ## The gun that it saves up for a missile against.
var _missions := {}  ## Unit instance id to point index.
var _escort: Array[Unit] = []


func _init(battle: Battle, faction: String, difficulty: int) -> void:
	_battle = battle
	side = faction
	_level = LEVELS[clampi(difficulty, 0, 2)]
	battle.sides[side].income_factor = _level.income


## Puts its force on the map before the battle.
func set_up() -> void:
	_battle.deployment.auto(side)


func tick(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = _level.think * randf_range(0.8, 1.2)
	_buy()
	_command()
	_flee()
	if randf() < _level.supports:
		_support()


func _buy() -> void:
	var beaten := _battle.count(side) < A_FEW_VEHICLES
	if beaten and _saving == "missile":
		_saving = ""
	elif not beaten and _saving != "missile" and randf() < _level.missiles and _missile_target():
		_saving = "missile"
	if _saving == "":
		_saving = _next_purchase()
	if _saving == "missile":
		if _launch():
			_saving = ""
	elif _saving != "" and UnitCatalog.UNITS[_saving].get("fixed", false):
		if _dig_in(_saving):
			_saving = ""
	elif _saving != "" and _battle.can_deploy(_saving):
		_battle.deploy(_saving)
		_saving = ""


## Returns false as long as it has to wait for supply. Guns stay where they were seen last, groups of vehicles do not.
func _launch() -> bool:
	var target := _missile_target()
	if target:
		_aim = target if target.fixed else null
	elif is_instance_valid(_aim) and _aim.alive and not _ours_near(_aim.position):
		target = _aim
	if target and _battle.sides[side].supply < UnitCatalog.SUPPORTS.missile.cost:
		return false
	if target:
		_battle.supports.call_in(side, "missile", target.position)
	_aim = null
	return true


func _ours_near(at: Vector3) -> bool:
	return _battle.units.any(func(unit: Unit) -> bool: return unit.faction == side and not unit.inert and unit.position.distance_to(at) < UnitCatalog.SUPPORTS.missile.radius)


## `digs` is the share of its purchases that are defences, as long as a flag needs some.
func _next_purchase() -> String:
	var full := _battle.count(side) >= SideState.UNIT_LIMIT
	if (full or randf() < _level.digs) and _flag_to_hold() != null:
		return Deployment.of(side, WORKS.pick_random())
	if full:
		return ""
	var have := {}
	for unit in _battle.units:
		if unit.faction == side:
			have[unit.def.role] = have.get(unit.def.role, 0) + 1
	var rivals := {}
	for unit in _battle.units:
		if unit.faction != side:
			rivals[unit.def.role] = rivals.get(unit.def.role, 0) + 1
	var best := ""
	var best_need := -INF
	for id in UnitCatalog.roster(side):
		var role: String = UnitCatalog.UNITS[id].role
		var need: float = _want(role, rivals) / (have.get(role, 0) + 0.7) * randf_range(0.7, 1.3)
		if need > best_need:
			best_need = need
			best = id
	return best


## How much it wants vehicles of this kind, compared with the others. `rivals` counts what the enemy has.
func _want(role: String, rivals: Dictionary) -> float:
	if role == "sam":
		return MIX.sam + rivals.get("helicopter", 0) * 2.4
	if role == "helicopter":
		return MIX.helicopter / (1.0 + rivals.get("sam", 0) * 1.3)
	return MIX[role]


## Returns false as long as it has to wait for supply or for a look at the map.
func _dig_in(id: String) -> bool:
	var flag := _flag_to_hold()
	if flag == null or _battle.deployment.defences(side) >= Deployment.MOST_DEFENCES:
		return true
	if _battle.sides[side].supply < _battle.sides[side].price(id) or not _battle.deployment.knows_road(side, flag):
		return false
	_battle.deployment.dig_in(id, side, flag)
	return true


## Its defences at a flag.
func _works(flag: CapturePoint) -> Array[Unit]:
	return _battle.units.filter(func(unit: Unit) -> bool: return unit.fixed and unit.faction == side and unit.position.distance_to(flag.position) < Deployment.FIELD + 10.0)


## Vehicles that it wants to have before it digs in.
func _enough() -> int:
	return ENOUGH_VEHICLES


## The held flag closest to the enemy that is quiet and has few defences, or null.
func _flag_to_hold() -> CapturePoint:
	if _battle.count(side) < _enough():
		return null
	var best: CapturePoint = null
	var rival: Vector3 = _battle.bases[UnitCatalog.opponent(side)]
	for flag in _battle.points:
		if _battle.deployment.closed(side, flag) != "" or _threat(flag.position) > 0:
			continue
		if _works(flag).size() < WORKS_AT_A_FLAG and (best == null or flag.position.distance_squared_to(rival) < best.position.distance_squared_to(rival)):
			best = flag
	return best


func _command() -> void:
	var idle: Array[Unit] = []
	var load_ := {}
	_choose_escort()
	for unit in _battle.units:
		if unit.faction != side or not unit.fights():
			continue
		var key := unit.get_instance_id()
		if _rests(unit):
			continue
		if unit.airborne:
			_hunt(unit)
			continue
		if _minds_the_convoy(unit):
			continue
		if unit.is_moving() and _missions.has(key) and _needs_us(_battle.points[_missions[key]]):
			load_[_missions[key]] = load_.get(_missions[key], 0) + 1
		elif unit.target == null or not _missions.has(key):
			idle.append(unit)
	for unit in idle:
		var at := unit.get_instance_id()
		var pick := _choose_point(unit, load_)
		if pick < 0:
			continue
		load_[pick] = load_.get(pick, 0) + 1
		if _missions.get(at, -1) == pick and unit.position.distance_to(_battle.points[pick].position) < CapturePoint.RADIUS:
			continue
		_missions[at] = pick
		var slots := _battle.navigator.formation(_post(unit, _battle.points[pick].position), 8, 12.0)
		unit.command_move(slots[load_[pick] % slots.size()], unit.def.role != "scout")


# --- Convoys ----------------------------------------------------------------

## The convoy that still has trucks on the road, or null.
func _convoy() -> ConvoyMission:
	var out := _battle.mission as ConvoyMission
	return out if out and not out.trucks.is_empty() else null


## Those closest to its own convoy stay with it for as long as they can fight.
func _choose_escort() -> void:
	var convoy := _convoy()
	if convoy == null or convoy.side != side:
		_escort.clear()
		return
	var able := _battle.units.filter(func(unit: Unit) -> bool:
		return unit.faction == side and unit.alive and unit.fights() and unit.def.role in ["ifv", "mbt", "heavy"] and unit.health > unit.max_health * 0.4)
	able.sort_custom(func(a: Unit, b: Unit) -> bool: return a.position.distance_squared_to(convoy.trucks[0].position) < b.position.distance_squared_to(convoy.trucks[0].position))
	_escort = _escort.filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and unit in able)
	for unit: Unit in able:
		if _escort.size() < ESCORTS and not unit in _escort:
			_escort.append(unit)


## Whether a convoy keeps this vehicle busy, as part of the escort or on the hunt for trucks.
func _minds_the_convoy(unit: Unit) -> bool:
	var convoy := _convoy()
	if convoy == null or unit.def.role in ["artillery", "sam"]:
		return false
	var to := Vector3.INF
	if convoy.side != side:
		var truck := _truck_near(unit, convoy)
		if truck:
			to = truck.position
	elif unit in _escort and convoy.state() != "shut":
		to = convoy.road[mini(convoy.place_at(convoy.trucks[0].position) + VANGUARD - _escort.find(unit) * 3, convoy.road.size() - 1)]
	if to == Vector3.INF:
		return false
	_missions.erase(unit.get_instance_id())
	if unit.target == null and (unit.goal if unit.is_moving() else unit.position).distance_to(to) > 20.0:
		unit.command_move(to, true)
	return true


func _truck_near(unit: Unit, convoy: ConvoyMission) -> Unit:
	var best: Unit = null
	for truck in convoy.trucks:
		var gap := unit.position.distance_to(truck.position)
		if gap < RAID and _battle.sees(side, truck) and (best == null or gap < unit.position.distance_to(best.position)):
			best = truck
	return best


# --- Vehicles ---------------------------------------------------------------

## Sends a damaged vehicle back, and leaves it alone while it is repaired.
func _rests(unit: Unit) -> bool:
	if not _level.retreat:
		return false
	var safe := _battle.is_friendly_ground(unit)
	if unit.health < unit.max_health * (0.45 if unit.airborne else 0.28) and not safe:
		_missions.erase(unit.get_instance_id())
		unit.command_move(_battle.navigator.formation(_battle.bases[side], 9, 13.0)[randi() % 9])
		return true
	return unit.health < unit.max_health * 0.7 and safe and unit.target == null


## Where a vehicle fights for a place. Howitzers and air defences stay behind.
func _post(unit: Unit, at: Vector3) -> Vector3:
	if not unit.def.role in ["artillery", "sam"]:
		return at
	var behind := 210.0 if unit.def.role == "artillery" else 75.0
	return at.lerp(_battle.bases[side], clampf(behind / maxf(at.distance_to(_battle.bases[side]), 1.0), 0.0, 1.0))


## Whether a missile of either side is about to hit this place.
func _doomed(at: Vector3) -> bool:
	for goal in _battle.supports.missiles():
		if Vector2(at.x - goal.x, at.z - goal.z).length() < UnitCatalog.SUPPORTS.missile.radius:
			return true
	return false


## Drives everything out of the rings of missiles. Beginners do not notice them.
func _flee() -> void:
	if not _level.retreat:
		return
	for goal in _battle.supports.missiles():
		for unit in _battle.units:
			var way := Vector3(unit.position.x - goal.x, 0, unit.position.z - goal.z)
			var reach: float = UnitCatalog.SUPPORTS.missile.radius
			if unit.faction != side or not unit.fights() or way.length() > reach + 4.0:
				continue
			way = way.normalized() if way.length() > 1.0 else Vector3(_battle.bases[side].x - goal.x, 0, _battle.bases[side].z - goal.z).normalized()
			var best := Vector3.INF
			for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.4, -2.4]:
				var spot := _battle.data.on_ground(goal + way.rotated(Vector3.UP, turn) * (reach + 16.0))
				if best == Vector3.INF or (not _battle.navigator.is_open(best) and _battle.navigator.is_open(spot)):
					best = spot
			_missions.erase(unit.get_instance_id())
			unit.command_move(best)


## Helicopters look for something worth a missile and keep away from air defences.
func _hunt(unit: Unit) -> void:
	if unit.target or (unit.is_moving() and randf() < 0.6):
		return
	var best: Unit = null
	var best_score := 0.0
	for enemy in _battle.units:
		if enemy.faction == side or enemy.airborne or not enemy.is_worth_a_shot() or not _battle.sees(side, enemy):
			continue
		var score: float = _prize(enemy) / (120.0 + unit.position.distance_to(enemy.position))
		for guard in _battle.units:
			if guard.faction != side and guard.def.has("radar") and _battle.sees(side, guard) and guard.position.distance_to(enemy.position) < 260.0:
				score *= 0.35
		if score > best_score:
			best_score = score
			best = enemy
	if best:
		unit.command_move(best.position, true)
	else:
		unit.command_move(_battle.points[_choose_point(unit, {})].position + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60)), true)


func _prize(enemy: Unit) -> float:
	return enemy.def.cost * (PRIZE if enemy.cargo else 1.0)


func _needs_us(point: CapturePoint) -> bool:
	return _is_the_goal(point) or point.owner != side or point.progress < 1.0 or point.contested


## The point that a mission is about is never safe.
func _is_the_goal(point: CapturePoint) -> bool:
	return _battle.mission != null and point == _battle.mission.focus()


func _choose_point(unit: Unit, load_: Dictionary) -> int:
	var best := -1
	var best_score := INF
	for i in _battle.points.size():
		var point := _battle.points[i]
		var score := unit.position.distance_to(point.position)
		score += load_.get(i, 0) * 130.0
		if not _needs_us(point):
			score += 420.0 + point.position.distance_to(_battle.bases[side]) * -0.35
		if _is_the_goal(point):
			score -= WORTH_A_BRIDGE
		if point.owner == UnitCatalog.opponent(side):
			score -= 90.0
		if _doomed(point.position):
			score += 5000.0
		score += _threat(point.position) * (45.0 if unit.def.role in ["heavy", "mbt"] else 110.0)
		score *= randf_range(0.88, 1.12)
		if score < best_score:
			best_score = score
			best = i
	return best


func _threat(at: Vector3) -> int:
	var total := 0
	for enemy in _battle.units:
		if enemy.faction != side and enemy.is_worth_a_shot() and _battle.sees(side, enemy) and enemy.position.distance_to(at) < 130.0:
			total += 1
	return total


## Where a missile does the most damage without hitting its own side, or null when nothing is worth one.
func _missile_target() -> Unit:
	if _battle.supports.ready_in(side, "missile") > 0.0:
		return null
	var best: Unit = null
	var most := WORTH_A_MISSILE
	for enemy in _battle.units:
		if enemy.faction == side or not enemy.is_worth_a_shot() or not _battle.sees(side, enemy) or enemy.speed > 5.0 or not _battle.supports.allows(side, "missile", enemy.position) or _ours_near(enemy.position):
			continue
		var worth := 0.0
		for other in _battle.units:
			if other.faction != side and not other.delivered and _battle.sees(side, other):
				var gap := other.position.distance_to(enemy.position)
				var hit := Ballistics.splash(Supports.WARHEAD.damage, gap, Supports.WARHEAD.splash)
				worth += other.def.cost * minf(hit / other.health, 1.0) * (1.0 if other.fixed else MAY_LEAVE)
		if worth > most:
			most = worth
			best = enemy
	return best


func _support() -> void:
	var best: Unit = null
	var crowd := 1
	for enemy in _battle.units:
		if enemy.faction == side or not enemy.is_worth_a_shot() or not _battle.sees(side, enemy) or enemy.speed > 5.0 or not _battle.supports.allows(side, "airstrike", enemy.position):
			continue
		var near := 0
		for other in _battle.units:
			if other.is_worth_a_shot() and other.position.distance_to(enemy.position) < 34.0:
				near += 1 if other.faction != side else -2
		if near > crowd:
			crowd = near
			best = enemy
	if best == null:
		return
	if crowd >= 3 and _battle.supports.can_call(side, "airstrike"):
		_battle.supports.call_in(side, "airstrike", best.position)
	elif _battle.supports.can_call(side, "barrage"):
		_battle.supports.call_in(side, "barrage", best.position)
