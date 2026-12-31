extends BattleCase
## What places of the campaign give for as long as they are held.

const PATH := "user://test_rewards.cfg"


func _campaign(side := "nato", taken: Array = []) -> Campaign:
	DirAccess.remove_absolute(PATH)
	var campaign := Campaign.new(MapFile.open("campaign/germany").meta, side, PATH)
	for id: String in taken:
		campaign.conquer(id)
	return campaign


func test_every_kind_is_at_two_places_one_near_each_side() -> void:
	var places := _campaign().ids()
	var near_blue := _campaign("nato").targets()
	var near_red := _campaign("russia").targets()
	var found := {}
	for id: String in Rewards.PLACES:
		check(id in places, id + " is on the campaign map")
		var kind: String = Rewards.PLACES[id]
		found[kind] = found.get(kind, []) + [id]
		equal(Rewards.at(id), kind, id)
		check(Rewards.about(id, "nato") != "" and not Rewards.about(id, "nato").contains("%"), "it says what it gives: " + Rewards.about(id, "nato"))
	equal(found.keys().size(), Rewards.KINDS.size(), "kinds that are somewhere")
	for kind: String in found:
		equal(found[kind].size(), 2, "places with a " + kind)
		check(not (found[kind].all(func(id: String) -> bool: return id in near_blue) or found[kind].all(func(id: String) -> bool: return id in near_red)), "not both at one end of the country: " + kind)
	for near_: Array in [near_blue, near_red]:
		check(near_.filter(func(id: String) -> bool: return Rewards.at(id) != "").size() >= 3, "a choice for the first attack: %s" % [near_])
		check(near_.any(func(id: String) -> bool: return Rewards.at(id) == ""), "and a place without a reward")
	check(Rewards.about("cologne", "nato").contains("Leopard 2A7") and Rewards.about("cologne", "russia").contains("T-90M"), "each side has its own tank")
	equal([Rewards.at("fulda"), Rewards.about("fulda", "nato")], ["", ""], "a place without a reward")


func test_a_campaign_has_the_rewards_of_the_places_it_holds() -> void:
	equal(_campaign().rewards(), {}, "at the beginning")
	var campaign := _campaign("nato", ["cologne", "frankfurt", "leer", "hamburg", "wismar"])
	equal(campaign.rewards(), {"factory": 1, "airport": 1, "port": 2}, "with five places")
	campaign.threat = "wismar"
	campaign.settle("berlin", false, 0.0)
	equal(campaign.rewards(), {"factory": 1, "airport": 1, "port": 1}, "after Wismar has fallen")
	equal(Campaign.new(MapFile.open("campaign/germany").meta, "nato", PATH).rewards(), campaign.rewards(), "after starting the game again")


func test_ports_bring_supply() -> void:
	for ports: int in 3:
		var side := SideState.new("nato")
		side.supply = 1000.0
		side.accept({"port": ports} if ports else {})
		equal(side.supply, 1000.0 + Rewards.SUPPLY * ports, "%d ports" % ports)


func test_nothing_changes_without_rewards() -> void:
	var side := SideState.new("nato")
	side.accept({})
	for id: String in UnitCatalog.UNITS:
		equal(side.price(id), float(UnitCatalog.UNITS[id].cost), id)
	for id: String in UnitCatalog.SUPPORTS:
		equal(side.price(id), float(UnitCatalog.SUPPORTS[id].cost), id)


func test_factories_make_the_battle_tank_cheaper_and_nothing_else() -> void:
	for factories: int in [1, 2]:
		var side := SideState.new("nato")
		side.accept({"factory": factories})
		for id: String in UnitCatalog.UNITS:
			var def: Dictionary = UnitCatalog.UNITS[id]
			equal(side.price(id), def.cost - Rewards.CHEAPER * factories if id in ["leopard2a7", "t90m"] else float(def.cost), id)
		for id: String in UnitCatalog.SUPPORTS:
			equal(side.price(id), float(UnitCatalog.SUPPORTS[id].cost), id)


