extends BattleCase
## The missile strike: late, huge and impossible to stop.

const TARGET := Vector3(-20, 0, 0)


## Lets time pass for the strikes alone and returns the seconds until none is left.
func _land(battle: Battle, most := 30.0) -> float:
	var time := 0.0
	while not battle.supports.flyers.is_empty() and time < most:
		battle.supports.tick(0.05)
		time += 0.05
	return time


func test_it_is_the_dearest_strike_and_the_longest_wait() -> void:
	var missile: Dictionary = UnitCatalog.SUPPORTS.missile
	for id: String in UnitCatalog.SUPPORTS:
		if id != "missile":
			check(missile.cost > UnitCatalog.SUPPORTS[id].cost, "dearer than %s" % id)
			check(missile.cooldown > UnitCatalog.SUPPORTS[id].cooldown, "a longer wait than %s" % id)


func test_it_flies_for_a_while_and_hits_once() -> void:
	var battle := make_battle_with_strikes()
	var gun := battle.spawn("gun_russia", TARGET)
	var parked := battle.spawn("t90m", TARGET + Vector3(9, 0, 0))
	var spared := battle.spawn("bmp3", TARGET + Vector3(0, 0, UnitCatalog.SUPPORTS.missile.radius + 6.0))
	check(battle.supports.call_in("nato", "missile", TARGET), "it can be called")
	equal(battle.sides.nato.supply, 2000.0 - UnitCatalog.SUPPORTS.missile.cost, "supply left")
	check(not battle.supports.can_call("nato", "missile"), "the next one takes a while")
	equal(battle.supports.flyers.size(), 1, "missiles in the air")
	for i in int((Supports.MISSILE_TIME - 0.5) / 0.05):
		battle.supports.tick(0.05)
	equal(gun.health, gun.max_health, "health of the gun shortly before")
	near(_land(battle), 0.5, 0.11, "seconds to go")
	check(not gun.alive, "the gun is gone")
	check(not parked.alive, "the tank beside it is gone")
	equal(spared.health, spared.max_health, "health of a vehicle outside the ring")
	near(battle.sides.nato.ledger.of("missile").dealt, float(gun.def.cost + parked.def.cost), 0.01, "worth of the damage")
	finish_strikes(battle)


func test_it_comes_down_where_it_was_called_and_starts_at_home() -> void:
	var battle := make_battle_with_strikes()
	battle.supports.call_in("nato", "missile", TARGET)
	var flyer := battle.supports.flyers[0]
	check(flyer.view.position.distance_to(battle.bases.nato) < 40.0, "it starts at its headquarters, not at %s" % flyer.view.position)
	var highest := 0.0
	var last := flyer.view.position
	while not battle.supports.flyers.is_empty():
		last = flyer.view.position
		highest = maxf(highest, last.y)
		battle.supports.tick(0.02)
	check(highest > 200.0, "it climbs high above the battle, not just to %.0f" % highest)
	check(last.distance_to(TARGET) < 15.0, "it ends at the target, not %.0f m away" % last.distance_to(TARGET))
	finish_strikes(battle)


func test_air_defence_cannot_stop_it() -> void:
	var battle := make_battle_with_strikes()
	battle.supports.call_in("nato", "missile", TARGET)
	for i in 40:
		battle.supports.tick(0.05)
		check(battle.supports.nearest_flyer("nato", TARGET, 5000.0) == null, "nothing to aim at")
	battle.supports.call_in("nato", "drone", TARGET)
	equal(battle.supports.nearest_flyer("nato", TARGET, 5000.0).kind, "drone", "a drone beside it can still be shot down")
	finish_strikes(battle)


func test_every_vehicle_can_drive_out_of_the_ring_in_time() -> void:
	const LATE := 3.0  ## Seconds to notice the warning, to give the order and to get going.
	for id: String in UnitCatalog.UNITS:
		var def: Dictionary = UnitCatalog.UNITS[id]
		if not def.get("fixed", false):
			check(def.speed * (Supports.MISSILE_TIME - LATE) >= UnitCatalog.SUPPORTS.missile.radius, "%s gets out in time" % id)


func test_it_spares_the_enemy_headquarters() -> void:
	var battle := make_battle_with_strikes()
	check(not battle.supports.call_in("nato", "missile", battle.bases.russia + Vector3(-90, 0, 0)), "too close")
	equal(battle.sides.nato.supply, 2000.0, "and it costs nothing")
	finish_strikes(battle)


func test_the_enemy_is_warned() -> void:
	var battle := make_battle_with_strikes()
	var heard := []
	battle.notice.connect(func(text: String, side: String) -> void: heard.append([text, side]))
	battle.supports.call_in("russia", "missile", Vector3(80, 0, 0))
	equal(heard, [["Enemy missile incoming", "russia"]], "warnings")
	equal(battle.supports.missiles(), [Vector3(80, 0, 0)], "places to get away from")
	_land(battle)
	equal(battle.supports.missiles(), [], "places afterwards")
	finish_strikes(battle)


