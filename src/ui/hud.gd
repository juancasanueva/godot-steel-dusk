class_name Hud
extends Control
## The battle interface. Lays itself out inside the safe area of the screen.

signal pause_pressed

const LESSONS: Array[Array] = [
	["select", "Click one of your tanks to select it", "Tap one of your tanks to select it"],
	["move", "Click the map to send it there", "Tap the map to send it there"],
	["camera", "WASD or middle-drag moves the camera, right-drag rotates it, the wheel zooms", "Drag to move the camera, use two fingers to zoom and rotate"],
	["attack", "Click an enemy to attack it. Hits on the side and rear do far more damage", "Tap an enemy to attack it. Hits on the side and rear do far more damage"],
	["deploy", "Buy reinforcements below. Holding points A to E earns more supply", "Buy reinforcements below. Holding points A to E earns more supply"],
	["support", "Call a drone, artillery or a jet with the round buttons on the right", "Call a drone, artillery or a jet with the round buttons on the right"],
]

var battle: Battle
var control: PlayerControl
var settings: Settings

var _frame: MarginContainer
var _supply: Label
var _income: Label
var _count: Label
var _sky: Button  ## Hour and weather.
var _sky_wait := 0.0
var _notices: VBoxContainer
var _commands: GridContainer
var _attack: Button
var _hint: Label
var _hint_panel: PanelContainer
var _lesson := -1
var _toast_left := 0.0


func setup(running: Battle, player: PlayerControl, file: MapFile, camera: RtsCamera, preferences: Settings) -> void:
	battle = running
	control = player
	settings = preferences
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = MarginContainer.new()
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(area)
	_build_top(area)
	_build_left(area, file, camera)
	_build_right(area)
	_build_hint(area)
	_layout()
	get_viewport().size_changed.connect(_layout)
	battle.notice.connect(notify)
	battle.promoted.connect(func(unit: Unit) -> void:
		if unit.faction == control.side:
			notify(Words.t("%s promoted") % unit.def.name, control.side))
	battle.unit_lost.connect(func(unit: Unit, killer: Unit) -> void:
		if unit.faction == control.side:
			notify(Words.t("%s lost") % unit.def.name, UnitCatalog.opponent(control.side))
		elif killer and killer.faction == control.side:
			notify(Words.t("%s destroyed") % unit.def.name, control.side))
	control.hinted.connect(toast)
	control.mode_changed.connect(func() -> void: _attack.set_pressed_no_signal(control.mode == "attack"))
	control.selection_changed.connect(_show_commands)
	control.acted.connect(_learn)
	battle.unit_added.connect(func(unit: Unit) -> void:
		if unit.faction == control.side:
			_learn("deploy"))
	_show_commands()
	if not settings.taught:
		_next_lesson(0)


func _layout() -> void:
	var insets := UiStyle.safe_insets(self)
	for pair: Array in [["margin_left", insets.x], ["margin_top", insets.y], ["margin_right", insets.z], ["margin_bottom", insets.w * 0.6]]:
		_frame.add_theme_constant_override(pair[0], int(pair[1]) + 12)


func _pin(node: Control, preset: Control.LayoutPreset) -> void:
	node.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	node.grow_horizontal = {0.0: Control.GROW_DIRECTION_END, 1.0: Control.GROW_DIRECTION_BEGIN}.get(node.anchor_left, Control.GROW_DIRECTION_BOTH)
	node.grow_vertical = {0.0: Control.GROW_DIRECTION_END, 1.0: Control.GROW_DIRECTION_BEGIN}.get(node.anchor_top, Control.GROW_DIRECTION_BOTH)


