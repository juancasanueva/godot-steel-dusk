extends "res://tests/field.gd"
## Saves groups of vehicles and calls them back with a finger, like a player without a keyboard.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/groups.tscn

const PLUS := "Save the selection as a group (Ctrl and a number)"
const SET := "Group %d set. Its button calls it back, and holding the button changes it"
const HOLD := "Hold Shift and click a vehicle to add it to the selection or remove it"

var _map_at := Vector2.ZERO


func _play() -> void:
	main.settings.taught = true
	_pick("cologne")
	_press("Attack")
	await _battle("Cologne")
	var battle := main.battle
	var control := main.control
	battle.deployment.auto("nato")
	control.select([])
	await _settle()
	_map_at = _map()
	_expect(_map_at.y + 194.0 > main.hud.size.y - 20.0, "the small map stands at the lower edge: %d" % _map_at.y)
	_expect(_buttons().is_empty() and _plus() == null, "without a selection there is nothing to save")
	var force := control.own_units()
	var pair := _list([force[0], force[1]])
	control.select(pair)
	await _settle()
	_expect(_plus() != null and _map() == _map_at, "a selection offers a plus, and the small map stays where it is")
	await _touch_button(_plus())
	_expect(control.groups.of(1) == pair and _shows(SET % 1), "a tap on it saves the first group, before the battle has begun")
	_expect(_numbers() == [1] and _plus() == null, "the group has a button, and is not saved twice")
	battle.start()
	_quiet_battle()
	await _settle()
	_expect(_numbers() == [1] and _map() == _map_at, "it goes along into the battle")

	_expect(not main.settings.told_hold and not _shows(HOLD), "setting up says nothing about adding vehicles")
	main.hud.toast("", 0.0)
	main.settings.taught = false
	control.select(_list([force[2]]))
	_expect(not _shows(HOLD), "nor do the lessons get interrupted")
	main.settings.taught = true
	control.select(pair)
	_expect(not _shows(HOLD), "nor is it news to somebody who has selected two")
	main.hud.toast("Something else", 5.0)
	control.select(_list([force[2]]))
	_expect(_shows("Something else") and not main.settings.told_hold, "another message comes first")
	main.hud.toast("", 0.0)
	control.select(_list([force[2]]))
	_expect(_shows(HOLD) and Settings.restore().told_hold, "the first single vehicle tells how to add others")
	main.hud.toast("", 0.0)
	control.select(_list([force[1]]))
	_expect(not _shows(HOLD), "but only once")
	control.select(pair)

	var first: GroupButton = _buttons()[0]
	var at: Vector2 = first.global_position
	var single := _list([force[2]])
	control.select(single)
	await _settle()
	await _touch_button(_plus())
	_expect(control.groups.of(2) == single and _numbers() == [1, 2], "the next one becomes the second")
	control.select([])
	await _settle()
	_expect(_numbers() == [1, 2] and _plus() == null and first.global_position == at and _map() == _map_at, "nothing moves when the selection is gone")

	_look(Vector3.ZERO)
	await _touch_button(first)
	_expect(control.selection == pair and first.global_position == at, "a tap calls the group, and its button stays under the finger")
	_expect(main.camera.rig.focus.distance_to(pair[0].position) > 150.0, "the camera stays where it is")
	await _touch_button(first)
	var middle := (pair[0].position + pair[1].position) * 0.5
	await _until(func() -> bool: return main.camera.rig.focus.distance_to(middle) < 30.0, "the second tap goes there")
	_expect(control.selection == pair, "with the group still selected")

	control.select(_list([force[0], force[1], force[2]]))
	await _settle()
	await _touch_button(first, 0.7)
	_expect(control.groups.of(1).size() == 3 and control.selection.size() == 3 and _shows(SET % 1), "holding a button puts the selection into the group")
	await _touch_button(_buttons()[1], 0.7)
	_expect(control.groups.of(2).size() == 3, "also into another one")
	await _touch_button(_buttons()[1], 0.7)
	_expect(_numbers() == [1] and _shows("Group 2 dissolved"), "holding it once more dissolves it")
	control.select([])
	await _touch_button(first, 0.7)
	_expect(_numbers().is_empty() and control.selection.is_empty(), "so does holding without a selection, and nothing gets selected")

	for i in 3:
		control.select(pair)
		await _settle()
		await _touch_button(_plus())
		await _touch_button(first, 0.7)
		_expect(_numbers().is_empty(), "the only group dissolves while it is selected, every time: %d" % (i + 1))
	await _touch_button(_plus())
	control.select([])
	await _touch_button(first)
	_expect(control.selection == pair, "a new group with the number of a dissolved one answers the first tap")
	await _touch_button(first, 0.7)
	_expect(_numbers().is_empty(), "and the first hold after a tap")
	control.select([])

	control._key(_number_key(1, true))
	_expect(control.groups.numbers().is_empty(), "the keyboard makes no group of nobody either")
	control.select(pair)
	control._key(_number_key(1, true))
	_expect(_shows("Group 1 set"), "Ctrl+1 saves a group as before")
	control.select(single)
	control._key(_number_key(7, true))
	control._key(_number_key(1))
	_expect(control.selection == pair, "1 calls it")
	_look(Vector3.ZERO)
	control._key(_number_key(1))
	await _until(func() -> bool: return main.camera.rig.focus.distance_to(middle) < 30.0, "1 again goes there")
	control._key(_number_key(5))
	_expect(control.selection == pair, "a number without a group changes nothing")
	await _settle()
	_expect(_numbers() == [1, 7] and _map() == _map_at, "groups of the keyboard have buttons as well")

	var kinds := pair.map(func(u: Unit) -> String: return u.id)
	main._pause()
	_press("Campaign map")
	await _menu()
	_expect(_press("Resume battle"), "the battle can be left")
	await _until(func() -> bool: return main.battle != null and main._modal != null, "and opens again")
	battle = main.battle
	control = main.control
	_press("Resume")
	await _settle()
	_expect(_numbers() == [1, 7] and control.groups.of(1).size() == 2 and control.groups.of(7).size() == 1, "with the same groups")
	_expect(control.groups.of(1).map(func(u: Unit) -> String: return u.id) == kinds, "of the same vehicles")
	var members := control.groups.of(1)
	members[0].alive = false
	battle.bury_the_dead()
	await _settle()
	_expect(control.groups.of(1) == _list([members[1]]) and _numbers() == [1, 7], "a destroyed vehicle leaves its group")
	battle.let_go(members[1])
	await _settle()
	_expect(_numbers() == [7], "and a group of nobody is gone")
	await _touch_button(_buttons()[0])
	_expect(control.selection == control.groups.of(7), "the others still work")


func _list(units: Array) -> Array[Unit]:
	var out: Array[Unit] = []
	out.assign(units)
	return out


## Containers sort their children a frame later.
func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


func _map() -> Vector2:
	return _find(Minimap)[0].global_position


func _buttons() -> Array:
	return _find(GroupButton)


func _numbers() -> Array:
	return _buttons().map(func(b: GroupButton) -> int: return b.number)


func _plus() -> Button:
	for button: Button in main.hud.find_children("*", "Button", true, false):
		if button.tooltip_text == PLUS and button.is_visible_in_tree():
			return button
	return null


## A finger on the middle of a button, for some seconds.
func _touch_button(button: Button, seconds := 0.05) -> void:
	var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at * Vector2(get_window().size) / get_viewport().get_visible_rect().size
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().create_timer(seconds).timeout
		await _settle()


func _number_key(number: int, saves := false) -> InputEventKey:
	var event := _key(KEY_0 + number)
	event.ctrl_pressed = saves
	return event
