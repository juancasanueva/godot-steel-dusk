extends "res://tests/flow.gd"
## Earns medals the way a player does.
##   HOME=$(mktemp -d) godot --headless --path . res://tests/medals.tscn


func _play() -> void:
	var total := Medals.LIST.size()
	_expect(_press("Medals") and _shows("Medals: 0 of %d" % total), "the menu opens the medals")
	_expect(_shows("Tank killer") and _shows("0 / 25"), "they show what is still to do")
	_expect(_press("Done") and main._modal == null, "and can be closed")
	await get_tree().process_frame
	_press("Night")
	_press("Attack")
	await _battle("Cologne")
	await _set_up()
	main.battle.sides.nato.kills = 30
	main.battle.sides.nato.losses = 1
	main._pause()
	_press("Campaign map")
	await _menu()
	_expect(main.medals.earned() == 0, "a battle that is not over earns nothing")
	_press("Resume battle")
	await _battle("Cologne")
	await _until(func() -> bool: return main._modal != null, "the battle goes on")
	_press("Resume")
	await _finish(true)
	for text: String in ["Tank killer", "Night watch", "Lightning war"]:
		_expect(_shows(text), "the victory panel shows the medal " + text)
	_expect(not _shows("Not one lost"), "but not one that was not earned")
	_expect(main._modal.find_children("*", "PanelContainer", true, false)[0].get_combined_minimum_size().y < 665.0, "the panel fits on a phone")
	_press("Continue")
	await _menu()
	main.queue_free()
	await get_tree().process_frame
	await _open()
	_press("Medals")
	_expect(_shows("Medals: 3 of %d" % total) and _shows("30 / 150"), "medals survive closing the game")
	await get_tree().process_frame
	_expect(main._modal.find_children("*", "PanelContainer", true, false)[0].get_combined_minimum_size().y < 665.0, "the page fits on a phone")
	_press("Done")
	await get_tree().process_frame
	main.campaign.reset()
	_expect(Medals.new().earned() == 3, "starting over keeps them")
