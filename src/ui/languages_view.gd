class_name LanguagesView
extends RefCounted
## The languages of the game, each with its flag and its own name.

const IN_A_ROW := 7


static func page(spoken: String, chosen: Callable, closed: Callable) -> Control:
	var parts := Dialogs.modal("Language")
	var column: VBoxContainer = parts[1]
	var row: HBoxContainer
	for language: String in Words.LANGUAGES:
		if row == null or row.get_child_count() == IN_A_ROW:
			row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 12)
			column.add_child(row)
		row.add_child(_card(language, language == spoken, chosen.bind(language)))
	Dialogs.button(column, "Back", closed)
	return parts[0]


static func _card(language: String, current: bool, action: Callable) -> Button:
	var out := Button.new()
	out.text = Words.LANGUAGES[language]
	out.icon = UiStyle.flag(language)
	out.expand_icon = true
	out.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	out.custom_minimum_size = Vector2(144, 142)
	out.focus_mode = Control.FOCUS_NONE
	out.add_theme_font_size_override("font_size", 21)
	out.add_theme_constant_override("h_separation", 8)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var lit := current or state != "normal"
		out.add_theme_stylebox_override(state, UiStyle.box(Color(UiStyle.AMBER, 0.2) if current else UiStyle.GLASS_SOFT.lightened(0.12 if lit else 0.0),
			16, UiStyle.AMBER if lit else UiStyle.LINE, 3 if current else 1, 12))
	if current:
		out.add_theme_color_override("font_color", UiStyle.AMBER)
		out.add_theme_color_override("font_hover_color", UiStyle.AMBER)
	out.pressed.connect(action)
	return out
