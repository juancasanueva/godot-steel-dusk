extends BattleCase
## The rules of the raid: destroy the fuel stores and get out again.

const TICK := 0.05
const OUT := Vector3(0, 0, -90)


## A raid on the small battlefield for a side whose force stands at its headquarters. The stores lie around the last flag.
func _begin(side := "nato", vehicles := 4) -> Battle:
	var battle := make_battle_with_strikes()
	battle.bases.russia = EAST
	battle.preparing = true
	for unit in battle.units.duplicate():
		battle.remove(unit)
	for i in 3:
		battle.points[i].id = "ABC"[i]
		battle.points[i].title = "Flag %d" % i
		battle.points[i].from_save({"owner": UnitCatalog.opponent(side), "taking": UnitCatalog.opponent(side), "progress": 1.0})
	battle.shells = Shells.new()
	battle.shells.battle = battle
	battle.mission = RaidMission.new(battle, side, "C" if side == "nato" else "A", OUT)
	_raid(battle).place_stores()
	for i in vehicles:
		battle.spawn("leopard2a7" if side == "nato" else "t90m", battle.bases[side] + Vector3(0, 0, -12 * i))
	battle.start()
	return battle


func _end(battle: Battle) -> void:
	battle.shells.free()
	finish_strikes(battle)


func _raid(battle: Battle) -> RaidMission:
	return battle.mission


