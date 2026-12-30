class_name Mission
extends RefCounted
## A battle that is not about tickets. One side has a task, and its enemy gets supply for some waves. See BridgeMission, ConvoyMission and RaidMission.

const ABOUT := {"bridge": "Mission: hold %s until help arrives.", "convoy": "Mission: bring a convoy through to %s.", "raid": "Mission: a raid on the fuel stores at %s."}

var side: String  ## Who has the task.
var goal: CapturePoint  ## The point that it is about.
var left := 0.0  ## Seconds until it is decided.
var strength := 1.0  ## Of the waves. Rivers and roads favour one side or the other, which this makes up for.

var _battle: Battle


func _init(battle: Battle, faction: String) -> void:
	_battle = battle
	side = faction


## The kind of mission that a place has: "bridge", "convoy", "raid" or an empty text.
static func at(place: String) -> String:
	return "bridge" if BridgeMission.PLACES.has(place) else "convoy" if ConvoyMission.PLACES.has(place) else "raid" if RaidMission.PLACES.has(place) else ""


## The mission of a place for the side that attacks it.
static func begin(battle: Battle, place: String, faction: String) -> Mission:
	match at(place):
		"bridge":
			return BridgeMission.at_place(battle, place, faction)
		"convoy":
			return ConvoyMission.at_place(battle, place, faction)
	return RaidMission.at_place(battle, place, faction)


## Battles stored before there were other missions are about a bridge.
static func from_save(battle: Battle, saved: Dictionary) -> Mission:
	var out: Mission
	match saved.get("kind", "bridge"):
		"convoy":
			out = ConvoyMission.stored(battle, saved)
		"raid":
			out = RaidMission.stored(battle, saved)
		_:
			out = BridgeMission.stored(battle, saved)
	out.left = saved.left
	out.strength = saved.strength
	return out


func to_save() -> Dictionary:
	return {"side": side, "left": left, "strength": strength}


## Everybody has set up, and the clock starts.
func start() -> void:
	pass


func tick(_delta: float) -> void:
	pass


## The point that matters most to both commanders right now.
func focus() -> CapturePoint:
	return goal


## How long it takes, in seconds.
func length() -> float:
	return 0.0


## When the enemy gets how much supply.
func waves() -> Array[Dictionary]:
	return []


# --- What the player reads --------------------------------------------------

## What the mission of a map is, on the card of the place.
static func about(map: MapFile, place: String, faction: String) -> String:
	var kind := at(place)
	if map == null or kind == "":
		return ""
	var wanted: String = BridgeMission.PLACES[place].point if kind == "bridge" else ConvoyMission.PLACES[place][faction].road.right(1) if kind == "convoy" else RaidMission.PLACES[place][faction].point
	for point: Dictionary in map.meta.objectives:
		if point.id == wanted:
			return Words.t(ABOUT[kind]) % point.name
	return ""


## How a stored one stands.
static func news(saved: Dictionary) -> String:
	match saved.get("kind", "bridge"):
		"convoy":
			return ConvoyMission.tell(saved)
		"raid":
			return RaidMission.tell(saved)
	return Words.t("Mission in progress. Help arrives in %s.") % UiStyle.clock(ceilf(saved.left))


func title() -> String:
	return ""


## The task in one line.
func task() -> String:
	return ""


## What the player should know before setting up.
func briefing() -> Array[String]:
	return []


## How it ended.
func outcome(_winner: String) -> String:
	return ""


## The flags that its side sets up around. Without any, it sets up for an attack.
func holds() -> Array[CapturePoint]:
	return []


## Whether a flag stands out because the mission is about it.
func wants(point: CapturePoint) -> bool:
	return point == goal or point == focus()


## Whether a defence would stand in the way of the mission here.
func blocks(_def: Dictionary, _at: Vector3) -> bool:
	return false


## Roles of the vehicles for a side that lets Auto set up its attack. Without any, it takes one of the usual plans.
func plans() -> Array[Array]:
	return []


## Whether a side earns supply.
func pays(_faction: String) -> bool:
	return true


## Whether a side can call vehicles right now.
func lets_deploy(_faction: String) -> bool:
	return true


## Why a side cannot build defences, or an empty text.
func forbids_building(_faction: String) -> String:
	return ""


## Why something cannot come along, or an empty text.
func refuses(_id: String) -> String:
	return ""


## Why a side cannot call strikes here, or an empty text.
func forbids_strike(_faction: String, _at: Vector3) -> String:
	return ""


## Vehicles of a side that have left the battle and are safe.
func rescued(_faction: String) -> Array[Dictionary]:
	return []


# --- Time -------------------------------------------------------------------

## Lets time pass. Returns what was left before.
func _count_down(delta: float) -> float:
	var before := left
	left = maxf(left - delta, 0.0)
	for wave in waves():
		if _passes(before, length() - wave.time):
			_reinforce(wave.supply)
	return before


func _passes(before: float, moment: float) -> bool:
	return before > moment and left <= moment


func _reinforce(supply: float) -> void:
	var enemy := UnitCatalog.opponent(side)
	_battle.sides[enemy].supply += supply * strength * _share(_battle.sides[enemy].income_factor)
	_battle.notice.emit(Words.t("%s sends reinforcements") % UnitCatalog.side_name(enemy), enemy)


## A weak commander gets less out of a wave and a strong one more, as with everything else.
func _share(factor: float) -> float:
	return factor


func _flag(id: String) -> CapturePoint:
	for point in _battle.points:
		if point.id == id:
			return point
	return null


static func _gap(unit: Unit, to: Vector3) -> float:
	return Vector2(unit.position.x - to.x, unit.position.z - to.z).length()
