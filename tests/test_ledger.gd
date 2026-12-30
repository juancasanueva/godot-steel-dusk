extends BattleCase
## What each side pays for in a battle, what it loses, and what everything does for its price.


## Nothing to draw and nothing to hear.
func _quiet(battle: Battle, id: String, at: Vector3, heading := INF) -> Unit:
	var unit := battle.spawn(id, at, heading)
	unit.spotted = false
	return unit


func _ledger(battle: Battle, side: String) -> Ledger:
	return battle.sides[side].ledger


## Hits a vehicle with the first weapon of another one and returns the damage.
func _hit(battle: Battle, shooter: Unit, unit: Unit, travel := Vector3.RIGHT) -> float:
	var before := unit.health
	battle.strike(unit, shooter.def.weapons[0], shooter, shooter.faction, travel, unit.position, 10.0)
	return before - unit.health


func test_the_force_is_paid_when_the_battle_starts() -> void:
	var battle := make_battle()
	battle.sides.nato.supply = 2000.0
	var gun := battle.deployment.place("gun_nato", Vector3(-60, 0, 0))
	battle.deployment.place("leopard2a7", Vector3(-60, 0, -40))
	battle.deployment.place("leopard2a7", Vector3(-60, 0, -60))
	var veteran := battle.spawn("m1a2", Vector3(-80, 0, 20))
	veteran.rank = 2
	check(battle.deployment.take_back(gun), "the gun goes back")
	equal(_ledger(battle, "nato").total("used"), 0, "nothing counts before the battle")
	battle.start()
	equal(_ledger(battle, "nato").of("gun_nato").used, 0, "guns, taken back before the start")
	equal(_ledger(battle, "nato").of("leopard2a7").used, 2, "tanks")
	equal(_ledger(battle, "nato").of("leopard2a7").paid, 560.0, "supply for the tanks")
	equal(_ledger(battle, "nato").of("m1a2").used, 1, "veterans")
	equal(_ledger(battle, "nato").of("m1a2").paid, 0.0, "supply for the veterans")
	equal(_ledger(battle, "nato").total("paid"), 560.0, "supply in all")
	finish(battle)


func test_everything_bought_during_the_battle_counts() -> void:
	var battle := make_battle()
	battle.start()
	battle.sides.nato.supply = 2000.0
	battle.points[0].from_save({"owner": "nato", "taking": "nato", "progress": 1.0})
	var before: float = battle.sides.nato.supply
	check(battle.deploy("fennek") != null, "a scout")
	check(battle.deployment.place("gun_nato", battle.points[0].position, INF, battle.points[0]) != null, "a gun at a flag")
	equal(_ledger(battle, "nato").of("fennek").used, 1, "scouts")
	equal(_ledger(battle, "nato").of("gun_nato").used, 1, "guns")
	equal(_ledger(battle, "nato").total("paid"), before - battle.sides.nato.supply, "all supply that is gone")
	finish(battle)


func test_damage_counts_at_the_price_of_what_it_hits() -> void:
	var battle := make_battle()
	var tank := _quiet(battle, "leopard2a7", Vector3(-60, 0, 0))
	var enemy := _quiet(battle, "bmp3", Vector3(60, 0, 0))
	var damage := _hit(battle, tank, enemy)
	check(damage > 0.0 and enemy.alive, "a hit")
	near(_ledger(battle, "nato").of("leopard2a7").dealt, damage / enemy.max_health * enemy.def.cost, 0.01, "after one hit")
	while enemy.alive:
		_hit(battle, tank, enemy)
	near(_ledger(battle, "nato").of("leopard2a7").dealt, enemy.def.cost, 0.01, "a destroyed vehicle is worth its price")
	battle.bury_the_dead()
	equal(_ledger(battle, "russia").of("bmp3").lost, 1, "losses of the enemy")
	equal(_ledger(battle, "nato").total("lost"), 0, "own losses")
	finish(battle)


func test_hits_on_the_own_side_earn_nothing() -> void:
	var battle := make_battle()
	var tank := _quiet(battle, "leopard2a7", Vector3(-60, 0, 0))
	check(_hit(battle, tank, _quiet(battle, "bradley", Vector3(-40, 0, 0))) > 0.0, "a hit")
	equal(_ledger(battle, "nato").total("dealt"), 0.0, "damage")
	finish(battle)


func test_lost_defences_count() -> void:
	var battle := make_battle()
	for id: String in ["gun_nato", "sandbags_nato"]:
		_quiet(battle, id, Vector3(-60, 0, 0)).suffer(5000.0, null)
		battle.bury_the_dead()
		equal(_ledger(battle, "nato").of(id).lost, 1, id)
	equal(battle.sides.nato.losses, 0, "vehicles lost")
	finish(battle)


