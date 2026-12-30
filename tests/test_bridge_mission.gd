extends BattleCase
## The rules of the bridge that has to be held until help arrives.


func _begin(side := "nato") -> Battle:
	var battle := make_battle()
	for i in 3:
		battle.points[i].id = "ABC"[i]
		battle.points[i].title = "Bridge" if i == 1 else "Flag"
	battle.mission = BridgeMission.new(battle, side, "B")
	battle.hold_up_to(battle.mission.goal, side)
	return battle


## Lets time pass, with the bridge in the hands of `holder`.
func _pass(battle: Battle, seconds: float, holder: String) -> void:
	battle.mission.goal.from_save({"owner": holder, "taking": holder, "progress": 1.0 if holder else 0.0})
	for i in roundi(seconds * 10.0):
		if battle.over:
			return
		battle.mission.tick(0.1)


func test_two_places_have_a_bridge_to_hold() -> void:
	for id: String in ["dresden", "friedrichstadt"]:
		equal(Mission.at(id), "bridge")
		var goal: String = BridgeMission.PLACES[id].point
		var points: Array = MapFile.open(id).meta.objectives.filter(func(entry: Dictionary) -> bool: return entry.id == goal)
		check(points.size() == 1 and points[0].name.to_lower().contains("brücke"), "%s has a bridge: %s" % [id, points])
	equal(Mission.at("berlin"), "", "other places have none")


func test_the_spearhead_holds_the_bridge_and_what_lies_before_it() -> void:
	for side: String in ["nato", "russia"]:
		var battle := _begin(side)
		var near := 0 if side == "nato" else 2
		equal(battle.points.map(func(point: CapturePoint) -> bool: return point.belongs_to(side)), [near == 0, true, near == 2], side)
		equal(battle.points[2 - near].owner, "", "the rest is nobody's")
		check(battle.deployment.owns(side, battle.points[1].position), "it can set up at the bridge")
		check(not battle.deployment.owns(UnitCatalog.opponent(side), battle.points[1].position), "the enemy cannot")
		finish(battle)


func test_help_arrives_when_the_time_is_up() -> void:
	var battle := _begin()
	var winners := []
	battle.ended.connect(func(winner: String) -> void: winners.append(winner))
	_pass(battle, BridgeMission.TIME - 1.0, "nato")
	check(not battle.over and is_equal_approx(snappedf(battle.mission.left, 0.1), 1.0), "one second is left: %.2f" % battle.mission.left)
	_pass(battle, 2.0, "nato")
	equal(winners, ["nato"])
	finish(battle)


func test_the_enemy_has_to_keep_the_bridge_for_a_while() -> void:
	var battle := _begin()
	var winners := []
	battle.ended.connect(func(winner: String) -> void: winners.append(winner))
	_pass(battle, BridgeMission.GRACE - 1.0, "russia")
	check(not battle.over and battle.mission.grace < 1.5, "there is still a second")
	_pass(battle, 5.0, "")
	check(not battle.over and battle.mission.grace < 1.5, "a bridge without a flag wins nothing for anybody")
	_pass(battle, 1.0, "nato")
	equal(battle.mission.grace, BridgeMission.GRACE, "taking it back starts anew")
	_pass(battle, BridgeMission.GRACE + 1.0, "russia")
	equal(winners, ["russia"])
	finish(battle)


func test_a_lost_bridge_can_be_taken_back_after_the_time_is_up() -> void:
	var battle := _begin()
	_pass(battle, BridgeMission.TIME - 1.0, "nato")
	_pass(battle, 10.0, "russia")
	check(not battle.over and battle.mission.left == 0.0, "help cannot cross")
	_pass(battle, 30.0, "")
	check(not battle.over, "nor while the flag is down")
	var winners := []
	battle.ended.connect(func(winner: String) -> void: winners.append(winner))
	_pass(battle, 0.2, "nato")
	equal(winners, ["nato"])
	finish(battle)


func test_tickets_do_not_decide_a_mission() -> void:
	var battle := _begin()
	battle.start()
	battle.sides.nato.tickets = 0.0
	battle._tick_points(0.1)
	check(not battle.over, "the bridge counts")
	near(battle.sides.nato.supply, battle.sides.nato.income(2) * 0.1, 0.01, "flags still bring supply")
	near(battle.mission.left, BridgeMission.TIME - 0.1, 0.001, "the battle drives the countdown")
	finish(battle)
	var other := make_battle()
	other.start()
	other.sides.nato.tickets = 0.0
	other._tick_points(0.1)
	check(other.over, "tickets still decide an ordinary battle")
	finish(other)


