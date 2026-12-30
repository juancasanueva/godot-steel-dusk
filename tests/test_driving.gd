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