func test_the_lower_price_is_what_is_paid_and_given_back() -> void:
	var battle := make_battle()
	var side: SideState = battle.sides.nato
	side.accept({"factory": 1})
	var price := side.price("leopard2a7")
	check(price < UnitCatalog.UNITS.leopard2a7.cost, "it is cheaper: %d" % price)
	side.supply = price - 1.0
	equal(battle.deployment.refusal("leopard2a7"), "Not enough supply", "one short")
	side.supply = price
	equal(battle.deployment.refusal("leopard2a7"), "", "just enough")
	var tank := battle.deployment.place("leopard2a7", Vector3(-70, 0, 0))
	equal(side.supply, 0.0, "after buying it")
	check(battle.deployment.take_back(tank), "it is taken back")
	equal(side.supply, price, "for what it has cost")
	battle.deployment.place("leopard2a7", Vector3(-70, 0, 0))
	battle.start()
	equal(side.ledger.of("leopard2a7").paid, price, "the report says what was paid")
	finish(battle)


func test_the_lower_price_counts_during_the_battle() -> void:
	var battle := make_battle()
	var side: SideState = battle.sides.nato
	side.accept({"factory": 2})
	battle.start()
	var price := side.price("leopard2a7")
	check(price < UnitCatalog.UNITS.leopard2a7.cost, "it is cheaper: %d" % price)
	side.supply = price - 1.0
	check(not battle.can_deploy("leopard2a7"), "one short")
	side.supply = price + 5.0
	check(battle.deploy("leopard2a7") != null, "enough")
	equal([side.supply, side.ledger.of("leopard2a7").paid], [5.0, price], "supply left and paid")
	finish(battle)


func test_a_veteran_takes_the_place_of_a_tank_at_its_present_price() -> void:
	var old := [{"id": "leopard2a7", "rank": 2, "dealt": 900.0}]
	equal(Deployment.budget("nato", old, {"factory": 1}), Deployment.BUDGET - (UnitCatalog.UNITS.leopard2a7.cost - Rewards.CHEAPER), "with a factory")
	equal(Deployment.budget("nato", old), Deployment.BUDGET - UnitCatalog.UNITS.leopard2a7.cost, "without one")


func test_airports_give_free_air_strikes() -> void:
	var battle := make_battle_with_strikes()
	var side: SideState = battle.sides.nato
	side.accept({"airport": 2})
	side.supply = 0.0
	for id: String in UnitCatalog.SUPPORTS:
		equal(battle.supports.can_call("nato", id), id == "airstrike", id + " without any supply")
	for i in 2:
		equal(side.price("airstrike"), 0.0, "price of strike %d" % (i + 1))
		check(battle.supports.call_in("nato", "airstrike", Vector3(0, 0, 0)), "strike %d" % (i + 1))
		check(not battle.supports.can_call("nato", "airstrike"), "the next jet still has to get ready")
		side.cooldowns.clear()
	equal([side.supply, side.ledger.of("airstrike").paid, side.ledger.of("airstrike").used], [0.0, 0.0, 2], "supply, paid and used")
	check(not battle.supports.can_call("nato", "airstrike"), "the third one is not free")
	side.supply = 300.0
	equal(side.price("airstrike"), float(UnitCatalog.SUPPORTS.airstrike.cost), "it has the usual price")
	check(battle.supports.call_in("nato", "airstrike", Vector3(0, 0, 0)), "which can be paid")
	equal(side.supply, 300.0 - UnitCatalog.SUPPORTS.airstrike.cost, "supply after that")
	finish_strikes(battle)


