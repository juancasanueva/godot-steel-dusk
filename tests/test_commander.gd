extends BattleCase
## How the enemy uses missiles, and what it does when one comes down on it.

const TARGET := Vector3(-20, 0, 0)


## Everybody knows about these vehicles.
func _in_sight(battle: Battle, id: String, at: Vector3) -> Unit:
	var unit := battle.spawn(id, at)
	for side: String in battle.sides:
		unit.seen_until[side] = Battle.FOR_GOOD
	return unit


## Just enough vehicles for the enemy to think about missiles, far away from the target.
func _army(battle: Battle) -> Array[Unit]:
	var army: Array[Unit] = []
	for n in Commander.A_FEW_VEHICLES:
		army.append(battle.spawn("bmp3", Vector3(80, 0, -40 + n * 14)))
	return army


func _shot_by(battle: Battle, level: int) -> Array[Vector3]:
	battle.sides.russia.cooldowns.clear()
	battle.supports.flyers.clear()
	var boss := Commander.new(battle, "russia", level)
	boss._saving = "missile"
	boss._buy()
	return battle.supports.missiles()


func test_the_enemy_uses_it_against_guns_and_groups() -> void:
	var battle := make_battle_with_strikes()
	battle.bases.nato = Vector3(-500, 0, 0)
	_army(battle)
	var scout := _in_sight(battle, "fennek", TARGET)
	equal(_shot_by(battle, 2), [], "missiles at a scout")
	_in_sight(battle, "gun_nato", TARGET + Vector3(8, 0, 0))
	_in_sight(battle, "gun_nato", TARGET + Vector3(-8, 0, 0))
	_in_sight(battle, "nest_nato", TARGET + Vector3(0, 0, 8))
	var aim := _shot_by(battle, 2)
	check(aim.size() == 1 and aim[0].distance_to(TARGET) < 12.0, "a missile at two guns and a nest: %s" % [aim])
	for n in 3:
		_in_sight(battle, "t90m", TARGET + Vector3(-9 + n * 9, 0, -12))
	equal(_shot_by(battle, 2), [], "missiles at its own tanks")
	check(is_instance_valid(scout), "nothing was hit yet")
	finish_strikes(battle)


func test_one_cheap_vehicle_of_its_own_is_enough_to_hold_fire() -> void:
	var battle := make_battle_with_strikes()
	battle.bases.nato = Vector3(-500, 0, 0)
	_army(battle)
	for n in 8:
		_in_sight(battle, "gun_nato", TARGET + Vector3(cos(n), 0, sin(n)) * 6.0)
	equal(_shot_by(battle, 2).size(), 1, "missiles at a nest of guns")
	_in_sight(battle, "brdm2", TARGET + Vector3(0, 0, 15))
	equal(_shot_by(battle, 2), [], "missiles with one of its own beside the guns")
	finish_strikes(battle)


func test_a_beaten_enemy_buys_vehicles_first() -> void:
	seed(7)
	var battle := make_battle_with_strikes()
	battle.bases.nato = Vector3(-500, 0, 0)
	for n in 3:
		_in_sight(battle, "gun_nato", TARGET + Vector3(n * 8, 0, 0))
	var army := _army(battle)
	battle.sides.russia.supply = 0.0
	var boss := Commander.new(battle, "russia", 2)
	boss._saving = "missile"
	boss._buy()
	equal(boss._saving, "missile", "what it saves up for with enough vehicles")
	battle.units.erase(army[0])
	army[0].free()
	for i in 50:
		boss._buy()
		check(boss._saving != "missile" and boss._saving != "", "with too few vehicles it saves up for one, not for: %s" % boss._saving)
	finish_strikes(battle)


func test_the_enemy_saves_up_for_it() -> void:
	seed(7)
	var battle := make_battle_with_strikes()
	battle.bases.nato = Vector3(-500, 0, 0)
	for n in 3:
		_in_sight(battle, "gun_nato", TARGET + Vector3(n * 8, 0, 0))
	_army(battle)
	var tally := [0, 0, 0]
	for level in 3:
		for i in 200:
			battle.sides.russia.supply = 0.0
			var hopeful := Commander.new(battle, "russia", level)
			hopeful._buy()
			tally[level] += int(hopeful._saving == "missile")
	check(0 < tally[0] and tally[0] < tally[1] and tally[1] < tally[2] and tally[2] < 200, "better commanders do it more often: %s of 200" % [tally])
	battle.sides.russia.supply = 100.0
	var boss := Commander.new(battle, "russia", 2)
	boss._saving = "missile"
	boss._buy()
	equal(boss._saving, "missile", "what it waits for")
	equal(battle.supports.missiles(), [], "missiles without supply")
	for gun in battle.units:
		gun.seen_until.russia = 0.0
	battle.sides.russia.supply = 330.0
	var friend := battle.spawn("t90m", TARGET + Vector3(8, 0, 12))
	boss._launch()
	equal(battle.supports.missiles(), [], "missiles at guns that its own tank has reached")
	battle.units.erase(friend)
	friend.free()
	boss._saving = "missile"
	boss._aim = battle.units[1]
	boss._buy()
	equal(battle.supports.missiles().size(), 1, "missiles with supply, at guns that are out of sight by now")
	equal(boss._saving, "", "what it waits for afterwards")
	finish_strikes(battle)


func test_the_enemy_gets_out_of_the_way() -> void:
	var battle := make_battle_with_strikes()
	var tank := _in_sight(battle, "t90m", TARGET + Vector3(5, 0, 0))
	var far := _in_sight(battle, "t90m", TARGET + Vector3(60, 0, 40))
	battle.supports.call_in("nato", "missile", TARGET)
	Commander.new(battle, "russia", 0)._flee()
	check(not tank.is_moving(), "a beginner does not notice")
	Commander.new(battle, "russia", 1)._flee()
	check(tank.is_moving() and tank.goal.distance_to(TARGET) > UnitCatalog.SUPPORTS.missile.radius, "a tank leaves the ring for %s" % tank.goal)
	check(not far.is_moving(), "others stay where they are")
	battle.points[0].position = TARGET
	var boss := Commander.new(battle, "russia", 2)
	for i in 12:
		check(boss._choose_point(far, {}) != 0, "nobody drives into the ring")
	finish_strikes(battle)
