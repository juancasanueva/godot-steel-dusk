extends Node
## Walks through the menu the way a player does and checks that nothing goes missing on the way.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/flow.tscn
## The temporary folder keeps the player's own settings untouched.

var main: Main
var failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = load("res://src/main.tscn").instantiate()
	add_child(main)
	await _until(func() -> bool: return main.menu != null, "the menu opens")
	await _choose("Hamburg")
	await _choose("Fulda Gap")
	_expect(_press("To battle"), "the battle button is there")
	await _until(func() -> bool: return main.battle != null and main.menu == null, "the battle replaces the menu")
	_expect(main.file.meta.name == "Fulda Gap", "the battle is on the chosen map")
	main._pause()
	_expect(_press("Main menu"), "the pause panel leads back to the menu")
	await _until(func() -> bool: return main.menu != null and main.battle == null, "the menu replaces the battle")
	await _choose("Berlin")
	print("%s, %d failed" % ["flow checked", failures])
	get_tree().quit(mini(failures, 1))


func _choose(title: String) -> void:
	_expect(_press_card(title), title + " can be chosen")
	await _until(func() -> bool: return main.file.meta.name == title and not main._loading, title + " loads")
	await get_tree().create_timer(0.2).timeout
	_expect(main.menu != null and main.menu.is_visible_in_tree(), "the menu is still there after choosing " + title)


func _until(done: Callable, what: String) -> void:
	var limit := Time.get_ticks_msec() + 15000
	while not done.call() and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	_expect(done.call(), what)


func _expect(right: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if right else "FAIL", what])
	failures += int(not right)


func _press(text: String) -> bool:
	for button: Button in main.find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			return true
	return false


## Map cards are buttons that carry their name in a label.
func _press_card(title: String) -> bool:
	for label: Label in main.find_children("*", "Label", true, false):
		if label.text != title or not label.is_visible_in_tree():
			continue
		var node: Node = label
		while node and not node is Button:
			node = node.get_parent()
		if node and not (node as Button).disabled:
			(node as Button).pressed.emit()
			return true
	return false
