extends BattleCase
## Vehicles get through narrow streets.

const TICK := 0.05
const WALL := 0


## A battlefield whose ground is closed except for some cells of 3 m.
func _town(open: Array[Rect2i]) -> Battle:
	var battle := make_battle_with_strikes()
	for i in battle.data.costs.size():
		battle.data.costs[i] = WALL
	for area in open:
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				battle.data.costs[y * battle.data.nav_size + x] = 8
	battle.navigator = Navigator.new(battle.data)
	return battle


func _at(battle: Battle, x: int, y: int) -> Vector3:
	return battle.data.cell_centre(Vector2i(x, y))


func _pass(battle: Battle, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		battle.navigator.tick()
		while battle.navigator._task != -1 and not WorkerThreadPool.is_task_completed(battle.navigator._task):
			OS.delay_usec(20)
		for unit in battle.units:
			unit.tick(TICK)


func test_vehicles_do_not_cut_a_corner_into_a_wall() -> void:
	var battle := _town([Rect2i(10, 10, 2, 20), Rect2i(10, 28, 30, 2)])
	for id: String in ["truck_nato", "m1a2"]:
		var unit := battle.spawn(id, _at(battle, 11, 27) + Vector3(1, 0, 0), PI)
		unit.command_move(_at(battle, 36, 29))
		_pass(battle, 25.0)
		check(unit.position.distance_to(_at(battle, 36, 29)) < 12.0, "%s stops at %s" % [id, unit.position])
		unit.stand(Vector3(500, 0, 500), 0.0)
	finish_strikes(battle)


func test_vehicles_do_not_swerve_into_a_wall() -> void:
	var battle := _town([Rect2i(10, 10, 40, 2)])
	for id: String in ["truck_nato", "m1a2"]:
		var unit := battle.spawn(id, _at(battle, 12, 11), -PI / 2.0)
		var parked := battle.spawn("bradley", _at(battle, 25, 10) + Vector3(0, 0, 1), 0.0)
		unit.command_move(_at(battle, 46, 11))
		_pass(battle, 30.0)
		check(unit.position.distance_to(_at(battle, 46, 11)) < 12.0, "%s stops at %s" % [id, unit.position])
		for one: Unit in [unit, parked]:
			one.stand(Vector3(500, 0, 500), 0.0)
	finish_strikes(battle)


func test_trucks_have_the_right_of_way() -> void:
	var battle := make_battle_with_strikes("wismar")
	for i in battle.points.size():
		battle.points[i].id = battle.data.meta.objectives[i].id
	var mission := ConvoyMission.new(battle, "russia", "ECB")
	var truck := battle.spawn("truck_russia", battle.data.on_ground(Vector3(36, 0, 173)), 0.0)
	var tank := battle.spawn("t90m", battle.data.on_ground(Vector3(36, 0, 168)), 0.0)
	for back: int in [60, 80, 100, 110]:
		truck.stand(battle.data.on_ground(Vector3(36, 0, 173)), 0.96)
		tank.stand(battle.data.on_ground(Vector3(36, 0, 168)), -2.34)
		truck.follow(mission.road)
		tank.command_move(mission.road[back])
		var from := mission.place_at(truck.position)
		_pass(battle, 20.0)
		check(mission.place_at(truck.position) - from > 12, "%d: the truck stops at %s, the tank at %s" % [back, truck.position, tank.position])
	finish_strikes(battle)


## Trucks stopped here for good, because the corner that they had cut was in their way.
func test_trucks_get_around_the_corners_of_their_road() -> void:
	for spot: Array in [["leer", "BCD", Vector3(81, 0, 3), 3.09], ["wismar", "ACD", Vector3(24, 0, -471), -0.43]]:
		var battle := make_battle_with_strikes(spot[0])
		for i in battle.points.size():
			battle.points[i].id = battle.data.meta.objectives[i].id
		var mission := ConvoyMission.new(battle, "nato", spot[1])
		var truck := battle.spawn("truck_nato", battle.data.on_ground(spot[2]), 0.0)
		for x in range(-2, 3):
			for z in range(-2, 3):
				var at := battle.data.on_ground(spot[2] + Vector3(x, 0, z) * 0.4)
				if battle.data.cost_at(at) == 0:
					continue
				truck.stand(at, spot[3])
				truck.follow(mission.road)
				truck._go(truck.goal)
				var from := mission.place_at(at)
				_pass(battle, 9.0)
				check(mission.place_at(truck.position) - from > 4, "%s from %s to %s" % [spot[0], at, truck.position])
		finish_strikes(battle)


## Two squares with a lane of 6 m between them.
func _lane() -> Battle:
	return _town([Rect2i(4, 24, 14, 14), Rect2i(18, 30, 26, 2), Rect2i(44, 24, 14, 14)])


func test_vehicles_that_meet_in_a_narrow_street_let_each_other_pass() -> void:
	for ids: Array in [["m1a2", "leopard2a7"], ["bradley", "m1a2"], ["fennek", "pzh2000"], ["iris_t", "bradley"]]:
		for lead: int in [0, 6, 12]:  # Metres that the first one is ahead.
			var battle := _lane()
			var one := battle.spawn(ids[0], _at(battle, 24 + lead / 3, 30), -PI / 2.0)
			var other := battle.spawn(ids[1], _at(battle, 42, 31), PI / 2.0)
			var east := _at(battle, 54, 28)
			var west := _at(battle, 8, 34)
			one.command_move(east)
			other.command_move(west)
			_pass(battle, 50.0)
			check(one.position.distance_to(east) < 12.0 and other.position.distance_to(west) < 12.0, "%s %d: they stop at %s and %s" % [ids, lead, one.position, other.position])
			finish_strikes(battle)


func test_columns_that_meet_in_a_narrow_street_let_each_other_pass() -> void:
	var battle := _lane()
	var goals := {}
	for i in 3:
		var one := battle.spawn("m1a2", _at(battle, 26 - i * 4, 30), -PI / 2.0)
		goals[one] = _at(battle, 50 + i * 3, 27 + i * 3)
		var other := battle.spawn("bradley", _at(battle, 36 + i * 4, 31), PI / 2.0)
		goals[other] = _at(battle, 12 - i * 3, 27 + i * 3)
	for unit: Unit in goals:
		unit.command_move(goals[unit])
	_pass(battle, 90.0)
	for unit: Unit in goals:
		check(unit.position.distance_to(goals[unit]) < 14.0, "%s stops at %s, %d m from its goal" % [unit.id, unit.position, unit.position.distance_to(goals[unit])])
	finish_strikes(battle)


## They blocked each other for good in this gap between two houses, where neither is right in front of the other.
func test_vehicles_let_each_other_pass_in_the_gap_behind_doemitz() -> void:
	for ids: Array in [["t90m", "t90m"], ["msta", "pantsir"], ["t14", "bmp3"]]:
		var battle := make_battle_with_strikes("doemitz")
		var one := battle.spawn(ids[0], battle.data.on_ground(Vector3(704, 0, 292)), 0.0)
		var other := battle.spawn(ids[1], battle.data.on_ground(Vector3(722, 0, 242)), PI)
		var north := battle.data.on_ground(Vector3(735, 0, 225))
		var south := battle.data.on_ground(Vector3(700, 0, 310))
		one.command_move(north)
		other.command_move(south)
		_pass(battle, 45.0)
		check(one.position.distance_to(north) < 14.0 and other.position.distance_to(south) < 14.0, "%s: they stop at %s and %s" % [ids, one.position, other.position])
		finish_strikes(battle)
