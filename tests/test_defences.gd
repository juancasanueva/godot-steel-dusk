extends BattleCase
## Defences in battle: guns that stay put and are hard to see, walls that protect, and traps that hold vehicles up.


func _place(battle: Battle, id: String, at: Vector3, heading := INF) -> Unit:
	var unit := battle.spawn(id, at, heading)
	unit.spotted = false  # Nothing to draw and nothing to hear.
	return unit


func test_pictures_show_the_colour_of_the_side() -> void:
	for role: String in UnitCatalog.DEFENCE_HINTS:
		var tones := {}
		for side: String in ["nato", "russia"]:
			var image := UiStyle.portrait("%s_%s" % [role, side]).get_image()
			image.decompress()
			var tone := Vector2.ZERO
			for y in image.get_height():
				for x in image.get_width():
					var c := image.get_pixel(x, y)
					tone += Vector2(float(c.a > 0.5 and c.b > c.r * 1.6 and c.b > 0.3), float(c.a > 0.5 and c.r > c.g * 2.2 and c.r > 0.3))
			tones[side] = tone
		check(tones.nato.x > tones.russia.x * 3.0 and tones.russia.y > tones.nato.y * 3.0, "%s: blue and red pixels %s" % [role, tones])


func test_guns_never_leave_their_place() -> void:
	var battle := make_battle()
	var gun := _place(battle, "gun_nato", Vector3(-60, 0, 0))
	gun.command_move(Vector3(0, 0, 0))
	check(gun.order == Unit.Order.HOLD and not gun.is_moving(), "no marching orders")
	var tank := _place(battle, "t90m", Vector3(60, 0, 0))
	check(gun.command_attack(tank) and gun.order == Unit.Order.ATTACK and not gun.is_moving(), "but it takes targets")
	finish(battle)


## Seconds until a target is destroyed by all weapons that reach it, with the first shot at once. INF when nothing gets through.
func _seconds_to_destroy(id: String, target: String, distance: float, side := "front") -> float:
	var health: float = UnitCatalog.UNITS[target].health
	var hits: Array[Vector2] = []
	for weapon: Dictionary in UnitCatalog.UNITS[id].weapons:
		var amount := Ballistics.damage(weapon.damage, Ballistics.penetration_at(weapon.penetration, distance, weapon.range), UnitCatalog.UNITS[target].armour[side])
		if amount > 0.0 and distance <= weapon.range:
			for i in 200:
				hits.append(Vector2(i * weapon.reload, amount))
	hits.sort()
	for hit in hits:
		health -= hit.y
		if health <= 0.0:
			return hit.x
	return INF


func test_an_anti_tank_gun_is_worth_its_price() -> void:
	for id: String in ["t90m", "bmp3", "brdm2"]:
		check(_seconds_to_destroy("gun_nato", id, 200.0) <= _seconds_to_destroy(id, "gun_nato", 200.0), "it stands its ground against a %s: %.0f s against %.0f s" % [id, _seconds_to_destroy("gun_nato", id, 200.0), _seconds_to_destroy(id, "gun_nato", 200.0)])
	check(_seconds_to_destroy("t14", "gun_nato", 200.0) < _seconds_to_destroy("gun_nato", "t14", 200.0), "a heavy tank costs twice as much and wins")
	check(_seconds_to_destroy("t90m", "gun_nato", 200.0, "side") < _seconds_to_destroy("gun_nato", "t90m", 200.0), "from the side a tank wins as well")


func test_a_nest_stops_light_vehicles_but_no_tanks() -> void:
	for id: String in ["bmp3", "brdm2"]:
		check(_seconds_to_destroy("nest_nato", id, 150.0) <= _seconds_to_destroy(id, "nest_nato", 150.0), "it stands its ground against a %s: %.0f s against %.0f s" % [id, _seconds_to_destroy("nest_nato", id, 150.0), _seconds_to_destroy(id, "nest_nato", 150.0)])
	for id: String in ["t90m", "t14"]:
		check(_seconds_to_destroy("nest_nato", id, 100.0) == INF and _seconds_to_destroy("nest_nato", id, 100.0, "side") == INF, "it cannot harm a %s" % id)
	check(UnitCatalog.UNITS.nest_nato.weapons[0].range < UnitCatalog.UNITS.bmp3.weapons[1].range, "missiles reach further")


func test_defences_are_no_vehicles() -> void:
	var battle := make_battle()
	var gun := _place(battle, "gun_nato", Vector3(-60, 0, 0))
	_place(battle, "traps_nato", Vector3(-50, 0, 0))
	_place(battle, "leopard2a7", Vector3(-70, 0, 0))
	equal(battle.count("nato"), 1, "vehicles")
	equal(battle.survivors("nato").size(), 1, "vehicles that can become veterans")
	var tickets: float = battle.sides.nato.tickets
	gun.suffer(5000.0, null)
	battle.bury_the_dead()
	equal(battle.sides.nato.tickets, tickets, "losing a gun costs no tickets")
	equal(battle.sides.russia.kills, 0, "and is no kill")
	finish(battle)