func test_a_battle_keeps_the_rewards_it_began_with() -> void:
	var side := SideState.new("nato")
	side.accept({"factory": 1, "airport": 2, "port": 1})
	side.free_strikes = 1
	var stored: Dictionary = bytes_to_var(var_to_bytes(side.to_save()))
	var again := SideState.new("nato")
	again.from_save(stored)
	equal([again.rewards, again.free_strikes, again.supply], [side.rewards, 1, side.supply], "after resuming")
	equal(again.price("leopard2a7"), side.price("leopard2a7"), "price of a tank")
	stored.erase("rewards")
	stored.erase("free_strikes")
	var old := SideState.new("nato")
	old.from_save(stored)
	equal([old.rewards, old.free_strikes, old.price("leopard2a7")], [{}, 0, float(UnitCatalog.UNITS.leopard2a7.cost)], "a battle from before there were rewards")


func test_a_battle_remembers_the_veterans_that_it_cost() -> void:
	var battle := make_battle_with_strikes()
	for entry: Array in [["m1a2", 2, 800.0], ["bradley", 0, 90.0], ["t90m", 3, 2000.0], ["leopard2a7", 1, 300.0]]:
		var unit := battle.spawn(entry[0], Vector3(-40.0 + 25.0 * battle.units.size(), 0, 0))
		unit.rank = entry[1]
		unit.dealt = entry[2]
		unit.alive = entry[0] == "leopard2a7"
	battle.bury_the_dead()
	equal(battle.fallen("nato"), [{"id": "m1a2", "rank": 2, "dealt": 800.0}] as Array[Dictionary], "of the player")
	equal(battle.fallen("russia").size(), 1, "of the enemy")
	finish_strikes(battle)


func test_a_hospital_brings_the_best_lost_veteran_back() -> void:
	var lost := [{"id": "bradley", "rank": 1, "dealt": 300.0}, {"id": "m1a2", "rank": 3, "dealt": 2500.0}, {"id": "ah64", "rank": 2, "dealt": 900.0}]
	var left := [{"id": "leopard2a7", "rank": 2, "dealt": 1000.0}]
	var ids := func(from: Array) -> Array: return from.map(func(v: Dictionary) -> String: return v.id)
	var campaign := _campaign("nato", ["cologne"])
	equal(campaign.keep_veterans(left, lost), [] as Array[Dictionary], "nobody comes back without a hospital")
	equal(ids.call(campaign.veterans), ["leopard2a7"], "only who survived")
	campaign.conquer("tuebingen")
	equal(ids.call(campaign.keep_veterans(left, lost)), ["m1a2"], "back from the hospital")
	equal(ids.call(campaign.veterans), ["m1a2", "leopard2a7"], "the best come first")
	for id: String in ["fulda", "ummerstadt", "dresden"]:
		campaign.conquer(id)
	equal(ids.call(campaign.keep_veterans(left, lost)), ["m1a2", "ah64"], "two hospitals")
	equal(campaign.keep_veterans(left, []), [] as Array[Dictionary], "nobody was lost")


func test_who_comes_back_still_has_to_be_among_the_best() -> void:
	var campaign := _campaign("nato", ["tuebingen"])
	var left := []
	for i in Campaign.VETERANS:
		left.append({"id": "m1a2", "rank": 3, "dealt": 2000.0 + i})
	equal(campaign.keep_veterans(left, [{"id": "bradley", "rank": 1, "dealt": 300.0}]), [] as Array[Dictionary], "no room for a worse one")
	equal(campaign.veterans.size(), Campaign.VETERANS, "veterans")
	equal(campaign.keep_veterans(left, [{"id": "bradley", "rank": 0, "dealt": 300.0}, "x", {"id": "t90m", "rank": 3, "dealt": 9000.0}]), [] as Array[Dictionary], "no rank, no vehicle, not ours")


func test_the_enemy_prefers_places_with_a_reward() -> void:
	var hits := {}
	for i in 600:
		var campaign := _campaign("nato", ["cologne", "leer"])
		campaign.settle("friedrichstadt", false, 10.0)
		hits[campaign.threat] = hits.get(campaign.threat, 0) + 1
	equal(hits.get("cologne", 0) + hits.get("leer", 0), 600, "attacks")
	check(hits.cologne > 340 and hits.cologne < 460, "two out of three on the factory: %s" % hits)
