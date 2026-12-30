class_name Warden
extends Commander
## Guards what a raid is after, see RaidMission. At first its vehicles stand at the flags, and a few scouts drive around between them.
## After the alarm it hunts the raiders with all of them and with everything that it can buy.

## What stands at the stores and, by turns, at the other flags before the battle, how many scouts drive around,
## and the share of its vehicles that block the way out when the stores are gone, whatever they see. The others hunt, and wait there
## as well while they see nobody. The lowest level guards the stores nearly as well as the next one, but it thinks slowly and hardly
## ever calls for strikes.
const POSTS := [
	{"stores": ["gun", "nest", "mbt", "ifv", "sam"], "flags": [["gun"], ["nest"]], "patrols": 2, "blocks": 0.3},
	{"stores": ["gun", "gun", "mbt", "ifv", "sam"], "flags": [["gun"], ["nest"]], "patrols": 2, "blocks": 0.3},
	{"stores": ["gun", "gun", "nest", "nest", "mbt", "ifv", "sam", "sam"], "flags": [["gun"], ["nest", "ifv"]], "patrols": 3, "blocks": 0.6},
]
const FEW := 2  ## With fewer vehicles than that which can shoot at helicopters, raiders have to expect some.
const WANTS := {"scout": 1.6, "ifv": 4.0, "mbt": 5.0, "heavy": 1.6, "artillery": 0.0, "sam": 0.0, "helicopter": 1.8}  ## Fast vehicles first.
# Metres.
const HUNTS := 550.0  ## Vehicles go this far for a raider while the stores stand. Later they go as far as they have to.
const LEASH := 230.0  ## The same for those that guard the stores.
const AWAY := 560.0  ## Scouts do not come closer to where the raiders start, who would be seen before they have moved.
const CLOSE := 25.0  ## An order is changed when it leads further away than this from where it should.
# Seconds.
const REMEMBERS := 25.0  ## It looks for a raider where it was last seen for as long as that.
const PAUSE := Vector2(6.0, 14.0)  ## Scouts wait at a flag for some time between these two.

var _mission: RaidMission
var _plan: Dictionary
var _guards: Array[Unit] = []  ## Those that stand at the stores.
var _known := {}  ## Raider to where and when it was seen last.
var _blockers := {}  ## Number of a vehicle to whether it blocks the way out.
var _goes_on := {}  ## Scout to when it drives to the next flag.


func _init(battle: Battle, faction: String, difficulty: int) -> void:
	super(battle, faction, difficulty)
	_mission = battle.mission
	_plan = POSTS[clampi(difficulty, 0, 2)]
	for unit in battle.units:
		if unit.faction == side and unit.fights() and unit.position.distance_to(_mission.goal.position) < Deployment.FIELD:
			_guards.append(unit)


## Everything stands at the flags already and costs nothing. Supply comes after the alarm.
func set_up() -> void:
	_battle.sides[side].supply = 0.0
	for role: String in _plan.stores:
		var unit := _battle.deployment.station(Deployment.of(side, role), side, _mission.goal)
		if unit and unit.fights():
			_guards.append(unit)
	var flags: Array[CapturePoint] = _battle.points.filter(func(flag: CapturePoint) -> bool: return flag != _mission.goal)
	flags.shuffle()
	var rounds := _rounds()
	rounds.shuffle()
	for i: int in _plan.patrols:
		_battle.deployment.station(Deployment.of(side, "scout"), side, rounds[i % rounds.size()])
	for i in flags.size():
		for role: String in _plan.flags[i % _plan.flags.size()]:
			_battle.deployment.station(Deployment.of(side, role), side, flags[i])


func tick(delta: float) -> void:
	if _mission.alarm:
		super(delta)
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = _level.think
		_patrol()


## The flags that scouts drive to before the alarm.
func _rounds() -> Array[CapturePoint]:
	return _battle.points.filter(func(flag: CapturePoint) -> bool: return flag == _mission.goal or flag.position.distance_to(_battle.bases[_mission.side]) >= AWAY)


func _patrol() -> void:
	for unit in _battle.units:
		if unit.faction != side or unit.def.role != "scout" or unit.is_moving() or unit.target:
			continue
		if not _goes_on.has(unit):
			_goes_on[unit] = _battle.clock + randf_range(PAUSE.x, PAUSE.y)
		elif _battle.clock > _goes_on[unit]:
			_goes_on.erase(unit)
			var next: CapturePoint = _rounds().pick_random()
			unit.command_move(_battle.navigator.formation(next.position, 6, 14.0)[randi() % 6], true)


# --- The hunt ---------------------------------------------------------------

func _command() -> void:
	_remember()
	for unit in _battle.units:
		if unit.faction != side or not unit.alive or not unit.fights() or _rests(unit):
			continue
		if unit.airborne:
			_hunt(unit)
		elif unit.target == null:
			_send(unit, _destination(unit))


func _send(unit: Unit, to: Vector3) -> void:
	if (unit.goal if unit.is_moving() else unit.position).distance_to(to) > CLOSE:
		unit.command_move(to, true)


func _remember() -> void:
	_guards = _guards.filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and unit.alive)
	for enemy in _mission.raiders():
		if _battle.sees(side, enemy):
			_known[enemy] = {"at": enemy.position, "time": _battle.clock}
	for enemy: Variant in _known.keys():
		if not is_instance_valid(enemy) or not enemy.alive or _battle.clock - _known[enemy].time > REMEMBERS:
			_known.erase(enemy)


## The closest raider that it knows of, or else the place where raiders have to come by.
func _destination(unit: Unit) -> Vector3:
	var leaving := _mission.stage() == RaidMission.Stage.LEAVE
	var reach := INF if leaving else LEASH if unit in _guards else HUNTS
	var out := Vector3.INF
	for enemy: Unit in _known:
		var at: Vector3 = _known[enemy].at
		var gap := unit.position.distance_to(at)
		if gap < reach and (out == Vector3.INF or gap < unit.position.distance_to(out)):
			out = at
	if out != Vector3.INF and not (leaving and _blocks(unit)):
		return out
	var place: Vector3 = _mission.way_out if leaving else _mission.goal.position
	var slots := _battle.navigator.formation(place, 12, 13.0)
	return slots[unit.get_instance_id() % slots.size()]


## Drawn once for every vehicle.
func _blocks(unit: Unit) -> bool:
	return _blockers.get_or_add(unit.get_instance_id(), randf() < _plan.blocks)


# --- Supply -----------------------------------------------------------------

## It has no time to dig in.
func _flag_to_hold() -> CapturePoint:
	return null


func _want(role: String, rivals: Dictionary) -> float:
	if role == "sam":
		return rivals.get("helicopter", 0) * 2.4
	if role == "helicopter" and rivals.get("ifv", 0) + rivals.get("scout", 0) + rivals.get("sam", 0) < FEW:
		return WANTS.helicopter * 4.0
	return WANTS[role]
