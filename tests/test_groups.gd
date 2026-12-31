extends BattleCase
## Groups of vehicles that the player calls back by number.


func _vehicles(battle: Battle, count: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for i in count:
		out.append(battle.spawn("leopard2a7", WEST + Vector3(0, 0, i * 12.0)))
	return out


func _some(units: Array[Unit], numbers: Array) -> Array[Unit]:
	var out: Array[Unit] = []
	for i: int in numbers:
		out.append(units[i])
	return out


func test_a_group_is_called_by_its_number() -> void:
	var battle := make_battle()
	var units := _vehicles(battle, 4)
	var groups := VehicleGroups.new()
	equal([groups.numbers(), groups.of(1), groups.vacant()], [[] as Array[int], [] as Array[Unit], 1], "at first there are none")
	groups.put(1, _some(units, [0, 1]))
	groups.put(3, _some(units, [2]))
	equal(groups.numbers(), [1, 3] as Array[int])
	equal(groups.of(1), _some(units, [0, 1]))
	equal(groups.of(2), [] as Array[Unit])
	equal(groups.vacant(), 2, "the lowest free number")
	groups.put(1, _some(units, [3]))
	equal(groups.of(1), _some(units, [3]), "it can be changed")
	groups.put(3, [])
	equal(groups.numbers(), [1] as Array[int], "a group of nobody is none")
	finish(battle)


func test_a_group_keeps_its_own_list() -> void:
	var battle := make_battle()
	var units := _vehicles(battle, 2)
	var groups := VehicleGroups.new()
	var selection := _some(units, [0, 1])
	groups.put(1, selection)
	selection.clear()
	groups.of(1).clear()
	equal(groups.of(1).size(), 2, "whatever happens to the selection")
	finish(battle)


func test_it_knows_whether_a_selection_is_a_group() -> void:
	var battle := make_battle()
	var units := _vehicles(battle, 4)
	var groups := VehicleGroups.new()
	groups.put(2, _some(units, [0, 1, 2]))
	equal(groups.find(_some(units, [2, 0, 1])), 2, "in any order")
	equal(groups.find(_some(units, [0, 1])), 0, "a part is not the group")
	equal(groups.find(_some(units, [0, 1, 3])), 0, "nor are others")
	equal(groups.find([] as Array[Unit]), 0, "nor is nobody")
	finish(battle)


func test_a_vehicle_can_be_in_several_groups() -> void:
	var battle := make_battle()
	var units := _vehicles(battle, 3)
	var groups := VehicleGroups.new()
	groups.put(4, _some(units, [0, 1]))
	groups.put(1, _some(units, [1, 2]))
	equal(units.map(groups.numbers_of), [[4] as Array[int], [1, 4] as Array[int], [1] as Array[int]])
	groups.forget(units[1])
	equal([groups.of(1), groups.of(4)], [_some(units, [2]), _some(units, [0])], "whoever is gone leaves all of them")
	groups.forget(units[0])
	equal(groups.numbers(), [1] as Array[int], "and an empty group is gone")
	finish(battle)


func test_only_five_numbers_have_a_place_on_the_screen() -> void:
	var battle := make_battle()
	var units := _vehicles(battle, 6)
	var groups := VehicleGroups.new()
	for i in 5:
		equal(groups.vacant(), i + 1)
		groups.put(i + 1, _some(units, [i]))
	equal(groups.vacant(), 0, "then there is none left")
	groups.put(9, _some(units, [5]))
	equal(groups.numbers().size(), 6, "but a keyboard has more")
	finish(battle)


func test_groups_are_stored() -> void:
	var battle := make_battle()
	var units := _vehicles(battle, 4)
	var groups := VehicleGroups.new()
	groups.put(1, _some(units, [3, 0]))
	groups.put(7, _some(units, [2]))
	units[0].alive = false
	groups.forget(units[0])
	var saved: Dictionary = bytes_to_var(var_to_bytes(groups.to_save(battle.units)))
	var other := make_battle()
	var others := _vehicles(other, 3)
	var back := VehicleGroups.new()
	back.from_save(saved, other.units)
	equal([back.numbers(), back.of(1), back.of(7)], [[1, 7] as Array[int], _some(others, [2]), _some(others, [1])], "by their place among the living, like in Battle.to_save()")
	back.from_save({}, other.units)
	equal(back.numbers(), [] as Array[int], "older battles have none")
	back.from_save({1: [0, 99, -1], 2: [50]}, other.units)
	equal([back.numbers(), back.of(1)], [[1] as Array[int], _some(others, [0])], "nobody is made up")
	finish(battle)
	finish(other)
