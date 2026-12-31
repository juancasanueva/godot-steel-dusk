class_name MainMenu
extends Control
## Title screen over the campaign map: choose a side, choose a place at the front, attack.

signal attack_requested(id: String)
signal resume_requested
signal abandon_requested
signal side_changed(side: String)
signal mode_changed
signal restart_requested
signal settings_requested
signal languages_requested
signal about_requested
signal medals_requested

const WIDTH := 412.0

var settings: Settings
var map: CampaignMap
var waiting := {}  ## The battle that was left, see BattleSave.

var _frame: MarginContainer
var _column: VBoxContainer
var _markers: PlaceMarkers
var _standing: VBoxContainer  ## Progress and veterans of the campaign.
var _progress: Label
var _pips: HBoxContainer
var _over: Button
var _veterans: VBoxContainer
var _card: PanelContainer
var _picture: TextureRect
var _name: Label
var _about: Label
var _state: Label
var _reward: HBoxContainer  ## What the place gives to whoever holds it.
var _enemy: VBoxContainer
var _start: Button
var _mission: Button  ## The other way to fight at a place with a mission, for skirmishes.
var _abandon: Button
var _hours: Array[Button] = []
var _skies: HBoxContainer
var _weather: Label
var _pictures := {}


func setup(preferences: Settings, board: CampaignMap) -> void:
	settings = preferences
	map = board
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_markers = PlaceMarkers.new()
	_markers.map = map
	add_child(_markers)
	var shade := TextureRect.new()
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.colors = PackedColorArray([Color(UiStyle.INK, 0.90), Color(UiStyle.INK, 0.60), Color(UiStyle.INK, 0.0)])
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.24, 0.46])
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
	_build_corners(area)
	_layout()
	get_viewport().size_changed.connect(_layout)
	map.picked.connect(choose)


func _layout() -> void:
	var insets := UiStyle.safe_insets(self)
	for pair: Array in [["margin_left", insets.x + 20.0], ["margin_top", insets.y - 4.0], ["margin_right", insets.z + 8.0], ["margin_bottom", insets.w * 0.6]]:
		_frame.add_theme_constant_override(pair[0], int(pair[1]) + 18)
	map.left_margin = insets.x + 38.0 + WIDTH


func _build_left(area: Control) -> void:
	var column := VBoxContainer.new()
	_column = column
	column.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	column.custom_minimum_size.x = WIDTH
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(column)
	column.add_child(UiStyle.label("STEEL DUSK", 56, UiStyle.TEXT, UiStyle.BOLD))
	Dialogs.choice(column, ["Campaign", "Skirmish"], int(settings.skirmish), func(i: int) -> void:
		if settings.skirmish != (i == 1):
			settings.skirmish = i == 1
			mode_changed.emit())
	_build_campaign(column)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)
	_build_card(column)


func _panel(column: Container) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.GLASS, 20, UiStyle.LINE, 1, 11))
	column.add_child(card)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 6)
	card.add_child(inside)
	return inside


func _build_campaign(column: Container) -> void:
	var inside := _panel(column)
	Dialogs.choice(inside, UnitCatalog.FACTION_NAMES.values(), UnitCatalog.FACTION_NAMES.keys().find(settings.side), func(i: int) -> void:
		var next: String = UnitCatalog.FACTION_NAMES.keys()[i]
		if settings.side != next:
			settings.side = next
			side_changed.emit(next),
		[UnitCatalog.FACTION_COLOURS.nato, UnitCatalog.FACTION_COLOURS.russia])
	_standing = VBoxContainer.new()
	_standing.add_theme_constant_override("separation", 5)
	inside.add_child(_standing)
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 40
	_standing.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 5)
	row.add_child(texts)
	_progress = UiStyle.label("", 17, UiStyle.MUTED)
	texts.add_child(_progress)
	_pips = HBoxContainer.new()
	_pips.add_theme_constant_override("separation", 4)
	texts.add_child(_pips)
	_over = Button.new()
	_over.text = "Start over"
	_over.focus_mode = Control.FOCUS_NONE
	_over.add_theme_font_size_override("font_size", 16)
	_over.pressed.connect(func() -> void: restart_requested.emit())
	row.add_child(_over)
	_veterans = VBoxContainer.new()
	_standing.add_child(_veterans)