func _build_top(area: Control) -> void:
	var score := ScoreBar.new()
	score.setup(battle)
	area.add_child(score)
	_pin(score, Control.PRESET_CENTER_TOP)
	var pause := UiStyle.icon_button("pause", 56, "Pause (Esc)")
	pause.pressed.connect(func() -> void: pause_pressed.emit())
	area.add_child(pause)
	_pin(pause, Control.PRESET_TOP_LEFT)
	_notices = VBoxContainer.new()
	_notices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notices.add_theme_constant_override("separation", 4)
	area.add_child(_notices)
	_pin(_notices, Control.PRESET_TOP_LEFT)
	_notices.position = Vector2(0, 68)
	var purse := PanelContainer.new()
	purse.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.GLASS, 16, UiStyle.LINE, 1, 10))
	purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	purse.add_child(row)
	var crate := TextureRect.new()
	crate.texture = UiStyle.icon("supply")
	crate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crate.custom_minimum_size = Vector2(26, 26)
	crate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crate.modulate = UiStyle.AMBER
	row.add_child(crate)
	_supply = UiStyle.label("0", 28, UiStyle.AMBER, UiStyle.BOLD)
	_supply.custom_minimum_size.x = 54
	row.add_child(_supply)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -4)
	_income = UiStyle.label("", 15, UiStyle.GOOD)
	_count = UiStyle.label("", 15, UiStyle.MUTED)
	column.add_child(_income)
	column.add_child(_count)
	row.add_child(column)
	var corner := VBoxContainer.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_theme_constant_override("separation", 6)
	corner.add_child(purse)
	_sky = Button.new()
	_sky.focus_mode = Control.FOCUS_NONE
	_sky.add_theme_constant_override("icon_max_width", 26)
	_sky.add_theme_font_size_override("font_size", 17)
	_sky.custom_minimum_size.y = 42
	_sky.size_flags_horizontal = Control.SIZE_SHRINK_END
	for state: String in ["normal", "hover", "pressed"]:
		var style := UiStyle.box(UiStyle.GLASS, 14, UiStyle.LINE, 1, 7)
		style.content_margin_left = 12
		style.content_margin_right = 14
		_sky.add_theme_stylebox_override(state, style)
	_sky.pressed.connect(func() -> void: toast(_weather_report()))
	corner.add_child(_sky)
	area.add_child(corner)
	_show_sky()
	_pin(corner, Control.PRESET_TOP_RIGHT)


func _show_sky() -> void:
	var weather := battle.weather
	_sky.icon = UiStyle.icon(weather.icon())
	_sky.text = "%s  %s" % [weather.clock(), weather.title()]
	_sky.tooltip_text = _weather_report()


func _weather_report() -> String:
	var effects := battle.weather.effects()
	return ". ".join(effects) if not effects.is_empty() else Words.t("The weather hampers nobody")


func _build_left(area: Control, file: MapFile, camera: RtsCamera) -> void:
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 8)
	area.add_child(stack)
	var chosen := SelectionPanel.new()
	chosen.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	stack.add_child(chosen)
	chosen.setup(control)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	stack.add_child(row)
	var map := Minimap.new()
	map.custom_minimum_size = Vector2(194, 194)
	row.add_child(map)
	map.setup(file, battle, camera, control)
	_commands = GridContainer.new()
	_commands.columns = 2
	_commands.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_commands.size_flags_vertical = Control.SIZE_SHRINK_END
	_commands.add_theme_constant_override("h_separation", 8)
	_commands.add_theme_constant_override("v_separation", 8)
	row.add_child(_commands)
	_attack = _command("attack", "Attack-move: stop and fight on the way (F)", func() -> void: control.set_mode("" if control.mode == "attack" else "attack"))
	_attack.toggle_mode = true
	_command("stop", "Stop (X)", func() -> void: control.stop())
	_command("select_all", "Select everything (C)", func() -> void: control.select_all())
	_command("deselect", "Clear selection (Esc)", func() -> void: control.select([]))
	_pin(stack, Control.PRESET_BOTTOM_LEFT)


func _command(name_: String, hint: String, action: Callable) -> Button:
	var button := UiStyle.icon_button(name_, 68, hint)
	button.pressed.connect(action)
	_commands.add_child(button)
	return button


