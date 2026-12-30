class_name Raider
extends Commander
## Leads a raid in simulated battles, see sim.gd: sneaks up to the stores, destroys them and drives to the way out.

const STAND_OFF := 330.0  ## Metres from the target at which the force gathers.
const CLEARANCE := 250.0  ## It keeps this far away from flags when it can.
const TOGETHER := 70.0
const NEAR := 250.0
const PATIENCE := 60.0  ## Seconds that it waits for the last ones.

var _road := PackedVector3Array()
var _rally := Vector3.ZERO
var _attacks := false
var _since := 0.0
var _hidden: Array[Unit] = []


## Looks for the way that passes the fewest flags.
func _init(battle: Battle, faction: String, difficulty: int) -> void:
	super(battle, faction, difficulty)
	var from: Vector3 = battle.bases[side]
	var to := _raid().goal.position
	var least := INF
	for sideways: float in [0.0, 150.0, -150.0, 300.0, -300.0, 450.0, -450.0]:
		var middle := (from + to) * 0.5 + (to - from).normalized().cross(Vector3.UP) * sideways
		if maxf(absf(middle.x), absf(middle.z)) > battle.data.play - 20.0:
			continue
		var road := Deployment.paced(battle.navigator.find_path(from, to) if sideways == 0.0 else battle.navigator.find_path(from, middle) + battle.navigator.find_path(middle, to))
		var price := float(road.size())
		for at in road:
			if at.distance_to(to) > STAND_OFF and battle.points.any(func(flag: CapturePoint) -> bool: return flag.position.distance_to(at) < CLEARANCE):
				price += 4.0
		if price < least:
			least = price
			_road = road
	_rally = from
	for at in _road:
		if at.distance_to(to) < STAND_OFF:
			break
		_rally = at


func _raid() -> RaidMission:
	return _battle.mission


func tick(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.5
	var force := _raid().raiders()
	if force.is_empty():
		return
	if _raid().stage() == RaidMission.Stage.LEAVE:
		for unit in force:
			if unit.goal.distance_to(_raid().way_out) > 30.0 or not unit.is_moving():
				unit.command_move(_raid().way_out)
		return
	if OS.has_environment("DECOY"):
		force = _hide_half(force)
	if not _attacks:
		_gather(force)
		return
	if _battle.supports.can_call(side, "drone"):
		_battle.supports.call_in(side, "drone", _raid().goal.position)
	_support()
	for unit in force:
		var store := _closest(unit)
		if store == null:
			return
		if _is_in_danger(unit):
			if unit.order == Unit.Order.ATTACK or not unit.is_moving() and unit.target == null:
				unit.command_move(store.position, true)
		elif unit.focus != store:
			unit.command_attack(store)


## With DECOY set, the cheapest half of the force waits next to the way out while the others do the work. Returns the others.
func _hide_half(force: Array[Unit]) -> Array[Unit]:
	if _hidden.is_empty():
		force.sort_custom(func(a: Unit, b: Unit) -> bool: return a.def.cost < b.def.cost)
		_hidden = force.slice(0, _raid().needed)
		var at := _raid().way_out.move_toward(Vector3.ZERO, 70.0)
		for i in _hidden.size():
			_hidden[i].command_move(_battle.navigator.formation(at, _hidden.size(), 13.0)[i])
	return force.filter(func(unit: Unit) -> bool: return not unit in _hidden)


## Whether it knows of something armed close by, which it fights first.
func _is_in_danger(unit: Unit) -> bool:
	for enemy in _battle.units:
		if enemy.faction != side and enemy.alive and not enemy.def.weapons.is_empty() and _battle.sees(side, enemy) and enemy.position.distance_to(unit.position) < NEAR and not unit.weapon_for(enemy).is_empty():
			return true
	return false


func _gather(force: Array[Unit]) -> void:
	var slots := _battle.navigator.formation(_rally, maxi(force.size(), 8), 13.0)
	for i in force.size():
		if _since == 0.0:
			var last := PackedVector3Array()
			for at in _road:
				last.append(at)
				if at == _rally:
					break
			if force[i].airborne:
				force[i].command_move(_rally)
			else:
				force[i].follow(last)
		elif not force[i].is_moving() and force[i].position.distance_to(slots[i]) > TOGETHER:
			force[i].command_move(slots[i])
	_since += 1.5
	var there := force.filter(func(unit: Unit) -> bool: return Vector2(unit.position.x - _rally.x, unit.position.z - _rally.z).length() < TOGETHER)
	if there.size() >= force.size() * 0.8 or _since > PATIENCE * 1.6:
		_attacks = true


func _closest(unit: Unit) -> Unit:
	var out: Unit = null
	for store in _raid().stores:
		if store.alive and (out == null or unit.position.distance_to(store.position) < unit.position.distance_to(out.position)):
			out = store
	return out