func _build_card(column: Container) -> void:
	var inside := _panel(column)
	_card = inside.get_parent()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	inside.add_child(head)
	_picture = TextureRect.new()
	_picture.custom_minimum_size = Vector2(80, 80)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	head.add_child(_picture)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 0)
	head.add_child(texts)
	_name = UiStyle.label("", 32, UiStyle.TEXT, UiStyle.BOLD)
	texts.add_child(_name)
	_about = UiStyle.label("", 16, UiStyle.MUTED)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(_about)
	_reward = HBoxContainer.new()
	_reward.add_theme_constant_override("separation", 8)
	inside.add_child(_reward)
	_state = UiStyle.label("", 18, UiStyle.TEXT)
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inside.add_child(_state)
	_enemy = VBoxContainer.new()
	_enemy.add_theme_constant_override("separation", 5)
	inside.add_child(_enemy)
	_build_hours()
	_enemy.add_child(UiStyle.label("Enemy commander", 16, UiStyle.MUTED))
	Dialogs.choice(_enemy, Settings.DIFFICULTY_NAMES, settings.difficulty, func(i: int) -> void: settings.difficulty = i)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	inside.add_child(row)
	_start = Dialogs.button(row, "Attack", func() -> void:
		if _resumes(map.chosen):
			resume_requested.emit()
		else:
			settings.mission = false
			attack_requested.emit(map.chosen), true)
	_mission = Dialogs.button(row, "Mission", func() -> void:
		settings.mission = true
		attack_requested.emit(map.chosen), true)
	for button: Button in [_start, _mission]:
		button.custom_minimum_size.y = 60
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_abandon = Dialogs.button(inside, "Give up", func() -> void: abandon_requested.emit())


## Four times to attack, each with the weather to expect.
func _build_hours() -> void:
	var names := Weather.WINDOWS.map(func(window: Dictionary) -> String: return window.name)
	var row := Dialogs.choice(_enemy, names, settings.window, func(i: int) -> void:
		settings.window = i
		_show_weather())
	for hour: Button in row.get_children():
		hour.custom_minimum_size.y = 60
		hour.expand_icon = true
		hour.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hour.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		hour.add_theme_font_size_override("font_size", 17)
		hour.add_theme_constant_override("h_separation", 0)
		for key: String in ["icon_pressed_color", "icon_hover_pressed_color"]:
			hour.add_theme_color_override(key, UiStyle.INK)
		_hours.append(hour)
	_skies = Dialogs.choice(_enemy, Weather.KINDS.keys().map(func(_kind: String) -> String: return ""), Weather.KINDS.keys().find(settings.sky), func(i: int) -> void:
		settings.sky = Weather.KINDS.keys()[i]
		_show_weather())
	for i in _skies.get_child_count():
		var sky: Button = _skies.get_child(i)
		sky.icon = UiStyle.icon("weather_" + Weather.KINDS.keys()[i])
		sky.tooltip_text = Weather.KINDS.values()[i].name
		sky.expand_icon = true
		sky.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var style: StyleBoxFlat = sky.get_theme_stylebox(state).duplicate() if sky.has_theme_stylebox_override(state) else UiStyle.theme().get_stylebox(state, "Button").duplicate()
			style.set_content_margin_all(9)
			sky.add_theme_stylebox_override(state, style)
		for key: String in ["icon_pressed_color", "icon_hover_pressed_color"]:
			sky.add_theme_color_override(key, UiStyle.INK)
	_weather = UiStyle.label("", 16, UiStyle.TEXT)
	_weather.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_enemy.add_child(_weather)


func _show_weather() -> void:
	for i in _hours.size():
		_hours[i].icon = UiStyle.icon(_expected(i).icon())
	var weather := _expected(settings.window)
	_weather.text = ". ".join(PackedStringArray([weather.title()]) + weather.effects())


func _expected(window: int) -> Weather:
	if settings.skirmish:
		return Weather.chosen(settings.sky, window, 0)
	return Weather.expected(map.chosen, map.campaign.taken(), window, 0)


func _build_corners(area: Control) -> void:
	var gear := UiStyle.icon_button("settings", 58, "Settings")
	gear.pressed.connect(func() -> void: settings_requested.emit())
	var about := UiStyle.icon_button("about", 58, "About")
	about.pressed.connect(func() -> void: about_requested.emit())
	var corner := HBoxContainer.new()
	corner.add_theme_constant_override("separation", 10)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var medals := UiStyle.icon_button("medal", 58, "Medals")
	medals.pressed.connect(func() -> void: medals_requested.emit())
	var languages := UiStyle.icon_button("settings", 58, "Language")
	languages.icon = UiStyle.flag(Words.spoken(settings.language))
	languages.pressed.connect(func() -> void: languages_requested.emit())
	corner.add_child(languages)
	corner.add_child(medals)
	corner.add_child(about)
	corner.add_child(gear)
	area.add_child(corner)
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var credit := UiStyle.label(map.file.meta.attribution, 12, UiStyle.MUTED, UiStyle.MEDIUM)
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credit.custom_minimum_size.x = 420
	credit.add_theme_stylebox_override("normal", UiStyle.box(Color(UiStyle.INK, 0.6), 7, Color.TRANSPARENT, 0, 4))
	area.add_child(credit)
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	credit.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	credit.grow_vertical = Control.GROW_DIRECTION_BEGIN


