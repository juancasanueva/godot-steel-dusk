class_name MedalsView
extends RefCounted
## All medals, with what each asks for and how far the player has come.

const LEVELS: Array[String] = ["", "Bronze", "Silver", "Gold"]


static func page(medals: Medals, closed: Callable) -> Control:
	var parts := Dialogs.modal(Words.t("Medals: %d of %d") % [medals.earned(), Medals.LIST.size()])
	var column: VBoxContainer = parts[1]
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for id: String in Medals.LIST:
		grid.add_child(_card(medals, id))
	Dialogs.button(column, "Done", closed, true)
	return parts[0]


static func _card(medals: Medals, id: String) -> Control:
	var medal: Dictionary = Medals.LIST[id]
	var level := medals.level(id)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 84)
	card.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.GLASS_SOFT if level > 0 else Color(UiStyle.GLASS_SOFT, 0.25), 14, UiStyle.LINE, 1, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	row.add_child(MedalBadge.of(id, level))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", -1)
	row.add_child(texts)
	texts.add_child(UiStyle.label(medal.name, 19, UiStyle.TEXT if level > 0 else UiStyle.MUTED, UiStyle.BOLD))
	var about := UiStyle.label(medal.text, 15, UiStyle.MUTED, UiStyle.MEDIUM)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(about)
	if medal.goals.back() > 1:
		var goal := medals.next_goal(id)
		texts.add_child(UiStyle.label("%d / %d" % [mini(medals.count(id), goal), goal], 15, UiStyle.AMBER if level > 0 else UiStyle.MUTED))
	return card


## The medals that a battle has just earned, side by side.
static func news(earned: Array[Dictionary]) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	for entry in earned:
		var medal: Dictionary = Medals.LIST[entry.id]
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		column.add_child(MedalBadge.of(entry.id, entry.level, 58.0))
		for line: Array in [[medal.name, UiStyle.TEXT], [LEVELS[entry.level] if medal.goals.size() > 1 else "", UiStyle.MUTED]]:
			var label := UiStyle.label(line[0], 15, line[1])
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(label)
		row.add_child(column)
	return row
