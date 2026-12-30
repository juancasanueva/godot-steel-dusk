extends "res://tests/flow.gd"
## Plays skirmishes the way a player does and checks that the campaign does not notice.
##   HOME=$(mktemp -d) godot --headless --path . res://tests/skirmish.tscn


func _play() -> void:
	main.campaign.settle("cologne", true, 0.0)
	main.campaign.keep_veterans([{"id": "m1a2", "rank": 2, "dealt": 900.0}])
	_expect(_press("Skirmish") and main.settings.skirmish, "the menu offers skirmishes")
	_expect(not _shows_part("places taken") and not _shows_part("M1A2 Abrams"), "the campaign steps aside")
	for id: String in ["berlin", "cologne"]:
		_pick(id)
		_expect(_shows_part(main.campaign.title(id)) and main.menu._start.visible and main.menu._start.text == "Fight", "every place can be chosen: " + id)
	_expect(_press("Night") and _press("Blizzard"), "hour and weather can be chosen")
	_expect(_shows_part("Blizzard. Sight"), "the card tells what the weather does")
	await _check_height()
	_expect(_press("Ace") and _press("RED"), "enemy and side as well")
	_expect(main.settings.skirmish and main.board.chosen == "cologne", "changing sides keeps the place")
	_press("Fight")
	await _battle("Cologne")
	var weather := main.battle.weather
	_expect(main.battle.player == "russia" and weather.kind == "blizzard" and weather.darkness() > 0.9 and weather.cover > 0.5, "everything is as chosen")
	_expect(not weather.changing, "and the weather stays")
	_expect(main.battle.units.is_empty() and main.battle.sides.russia.supply == Deployment.BUDGET, "veterans stay at home")
	await _set_up()
	main._pause()
	_press("Campaign map")
	await _menu()
	_expect(_press("Resume battle"), "a skirmish can be resumed")
	await _battle("Cologne")
	await _until(func() -> bool: return main._modal != null, "it opens paused")
	_press("Resume")
	_expect(main._kind == "skirmish" and not main.battle.weather.changing, "and is still the same skirmish")
	main.battle.sides.nato.tickets = 0.0
	await _until(func() -> bool: return main._modal != null, "the battle ends")
	_expect(_shows("VICTORY") and not _shows_part("front line") and not _shows_part("veterans"), "the panel does not speak of the campaign")
	_expect(_press("Fight again"), "the same battle can be fought again")
	await _until(func() -> bool: return main.battle != null and not main.battle.over and main._modal == null, "it starts again")
	_expect(main.battle.weather.kind == "blizzard", "in the same weather")
	_expect(main.battle.preparing and main.battle.count("russia") > 3, "with the same setup")
	main._pause()
	_press("Campaign map")
	await _menu()

	_expect(_press("Campaign") and not _shows_part("Battle in progress"), "a waiting skirmish is not part of the campaign")
	_expect(main.campaign.taken() == 0 and main.campaign.side == "russia" and main.board.chosen in main.campaign.targets(), "the campaign proposes a place at the front")
	_press("BLUE")
	_expect(main.campaign.taken() == 1 and main.campaign.veterans.size() == 1, "and nothing has changed there")
	_press("Skirmish")
	_press("RED")
	_expect(_shows_part("Battle in progress"), "the skirmish still waits")
	main.queue_free()
	await get_tree().process_frame
	await _open()
	_expect(main.settings.skirmish and _shows_part("Battle in progress"), "also after closing the game")
