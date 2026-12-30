extends BattleCase
## How the best commander attacks flags that are held, and what it does when that fails.

const MAP := "fulda"


## RED plays as Ace, BLUE has the flag closest to the base of RED and nothing else.
func _begin() -> Battle:
	seed(3)
	var battle := make_battle_with_strikes(MAP)
	for point in battle.points:
		point.from_save({"owner": "russia", "taking": "russia", "progress": 1.0})
	_give(_front(battle), "nato")
	return battle


func _front(battle: Battle) -> CapturePoint:
	var out: CapturePoint = battle.points[0]
	for point in battle.points:
		if point.position.distance_to(battle.bases.russia) < out.position.distance_to(battle.bases.russia):
			out = point
	return out


func _give(point: CapturePoint, side: String) -> void:
	point.from_save({"owner": side, "taking": side, "progress": 1.0})


## Somebody that RED knows about.
func _enemy(battle: Battle, id: String, at: Vector3) -> Unit:
	var unit := battle.spawn(id, at)
	unit.seen_until.russia = Battle.FOR_GOOD
	return unit


func _tanks(battle: Battle, at: Vector3, count: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for i in count:
		out.append(battle.spawn("t90m", at + Vector3(i * 12.0, 0, 0)))
	return out


func _think(battle: Battle, boss: Ace) -> void:
	boss._remember()
	boss._command()
	_find_ways(battle)


func _find_ways(battle: Battle) -> void:
	for wait in 4000:
		battle.navigator.tick()
		if battle.navigator._task == -1 and battle.navigator._queue.is_empty():
			break
		OS.delay_usec(500)


func _aim_at(battle: Battle, boss: Ace, flag: CapturePoint) -> void:
	battle.deployment.knows_road("nato", flag)
	_find_ways(battle)
	boss.goal = flag


## A group that is where it should gather, after a drone has seen the flag.
func _gathered(battle: Battle, boss: Ace, count: int) -> Array[Unit]:
	_aim_at(battle, boss, _front(battle))
	var group := _tanks(battle, boss._rally(), count)
	boss._looked[boss.goal] = battle.clock - 20.0
	return group


func _drones(battle: Battle) -> int:
	return battle.supports.flyers.filter(func(flyer: Flyer) -> bool: return flyer.kind == "drone" and flyer.side == "russia").size()


func test_only_the_highest_level_plays_like_this() -> void:
	var battle := make_battle()
	for level in 3:
		equal(battle.commander("russia", level) is Ace, level == 2, "Ace at level %d" % level)
	finish(battle)


func test_it_gathers_out_of_reach_of_the_guns() -> void:
	var battle := _begin()
	var flag := _front(battle)
	_enemy(battle, "gun_nato", flag.position + Vector3(20, 0, 0))
	var tanks := _tanks(battle, battle.bases.russia, 2)
	var howitzer := battle.spawn("msta", battle.bases.russia + Vector3(0, 0, 14))
	var boss := Ace.new(battle, "russia")
	for i in 3:
		_think(battle, boss)
	equal(boss.goal, flag, "the flag it wants")
	equal(boss.stage, Ace.Stage.GATHER, "two tanks do not attack")
	for unit: Unit in tanks + [howitzer]:
		var gap := (unit.goal if unit.is_moving() else unit.position).distance_to(flag.position)
		check(gap > UnitCatalog.UNITS.gun_nato.weapons[0].range, "a %s stops %d m from the flag" % [unit.def.role, gap])
	check((howitzer.goal if howitzer.is_moving() else howitzer.position).distance_to(flag.position) < howitzer.def.weapons[0].range, "the howitzer reaches it")
	finish_strikes(battle)


func test_it_looks_before_it_attacks() -> void:
	var battle := _begin()
	var boss := Ace.new(battle, "russia")
	var tanks := _gathered(battle, boss, 4)
	boss._looked.clear()
	battle.clock = 100.0
	for i in 3:
		_think(battle, boss)
	equal(boss.stage, Ace.Stage.GATHER, "stage without a look")
	equal(_drones(battle), 1, "drones")
	boss._looked[boss.goal] = battle.clock - 20.0
	_think(battle, boss)
	equal(boss.stage, Ace.Stage.STRIKE, "stage after a look")
	battle.clock += Ace.OPENING + 1.0
	_think(battle, boss)
	equal(boss.stage, Ace.Stage.ATTACK, "stage after the strikes")
	for tank in tanks:
		check(tank.is_moving() and tank.goal.distance_to(boss.goal.position) < 40.0, "all of them go at once")
	finish_strikes(battle)


func test_it_waits_when_the_flag_is_too_strong() -> void:
	var battle := _begin()
	var boss := Ace.new(battle, "russia")
	_gathered(battle, boss, 4)
	battle.clock = 1000.0
	boss._since = 0.0
	for i in 5:
		_enemy(battle, "gun_nato", boss.goal.position + Vector3(i * 12.0, 0, 0))
	boss._looked[boss.goal] = battle.clock - 20.0
	for i in 3:
		_think(battle, boss)
	equal(boss.stage, Ace.Stage.GATHER, "stage with four tanks against five guns, even after a long time")
	finish_strikes(battle)


func test_it_calls_an_attack_off_when_there_is_more_than_it_thought() -> void:
	var battle := _begin()
	var boss := Ace.new(battle, "russia")
	_gathered(battle, boss, 4)
	_think(battle, boss)
	equal(boss.stage, Ace.Stage.STRIKE, "stage")
	for i in 5:
		_enemy(battle, "gun_nato", boss.goal.position + Vector3(i * 12.0, 0, 0))
	battle.clock += Ace.OPENING + 1.0
	_think(battle, boss)
	equal(boss.stage, Ace.Stage.GATHER, "stage with five guns that nobody knew about")
	finish_strikes(battle)


func test_its_howitzers_get_a_drone_and_strikes_hit_the_guns() -> void:
	var battle := _begin()
	var flag := _front(battle)
	var boss := Ace.new(battle, "russia")
	_aim_at(battle, boss, flag)
	battle.spawn("msta", boss._rally(Ace.FAR_BACK))
	_enemy(battle, "gun_nato", flag.position + Vector3(20, 0, 0))
	_enemy(battle, "gun_nato", flag.position + Vector3(20, 0, 12))
	_think(battle, boss)
	equal(_drones(battle), 1, "drones for one howitzer")
	equal(battle.supports.missiles().size(), 1, "missiles at two guns side by side")
	finish_strikes(battle)


func test_those_that_arrive_late_wait() -> void:
	var battle := _begin()
	var boss := Ace.new(battle, "russia")
	var tanks := _gathered(battle, boss, 4)
	_think(battle, boss)
	_enemy(battle, "gun_nato", boss.goal.position)
	battle.clock += Ace.OPENING + 1.0
	_think(battle, boss)
	equal(boss.stage, Ace.Stage.ATTACK, "stage")
	var late := battle.spawn("t90m", battle.bases.russia)
	_think(battle, boss)
	check(late.goal.distance_to(boss.goal.position) > 200.0, "one tank does not follow alone")
	for tank: Unit in tanks.slice(0, 3):
		tank.alive = false
	_think(battle, boss)
	equal(boss.stage, Ace.Stage.GATHER, "stage with one of four left")
	_think(battle, boss)
	check(tanks[3].goal.distance_to(_front(battle).position) > 200.0, "the last one turns back")
	finish_strikes(battle)


func test_a_flag_on_the_way_comes_first() -> void:
	var battle := _begin()
	var front := _front(battle)
	var boss := Ace.new(battle, "russia")
	for point in battle.points:
		_give(point, "nato")
	_tanks(battle, battle.bases.russia, 2)
	for i in 4:
		_think(battle, boss)
	equal(boss.goal, front, "the flag it wants when the enemy has them all")
	finish_strikes(battle)


func test_it_saves_its_own_flags() -> void:
	var battle := _begin()
	var own := battle.points.filter(func(point: CapturePoint) -> bool: return point.owner == "russia")
	own.sort_custom(func(a: CapturePoint, b: CapturePoint) -> bool: return a.position.distance_to(battle.bases.russia) < b.position.distance_to(battle.bases.russia))
	var flag: CapturePoint = own[0]
	var tanks := _tanks(battle, flag.position + Vector3(200, 0, 0), 4)
	var boss := Ace.new(battle, "russia")
	_think(battle, boss)
	_enemy(battle, "leopard2a7", flag.position)
	_think(battle, boss)
	equal(boss.goal, flag, "where it goes")
	for tank in tanks:
		check(tank.goal.distance_to(flag.position) < 60.0, "with everything")
	battle.units[-1].alive = false
	_think(battle, boss)
	check(boss.goal != flag, "and on to the next one")
	finish_strikes(battle)


func test_damaged_vehicles_mend_at_the_closest_quiet_flag() -> void:
	var battle := _begin()
	var boss := Ace.new(battle, "russia")
	var home: CapturePoint = battle.points.filter(func(point: CapturePoint) -> bool: return point.owner == "russia")[0]
	var tank := battle.spawn("t90m", home.position + Vector3(120, 0, 0))
	tank.health = tank.max_health * 0.5
	_think(battle, boss)
	check(tank.goal.distance_to(home.position) < CapturePoint.RADIUS, "it goes to the flag beside it")
	_enemy(battle, "leopard2a7", home.position + Vector3(0, 0, 90))
	_think(battle, boss)
	check(tank.goal.distance_to(home.position) > CapturePoint.RADIUS, "unless that is under fire")
	finish_strikes(battle)


func test_guns_make_it_buy_howitzers() -> void:
	var battle := _begin()
	var boss := Ace.new(battle, "russia")
	var plain: float = boss._want("artillery", {})
	check(boss._want("artillery", {"gun": 4}) > plain * 1.5, "more against guns")
	equal(boss._want("mbt", {"gun": 4}), Commander.MIX.mbt, "tanks as before")
	_tanks(battle, battle.bases.russia, 3)
	equal(boss._next_purchase(), "gun_russia", "the first thing for the flag in front")
	finish_strikes(battle)