func test_a_missile_in_the_air_is_stored_with_the_battle() -> void:
	var battle := make_battle_with_strikes()
	battle.supports.call_in("nato", "missile", TARGET)
	for i in 60:
		battle.supports.tick(0.05)
	var saved: Dictionary = bytes_to_var(var_to_bytes(battle.supports.to_save()))
	var at := battle.supports.flyers[0].view.position
	var left := _land(battle)
	var gun := battle.spawn("gun_russia", TARGET)
	battle.supports.from_save(saved)
	check(battle.supports.flyers[0].view.position.distance_to(at) < 0.01, "it goes on where it was")
	equal(battle.supports.missiles(), [TARGET], "with its ring")
	near(_land(battle), left, 0.06, "and takes as long")
	check(not gun.alive, "it still hits")
	finish_strikes(battle)


func test_it_brings_houses_down() -> void:
	var data := MapData.from_file(MapFile.open("leer"))
	var houses := range(1, data.building_count()).filter(func(id: int) -> bool:
		return BuildingDamage.full_health(data.building_value(id, MapData.Building.AREA), data.building_value(id, MapData.Building.TOP)) < 500.0)
	var tally := {"missile": 0, "bomb": 0}
	var battle := make_battle_at("leer")
	battle.fx = Fx.new()
	battle.fx.data = data
	(Engine.get_main_loop() as SceneTree).root.add_child(battle.fx)
	battle.fx._ready()
	battle.sound = AudioBank.new()
	for strike: Array in [["missile", Supports.WARHEAD], ["bomb", Supports.BOMB]]:
		for i in 20:
			battle.world.damage = BuildingDamage.new(battle.data)
			var id: int = houses[i * houses.size() / 20]
			var beside := Vector3(data.building_value(id, MapData.Building.X), 0, data.building_value(id, MapData.Building.Z) + 13.0)
			battle._shake_buildings(beside, strike[1].damage * 0.45, strike[1].splash)
			tally[strike[0]] += battle.world.damage.collapsed.size()
	check(tally.missile >= 20, "houses that 20 missiles bring down: %d" % tally.missile)
	check(tally.missile > tally.bomb * 2, "far more than bombs do: %d" % tally.bomb)
	battle.fx.free()
	battle.sound.free()
	finish(battle)


func test_it_hits_the_houses_on_every_side() -> void:
	var battle := make_battle()
	var ids := battle.data.building_ids
	battle.data.buildings = PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 8, 6, 81])
	var cell := battle.data.nav_cell
	for n in 12:
		var way := Vector3(cos(TAU * n / 12.0), 0, sin(TAU * n / 12.0))
		for away: float in [10.0, 18.0, 26.0]:
			ids.fill(0)
			for x in range(-1, 2):
				for z in range(-1, 2):
					var at := battle.data.cell_of(TARGET + way * away + Vector3(x, 0, z) * cell)
					ids.encode_u16((at.y * battle.data.nav_size + at.x) * 2, 1)
			battle.data.building_ids = ids
			battle.world.damage = BuildingDamage.new(battle.data)
			battle._shake_buildings(TARGET, 100.0, Supports.WARHEAD.splash)
			check(battle.world.damage.health_of(1) < battle.world.damage._full(1), "a house %.0f m away at %d degrees is hit" % [away, n * 30])
	finish(battle)


func test_the_ring_shows_how_far_it_reaches() -> void:
	equal(UnitCatalog.SUPPORTS.missile.radius, Supports.WARHEAD.splash, "radius of the ring")


func test_battles_saved_before_there_were_missiles_go_on() -> void:
	var battle := make_battle_with_strikes()
	battle.supports.call_in("nato", "barrage", TARGET)
	var saved := battle.supports.to_save()
	saved.zones[0].erase("closing")
	battle.supports.from_save(saved)
	battle.supports.tick(0.05)
	equal(battle.supports._zones.size(), 2, "rings, the old one and the loaded one")
	finish_strikes(battle)


func test_everybody_sees_it_land_but_not_every_bomb() -> void:
	var battle := make_battle_with_strikes()
	battle.bases.nato = Vector3(-400, 0, 0)
	check(not battle._visible_spot(TARGET), "nobody of the player's side sees the spot")
	battle.burst(TARGET, Supports.BOMB, null, "russia")
	equal(battle.fx._smoulders.size(), 0, "smoke of a bomb that nobody sees")
	battle.burst(TARGET, Supports.WARHEAD, null, "russia")
	equal(battle.fx._smoulders.size(), 1, "smoke of a missile that nobody sees")
	finish_strikes(battle)


func test_explosions_in_the_open_leave_the_houses_alone() -> void:
	var battle := make_battle_with_strikes()
	for weapon: Dictionary in [Supports.BOMB, Supports.WARHEAD]:
		battle.burst(TARGET, weapon, null, "nato")
	check(battle.world.damage.collapsed.is_empty(), "no house falls")
	check(battle.world.damage._health.is_empty(), "no house is hit")
	finish_strikes(battle)