func test_a_gun_holds_no_point() -> void:
	var battle := make_battle()
	_place(battle, "gun_nato", battle.points[0].position)
	for i in 100:
		battle.points[0].advance(battle.crews(battle.points[0]), 0.5)
	equal(battle.points[0].owner, "", "with a gun alone")
	_place(battle, "fennek", battle.points[0].position)
	for i in 100:
		battle.points[0].advance(battle.crews(battle.points[0]), 0.5)
	equal(battle.points[0].owner, "nato", "with a vehicle")
	finish(battle)


func test_a_hidden_gun_is_seen_late_until_it_fires() -> void:
	var battle := make_battle()
	battle.clock = 10.0
	var scout := _place(battle, "bmp3", Vector3(80, 0, 0))
	var gun := _place(battle, "gun_nato", Vector3(-80, 0, 0))
	battle.look_around(scout)
	check(not battle.sees("russia", gun), "at 160 m")
	gun.revealed = true
	battle.look_around(scout)
	check(battle.sees("russia", gun), "after its first shot")
	gun.revealed = false
	gun.seen_until.russia = 0.0
	scout.position.x = 40.0
	battle.look_around(scout)
	check(battle.sees("russia", gun), "from close by")
	finish(battle)


func test_walls_are_no_targets_but_can_be_shot_at() -> void:
	var battle := make_battle()
	battle.clock = 10.0
	var tank := _place(battle, "t90m", Vector3(60, 0, 0))
	var traps := _place(battle, "traps_nato", Vector3(0, 0, 0))
	battle.look_around(tank)
	battle.clock = 1000.0
	check(battle.sees("russia", traps), "once seen, a wall stays on the map")
	equal(battle.pick_target(tank), null, "target of its own choice")
	check(tank.command_attack(traps), "on order")
	finish(battle)


func test_sandbags_protect_a_parked_vehicle_from_the_front() -> void:
	var battle := make_battle()
	var gun: Dictionary = UnitCatalog.UNITS.t90m.weapons[0]
	var hit := func(tank: Unit, travel: Vector3) -> float:
		tank.health = tank.max_health
		battle.strike(tank, gun, null, "russia", travel, tank.position, 10.0)
		return tank.max_health - tank.health
	var tank := _place(battle, "bradley", Vector3(-60, 0, 0), -PI / 2)
	var bare: float = hit.call(tank, Vector3.LEFT)
	var behind: float = hit.call(tank, Vector3.RIGHT)
	_place(battle, "sandbags_nato", Vector3(-51, 0, 0), -PI / 2)
	near(hit.call(tank, Vector3.LEFT), bare * UnitCatalog.UNITS.sandbags_nato.cover, 0.5, "damage from the front")
	near(hit.call(tank, Vector3(-1, 0, 0.3).normalized()), bare * UnitCatalog.UNITS.sandbags_nato.cover, 0.5, "damage a little from the side")
	near(hit.call(tank, Vector3.RIGHT), behind, 0.5, "damage from behind")
	tank.speed = 8.0
	near(hit.call(tank, Vector3.LEFT), bare, 0.5, "damage while driving")
	finish(battle)


func test_tank_traps_make_way_but_only_slowly() -> void:
	var battle := make_battle()
	battle.preparing = true
	var traps := _place(battle, "traps_nato", Vector3(0, 0, 0), -PI / 2)
	var before := battle.data.costs.duplicate()
	battle.start()
	equal(battle.data.cost_at(Vector3.ZERO), Navigator.TRAPS, "ground between the traps")
	check(not battle.navigator.find_path(Vector3(-60, 0, 0), Vector3(60, 0, 0)).is_empty(), "there is always a way")
	var tank := _place(battle, "leopard2a7", Vector3(2, 0, 0), PI / 2)
	battle.tick_walls(1.0)
	equal(traps.health, traps.max_health, "a parked tank breaks nothing")
	tank.speed = 1.5
	var seconds := 0
	while traps.alive and seconds < 60:
		battle.tick_walls(1.0)
		seconds += 1
	check(seconds >= 3 and seconds <= 8, "seconds to break through: %d" % seconds)
	battle.bury_the_dead()
	check(not battle.units.has(traps), "the traps are gone")
	check(battle.data.costs == before, "and the ground is free again")
	finish(battle)


func test_only_the_enemy_flattens_sandbags() -> void:
	var battle := make_battle()
	var bags := _place(battle, "sandbags_nato", Vector3(0, 0, 0), -PI / 2)
	_place(battle, "leopard2a7", Vector3(2, 0, 0), PI / 2).speed = 5.0
	battle.tick_walls(0.1)
	check(bags.alive, "our own tank drives over them")
	_place(battle, "t90m", Vector3(2, 0, 0), PI / 2).speed = 5.0
	battle.tick_walls(0.1)
	check(not bags.alive, "that of the enemy crushes them")
	finish(battle)


func test_defences_that_overlap_give_the_ground_back_in_any_order() -> void:
	var battle := make_battle()
	var before := battle.data.costs.duplicate()
	var size := Vector2(12, 5)
	battle.navigator.cover(Vector3.ZERO, 0.3, size, Navigator.TRAPS)
	battle.navigator.cover(Vector3(4, 0, 0), 1.2, size, Navigator.POSITION)
	check(battle.data.costs != before, "covered")
	battle.navigator.uncover(Vector3.ZERO, 0.3, size, Navigator.TRAPS)
	battle.navigator.uncover(Vector3(4, 0, 0), 1.2, size, Navigator.POSITION)
	check(battle.data.costs == before, "the ground is as before")
	finish(battle)
