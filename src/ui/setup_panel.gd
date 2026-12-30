class_name SetupPanel
extends PanelContainer
## The buttons for setting up a force before the battle starts.

var battle: Battle
var control: PlayerControl

var _clear: Button
var _start: Button


func setup(running: Battle, player: PlayerControl) -> void:
	battle = running
	control = player
	add_theme_stylebox_override("panel", UiStyle.box(UiStyle.GLASS, 18, UiStyle.LINE, 1, 9))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var title := UiStyle.label(Words.t("Hold %s until help arrives") % battle.mission.goal.title if battle.mission else "Set up your force", 18, UiStyle.AMBER if battle.mission else UiStyle.MUTED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	row.add_child(_button("Auto", func() -> void:
		control.rearranged()
		battle.deployment.auto(control.side)
		control.camera.jump_to(battle.deployment.front(control.side))
		battle.sound.ui("deploy", -6.0)))
	_clear = _button("Clear", func() -> void:
		control.rearranged()
		battle.deployment.clear(control.side))
	row.add_child(_clear)
	_start = UiStyle.primary("Start battle")
	_start.focus_mode = Control.FOCUS_NONE
	_start.add_theme_font_size_override("font_size", 22)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style: StyleBoxFlat = _start.get_theme_stylebox(state).duplicate()
		style.content_margin_left = 22
		style.content_margin_right = 22
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		_start.add_theme_stylebox_override(state, style)
	_start.pressed.connect(func() -> void:
		control.rearranged()
		battle.start())
	row.add_child(_start)
	_process(0.0)


func _button(text: String, action: Callable) -> Button:
	var out := Button.new()
	out.text = text
	out.focus_mode = Control.FOCUS_NONE
	out.custom_minimum_size = Vector2(84, 48)
	out.pressed.connect(action)
	return out


func _process(_delta: float) -> void:
	_start.disabled = battle.count(control.side) == 0
	_clear.disabled = _start.disabled and battle.deployment.defences(control.side) == 0
