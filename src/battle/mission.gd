class_name Mission
extends RefCounted
## A battle that is not about tickets. One side holds a bridge from the start and has to keep it until help arrives.

## The point to hold for each place that has a mission, and how strong the waves of the enemy are when this side holds it.
## Rivers and roads favour one side or the other, which the waves make up for.
const BRIDGES := {
	"dresden": {"point": "C", "nato": 1.1, "russia": 0.6},
	"friedrichstadt": {"point": "C", "nato": 0.95, "russia": 1.6},
}
const TIME := 360.0  ## Seconds until help arrives.
const GRACE := 45.0  ## How long the enemy has to keep the bridge to win.
const SOON := 60.0  ## Help is announced this long before it arrives.
const WAVES: Array[Dictionary] = [{"time": 70.0, "supply": 400.0}, {"time": 150.0, "supply": 500.0}, {"time": 230.0, "supply": 600.0}]  ## Extra supply of the enemy.
const JETS := 3
const JETS_AT := 4.0  ## Seconds before the end at which the jets of the help appear.
const JETS_REACH := 220.0  ## They look for enemies this close to the bridge.
const JETS_SPARE := 55.0  ## They drop nothing this close to their own side.

var side: String  ## Who holds the bridge at the start.
var goal: CapturePoint
var left := TIME
var strength := 1.0  ## Of the waves, see BRIDGES.
var grace := GRACE  ## What is left of it while the enemy has the bridge.

var _battle: Battle


func _init(battle: Battle, point: String, holder: String) -> void:
	_battle = battle
	side = holder
	for each in battle.points:
		if each.id == point:
			goal = each


## The point to hold at a place, or an empty text when there is no mission.
static func at(place: String) -> String:
	return BRIDGES[place].point if BRIDGES.has(place) else ""


## Whether the enemy has the bridge and wins soon.
func lost() -> bool:
	return goal.owner == UnitCatalog.opponent(side)


func tick(delta: float) -> void:
	var before := left
	left = maxf(left - delta, 0.0)
	for wave in WAVES:
		if _passes(before, TIME - wave.time):
			_reinforce(wave.supply)
	if _passes(before, SOON):
		_battle.notice.emit("Help arrives in one minute", side)
	if _passes(before, JETS_AT) and not lost():
		_send_jets()
	if goal.owner == side:
		grace = GRACE
		if left <= 0.0:
			_battle.finish(side)
	elif lost():
		grace -= delta
		if grace <= 0.0:
			_battle.finish(UnitCatalog.opponent(side))


func _passes(before: float, moment: float) -> bool:
	return before > moment and left <= moment


## A weak commander gets less out of a wave, as with everything else.
func _reinforce(supply: float) -> void:
	var enemy := UnitCatalog.opponent(side)
	_battle.sides[enemy].supply += supply * strength * _battle.sides[enemy].income_factor
	_battle.notice.emit(Words.t("%s sends reinforcements") % UnitCatalog.side_name(enemy), enemy)


func _send_jets() -> void:
	var enemies := _battle.units.filter(func(unit: Unit) -> bool:
		return unit.alive and unit.faction != side and not unit.airborne and not unit.inert and _gap(unit, goal.position) < JETS_REACH \
			and not _battle.units.any(func(other: Unit) -> bool: return other.alive and other.faction == side and _gap(unit, other.position) < JETS_SPARE))
	enemies.sort_custom(func(a: Unit, b: Unit) -> bool: return _gap(a, goal.position) < _gap(b, goal.position))
	for enemy: Unit in enemies.slice(0, JETS):
		_battle.supports.send_jet(side, enemy.position)


func _gap(unit: Unit, to: Vector3) -> float:
	return Vector2(unit.position.x - to.x, unit.position.z - to.z).length()


func to_save() -> Dictionary:
	return {"point": goal.id, "side": side, "left": left, "grace": grace, "strength": strength}


static func from_save(battle: Battle, saved: Dictionary) -> Mission:
	var out := Mission.new(battle, saved.point, saved.side)
	out.left = saved.left
	out.grace = saved.grace
	out.strength = saved.strength
	return out