func test_waves_bring_supply_to_the_enemy() -> void:
	var battle := _begin()
	var news := []
	battle.notice.connect(func(text: String, side: String) -> void: news.append([text, side]))
	var before: float = battle.sides.russia.supply
	_pass(battle, BridgeMission.WAVES[0].time - 1.0, "nato")
	equal(battle.sides.russia.supply, before)
	_pass(battle, 2.0, "nato")
	equal(battle.sides.russia.supply, before + BridgeMission.WAVES[0].supply)
	equal(news.size(), 1, "the player hears about it: %s" % [news])
	equal(news[0][1], "russia")
	_pass(battle, BridgeMission.TIME - BridgeMission.WAVES[0].time - 2.0, "nato")
	var all: float = BridgeMission.WAVES.reduce(func(sum: float, wave: Dictionary) -> float: return sum + wave.supply, 0.0)
	equal(battle.sides.russia.supply, before + all, "every wave comes once")
	equal(news.filter(func(entry: Array) -> bool: return entry[1] == "nato").size(), 1, "and help is announced once")
	finish(battle)


func test_a_mission_goes_on_where_it_stopped() -> void:
	var battle := _begin()
	_pass(battle, BridgeMission.WAVES[0].time + 1.0, "nato")
	_pass(battle, 10.0, "russia")
	var saved: Dictionary = battle.mission.to_save()
	var other := make_battle()
	for i in 3:
		other.points[i].id = "ABC"[i]
	saved.erase("kind")  # Battles that were saved when there were no other missions.
	other.mission = Mission.from_save(other, bytes_to_var(var_to_bytes(saved)))
	equal(other.mission.goal, other.points[1])
	equal(other.mission.side, "nato")
	near(other.mission.left, battle.mission.left, 0.001)
	near(other.mission.grace, battle.mission.grace, 0.001)
	var before: float = other.sides.russia.supply
	_pass(other, 5.0, "nato")
	equal(other.sides.russia.supply, before, "a wave does not come twice")
	finish(battle)
	finish(other)


func test_jets_clear_the_far_side_just_before_help_arrives() -> void:
	var battle := make_battle_with_strikes()
	battle.points[1].id = "B"
	battle.mission = BridgeMission.new(battle, "nato", "B")
	var supply: float = battle.sides.nato.supply
	battle.spawn("t90m", battle.points[1].position + Vector3(70, 0, 0))
	battle.spawn("t90m", Vector3(400, 0, 0))
	_pass(battle, BridgeMission.TIME - BridgeMission.JETS_AT - 1.0, "nato")
	equal(battle.supports.flyers.size(), 0)
	_pass(battle, 2.0, "nato")
	equal(battle.supports.flyers.filter(func(flyer: Flyer) -> bool: return flyer.kind == "jet" and flyer.side == "nato").size(), 1, "one for the enemy at the bridge, none for the one far away")
	equal(battle.sides.nato.supply, supply, "for free")
	check(battle.sides.nato.cooldowns.is_empty(), "and the own air strike stays ready")
	finish_strikes(battle)


func test_both_sides_go_for_the_bridge() -> void:
	seed(4)
	for level in 3:
		for side: String in ["nato", "russia"]:
			var battle := make_battle_at("dresden")
			battle.points[2].id = "C"
			battle.mission = BridgeMission.new(battle, "nato", "C")
			battle.hold_up_to(battle.mission.goal, "nato")
			battle.start()
			var crowd: Array[Unit] = []
			for slot in battle.navigator.formation(battle.bases[side], 8, 13.0):
				crowd.append(battle.spawn("m1a2" if side == "nato" else "t90m", slot))
			var commander := Commander.new(battle, side, level)
			commander._command()
			var there := commander._missions.values().count(2)
			check(there >= 3 and there <= 6, "%s on level %d sends %d of 8 to the bridge" % [side, level, there])
			battle.points[2].from_save({"owner": side, "taking": side, "progress": 1.0})
			for unit in crowd:
				unit.stand(battle.navigator.formation(battle.points[2].position, 8, 9.0)[crowd.find(unit)], 0.0)
				commander._missions[unit.get_instance_id()] = 2
				unit.command_stop()
			commander._command()
			check(commander._missions.values().count(2) >= 3, "and some stay there once it is taken: %s" % [commander._missions.values()])
			finish(battle)


func test_auto_sets_up_around_the_bridge() -> void:
	seed(2)
	for id: String in ["dresden", "friedrichstadt"]:
		for side: String in ["nato", "russia"]:
			var battle := make_battle_at(id)
			battle.sides[side].supply = Deployment.BUDGET
			battle.points[2].id = "C"
			battle.mission = BridgeMission.new(battle, side, "C")
			battle.hold_up_to(battle.mission.goal, side)
			battle.deployment.auto(side)
			var bridge := battle.points[2].position
			var works := battle.units.filter(func(unit: Unit) -> bool: return unit.fixed)
			var force := battle.units.filter(func(unit: Unit) -> bool: return not unit.fixed)
			check(works.size() >= 4 and force.size() >= 3, "%s in %s has %d vehicles and %d defences" % [side, id, force.size(), works.size()])
			check(works.all(func(unit: Unit) -> bool: return unit.position.distance_to(bridge) < 110.0), "all defences are at the bridge")
			check(force.all(func(unit: Unit) -> bool: return unit.position.distance_to(bridge) < 190.0), "and so are the vehicles: %s" % [force.map(func(unit: Unit) -> int: return int(unit.position.distance_to(bridge)))])
			finish(battle)