func _pass(battle: Battle, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		if battle.over:
			return
		battle.clock += TICK
		battle.bury_the_dead()
		battle._tick_points(TICK)


func _winners(battle: Battle) -> Array:
	var out := []
	battle.ended.connect(func(winner: String) -> void: out.append(winner))
	return out


func _news(battle: Battle) -> Array:
	var out := []
	battle.notice.connect(func(text: String, _side: String) -> void: out.append(text))
	return out


func _burn(battle: Battle, count := 3) -> void:
	for store: Unit in _raid(battle).stores.slice(0, count):
		store.suffer(9000.0, null)
	_pass(battle, TICK)


func _leave(battle: Battle, count: int) -> void:
	for unit: Unit in _raid(battle).raiders().slice(0, count):
		unit.stand(OUT, 0.0)
	_pass(battle, TICK)


func test_two_places_have_a_raid() -> void:
	for id: String in ["fulda", "straubing"]:
		equal(Mission.at(id), "raid")
		for side: String in ["nato", "russia"]:
			var battle := make_battle_at(id)
			for i in battle.points.size():
				battle.points[i].id = battle.data.meta.objectives[i].id
			var enemy := UnitCatalog.opponent(side)
			var mission := RaidMission.at_place(battle, id, side)
			var name := "%s %s" % [id, side]
			check(battle.points.all(func(point: CapturePoint) -> bool: return point.belongs_to(enemy)), name + ": the enemy holds every flag")
			equal(mission.stores.size(), RaidMission.STORES, name)
			check(mission.goal.position.distance_to(battle.bases[side]) > 800.0, name + ": the target is far away")
			for store in mission.stores:
				equal([store.faction, store.fixed, store.fights()], [enemy, true, false])
				check(store.position.distance_to(mission.goal.position) < Deployment.FIELD, name + ": the stores stand around the flag")
				check(battle.sees(side, store) and store.spotted, "and everybody knows where")
				check(mission.stores.all(func(other: Unit) -> bool: return other == store or other.position.distance_to(store.position) > 34.0), "but not close together")
				var way := battle.navigator.find_path(battle.bases[side], store.position)
				check(way[-1].distance_to(store.position) < 20.0, "%s: a way leads to each of them: %s" % [name, store.position])
			check(maxf(absf(mission.way_out.x), absf(mission.way_out.z)) > battle.data.play - 45.0, name + ": the way out is at the edge")
			for base: String in battle.bases:
				check(mission.way_out.distance_to(battle.bases[base]) > 800.0, name + ": and far from both headquarters")
			var home := battle.navigator.find_path(mission.goal.position, mission.way_out)
			var length := 0.0
			for i in range(1, home.size()):
				length += home[i].distance_to(home[i - 1])
			check(home[-1].distance_to(mission.way_out) < 10.0 and length > 400.0 and length < 700.0, "%s: %d m to get there" % [name, length])
			finish(battle)


func test_raiders_get_no_help() -> void:
	var battle := _begin()
	battle.sides.nato.supply = 500.0
	battle.sides.nato.cooldowns.drone = 1.0
	_pass(battle, 2.0)
	equal(battle.sides.nato.supply, 500.0, "they earn nothing")
	equal(battle.supports.ready_in("nato", "drone"), 0.0, "but strikes get ready again")
	check(not battle.can_deploy("leopard2a7") and battle.deploy("leopard2a7") == null, "and cannot call vehicles")
	_end(battle)


func test_the_stores_first_and_then_the_way_out() -> void:
	for side: String in ["nato", "russia"]:
		var battle := _begin(side)
		var mission := _raid(battle)
		var winners := _winners(battle)
		equal([mission.stores.size(), mission.needed, mission.stage()], [3, 2, RaidMission.Stage.STRIKE])
		_leave(battle, 2)
		check(mission.safe.is_empty() and battle.count(side) == 4, "nobody leaves before the work is done")
		_burn(battle, 2)
		equal([mission.stores.size(), mission.stage(), mission.safe.size()], [1, RaidMission.Stage.STRIKE, 0], "one store is left")
		for unit in mission.raiders():
			unit.stand(battle.bases[side], 0.0)
		_burn(battle)
		equal([mission.stores.size(), mission.stage()], [0, RaidMission.Stage.LEAVE])
		_leave(battle, 1)
		equal([mission.safe.size(), battle.count(side), winners], [1, 3, []], "one vehicle is out")
		_leave(battle, 1)
		equal(winners, [side], "half of them are enough")
		_end(battle)


func test_a_raid_fails_when_too_few_are_left() -> void:
	var battle := _begin("nato", 5)
	var mission := _raid(battle)
	var winners := _winners(battle)
	equal(mission.needed, 3, "half of five, rounded up")
	_burn(battle)
	_leave(battle, 1)
	for unit in mission.raiders().slice(0, 2):
		unit.suffer(9000.0, null)
	_pass(battle, TICK)
	equal(winners, [], "one is out and two can follow")
	mission.raiders()[0].suffer(9000.0, null)
	_pass(battle, TICK)
	equal(winners, ["russia"], "now they cannot be enough any more")
	_end(battle)


func test_a_raid_fails_when_the_time_is_up() -> void:
	var battle := _begin()
	var winners := _winners(battle)
	var news := _news(battle)
	_raid(battle).left = RaidMission.SOON + 0.01
	_pass(battle, TICK)
	check(news.has("One minute left to get out"), "the end is announced: %s" % [news])
	_raid(battle).left = 0.5
	_pass(battle, 0.4)
	equal(winners, [])
	_pass(battle, 0.2)
	equal(winners, ["russia"])
	_end(battle)


func test_what_happens_in_the_last_moment_counts() -> void:
	var battle := _begin()
	var winners := _winners(battle)
	_burn(battle)
	_raid(battle).left = TICK * 0.5
	_leave(battle, 2)
	equal(winners, ["nato"], "out as the time runs out")
	_end(battle)

	battle = _begin()
	winners = _winners(battle)
	for unit in _raid(battle).raiders():
		unit.stand(OUT, 0.0)
	_pass(battle, 1.0)
	equal([_raid(battle).safe.size(), winners], [0, []], "nobody leaves before the stores are gone")
	_burn(battle)
	equal([_raid(battle).safe.size(), winners], [4, ["nato"]], "then all leave at once")
	equal(battle.survivors("nato").size(), 4, "and are counted once")
	_end(battle)

	battle = _begin("nato", 1)
	winners = _winners(battle)
	_raid(battle).raiders()[0].suffer(9000.0, null)
	_burn(battle)
	equal(winners, ["russia"], "a raider that dies with the last store has not won")
	_end(battle)


func test_a_raid_without_vehicles_is_lost_at_once() -> void:
	var battle := _begin("nato", 0)
	var winners := _winners(battle)
	_pass(battle, TICK)
	equal(winners, ["russia"], "nobody can get out")
	_end(battle)


func test_raiders_know_what_the_enemy_can_see() -> void:
	var battle := _begin()
	var hidden := battle.spawn("t90m", Vector3(60, 0, 60))
	var known := battle.spawn("bmp3", Vector3(60, 0, -60))
	known.spotted = true
	hidden.spotted = false
	var danger := _raid(battle).danger()
	equal(danger.keys(), [known], "only of those that they have found, and not of the stores")
	equal(danger[known], known.def.vision * battle.weather.sight(battle.data.lamp_at(known.position)), "as far as the weather lets it see")
	_raid(battle).raise_alarm()
	equal(_raid(battle).danger(), {}, "it no longer matters after the alarm")
	_end(battle)


func test_the_enemy_notices_what_it_sees_for_a_while() -> void:
	var battle := _begin()
	var mission := _raid(battle)
	var news := _news(battle)
	var tank := mission.raiders()[0]
	battle.sides.russia.supply = 300.0
	tank.seen_until.russia = INF
	_pass(battle, RaidMission.NOTICES * 0.5)
	check(absf(mission.noticed - 0.5) < 0.02 and not mission.alarm, "half of it")
	equal(battle.sides.russia.supply, 300.0, "it earns nothing while all is quiet")
	check(not battle.can_deploy("t90m"), "and calls nobody")
	tank.seen_until.russia = 0.0
	_pass(battle, RaidMission.FORGETS * 0.25)
	check(absf(mission.noticed - 0.25) < 0.02, "it forgets again: %.2f" % mission.noticed)
	tank.seen_until.russia = INF
	_pass(battle, RaidMission.NOTICES * 0.8)
	check(mission.alarm and mission.noticed == 1.0 and news.has("Alarm! RED knows about the raid"), "then it knows: %s" % [news])
	tank.seen_until.russia = 0.0
	_pass(battle, 1.0)
	check(mission.alarm, "and does not calm down")
	check(battle.can_deploy("t90m"), "now it can call vehicles")
	_end(battle)


func test_a_hit_store_or_a_lost_flag_raises_the_alarm() -> void:
	for cause: String in ["store", "flag", "wall"]:
		var battle := _begin()
		var mission := _raid(battle)
		_pass(battle, 1.0)
		check(not mission.alarm, "it is quiet")
		match cause:
			"store":
				mission.stores[0].suffer(10.0, null)
			"flag":
				battle.points[0].from_save({"owner": "", "taking": "nato", "progress": 0.0})
			"wall":
				battle.sides.russia.losses += 1
		_pass(battle, TICK)
		equal(mission.alarm, cause != "wall", cause)
		_end(battle)


func test_help_for_the_enemy_comes_after_the_alarm() -> void:
	var battle := _begin()
	var mission := _raid(battle)
	mission.strength = 2.0
	battle.sides.russia.supply = 0.0
	_pass(battle, RaidMission.WAVES[0].time + 1.0)
	equal(battle.sides.russia.supply, 0.0, "no alarm, no help")
	mission.raise_alarm()
	_pass(battle, RaidMission.WAVES[0].time - 1.0)
	var before: float = battle.sides.russia.supply
	_pass(battle, 2.0)
	var got: float = battle.sides.russia.supply - before
	equal([before, got], [0.0, RaidMission.WAVES[0].supply * 2.0], "the first wave, and nothing from its flags")
	_end(battle)


func test_the_waves_are_the_same_on_every_level() -> void:
	for factor: float in [0.75, 1.0, 1.6]:
		var battle := _begin("nato")
		_raid(battle).raise_alarm()
		battle.sides.russia.income_factor = factor
		battle.sides.russia.supply = 0.0
		_pass(battle, RaidMission.WAVES[0].time + 1.0)
		near(battle.sides.russia.supply, RaidMission.WAVES[0].supply * _raid(battle).strength, 0.1, "income %.2f" % factor)
		_end(battle)


func test_a_store_blows_up() -> void:
	var battle := _begin()
	var mission := _raid(battle)
	var store := mission.stores[0]
	var close := battle.spawn("t90m", store.position + Vector3(14, 0, 0))
	var far := battle.spawn("t90m", store.position + Vector3(0, 0, -60))
	battle._wound(store, 9000.0, mission.raiders()[0])
	battle.bury_the_dead()
	check(close.health < close.max_health * 0.8, "whoever stands next to it is hurt: %d" % close.health)
	equal(far.health, far.max_health, "nobody else is")
	equal([battle.sides.russia.losses, battle.sides.nato.kills], [0, 0], "it is no vehicle")
	equal(battle.sides.russia.ledger.of("store_russia").lost, 0, "and in no report, because nobody bought it")
	_pass(battle, TICK)
	equal(mission.stores.size(), 2)
	_end(battle)


func test_stores_are_no_defence_and_cannot_be_bought() -> void:
	var battle := _begin()
	equal(battle.deployment.defences("russia"), 0)
	for side: String in ["nato", "russia"]:
		check(not UnitCatalog.roster(side).has("store_" + side) and not UnitCatalog.defences(side).has("store_" + side), side)
	var store := _raid(battle).stores[0]
	store.suffer(100.0, null)
	battle.clock += 60.0
	store.position = battle.points[2].position
	store.tick(1.0)
	equal(store.health, store.max_health - 100.0, "nobody mends them")
	_end(battle)


func test_vehicles_shoot_at_armed_enemies_before_stores() -> void:
	var battle := _begin()
	var store := _raid(battle).stores[0]
	var tank := _raid(battle).raiders()[0]
	tank.stand(store.position + Vector3(-30, 0, 0), 0.0)
	equal(battle.pick_target(tank).id, "store_russia", "they fire at stores by themselves")
	var enemy := battle.spawn("bmp3", tank.position + Vector3(0, 0, -70))
	enemy.seen_until.nato = INF
	equal(battle.pick_target(tank), enemy, "but not while somebody can shoot back")
	_end(battle)


func test_strikes_stay_away_from_the_stores() -> void:
	var battle := _begin()
	var mission := _raid(battle)
	var at := mission.stores[0].position
	battle.bases = {"nato": Vector3(-900, 0, 0), "russia": Vector3(900, 0, 0)}
	for id: String in ["barrage", "airstrike", "missile"]:
		check(not battle.supports.allows("nato", id, at + Vector3(-60, 0, 0)), id)
	check(battle.supports.allows("nato", "drone", at), "drones may look")
	equal(battle.supports.refusal("nato", "barrage", at), "Destroy the fuel stores from close by: choose another place", "and says why")
	check(not battle.supports.allows("russia", "barrage", at + Vector3(-50, 0, 0)), "the enemy spares its own stores")
	check(battle.supports.allows("russia", "barrage", mission.goal.position + Vector3(0, 0, 180)), "but not much more than that")
	_burn(battle)
	check(battle.supports.allows("nato", "barrage", at), "nothing is left to protect")
	_end(battle)


func test_howitzers_and_a_third_helicopter_stay_at_home() -> void:
	var battle := _begin("nato", 1)
	battle.preparing = true
	equal(battle.deployment.refusal("pzh2000"), "Too slow for a raid")
	equal(battle.deployment.refusal("m1a2"), "")
	equal(battle.deployment.refusal("ah64"), "")
	for i in RaidMission.HELICOPTERS:
		battle.spawn("ah64", WEST + Vector3(20 * i, 0, -40))
	equal(battle.deployment.refusal("ah64"), "No more helicopters on a raid")
	equal(battle.deployment.refusal("msta"), "", "the enemy may have what it likes")
	battle.mission = null
	equal(battle.deployment.refusal("pzh2000"), "", "and so may everybody in other battles")
	_end(battle)


func test_raiders_build_nothing() -> void:
	var battle := _begin("nato", 1)
	var no := "No time to build on a raid"
	battle.preparing = true
	for id in UnitCatalog.defences("nato"):
		equal(battle.deployment.refusal(id), no, id)
	battle.preparing = false
	battle.points[0].from_save({"owner": "nato", "taking": "nato", "progress": 1.0})
	equal(battle.deployment.closed("nato", battle.points[0]), no, "at a flag of ours")
	equal(battle.deployment.closed("russia", battle.points[1]), "", "the enemy may")
	battle.mission = null
	equal(battle.deployment.closed("nato", battle.points[0]), "", "and so may everybody in other battles")
	_end(battle)


func test_veterans_that_cannot_come_along_are_not_lost() -> void:
	var battle := _begin("nato", 0)
	battle.preparing = true
	battle.sides.nato.supply = 1400.0
	battle._welcome([{"id": "pzh2000", "rank": 2, "dealt": 900.0}, {"id": "leopard2a7", "rank": 1, "dealt": 500.0}])
	equal(battle.units.filter(func(unit: Unit) -> bool: return unit.faction == "nato").map(func(unit: Unit) -> String: return unit.id), ["leopard2a7"])
	equal(battle.sides.nato.supply, Deployment.budget("nato", [{"id": "leopard2a7"}]), "nobody pays for who is missing")
	var kept := battle.survivors("nato")
	check(kept.has({"id": "pzh2000", "rank": 2, "dealt": 900.0}) and kept.size() == 2, "the howitzer waits at home: %s" % [kept])
	_end(battle)


func test_vehicles_that_are_out_survive() -> void:
	var battle := _begin()
	var mission := _raid(battle)
	var tank := mission.raiders()[0]
	tank.rank = 2
	tank.dealt = 700.0
	_burn(battle)
	_leave(battle, 1)
	check(not battle.units.has(tank), "it has left the battle")
	check(battle.survivors("nato").has({"id": "leopard2a7", "rank": 2, "dealt": 700.0}), "with its rank")
	equal(battle.survivors("nato").size(), 4)
	equal(battle.survivors("russia").size(), battle.count("russia"), "the enemy has nobody out there")
	var from := tank.position
	for i in roundi((Battle.LEAVES + 1.0) / TICK):
		if not tank.is_queued_for_deletion():
			battle._tick_leaving(TICK)
	check(tank.position.distance_to(from) > 20.0, "it drives on for a while: %d m" % tank.position.distance_to(from))
	check(tank.is_queued_for_deletion() and battle._leaving.is_empty() and not battle.over, "and is gone then, while the battle goes on")
	_end(battle)


func test_the_news_tell_how_many_are_out() -> void:
	var battle := _begin()
	var news := _news(battle)
	_burn(battle)
	_leave(battle, 4)
	equal(news.slice(-4), ["Vehicles out: 1, needed: 2", "Vehicles out: 2, needed: 2", "Vehicles out: 3, needed: 2", "Vehicles out: 4, needed: 2"], "also when more leave than are needed")
	_end(battle)


func test_a_raid_goes_on_where_it_stopped() -> void:
	var battle := _begin()
	var mission := _raid(battle)
	mission.raiders()[0].seen_until.russia = battle.clock + 2.0
	_burn(battle, 1)
	mission.alarm = true
	mission.since = 33.0
	mission.noticed = 1.0
	mission.safe = [{"id": "leopard2a7", "rank": 1, "dealt": 400.0}]
	mission.strength = 1.3
	var saved: Dictionary = bytes_to_var(var_to_bytes(battle.mission.to_save()))
	equal(saved.kind, "raid")
	var again: RaidMission = Mission.from_save(battle, saved)
	equal([again.side, again.goal, again.way_out, again.left, again.strength], [mission.side, mission.goal, mission.way_out, mission.left, 1.3])
	equal([again.needed, again.alarm, again.since, again.noticed, again.safe], [2, true, 33.0, 1.0, mission.safe])
	equal(again.stores, mission.stores, "the stores that still stand")
	equal(Mission.news(saved), "Raid in progress. 1 of 3 fuel stores destroyed.")
	saved.needed = 3
	equal((Mission.from_save(battle, saved) as RaidMission).needed, 3)
	_end(battle)


func test_auto_sets_up_a_force_for_a_raid() -> void:
	for side: String in ["nato", "russia"]:
		for n in 6:
			var battle := make_battle_at("fulda")
			for i in battle.points.size():
				battle.points[i].id = battle.data.meta.objectives[i].id
			battle.sides[side].supply = Deployment.BUDGET
			battle.mission = RaidMission.at_place(battle, "fulda", side)
			battle.deployment.auto(side)
			var force := battle.units.filter(func(unit: Unit) -> bool: return unit.faction == side)
			check(force.size() >= 5, "%d vehicles" % force.size())
			check(force.all(func(unit: Unit) -> bool: return unit.def.role != "artillery" and not unit.fixed), "that are fast enough")
			check(battle.sides[side].supply >= UnitCatalog.SUPPORTS.drone.cost * 2 and battle.sides[side].supply < 700.0, "some supply is left for drones: %d" % battle.sides[side].supply)
			finish(battle)


func test_what_the_player_reads() -> void:
	var battle := _begin()
	var mission := _raid(battle)
	equal(mission.title(), "Raid behind enemy lines")
	equal(mission.task(), "Destroy the fuel stores at Flag 2")
	check(mission.briefing()[0].contains("Flag 2"), mission.briefing()[0])
	check(mission.wants(battle.points[2]) and not mission.wants(battle.points[0]), "the flag at the stores stands out")
	_burn(battle)
	check(not mission.wants(battle.points[2]), "it no longer matters")
	_leave(battle, 1)
	equal(mission.outcome("russia"), "3 of 3 fuel stores destroyed, vehicles that got out: 1")
	equal(Mission.about(MapFile.open("fulda"), "fulda", "nato"), "Mission: a raid on the fuel stores at Hill 361.")
	_end(battle)


func test_stores_leave_the_roads_free() -> void:
	for map: String in RaidMission.PLACES:
		for side: String in ["nato", "russia"]:
			var battle := make_battle_at(map)
			for i in battle.points.size():
				battle.points[i].id = battle.data.meta.objectives[i].id
			battle.mission = RaidMission.at_place(battle, map, side)
			equal(_raid(battle).stores.size(), RaidMission.STORES, "%s, %s" % [map, side])
			for store in _raid(battle).stores:
				var spots := [store.position]
				for corner in Deployment.outline(store.def, store.position, store.heading):
					spots.append(Vector3(corner.x, 0, corner.y))
				var bad := spots.filter(func(at: Vector3) -> bool: return battle.data.cost_at(at) <= RaidMission.PAVED or battle.data.building_at(at) != 0)
				check(bad.size() <= 1 and not store.position in bad, "%s, %s: no more than a corner of a store at %s is on a road or touches a house" % [map, side, store.position])
			finish(battle)
