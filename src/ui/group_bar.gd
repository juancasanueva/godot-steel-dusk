class_name GroupBar
extends HBoxContainer
## The groups of the player above the small map, and a plus that makes a new one out of the selection.
## The plus comes last, so that nothing moves when it appears.

signal told(text: String)

const KEYS := 9

var control: PlayerControl

var _buttons: Array[GroupButton] = []
var _plus: Button


func setup(player: PlayerControl) -> void:
	control = player
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	for number in range(1, KEYS + 1):
		var button := GroupButton.new()
		button.setup(control, number)
		button.held.connect(_change.bind(number))
		add_child(button)
		_buttons.append(button)
	_plus = Button.new()
	_plus.text = "+"
	_plus.focus_mode = Control.FOCUS_NONE
	_plus.custom_minimum_size = GroupButton.SIZE
	_plus.tooltip_text = "Save the selection as a group (Ctrl and a number)"
	_plus.add_theme_font_override("font", UiStyle.BOLD)
	_plus.add_theme_font_size_override("font_size", 40)
	_plus.add_theme_color_override("font_color", UiStyle.AMBER)
	for state: String in ["normal", "hover", "pressed"]:
		var style: StyleBoxFlat = UiStyle.theme().get_stylebox(state, "Button").duplicate()
		style.set_content_margin_all(0)
		_plus.add_theme_stylebox_override(state, style)
	_plus.pressed.connect(func() -> void: _change(control.groups.vacant()))
	add_child(_plus)
	control.selection_changed.connect(refresh)
	control.groups.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var numbers := control.groups.numbers()
	for button in _buttons:
		button.visible = button.number in numbers
	_plus.visible = not control.selection.is_empty() and control.groups.find(control.selection) == 0 and control.groups.vacant() > 0
	visible = _plus.visible or not numbers.is_empty()


func _change(number: int) -> void:
	Input.vibrate_handheld(12)
	control.battle.sound.ui("select", -10.0)
	var set_ := control.change_group(number)
	told.emit(Words.t("Group %d set. Its button calls it back, and holding the button changes it" if set_ else "Group %d dissolved") % number)