func test_sandbags_count_what_they_keep_off() -> void:
	var battle := make_battle()
	var enemy := _quiet(battle, "t90m", Vector3(60, 0, 0))
	var parked := _quiet(battle, "bradley", Vector3(-60, 0, 0), -PI / 2)
	_quiet(battle, "sandbags_nato", Vector3(-51, 0, 0), -PI / 2)
	var damage := _hit(battle, enemy, parked, Vector3.LEFT)
	var bare: float = damage / UnitCatalog.UNITS.sandbags_nato.cover
	near(_ledger(battle, "nato").of("sandbags_nato").dealt, (bare - damage) / parked.max_health * parked.def.cost, 0.01, "kept off")
	near(_ledger(battle, "russia").of("t90m").dealt, damage / parked.max_health * parked.def.cost, 0.01, "what got through")
	finish(battle)


func test_strikes_count_like_vehicles() -> void:
	var battle := make_battle()
	battle.bases.nato = Vector3(-900, 0, 0)  # Out of sight, so there is nothing to draw.
	battle.supports = Supports.new()
	battle.supports.battle = battle
	battle.world.props = PropField.new()
	battle.world.add_child(battle.world.props)
	var enemy := _quiet(battle, "bmp3", Vector3(60, 0, 0))
	battle.burst(enemy.position, Supports.SHELL, null, "nato")
	var damage := enemy.max_health - enemy.health
	check(damage > 0.0, "a hit")
	near(_ledger(battle, "nato").of("barrage").dealt, damage / enemy.max_health * enemy.def.cost, 0.01, "a barrage")
	battle.burst(enemy.position, Supports.SHELL, null, "russia")
	check(enemy.max_health - enemy.health > damage, "shells of its own side hit as well")
	equal(_ledger(battle, "russia").total("dealt"), 0.0, "but earn nothing")
	enemy.health = enemy.max_health
	enemy.alive = true
	battle.burst(enemy.position, Supports.BOMB, null, "nato")
	check(_ledger(battle, "nato").of("airstrike").dealt > 0.0, "an air strike")
	battle.supports.free()
	finish(battle)


func test_shooting_down_a_jet_saves_the_price_of_the_strike() -> void:
	var battle := make_battle()
	battle.supports = Supports.new()
	battle.supports.battle = battle
	var sam := _quiet(battle, "iris_t", Vector3(-60, 0, 0))
	for kind: String in ["jet", "drone"]:
		var flyer := Flyer.new()
		flyer.kind = kind
		flyer.side = "russia"
		flyer.health = Supports.HEALTH[kind]
		var before: float = _ledger(battle, "nato").of("iris_t").dealt
		battle.supports.shot_at(flyer, flyer.health * 0.5, sam)
		check(flyer.alive, "still flying")
		battle.supports.shot_at(flyer, 5000.0, sam)
		check(not flyer.alive, "shot down")
		near(_ledger(battle, "nato").of("iris_t").dealt - before, UnitCatalog.SUPPORTS["airstrike" if kind == "jet" else "drone"].cost, 0.01, "worth of a " + kind)
	battle.supports.free()
	finish(battle)


func test_the_ledger_is_stored_with_the_battle() -> void:
	var side := SideState.new("nato")
	side.ledger.buy("gun_nato", 140.0)
	side.ledger.deal("gun_nato", 75.5)
	side.ledger.lose("gun_nato")
	var saved := side.to_save()
	side.ledger.buy("gun_nato", 140.0)
	var again := SideState.new("nato")
	again.from_save(saved)
	equal(again.ledger.of("gun_nato"), {"used": 1, "paid": 140.0, "lost": 1, "dealt": 75.5}, "a gun")
	saved.erase("ledger")
	again.from_save(saved)
	equal(again.ledger.total("used"), 0, "a battle from an older version has none")


func test_an_older_battle_counts_what_is_there() -> void:
	var battle := make_battle()
	_quiet(battle, "leopard2a7", Vector3(-60, 0, 0)).rank = 1
	_quiet(battle, "gun_russia", Vector3(60, 0, 0))
	battle.take_stock()
	equal(_ledger(battle, "nato").of("leopard2a7"), {"used": 1, "paid": 280.0, "lost": 0, "dealt": 0.0}, "a tank")
	equal(_ledger(battle, "russia").of("gun_russia").paid, 140.0, "a gun of the enemy")
	finish(battle)
