class_name Ace
extends Commander
## The best commander. It does not feed its vehicles one by one to a flag that is held. It gathers a group out of reach,
## looks at the defences with a drone, strikes at them, attacks with everything at once and breaks off when that fails.

enum Stage { GATHER, STRIKE, ATTACK }

# Places, in metres.
const STAND_OFF := 290.0  ## Where the group gathers, measured from the flag. Guns reach 235.
const FAR_BACK := 430.0  ## The same for howitzers and air defences.
const HOWITZER := 600.0  ## How far howitzers reach.
const NEAR := 75.0  ## Vehicles this close to the place where the group gathers are ready.
const AROUND := 150.0  ## Whatever stands this close to a flag defends it.
const PREY := 420.0  ## Helicopters hunt this far from the group.
const COVERED := 260.0  ## They keep away this far from air defences and nests.
const RESCUE := 700.0  ## The group turns back this far for a flag of its own.
# What it needs, in supply.
const HELD := 200.0  ## Defenders of a flag that are worth more take a group to beat.
const UNKNOWN := 400.0  ## What it expects at a flag of the enemy that it has not looked at.
const FIRST := 400.0  ## The smallest group for a flag that nobody has taken yet.
const SMALLEST := 600.0  ## The same for one that the enemy has.
const LARGEST := 2400.0
const SURE := 1.2  ## A group is worth this much more than what it knows about the defenders.
const GUNS_COUNT := 2.0  ## Guns are dug in and shoot first: they count as much more than they cost.
const STICKS := 300.0  ## How much better another flag has to be before it turns around.
const CHEST := 230.0  ## Kept for a drone and a barrage before an attack.
const WORTH_A_BARRAGE := 130.0
const WORTH_A_STRIKE := 0.8  ## Share of the price that other strikes should destroy at least.
# Time, in seconds.
const PATIENCE := 75.0  ## After that it attacks with less supply for strikes.
const OPENING := 6.0  ## Between the drone and the attack.
const PUSH := 80.0  ## After that, an attack goes on only if it can still win.
const FRESH := 45.0  ## It trusts what a drone has seen for as long as that.
const REMEMBERS := 25.0  ## It counts on a vehicle to be where it was for as long as that.
# Shares.
const BEATEN := 0.35  ## Breaks off when so little is left of those that attack.
const HURT := 0.6  ## Vehicles with less health than that are repaired before they fight again.
const BADLY_HURT := 0.35  ## Those leave an attack too.
const MENDED := 0.9

const GUARDS := 2  ## Vehicles for a flag that nobody defends.
const GUNS_IN_FRONT := 2  ## The flag closest to the enemy gets as many before it buys anything else.
const FEWEST := 2  ## Vehicles that it wants to have before it digs in.

var stage := Stage.GATHER
var goal: CapturePoint

var _group: Array[Unit] = []  ## Everything that waits for an attack or takes part in it.
var _wave: Array[Unit] = []  ## Those that attack.
var _since := 0.0
var _strength := 0.0  ## Of the group when it attacked.
var _curious := false  ## Whether it needs a drone before it can attack.
var _known := {}  ## Enemy to where and when it was seen last.
var _looked := {}  ## Flag to when it sent a drone there.


func _init(battle: Battle, faction: String) -> void:
	super(battle, faction, 2)


# --- What it knows ----------------------------------------------------------

func _remember() -> void:
	_group = _group.filter(_is_there)
	_wave = _wave.filter(_is_there)
	for enemy in _battle.units:
		if enemy.faction != side and enemy.alive and not enemy.inert and not enemy.delivered and not enemy.airborne and _battle.sees(side, enemy):
			_known[enemy] = {"at": enemy.position, "time": _battle.clock}
	for enemy: Variant in _known.keys():
		if not _is_there(enemy) or (not enemy.fixed and _battle.clock - _known[enemy].time > REMEMBERS):
			_known.erase(enemy)


func _is_there(unit: Variant) -> bool:
	return is_instance_valid(unit) and unit.alive and not unit.delivered


## What the known defenders around a place are worth.
func _defence(at: Vector3) -> float:
	var out := 0.0
	for enemy: Unit in _known:
		if _known[enemy].at.distance_to(at) < AROUND and not enemy.cargo:
			out += enemy.def.cost * (GUNS_COUNT if enemy.fixed else 1.0)
	return out


## Whether a drone has been there not long ago.
func _is_informed(point: CapturePoint) -> bool:
	var ago: float = _battle.clock - _looked.get(point, -INF)
	return ago > 3.0 + point.position.distance_to(_battle.bases[side]) / Supports.DRONE_SPEED and ago < FRESH


