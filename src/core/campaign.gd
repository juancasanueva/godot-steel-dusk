class_name Campaign
extends RefCounted
## Who holds which place, what can be attacked next and where the front line runs. Progress is saved for each side.
##
## The land comes from the campaign map: `places`, `sides` (fixed holders of the lands around Germany) and `neighbours`.

const PATH := "user://campaign.cfg"
const STRIKES: Array[float] = [0.25, 0.45, 0.65]  ## Chance of a counter-attack after a battle, for each difficulty.
const FOOTHOLD := 2  ## The enemy leaves a side alone that holds fewer places.
const VETERANS := 3
const STARTS := {"nato": "cologne", "russia": "buckow"}  ## The first battle that each side is offered.

var side: String
var threat := ""  ## A taken place that the enemy marches on. It falls unless the player defends it in the next battle.
var veterans: Array[Dictionary] = []  ## Vehicles that join the next battle: id, rank and dealt. The best come first.

var _land: Dictionary
var _path: String
var _ids: Array[String] = []
var _held: Array[String] = []  ## Taken by the player, oldest first.


func _init(land: Dictionary, player_side: String, path := PATH) -> void:
	_land = land
	side = player_side
	_path = path
	for place: Dictionary in land.places:
		_ids.append(place.id)
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	var saved: Variant = file.get_value("campaign", side, [])
	if saved is Array:
		for id: Variant in saved:
			if id is String and id in _ids and not id in _held:
				_held.append(id)
	var marked: Variant = file.get_value("threat", side, "")
	if marked is String and marked in _exposed():
		threat = marked
	var kept: Variant = file.get_value("veterans", side, [])
	if kept is Array:
		veterans = _fit(kept).slice(0, VETERANS)


func ids() -> Array[String]:
	return _ids


func title(id: String) -> String:
	for place: Dictionary in _land.places:
		if place.id == id:
			return place.name
	return id


## "nato", "russia", or an empty string for bystanders.
func holder(id: String) -> String:
	if _land.sides.has(id):
		return _land.sides[id]
	return side if id in _held else UnitCatalog.opponent(side)


func can_attack(id: String) -> bool:
	return id in _ids and not id in _held and _beside(id).any(func(other: String) -> bool: return holder(other) == side)


func can_fight(id: String) -> bool:
	return can_attack(id) or (threat != "" and id == threat)


func targets() -> Array[String]:
	return _ids.filter(can_attack)


## Places in enemy hands that lead to this one, on the shortest way from the front. Empty when it is open to attack.
func way_to(id: String) -> Array[String]:
	var steps := {}
	var row := targets()
	var depth := 0
	while not row.is_empty() and not steps.has(id):
		var next: Array[String] = []
		for place in row:
			steps[place] = depth
		for place in row:
			for other in _beside(place):
				if other in _ids and not other in _held and not steps.has(other) and not other in next:
					next.append(other)
		row = next
		depth += 1
	var out: Array[String] = []
	if steps.get(id, 0) > 0:
		out.assign(_beside(id).filter(func(other: String) -> bool: return steps.get(other, -1) == steps[id] - 1))
	return out


func is_front(a: String, b: String) -> bool:
	var one := holder(a)
	var two := holder(b)
	return one != "" and two != "" and one != two


func conquer(id: String) -> void:
	if can_attack(id):
		_held.append(id)
		_store()


## What a finished battle at a place changes, and what the enemy does next. `chance` is that of a counter-attack.
## Returns the place that was taken, the one that was lost and the one that is threatened now, each empty if there is none.
func settle(id: String, victory: bool, chance: float) -> Dictionary:
	var before := threat
	var out := {"taken": "", "lost": "", "threat": ""}
	threat = ""
	if victory and can_attack(id):
		_held.append(id)
		out.taken = id
	if before != "" and not won() and not (victory and id == before):
		_held.erase(before)
		out.lost = before
	# The enemy needs a rest after every counter-attack, and strikes more often when an attack on it has failed.
	if before == "" and taken() >= FOOTHOLD and randf() < chance * (1.0 if victory else 1.5):
		var open := _exposed()
		open.erase(id)
		# What gives the player something is worth more.
		open += open.filter(func(place: String) -> bool: return Rewards.at(place) != "")
		if not open.is_empty():
			threat = open.pick_random()
			out.threat = threat
	_store()
	return out


## Taken places that touch enemy ground.
func _exposed() -> Array[String]:
	return _held.filter(func(id: String) -> bool: return _beside(id).any(func(other: String) -> bool: return holder(other) == UnitCatalog.opponent(side)))


## What the places in the hands of the player give, see Rewards.
func rewards() -> Dictionary:
	return Rewards.of(_held)


## Picks those who come along to the next battle from the vehicles that survived this one. Each hospital adds the best of the lost ones.
## Returns those who come along because of a hospital.
func keep_veterans(survivors: Array, lost: Array = []) -> Array[Dictionary]:
	var healed := _fit(lost).slice(0, rewards().get("hospital", 0))
	var all := _fit(survivors) + healed
	all.sort_custom(_is_better)
	veterans = all.slice(0, VETERANS)
	_store()
	return veterans.filter(func(veteran: Dictionary) -> bool: return healed.any(func(entry: Dictionary) -> bool: return is_same(entry, veteran)))


## The vehicles of this side that have a rank, the best first.
func _fit(from: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Variant in from:
		if entry is Dictionary and entry.get("id") is String and entry.get("rank") is int and entry.get("dealt") is float and entry.rank > 0 \
				and UnitCatalog.UNITS.get(entry.id, {}).get("faction") == side:
			out.append({"id": entry.id, "rank": mini(entry.rank, Ballistics.RANK_DAMAGE.size() - 1), "dealt": entry.dealt})
	out.sort_custom(_is_better)
	return out


static func _is_better(a: Dictionary, b: Dictionary) -> bool:
	return a.dealt > b.dealt if a.rank == b.rank else a.rank > b.rank


func taken() -> int:
	return _held.size()


func won() -> bool:
	return _held.size() == _ids.size()


func reset() -> void:
	_held.clear()
	threat = ""
	veterans.clear()
	_store()


## The wish itself when it can be fought over, otherwise a sensible next target. Empty once everything is taken.
func suggest(wish: String) -> String:
	var open := targets()
	if can_fight(wish) or open.is_empty():
		return wish if can_fight(wish) else ""
	if _held.is_empty():
		return STARTS[side] if STARTS[side] in open else open[0]
	var last := _spot(_held.back())
	open.sort_custom(func(a: String, b: String) -> bool: return _spot(a).distance_squared_to(last) < _spot(b).distance_squared_to(last))
	return open[0]


func _beside(id: String) -> Array:
	return _land.neighbours.get(id, [])


func _spot(id: String) -> Vector2:
	for place: Dictionary in _land.places:
		if place.id == id:
			return Vector2(place.x, place.z)
	return Vector2.ZERO


func _store() -> void:
	var file := ConfigStore.open(_path)
	file.set_value("campaign", side, _held)
	file.set_value("threat", side, threat)
	file.set_value("veterans", side, veterans)
	ConfigStore.write(file, _path)
