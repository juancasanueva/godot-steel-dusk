class_name Rewards
extends RefCounted
## What some places of the campaign give for as long as the player holds them. Two places of the same kind add up.

const PLACES := {"hamburg": "port", "wismar": "port", "frankfurt": "airport", "berlin": "airport",
	"cologne": "factory", "goerlitz": "factory", "tuebingen": "hospital", "dresden": "hospital"}
const SUPPLY := 150.0  ## More to set up the force, for every port.
const DISCOUNT := 0.1  ## On tanks, for every factory.
const TANKS: Array[String] = ["mbt", "heavy"]
const KINDS := {
	"port": {"icon": "port", "about": "Port: %d more supply to set up your force"},
	"airport": {"icon": "airstrike", "about": "Airport: one free air strike in every battle"},
	"factory": {"icon": "factory", "about": "Factory: tanks cost %d%% less"},
	"hospital": {"icon": "health", "about": "Hospital: your best lost veteran comes back"},
}


## The kind of reward that a place gives, or an empty text.
static func at(place: String) -> String:
	return PLACES.get(place, "")


## What a place gives, in the language of the player. Empty when it gives nothing.
static func about(place: String) -> String:
	var kind := at(place)
	if kind == "":
		return ""
	var text := Words.t(KINDS[kind].about)
	return text % SUPPLY if kind == "port" else text % roundi(DISCOUNT * 100.0) if kind == "factory" else text


## How many places of each kind are among these.
static func of(places: Array[String]) -> Dictionary:
	var out := {}
	for place in places:
		if at(place) != "":
			out[at(place)] = out.get(at(place), 0) + 1
	return out


## What a vehicle, a defence or a strike costs with these rewards.
static func price(id: String, rewards: Dictionary) -> float:
	if UnitCatalog.SUPPORTS.has(id):
		return UnitCatalog.SUPPORTS[id].cost
	var def: Dictionary = UnitCatalog.UNITS[id]
	return roundf(def.cost * (1.0 - DISCOUNT * rewards.get("factory", 0))) if def.role in TANKS else float(def.cost)