func _guns(at: Vector3) -> int:
	return _known.keys().reduce(func(sum: int, enemy: Unit) -> int: return sum + int(enemy.fixed and enemy.position.distance_to(at) < AROUND), 0)


## Whether it takes a group to get this flag.
func _is_held(point: CapturePoint) -> bool:
	return not point.belongs_to(side) and (point.owner == UnitCatalog.opponent(side) or _defence(point.position) >= HELD)


## The flag to attack: the only one that matters, or else the one that is held by the fewest and closest.
func _weakest() -> CapturePoint:
	var best: CapturePoint = null
	var least := INF
	for point in _battle.points:
		if not _is_held(point):
			continue
		if _is_the_goal(point):
			return point
		var score := maxf(_defence(point.position), 0.0 if _is_informed(point) else UNKNOWN) + point.position.distance_to(_battle.bases[side]) * 0.6 - (STICKS if point == goal else 0.0)
		if score < least:
			least = score
			best = point
	return best


# --- Orders -----------------------------------------------------------------

func _command() -> void:
	var load_ := {}
	var idle: Array[Unit] = []
	_choose_escort()
	for unit in _battle.units:
		if unit.faction != side or not unit.fights() or not unit.alive:
			continue
		if _rests(unit):
			_group.erase(unit)
		elif unit.airborne:
			_hunt(unit)
		elif _minds_the_convoy(unit):
			_group.erase(unit)
		elif unit in _group:
			continue
		elif _missions.has(unit.get_instance_id()) and _is_open(_battle.points[_missions[unit.get_instance_id()]]):
			var there: int = _missions[unit.get_instance_id()]
			load_[there] = load_.get(there, 0) + 1
			if not unit.is_moving() and unit.position.distance_to(_battle.points[there].position) > CapturePoint.RADIUS and unit.target == null:
				_send(unit, there, load_[there])
		else:
			idle.append(unit)
	for unit in idle:
		var pick := _choose_point(unit, load_)
		if pick < 0:
			_missions.erase(unit.get_instance_id())
			_group.append(unit)
			continue
		load_[pick] = load_.get(pick, 0) + 1
		_missions[unit.get_instance_id()] = pick
		_send(unit, pick, load_[pick])
	_lead()


## Damaged vehicles go to the closest of its places that is quiet, which mends them.
func _rests(unit: Unit) -> bool:
	var share := unit.health / unit.max_health
	if _battle.is_friendly_ground(unit):
		return share < MENDED and unit.target == null
	if share > (BADLY_HURT if stage == Stage.ATTACK and unit in _wave else HURT):
		return false
	var shelter := _shelter(unit)
	_missions.erase(unit.get_instance_id())
	if not unit.is_moving() or unit.goal.distance_to(shelter) > CapturePoint.RADIUS:
		unit.command_move(_battle.navigator.formation(shelter, 9, 10.0)[randi() % 9])
	return true


func _shelter(unit: Unit) -> Vector3:
	var out: Vector3 = _battle.bases[side]
	for point in _battle.points:
		if point.belongs_to(side) and _threat(point.position) == 0 and unit.position.distance_to(point.position) < unit.position.distance_to(out):
			out = point.position
	return out


## A flag for which a few vehicles are enough: nobody defends it, or it is its own and in trouble.
func _is_open(point: CapturePoint) -> bool:
	return _needs_us(point) and not _is_held(point)


## A flag that needs another vehicle, or -1 when it should join the group.
func _choose_point(unit: Unit, load_: Dictionary) -> int:
	var best := -1
	var least := INF
	for i in _battle.points.size():
		var point := _battle.points[i]
		if not _is_open(point) or _doomed(point.position) or load_.get(i, 0) >= GUARDS + _threat(point.position):
			continue
		var score: float = unit.position.distance_to(point.position) + load_.get(i, 0) * 130.0
		if score < least:
			least = score
			best = i
	return best


func _send(unit: Unit, pick: int, place: int) -> void:
	unit.command_move(_battle.navigator.formation(_post(unit, _battle.points[pick].position), 8, 12.0)[place % 8], unit.def.role != "scout")


## Helicopters stay with the group and hunt what comes close to it or to its own flags.
func _hunt(unit: Unit) -> void:
	if unit.target:
		return
	var home := _rally() if goal else Vector3.INF
	if home == Vector3.INF:
		home = _battle.bases[side]
	var best: Unit = null
	var most := 0.0
	for enemy: Unit in _known:
		var at: Vector3 = _known[enemy].at
		if not _battle.sees(side, enemy) or unit.weapon_for(enemy).is_empty() or _is_covered(at) or not (at.distance_to(home) < PREY or _battle.points.any(func(point: CapturePoint) -> bool: return point.owner == side and point.position.distance_to(at) < PREY * 0.5)):
			continue
		var score: float = _prize(enemy) / (120.0 + unit.position.distance_to(at))
		if score > most:
			most = score
			best = enemy
	if best:
		unit.command_move(best.position, true)
	elif unit.position.distance_to(home) > NEAR and not unit.is_moving():
		unit.command_move(home + Vector3(randf_range(-40, 40), 0, randf_range(-40, 40)), true)


