class_name VehicleGroups
extends RefCounted
## Vehicles that the player calls back by a number. Whoever is gone leaves its groups, and an empty group disappears.

signal changed

const BUTTONS := 5  ## As many have a place on the screen. A keyboard reaches 9.

var _members := {}  ## Number to its vehicles.


func numbers() -> Array[int]:
	var out: Array[int] = []
	out.assign(_members.keys())
	out.sort()
	return out


func of(number: int) -> Array[Unit]:
	var out: Array[Unit] = []
	out.assign(_members.get(number, []))
	return out


## Nobody at all dissolves the group.
func put(number: int, units: Array[Unit]) -> void:
	if units.is_empty():
		_members.erase(number)
	else:
		_members[number] = units.duplicate()
	changed.emit()


## The lowest number with a place on the screen that is not taken, or 0.
func vacant() -> int:
	for number in range(1, BUTTONS + 1):
		if not _members.has(number):
			return number
	return 0


## Whether a group is made of exactly these vehicles.
func is_group(number: int, units: Array[Unit]) -> bool:
	return _members.has(number) and _members[number].size() == units.size() and units.all(func(unit: Unit) -> bool: return unit in _members[number])


## The first group of exactly these vehicles, or 0.
func find(units: Array[Unit]) -> int:
	for number in numbers():
		if is_group(number, units):
			return number
	return 0


func numbers_of(unit: Unit) -> Array[int]:
	return numbers().filter(func(number: int) -> bool: return unit in _members[number])


func forget(unit: Unit) -> void:
	for number in numbers_of(unit):
		_members[number].erase(unit)
		put(number, of(number))


# --- Storing ----------------------------------------------------------------

## Vehicles are stored as their place among the living, like in Battle.to_save().
func to_save(units: Array[Unit]) -> Dictionary:
	var living := units.filter(func(unit: Unit) -> bool: return unit.alive)
	var out := {}
	for number: int in _members:
		out[number] = _members[number].map(func(unit: Unit) -> int: return living.find(unit))
	return out


func from_save(saved: Dictionary, units: Array[Unit]) -> void:
	_members.clear()
	for number: int in saved:
		var members: Array[Unit] = []
		for i: int in saved[number]:
			if i >= 0 and i < units.size():
				members.append(units[i])
		put(number, members)
