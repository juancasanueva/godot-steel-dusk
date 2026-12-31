class_name Rewards
extends RefCounted
## What some places of the campaign give for as long as the player holds them. Two places of the same kind add up.

const PLACES := {"hamburg": "port", "wismar": "port", "frankfurt": "airport", "berlin": "airport",
	"cologne": "factory", "goerlitz": "factory", "tuebingen": "hospital", "dresden": "hospital"}
const SUPPLY := 100.0  ## More to set up the force, for every port.
const CHEAPER := 30.0  ## The battle tank, for every factory.
const KINDS := {
	"port": {"icon": "port", "name": "Port", "about": "Port: %d more supply to set up your force"},
	"airport": {"icon": "airstrike", "name": "Airport", "about": "Airport: one free air strike in every battle"},
	"factory": {"icon": "factory", "name": "Factory", "about": "Factory: the %s costs %d less"},
	"hospital": {"icon": "health", "name": "Hospital", "about": "Hospital: your best lost veteran comes back"},
}


## The kind of reward that a place gives, or an empty text.
static func at(place: String) -> String:
	return PLACES.get(place, "")


## What a place gives a side, in the language of the player. Empty when it gives nothing.
static func about(place: String, side: String) -> String:
	var kind := at(place)
	if kind == "":
		return ""
	var text := Words.t(KINDS[kind].about)
	match kind:
		"port":
			return text % SUPPLY
		"factory":
			return text % [UnitCatalog.title(UnitCatalog.roster(side).filter(_is_cheaper)[0]), CHEAPER]
	return text


## What a kind of place is called, in the language of the player.
static func title(place: String) -> String:
	return Words.t(KINDS[at(place)].name) if at(place) != "" else ""


## What so many places of a kind give together, for a short sign.
static func amount(kind: String, places: int) -> String:
	match kind:
		"port":
			return "+%d" % (SUPPLY * places)
		"factory":
			return "−%d" % (CHEAPER * places)
	return "×%d" % places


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
	return UnitCatalog.UNITS[id].cost - (CHEAPER * rewards.get("factory", 0) if _is_cheaper(id) else 0.0)


static func _is_cheaper(id: String) -> bool:
	return UnitCatalog.UNITS[id].role == "mbt"
