class_name ConvoyButton
extends Button
## Halts the convoy, lets it go on or sends it through. It says what pressing it would do now.

const SIZE := Vector2(150, 44)
const TEXTS := {"gathers": "Set off", "drives": "Halt", "waits": "Break through", "shut": "Break through", "halted": "Drive on"}

var mission: ConvoyMission
var _looks := {}  ## By whether the convoy waits for the player.


func setup(convoy: ConvoyMission) -> void:
	mission = convoy
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	clip_text = true
	tooltip_text = "Halts the convoy or sends it on (T)"
	add_theme_font_size_override("font_size", 18)
	for calls: bool in [false, true]:
		_looks[calls] = {}
		for state: String in ["normal", "hover", "pressed"]:
			var style := UiStyle.box(UiStyle.AMBER if calls else UiStyle.INK, 14, Color(1, 1, 1, 0.35) if calls else UiStyle.AMBER, 1 if calls else 2, 6)
			if state != "normal":
				style.bg_color = style.bg_color.lightened(0.15)
			_looks[calls][state] = style
	pressed.connect(mission.press)
	_process(0.0)


func _process(_delta: float) -> void:
	var state := mission.state()
	if text == TEXTS[state]:
		return
	text = TEXTS[state]
	var calls := state == "halted"
	for key: String in _looks[calls]:
		add_theme_stylebox_override(key, _looks[calls][key])
	for key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		add_theme_color_override(key, UiStyle.INK if calls else UiStyle.TEXT)
