class_name Medals
extends RefCounted
## What the player has achieved over all battles. Medals with three goals come in bronze, silver and gold.

const PATH := "user://medals.cfg"
const BLITZ := 480.0  ## Seconds.
const HAIR := 50.0  ## Tickets.

const LIST := {
	"tanks": {"name": "Tank killer", "text": "Destroy enemy vehicles", "icon": "attack", "goals": [25, 150, 500]},
	"places": {"name": "Conqueror", "text": "Take places in a campaign", "icon": "flag", "goals": [5, 15, 40]},
	"defence": {"name": "Stronghold", "text": "Beat back counter-attacks", "icon": "shield", "goals": [1, 5, 15]},
	"aces": {"name": "Old guard", "text": "Lead vehicles to the highest rank", "icon": "rank", "goals": [1, 10, 40]},
	"night": {"name": "Night watch", "text": "Win battles at night", "icon": "weather_night", "goals": [1, 5, 15]},
	"gale": {"name": "Storm rider", "text": "Win in a thunderstorm or a blizzard", "icon": "weather_storm", "goals": [1, 5, 15]},
	"ace": {"name": "Ace of aces", "text": "Beat the Ace commander", "icon": "medal", "goals": [1]},
	"spotless": {"name": "Not one lost", "text": "Win without losing a vehicle", "icon": "tank", "goals": [1]},
	"blitz": {"name": "Lightning war", "text": "Win within eight minutes", "icon": "play", "goals": [1]},
	"hair": {"name": "By a hair", "text": "Win with fewer than 50 tickets left", "icon": "health", "goals": [1]},
	"control": {"name": "Full control", "text": "Win while holding all five points", "icon": "locate", "goals": [1]},
	"hunter": {"name": "Clear skies", "text": "Destroy three helicopters in one battle and win", "icon": "helicopter", "goals": [1]},
	"tour": {"name": "Grand tour", "text": "Win in 15 different places", "icon": "transit", "goals": [15]},
	"blue": {"name": "Blue banner", "text": "Win the campaign with BLUE", "icon": "flag", "goals": [1]},
	"red": {"name": "Red banner", "text": "Win the campaign with RED", "icon": "flag", "goals": [1]},
}

var _path: String
var _counts := {}
var _places: Array[String] = []  ## Where the player has won.


func _init(path := PATH) -> void:
	_path = path
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	var counts: Variant = file.get_value("medals", "counts", {})
	if counts is Dictionary:
		for id: Variant in counts:
			if LIST.has(id) and counts[id] is int and counts[id] > 0:
				_counts[id] = counts[id]
	var places: Variant = file.get_value("medals", "places", [])
	if places is Array:
		for id: Variant in places:
			if id is String and not id in _places:
				_places.append(id)


func count(id: String) -> int:
	return _places.size() if id == "tour" else _counts.get(id, 0)


## 0 while the medal is not earned, 1 to 3 for bronze, silver and gold. A medal with a single goal is golden.
func level(id: String) -> int:
	var goals: Array = LIST[id].goals
	var reached := goals.filter(func(goal: int) -> bool: return count(id) >= goal).size()
	return 3 if goals.size() == 1 and reached == 1 else reached


## The goal to reach next, or the last one when all are reached.
func next_goal(id: String) -> int:
	for goal: int in LIST[id].goals:
		if count(id) < goal:
			return goal
	return LIST[id].goals.back()


func earned() -> int:
	return LIST.keys().filter(func(id: String) -> bool: return level(id) > 0).size()


## What a finished battle has to tell, for record(). `report` is what Campaign.settle() returned.
static func facts(battle: Battle, winner: String, kind: String, settings: Settings, campaign: Campaign, report: Dictionary) -> Dictionary:
	var mine: SideState = battle.sides[battle.player]
	return {"victory": winner == battle.player, "kind": kind, "place": settings.map, "side": battle.player, "difficulty": settings.difficulty,
		"clock": INF if battle.mission else battle.clock, "tickets": SideState.START_TICKETS if battle.mission else mine.tickets, "points": battle.held_points()[battle.player], "kills": mine.kills, "losses": mine.losses,
		"helicopters": mine.helicopters, "aces": mine.aces, "taken": report.taken != "", "won": report.taken != "" and campaign.won(),
		"night": battle.weather.darkness() > 0.5, "gale": battle.weather.kind in ["storm", "blizzard"]}


## Counts a finished battle. Returns the medals that it earned, each with its id and new level.
func record(battle: Dictionary) -> Array[Dictionary]:
	var before := {}
	for id: String in LIST:
		before[id] = level(id)
	_add("tanks", battle.kills)
	_add("aces", battle.aces)
	if battle.victory:
		_add("places", int(battle.taken))
		_add("defence", int(battle.kind == "defend"))
		_add("night", int(battle.night))
		_add("gale", int(battle.gale))
		_add("ace", int(battle.difficulty == 2))
		_add("spotless", int(battle.losses == 0))
		_add("blitz", int(battle.clock < BLITZ))
		_add("hair", int(battle.tickets < HAIR))
		_add("control", int(battle.points == 5))
		_add("hunter", int(battle.helicopters >= 3))
		_add("blue", int(battle.won and battle.side == "nato"))
		_add("red", int(battle.won and battle.side == "russia"))
		if not battle.place in _places:
			_places.append(battle.place)
	var file := ConfigStore.open(_path)
	file.set_value("medals", "counts", _counts)
	file.set_value("medals", "places", _places)
	ConfigStore.write(file, _path)
	var out: Array[Dictionary] = []
	for id: String in LIST:
		if level(id) > before[id]:
			out.append({"id": id, "level": level(id)})
	return out


func _add(id: String, amount: int) -> void:
	if amount > 0:
		_counts[id] = count(id) + amount
