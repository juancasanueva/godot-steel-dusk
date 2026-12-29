class_name MainMenu
extends Control
## Title screen over the live map. Choosing a map loads it behind the menu, so the battle starts at once.

signal map_chosen(id: String)
signal battle_requested
signal settings_requested

var settings: Settings

var _maps: Array[Dictionary] = []
var _list: VBoxContainer
var _frame: MarginContainer
var _start: Button
var _group := ButtonGroup.new()
var _credit: Label


func setup(preferences: Settings, headers: Array[Dictionary]) -> void:
	settings = preferences
	_maps = headers
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := TextureRect.new()
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.colors = PackedColorArray([Color(UiStyle.INK, 0.92), Color(UiStyle.INK, 0.62), Color(UiStyle.INK, 0.0)])
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.30, 0.62])
	shade.texture = ramp
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_frame = MarginContainer.new()
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(area)
	_build_left(area)
	_build_right(area)
	_layout()
	get_viewport().size_changed.connect(_layout)


func _layout() -> void:
	var insets := UiStyle.safe_insets(self)
	for pair: Array in [["margin_left", insets.x + 20.0], ["margin_top", insets.y], ["margin_right", insets.z + 8.0], ["margin_bottom", insets.w * 0.6]]:
		_frame.add_theme_constant_override(pair[0], int(pair[1]) + 18)


func _build_left(area: Control) -> void:
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	column.custom_minimum_size.x = 430
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(column)
	var title := UiStyle.label("STEEL DUSK", 74, UiStyle.TEXT, UiStyle.BOLD)
	title.add_theme_constant_override("line_spacing", 0)
	column.add_child(title)
	column.add_child(UiStyle.label("NATO against Russia, on real German ground", 21, UiStyle.AMBER))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 7)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	for header in _maps:
		_list.add_child(_map_row(header))


func _map_row(header: Dictionary) -> Button:
	var row := Button.new()
	row.toggle_mode = true
	row.button_group = _group
	row.button_pressed = header.id == settings.map
	row.custom_minimum_size = Vector2(412, 72)
	row.focus_mode = Control.FOCUS_NONE
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var on := UiStyle.box(Color(0.34, 0.26, 0.48, 0.92), 14, UiStyle.AMBER, 2)
	row.add_theme_stylebox_override("pressed", on)
	row.add_theme_stylebox_override("hover_pressed", on)
	var picture := TextureRect.new()
	picture.texture = header.picture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.position = Vector2(8, 8)
	picture.size = Vector2(56, 56)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var name_ := UiStyle.label(header.name, 25, UiStyle.TEXT, UiStyle.BOLD)
	name_.position = Vector2(78, 6)
	row.add_child(name_)
	var line := UiStyle.label(header.subtitle, 16, UiStyle.MUTED)
	line.position = Vector2(78, 38)
	row.add_child(line)
	row.pressed.connect(func() -> void:
		if settings.map != header.id:
			settings.map = header.id
			map_chosen.emit(header.id))
	return row


func _build_right(area: Control) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.GLASS, 22, UiStyle.LINE, 1, 20))
	area.add_child(card)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 370
	column.add_theme_constant_override("separation", 9)
	card.add_child(column)
	column.add_child(UiStyle.label("Command", 16, UiStyle.MUTED))
	Dialogs.choice(column, ["NATO", "Russia"], ["nato", "russia"].find(settings.side), func(i: int) -> void:
		settings.side = ["nato", "russia"][i],
		[UnitCatalog.FACTION_COLOURS.nato, UnitCatalog.FACTION_COLOURS.russia])
	column.add_child(UiStyle.label("Enemy commander", 16, UiStyle.MUTED))
	Dialogs.choice(column, Settings.DIFFICULTY_NAMES, settings.difficulty, func(i: int) -> void: settings.difficulty = i)
	_start = Dialogs.button(column, "To battle", func() -> void: battle_requested.emit(), true)
	_start.custom_minimum_size.y = 68
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_top -= 26
	card.offset_bottom -= 26
	var gear := UiStyle.icon_button("settings", 58, "Settings")
	gear.pressed.connect(func() -> void: settings_requested.emit())
	area.add_child(gear)
	gear.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	gear.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_credit = UiStyle.label("", 13, UiStyle.MUTED, UiStyle.MEDIUM)
	_credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_credit.add_theme_stylebox_override("normal", UiStyle.box(Color(UiStyle.INK, 0.6), 7, Color.TRANSPARENT, 0, 4))
	area.add_child(_credit)
	_credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	_credit.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_credit.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if not _maps.is_empty():
		_credit.text = _maps[0].attribution


func set_ready(on: bool) -> void:
	_start.disabled = not on
	_start.text = "To battle" if on else "Loading map"
