class_name BridgeMission
extends Mission
## One side holds a bridge from the start and has to keep it until help arrives.

## The point to hold for each place, and how strong the waves of the enemy are when this side holds it.
const PLACES := {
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

var grace := GRACE  ## What is left of it while the enemy has the bridge.


func _init(battle: Battle, faction: String, point: String) -> void:
	super(battle, faction)
	goal = _flag(point)
	left = TIME


## The side is there already, and so are all the flags on the way to it.
static func at_place(battle: Battle, place: String, faction: String) -> BridgeMission:
	var out := BridgeMission.new(battle, faction, PLACES[place].point)
	out.strength = PLACES[place][faction]
	battle.hold_up_to(out.goal, faction)
	return out


static func stored(battle: Battle, saved: Dictionary) -> BridgeMission:
	var out := BridgeMission.new(battle, saved.side, saved.point)
	out.grace = saved.grace
	return out


func title() -> String:
	return "Hold the bridge"


func task() -> String:
	return Words.t("Hold %s until help arrives") % goal.title


func briefing() -> Array[String]:
	return [Words.t("Your spearhead has taken %s. Hold it for %d minutes until help arrives.") % [goal.title, roundi(TIME / 60.0)],
		Words.t("%s attacks in waves. If it keeps the bridge for %d seconds, the battle is lost. Other flags bring supply, but only the bridge counts.") % [UnitCatalog.side_name(UnitCatalog.opponent(side)), roundi(GRACE)]]


func outcome(winner: String) -> String:
	return "The bridge is safe. Help has arrived." if winner == side else Words.t("%s has taken the bridge.") % UnitCatalog.side_name(winner)


func to_save() -> Dictionary:
	return super().merged({"kind": "bridge", "point": goal.id, "grace": grace})


func holds() -> Array[CapturePoint]:
	return [goal]


func length() -> float:
	return TIME


func waves() -> Array[Dictionary]:
	return WAVES


## Whether the enemy has the bridge and wins soon.
func lost() -> bool:
	return goal.owner == UnitCatalog.opponent(side)


func tick(delta: float) -> void:
	var before := _count_down(delta)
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


func _send_jets() -> void:
	var enemies := _battle.units.filter(func(unit: Unit) -> bool:
		return unit.alive and unit.faction != side and not unit.airborne and not unit.inert and _gap(unit, goal.position) < JETS_REACH \
			and not _battle.units.any(func(other: Unit) -> bool: return other.alive and other.faction == side and _gap(unit, other.position) < JETS_SPARE))
	enemies.sort_custom(func(a: Unit, b: Unit) -> bool: return _gap(a, goal.position) < _gap(b, goal.position))
	for enemy: Unit in enemies.slice(0, JETS):
		_battle.supports.send_jet(side, enemy.position)