func _show_commands() -> void:
	var some := not control.selection.is_empty()
	for i in [0, 1, 3]:
		(_commands.get_child(i) as Button).disabled = not some
		(_commands.get_child(i) as Button).modulate.a = 1.0 if some else 0.45


func _build_right(area: Control) -> void:
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 6)
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(cards)
	for id in UnitCatalog.roster(control.side):
		var card := UnitCard.new()
		card.setup(id, battle)
		cards.add_child(card)
	_pin(cards, Control.PRESET_BOTTOM_RIGHT)
	var strikes := HBoxContainer.new()
	strikes.add_theme_constant_override("separation", 10)
	strikes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(strikes)
	for id: String in UnitCatalog.SUPPORTS:
		var button := SupportButton.new()
		button.setup(id, battle, control)
		strikes.add_child(button)
	_pin(strikes, Control.PRESET_BOTTOM_RIGHT)
	strikes.offset_top -= 116
	strikes.offset_bottom -= 116


func _build_hint(area: Control) -> void:
	_hint_panel = PanelContainer.new()
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_theme_stylebox_override("panel", UiStyle.box(Color(UiStyle.INK, 0.86), 22, Color(UiStyle.AMBER, 0.55), 1, 12))
	_hint = UiStyle.label("", 21)
	_hint_panel.add_child(_hint)
	area.add_child(_hint_panel)
	_pin(_hint_panel, Control.PRESET_CENTER_TOP)
	_hint_panel.offset_top = 98
	_hint_panel.visible = false


func _process(delta: float) -> void:
	var state: SideState = battle.sides[control.side]
	_supply.text = "%d" % state.supply
	_income.text = "+%.1f /s" % state.income(battle.held_points()[control.side])
	_count.text = Words.t("%d / %d units") % [battle.count(control.side), SideState.UNIT_LIMIT]
	_sky_wait -= delta
	if _sky_wait <= 0.0:
		_sky_wait = 0.5
		_show_sky()
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_say(_lesson_text())


# --- Messages ---------------------------------------------------------------

func notify(text: String, side: String) -> void:
	var line := PanelContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style := UiStyle.box(Color(UiStyle.INK, 0.72), 9, Color.TRANSPARENT, 0, 5)
	style.border_color = UnitCatalog.FACTION_COLOURS.get(side, UiStyle.MUTED)
	style.border_width_left = 4
	style.content_margin_left = 12
	style.content_margin_right = 12
	line.add_theme_stylebox_override("panel", style)
	line.add_child(UiStyle.label(text, 17))
	_notices.add_child(line)
	while _notices.get_child_count() > 5:
		var first := _notices.get_child(0)
		_notices.remove_child(first)
		first.queue_free()
	var fade := line.create_tween()
	fade.tween_interval(4.2)
	fade.tween_property(line, "modulate:a", 0.0, 0.7)
	fade.tween_callback(line.queue_free)


func toast(text: String) -> void:
	_say(text)
	_toast_left = 2.4


func _say(text: String) -> void:
	_hint.text = text
	_hint_panel.visible = text != ""
	_hint_panel.reset_size()
	_hint_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_hint_panel.offset_top = 98
	_hint_panel.offset_bottom = 98 + _hint_panel.get_combined_minimum_size().y


func _lesson_text() -> String:
	if _lesson < 0 or _lesson >= LESSONS.size():
		return ""
	return LESSONS[_lesson][2 if DisplayServer.is_touchscreen_available() else 1]


func _next_lesson(index: int) -> void:
	_lesson = index
	if _lesson >= LESSONS.size():
		settings.taught = true
		settings.store()
	if _toast_left <= 0.0:
		_say(_lesson_text())


func _learn(what: String) -> void:
	if _lesson >= 0 and _lesson < LESSONS.size() and LESSONS[_lesson][0] == what:
		_next_lesson(_lesson + 1)