## Whether it knows of air defences or nests there.
func _is_covered(at: Vector3) -> bool:
	return _known.keys().any(func(enemy: Unit) -> bool: return (enemy.def.has("radar") or enemy.def.role == "nest") and _known[enemy].at.distance_to(at) < COVERED)


## Leads the group through the stages of an attack.
func _lead() -> void:
	if stage != Stage.GATHER and goal.belongs_to(side) and not goal.contested and _defence(goal.position) < HELD:
		_break_off()
	if stage == Stage.GATHER:
		var flag := _in_trouble()
		if flag:
			goal = flag
			_attack(_fighters())
			return
		_pick_goal()
	if goal == null or _group.is_empty():
		_break_off()
		return
	var rally := _rally(STAND_OFF if _worth(_fighters()) > _smallest() * 0.6 else FAR_BACK)
	if rally == Vector3.INF:
		return
	_line_up(rally)
	_besiege()
	match stage:
		Stage.GATHER:
			if _is_ready(rally):
				stage = Stage.STRIKE
				_since = _battle.clock
				_look()
		Stage.STRIKE:
			if _battle.clock - _since > OPENING:
				_attack(_ready(rally))
		Stage.ATTACK:
			_press_on(_ready(rally))


## One of its own flags that is attacked by something the group can beat, or null.
func _in_trouble() -> CapturePoint:
	var ours := _fighters()
	if ours.is_empty():
		return null
	for point in _battle.points:
		var danger := _defence(point.position)
		if point.owner == side and danger >= HELD and danger < _worth(ours) and ours[0].position.distance_to(point.position) < RESCUE:
			return point
	return null


func _pick_goal() -> void:
	goal = _weakest()
	if goal and not _is_the_goal(goal):
		var other := _in_the_way()
		if other:
			goal = other


## The flag is taken, or the attack has failed: whoever is left gathers for the next one.
func _break_off() -> void:
	stage = Stage.GATHER
	goal = null
	_curious = false
	_wave.clear()
	_since = _battle.clock


## Sends everything that does not attack to where the group gathers. Howitzers stop earlier, as long as they reach the flag.
func _line_up(rally: Vector3) -> void:
	var back := _rally(FAR_BACK)
	if back.distance_to(goal.position) > HOWITZER * 0.95:
		back = rally
	for i in _group.size():
		var unit := _group[i]
		var at := back if _stays_behind(unit) else rally
		var ends := unit.goal if unit.is_moving() else unit.position
		if not unit in _wave and ends.distance_to(at) > NEAR:
			unit.command_move(_battle.navigator.formation(at, maxi(_group.size(), 8), 13.0)[i], unit.def.role != "scout")


## Whether enough vehicles are there to attack what it knows about, after a look at it.
func _is_ready(rally: Vector3) -> bool:
	var ready := _worth(_ready(rally))
	var late := _battle.clock - _since > PATIENCE
	_curious = ready >= _smallest() * 0.6 and not _is_informed(goal)
	if _curious:
		_look()
		return false
	if late:
		return ready >= _smallest() and ready >= _defence(goal.position)
	return ready >= _needed() and _battle.sides[side].supply >= CHEST


## Howitzers reach the flag from where the group gathers, as long as somebody sees for them.
func _besiege() -> void:
	if _guns(goal.position) > 0 and _group.any(func(unit: Unit) -> bool: return unit.def.role == "artillery" and unit.position.distance_to(goal.position) < HOWITZER):
		_look()
	_open_fire()


func _look() -> void:
	if _battle.supports.can_call(side, "drone"):
		_battle.supports.call_in(side, "drone", goal.position)
		_looked[goal] = _battle.clock


func _needed() -> float:
	return clampf(_defence(goal.position) * SURE, _smallest(), LARGEST)


func _smallest() -> float:
	return FIRST if goal.owner == "" else SMALLEST


func _ready(rally: Vector3) -> Array[Unit]:
	return _fighters().filter(func(unit: Unit) -> bool: return not unit in _wave and unit.position.distance_to(rally) < NEAR)


func _fighters() -> Array[Unit]:
	return _group.filter(func(unit: Unit) -> bool: return not _stays_behind(unit))


func _stays_behind(unit: Unit) -> bool:
	return unit.def.role in ["artillery", "sam"]


func _worth(units: Array[Unit]) -> float:
	return units.reduce(func(sum: float, unit: Unit) -> float: return sum + unit.def.cost, 0.0)