## Brings texts and buttons in line with the campaign, and proposes a place to attack.
func refresh(wish: String) -> void:
	var campaign := map.campaign
	var all := campaign.ids().size()
	_standing.visible = not settings.skirmish
	_skies.visible = settings.skirmish
	_progress.text = Words.t("%d of %d places taken") % [campaign.taken(), all]
	for pip in _pips.get_children():
		pip.queue_free()
	for i in all:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(0, 7)
		pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pip.add_theme_stylebox_override("panel", UiStyle.box(UnitCatalog.FACTION_COLOURS[campaign.side] if i < campaign.taken() else Color(1, 1, 1, 0.14), 3, Color.TRANSPARENT, 0))
		_pips.add_child(pip)
	for row in _veterans.get_children():
		row.queue_free()
	_veterans.visible = not campaign.veterans.is_empty()
	if _veterans.visible:
		_veterans.add_child(VeteransRow.of(campaign.veterans))
	_over.visible = campaign.taken() > 0
	_over.text = "New campaign" if campaign.won() else "Start over"
	choose(wish if wish in campaign.ids() and (campaign.won() or settings.skirmish) else campaign.suggest(wish))


func choose(id: String) -> void:
	map.choose(id)
	var campaign := map.campaign
	_card.visible = id != ""
	if id == "":
		return
	var place: Dictionary = map.file.meta.places.filter(func(p: Dictionary) -> bool: return p.id == id)[0]
	_name.text = place.name
	_about.text = place.subtitle
	_about.add_theme_color_override("font_color", UiStyle.MUTED)
	_picture.texture = _picture_of(id)
	_show_reward(id)
	var open := settings.skirmish or campaign.can_fight(id)
	var mine := campaign.holder(id) == campaign.side
	var resumes := _resumes(id)
	_enemy.visible = open and not resumes
	_start.visible = open
	var mission := Mission.at(id) != "" and open and not resumes
	_mission.visible = mission and settings.skirmish
	mission = mission and not settings.skirmish and id != campaign.threat
	_start.text = "Resume battle" if resumes else "Fight" if settings.skirmish else "Defend" if id == campaign.threat else "Start mission" if mission else "Attack"
	_abandon.visible = resumes
	_state.visible = resumes or not open
	if campaign.won() and not settings.skirmish:
		_state.text = "All of Germany is in your hands."
		_state.add_theme_color_override("font_color", UiStyle.GOOD)
	elif mine and not open:
		_state.text = "In your hands."
		_state.add_theme_color_override("font_color", UiStyle.GOOD)
	elif not open:
		_state.text = Words.t("Behind the front line. Take %s first.") % Words.t(" or ").join(campaign.way_to(id).map(campaign.title))
		_state.add_theme_color_override("font_color", UiStyle.AMBER)
	elif resumes and waiting.battle.get("mission", {}):
		settings.map = id
		_state.text = Mission.news(waiting.battle.mission)
		_state.add_theme_color_override("font_color", UiStyle.AMBER)
	elif resumes:
		settings.map = id
		var sides: Dictionary = waiting.battle.sides
		_state.text = Words.t("Battle in progress. After %s you have %d tickets, the enemy has %d tickets.") % [
			UiStyle.clock(waiting.battle.clock), ceili(sides[campaign.side].tickets), ceili(sides[UnitCatalog.opponent(campaign.side)].tickets)]
		_state.add_theme_color_override("font_color", UiStyle.AMBER)
	else:
		settings.map = id
		_show_weather()
		if mission:
			_about.text = Mission.about(MapFile.open(id), id, campaign.side)
			_about.add_theme_color_override("font_color", UiStyle.AMBER)
		if id == campaign.threat and not settings.skirmish:
			_about.text = Words.t("%s is attacking. If you fight elsewhere first, this place falls.") % UnitCatalog.side_name(UnitCatalog.opponent(campaign.side))
			_about.add_theme_color_override("font_color", UiStyle.BAD)


func _show_reward(id: String) -> void:
	_reward.visible = Rewards.at(id) != "" and not settings.skirmish
	for part in _reward.get_children():
		_reward.remove_child(part)
		part.queue_free()
	if _reward.visible:
		_reward.add_child(RewardsRow.sign_of(Rewards.at(id), 18.0))
		var text := UiStyle.label(Rewards.about(id, map.campaign.side), 16, UiStyle.GOOD)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_reward.add_child(text)


func _resumes(id: String) -> bool:
	if waiting.is_empty() or waiting.map != id or waiting.side != map.campaign.side or (waiting.kind == "skirmish") != settings.skirmish:
		return false
	return settings.skirmish or map.campaign.can_fight(id)


## Null when the map cannot be read.
func _picture_of(id: String) -> Texture2D:
	if not _pictures.has(id):
		var battlefield := MapFile.open(id)
		if battlefield == null:
			return null
		var picture := battlefield.image("minimap")
		picture.resize(184, 184, Image.INTERPOLATE_LANCZOS)
		_pictures[id] = ImageTexture.create_from_image(picture)
	return _pictures[id]
