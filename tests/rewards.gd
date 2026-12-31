extends "res://tests/war.gd"
## Plays with the rewards of the campaign the way a player meets them: on the map, while setting up, in the battle and when a place falls.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/rewards.tscn


func _play() -> void:
	var land: Dictionary = main.board.file.meta
	_expect(land.places.all(func(place: Dictionary) -> bool: return _tells(place.id)), "every card tells what its place gives")
	var nameless := _markers()._order.filter(func(entry: Dictionary) -> bool: return entry.shift == Vector2.INF).map(func(entry: Dictionary) -> String: return entry.name)
	_expect(nameless.is_empty(), "every name has room on the map: %s" % [nameless])
	for id: String in ["cologne", "frankfurt", "leer", "hamburg"]:
		main.campaign.conquer(id)
	await _reopen()
	_pick("hamburg")
	_expect(_shows("In your hands.") and _shows(Rewards.about("hamburg", "nato")), "also when it is held already")
	_expect(_markers()._order.filter(func(entry: Dictionary) -> bool: return entry.reward != "").size() == Rewards.PLACES.size(), "the map marks them")
	await _check_height()
	_press("Skirmish")
	await get_tree().create_timer(0.3).timeout
	_pick("hamburg")
	_expect(not _shows(Rewards.about("hamburg", "nato")) and _markers()._order.all(func(entry: Dictionary) -> bool: return entry.reward == ""), "a skirmish knows no rewards")
	_press("Fight")
	await _battle("Hamburg")
	_expect(_mine().supply == Deployment.BUDGET and _mine().rewards.is_empty() and _signs().is_empty(), "and none are there")
	main._pause()
	_press("Campaign map")
	await _menu()
	main._forget_battle()
	_press("Campaign")

	_pick("boerde")
	_press("Attack")
	await _battle("Magdeburg Börde")
	_expect(_mine().supply == Deployment.BUDGET + Rewards.SUPPLY, "the port brings supply")
	_expect(main.battle.sides.russia.supply == Deployment.BUDGET and main.battle.sides.russia.rewards.is_empty(), "the enemy has nothing of the kind")
	_expect(_signs() == ["+%d" % Rewards.SUPPLY, "×1", "−%d" % Rewards.CHEAPER], "the corner shows port, airport and factory: %s" % [_signs()])
	await _set_up()
	_expect(_signs().is_empty(), "the signs go when the battle starts")
	_expect(_mine().ledger.total("paid") <= Deployment.BUDGET + Rewards.SUPPLY, "nobody spends more than there is")

	_mine().supply = 0.0
	_expect(main.battle.supports.can_call("nato", "airstrike") and not main.battle.supports.can_call("nato", "drone"), "the first air strike is free")
	main._pause()
	_press("Campaign map")
	await _menu()
	_press("Resume battle")
	await _battle("Magdeburg Börde")
	await _until(func() -> bool: return main._modal != null, "a battle can be left")
	_press("Resume")
	_mine().supply = 0.0
	_expect(_mine().free_strikes == 1 and _mine().rewards == main.campaign.rewards(), "and keeps the rewards")
	for button: SupportButton in main.hud.find_children("*", "SupportButton", true, false):
		if button.id == "airstrike":
			button.pressed.emit()
	_expect(main.control.mode == "airstrike", "a tap on the button arms the free strike")
	main.control.set_mode("")
	_expect(main.battle.supports.call_in("nato", "airstrike", main.battle.points[2].position) and _mine().supply < 5.0, "it costs nothing")
	_mine().cooldowns.clear()
	_expect(not main.battle.supports.can_call("nato", "airstrike"), "the next one does")

	main.campaign.threat = "hamburg"
	await _finish(true)
	_expect(_shows_part("Nobody defended Hamburg") and _shows("Reward lost: Port"), "the panel tells what is lost with a place")
	_press("Continue")
	await _menu()

	main.campaign.threat = "cologne"
	main.campaign._store()
	await _reopen()
	_pick("tuebingen")
	_press("Attack")
	_expect(_shows_part("RED is marching on Cologne") and _shows_part("You would lose its reward: Factory."), "the question before the battle does so, too")
	main.campaign.threat = ""
	_press("Start new battle")
	await _battle("Tübingen")
	_expect(_mine().supply == Deployment.BUDGET, "without a port there is no more supply")
	await _set_up()
	await _finish(true)
	_expect(_shows(Rewards.about("tuebingen", "nato")), "the panel tells what is won with a place")
	_expect(not _shows_part("Back from the hospital"), "but nobody was lost")
	_press("Continue")
	await _menu()

	main.campaign.threat = ""
	_pick("rothenburg")
	_press("Attack")
	await _battle("Rothenburg")
	await _set_up()
	var brave: Unit = main.battle.units.filter(func(unit: Unit) -> bool: return unit.faction == "nato" and unit.id == "leopard2a7")[0]
	brave.rank = 3
	brave.dealt = 3000.0
	brave.suffer(9999.0, null)
	await _until(func() -> bool: return main.battle.fallen("nato").size() == 1, "a veteran is lost")
	main._pause()
	_press("Campaign map")
	await _menu()
	_press("Resume battle")
	await _battle("Rothenburg")
	await _until(func() -> bool: return main._modal != null, "the battle is left once more")
	_press("Resume")
	await _finish(true)
	_expect(_shows("Back from the hospital: Leopard 2A7") and main.campaign.veterans[0] == {"id": "leopard2a7", "rank": 3, "dealt": 3000.0}, "the hospital brings it back")


## Whether the card of a place shows its reward, or none when there is none.
func _tells(id: String) -> bool:
	main.menu.choose(id)
	var texts := _labels()
	return texts.has(Rewards.about(id, "nato")) if Rewards.at(id) != "" else not Rewards.PLACES.keys().any(func(other: String) -> bool: return texts.has(Rewards.about(other, "nato")))


func _mine() -> SideState:
	return main.battle.sides.nato


func _markers() -> PlaceMarkers:
	return main.find_children("*", "PlaceMarkers", true, false)[0]


func _signs() -> Array:
	var out := []
	for row: Control in main.hud.find_children("*", "RewardsRow", true, false):
		if row.is_visible_in_tree():
			out.append_array(row.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))
	return out