## The last place on its road to the flag that is out of reach of the enemy, or INF as long as it does not know the road.
func _rally(distance := STAND_OFF) -> Vector3:
	var road := _battle.deployment.road(side, goal)
	if road.is_empty():
		return Vector3.INF
	var out: Vector3 = _battle.bases[side]
	for i in range(road.size() - 1, -1, -1):
		if road[i].distance_to(goal.position) < distance or _flag_near(road[i], STAND_OFF):
			break
		out = road[i]
	return out


## Another flag of the enemy that its road to the goal passes before, or null.
func _in_the_way() -> CapturePoint:
	var road := _battle.deployment.road(side, goal)
	for i in range(road.size() - 1, -1, -1):
		var flag := _flag_near(road[i], AROUND)
		if flag or road[i].distance_to(goal.position) < AROUND:
			return flag
	return null


## A flag of the enemy, other than the goal.
func _flag_near(at: Vector3, distance: float) -> CapturePoint:
	for point in _battle.points:
		if point != goal and point.owner == UnitCatalog.opponent(side) and point.position.distance_to(at) < distance:
			return point
	return null


## Everything goes at once, unless there is more at the flag than it thought.
func _attack(wave: Array[Unit]) -> void:
	_since = _battle.clock
	if _worth(wave) < _defence(goal.position):
		stage = Stage.GATHER
		return
	stage = Stage.ATTACK
	_wave = wave
	_strength = _worth(wave)
	_wave.map(_advance)


## Goes on as long as it can win. Those that arrive later wait until they are enough to help.
func _press_on(reserve: Array[Unit]) -> void:
	_wave = _wave.filter(func(unit: Unit) -> bool: return unit in _group)
	if _worth(reserve) > maxf(_defence(goal.position), HELD):
		_wave.append_array(reserve)
	var left := _worth(_wave)
	if left < _strength * BEATEN or (_battle.clock - _since > PUSH and left < _defence(goal.position) * SURE):
		_break_off()
		return
	for unit in _wave:
		if not unit.is_moving() and unit.target == null:
			_advance(unit)


func _advance(unit: Unit) -> void:
	var slots := _battle.navigator.formation(goal.position, maxi(_wave.size(), 8), 11.0)
	unit.command_move(slots[_wave.find(unit) % slots.size()], true)


# --- Supply -----------------------------------------------------------------

## It thinks about supply first, so this is where it looks around.
func _buy() -> void:
	_remember()
	if not _saves_up():
		super()


## Keeps some supply for the drone and the strikes when the group is almost complete.
func _saves_up() -> bool:
	var supply: float = _battle.sides[side].supply
	if stage == Stage.STRIKE or (_curious and supply < UnitCatalog.SUPPORTS.drone.cost):
		return true
	return stage == Stage.GATHER and goal != null and supply < CHEST and _worth(_fighters()) >= _needed() * 0.7 and _battle.supports.ready_in(side, "barrage") < 5.0


func _enough() -> int:
	return FEWEST


func _next_purchase() -> String:
	var flag := _flag_to_hold()
	if flag and _works(flag).filter(func(unit: Unit) -> bool: return unit.def.role == "gun").size() < GUNS_IN_FRONT:
		return Deployment.of(side, "gun")
	return super()


## Against guns it needs howitzers, which reach much further.
func _want(role: String, rivals: Dictionary) -> float:
	if role == "artillery":
		return MIX.artillery + minf((rivals.get("gun", 0) + rivals.get("nest", 0)) * 0.8, 5.0)
	return super(role, rivals)


## Strikes at the defenders before an attack.
func _open_fire() -> void:
	for id: String in ["missile", "airstrike", "barrage"]:
		if not _battle.supports.can_call(side, id):
			continue
		var target := _best_target(id)
		if target != Vector3.INF:
			_battle.supports.call_in(side, id, target)
			return


## Where a strike hits the most, or INF when it is not worth it.
func _best_target(id: String) -> Vector3:
	var def: Dictionary = UnitCatalog.SUPPORTS[id]
	var out := Vector3.INF
	var most: float = WORTH_A_BARRAGE if id == "barrage" else def.cost * WORTH_A_STRIKE
	for enemy: Unit in _known:
		var at: Vector3 = _known[enemy].at
		if at.distance_to(goal.position) > AROUND or not _battle.supports.allows(side, id, at) or _ours_near(at):
			continue
		var worth := 0.0
		for other: Unit in _known:
			if _known[other].at.distance_to(at) < def.radius * 0.8:
				worth += other.def.cost * (1.0 if other.fixed else MAY_LEAVE)
		if worth > most:
			most = worth
			out = at
	return out
