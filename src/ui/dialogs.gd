class_name Dialogs
extends RefCounted
## Modal panels: pause, settings, questions and the end of a battle.


## A dimmed full-screen layer with a centred card. Returns [layer, column to fill].
static func modal(title: String, colour := UiStyle.TEXT) -> Array:
	var layer := ColorRect.new()
	layer.color = Color(UiStyle.INK, 0.62)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.theme = UiStyle.theme()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(centre)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.box(Color(0.135, 0.10, 0.215, 0.96), 24, Color(UiStyle.LINE, 0.3), 1, 28))
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.custom_minimum_size.x = 380
	card.add_child(column)
	var heading := UiStyle.label(title, 38, colour, UiStyle.BOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	return [layer, column]


static func button(column: Container, text: String, action: Callable, main := false) -> Button:
	var out := UiStyle.primary(text) if main else Button.new()
	out.text = text
	out.custom_minimum_size.y = 58
	out.pressed.connect(action)
	column.add_child(out)
	return out


static func settings(preferences: Settings, changed: Callable, closed: Callable) -> Control:
	var parts := modal("Settings")
	var column: VBoxContainer = parts[1]
	column.custom_minimum_size.x = 480
	_slider(column, "Music", preferences.music, func(v: float) -> void:
		preferences.music = v
		changed.call())
	_slider(column, "Effects", preferences.effects, func(v: float) -> void:
		preferences.effects = v
		changed.call())
	choice(_row(column, "Graphics"), Settings.QUALITY_NAMES, preferences.quality, func(i: int) -> void:
		preferences.quality = i
		changed.call())
	_switch(column, "Place names", preferences.places, func(on: bool) -> void:
		preferences.places = on
		changed.call())
	_switch(column, "Lightning flashes", preferences.lightning, func(on: bool) -> void:
		preferences.lightning = on
		changed.call())
	if not DisplayServer.is_touchscreen_available():
		_switch(column, "Move the camera at the screen edge", preferences.edge_scroll, func(on: bool) -> void:
			preferences.edge_scroll = on
			changed.call())
	_switch(column, "Show the first-battle hints again", not preferences.taught, func(on: bool) -> void:
		preferences.taught = not on
		changed.call())
	button(column, "Done", closed, true)
	return parts[0]


static func _row(column: Container, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 46
	var name_ := UiStyle.label(text, 21)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_)
	column.add_child(row)
	return row


static func _slider(column: Container, text: String, value: float, changed: Callable) -> void:
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(250, 44)
	slider.value_changed.connect(changed)
	_row(column, text).add_child(slider)


static func _switch(column: Container, text: String, on: bool, changed: Callable) -> void:
	choice(_row(column, text), ["Off", "On"], int(on), func(i: int) -> void: changed.call(i == 1))


## A row of buttons of which exactly one is on.
static func choice(row: Container, names: Array, current: int, changed: Callable, colours: Array = []) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var group := ButtonGroup.new()
	for i in names.size():
		var option := Button.new()
		option.text = names[i]
		option.toggle_mode = true
		option.button_group = group
		option.button_pressed = i == current
		option.focus_mode = Control.FOCUS_NONE
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.custom_minimum_size.y = 46
		var tone: Color = colours[i] if i < colours.size() else UiStyle.AMBER
		var on := UiStyle.box(Color(tone, 0.92), 12, Color(1, 1, 1, 0.4), 1, 10)
		on.content_margin_left = 16
		on.content_margin_right = 16
		for state: String in ["pressed", "hover_pressed"]:
			option.add_theme_stylebox_override(state, on)
		for key: String in ["font_pressed_color", "font_hover_pressed_color"]:
			option.add_theme_color_override(key, UiStyle.INK)
		option.pressed.connect(changed.bind(i))
		box.add_child(option)
	row.add_child(box)
	return box


static func pause(actions: Dictionary, attribution: String) -> Control:
	var parts := modal("Paused")
	var column: VBoxContainer = parts[1]
	button(column, "Resume", actions.resume, true)
	button(column, "Settings", actions.settings)
	button(column, "Restart battle", actions.restart)
	button(column, "Campaign map", actions.leave)
	var credit := UiStyle.label(attribution, 13, UiStyle.MUTED, UiStyle.MEDIUM)
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(credit)
	return parts[0]


## The end of a battle of one kind: "attack", "defend" or "skirmish". `report` is what Campaign.settle() returned, `medals` what Medals.record() did.
static func finished(battle: Battle, winner: String, campaign: Campaign, kind: String, report: Dictionary, medals: Array[Dictionary], actions: Dictionary) -> Control:
	var won := winner == battle.player
	var defending := kind == "defend"
	var skirmish := kind == "skirmish"
	var all := won and campaign.won() and not skirmish
	var parts := modal("GERMANY IS YOURS" if all else "VICTORY" if won else "DEFEAT", UiStyle.AMBER if won else UiStyle.BAD)
	var column: VBoxContainer = parts[1]
	column.custom_minimum_size.x = 520
	column.add_theme_constant_override("separation", 9)
	var mine: SideState = battle.sides[battle.player]
	var theirs: SideState = battle.sides[UnitCatalog.opponent(battle.player)]
	var result := Words.t("%s is yours after %s")
	if not won:
		result = Words.t("%s was lost after %s")
	elif skirmish:
		result = Words.t("%s was won after %s")
	elif defending:
		result = Words.t("%s stays yours after %s")
	_line(column, result % [battle.data.meta.name, UiStyle.clock(battle.clock)], UiStyle.MUTED)
	if battle.mission:
		_line(column, battle.mission.outcome(winner), UiStyle.MUTED)
	if not skirmish:
		for news in _news(campaign, all, defending, report):
			_line(column, news[0], news[1])
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 4)
	column.add_child(grid)
	var rows: Array[Array] = [["", "You", "Enemy"], ["Vehicles destroyed", mine.kills, theirs.kills], ["Supply spent", int(mine.ledger.total("paid")), int(theirs.ledger.total("paid"))],
			["Damage dealt", int(mine.ledger.total("dealt")), int(theirs.ledger.total("dealt"))]]
	if not battle.mission:
		rows.append(["Tickets left", int(mine.tickets), int(theirs.tickets)])
	for row in rows:
		for i in 3:
			var cell := UiStyle.label(str(row[i]), 21, UiStyle.TEXT if i == 0 else UnitCatalog.FACTION_COLOURS[battle.player if i == 1 else UnitCatalog.opponent(battle.player)].lightened(0.35),
				UiStyle.SEMIBOLD if i == 0 else UiStyle.BOLD)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(cell)
	if not campaign.veterans.is_empty() and not skirmish:
		_line(column, "These veterans join your next battle:", UiStyle.MUTED)
		column.add_child(VeteransRow.of(campaign.veterans))
	if not medals.is_empty():
		column.add_child(MedalsView.news(medals))
	var again := skirmish or not (won or defending or campaign.threat != "")
	if again:
		button(column, "Fight again" if skirmish else "Try again", actions.restart, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	button(row, "Battle report", actions.report)
	button(row, "Campaign map" if again or not won else "Continue", actions.leave, not again)
	for each: Button in row.get_children():
		each.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if column.get_child_count() > 10:  # So much news that it would not fit on a phone.
		column.add_theme_constant_override("separation", 5)
	return parts[0]


## What the battle means for the front line, each with its colour.
static func _news(campaign: Campaign, all: bool, defending: bool, report: Dictionary) -> Array[Array]:
	var enemy: String = UnitCatalog.side_name(UnitCatalog.opponent(campaign.side))
	var out: Array[Array] = []
	if all:
		out.append(["The last place has fallen. The campaign is won.", UiStyle.MUTED])
	elif report.taken != "":
		out.append([Words.t("The front line moves. %d of %d places taken.") % [campaign.taken(), campaign.ids().size()], UiStyle.MUTED])
		if Rewards.at(report.taken) != "":
			out.append([Rewards.about(report.taken, campaign.side), UiStyle.GOOD])
	elif not defending:
		out.append(["The front line did not move.", UiStyle.MUTED])
	if report.lost != "" and not defending:
		out.append([Words.t("Nobody defended %s, and it fell to %s.") % [campaign.title(report.lost), enemy], UiStyle.BAD])
	if Rewards.at(report.lost) != "":
		out.append([Words.t("Reward lost: %s") % Rewards.title(report.lost), UiStyle.BAD])
	if report.threat != "":
		out.append([Words.t("%s strikes back and marches on %s.") % [enemy, campaign.title(report.threat)], UiStyle.BAD])
	if report.back:
		out.append([Words.t("Back from the hospital: %s") % ", ".join(report.back.map(func(veteran: Dictionary) -> String: return UnitCatalog.title(veteran.id))), UiStyle.GOOD])
	return out


static func _line(column: Container, text: String, colour: Color) -> void:
	var line := UiStyle.label(text, 21, colour)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(line)


## What a mission is about, before the player sets up.
static func briefing(battle: Battle, act: Callable) -> Control:
	var parts := modal(battle.mission.title())
	for text in battle.mission.briefing():
		_note(parts[1], text, UiStyle.TEXT if parts[1].get_child_count() < 2 else UiStyle.MUTED)
	button(parts[1], "Set up your force", act, true)
	return parts[0]


static func message(title: String, text: String, act: Callable, label := "Back") -> Control:
	var parts := modal(title)
	_note(parts[1], text)
	button(parts[1], label, act, true)
	return parts[0]


static func _note(column: Container, text: String, colour := UiStyle.MUTED) -> void:
	var line := UiStyle.label(text, 21, colour)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(line)


static func confirm(title: String, text: String, yes: String, act: Callable, back: Callable, no := "Keep playing") -> Control:
	var parts := modal(title)
	var column: VBoxContainer = parts[1]
	_note(column, text)
	button(column, no, back, true)
	button(column, yes, act)
	return parts[0]
