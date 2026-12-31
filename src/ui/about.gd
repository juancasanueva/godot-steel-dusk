class_name AboutView
extends RefCounted
## Version, credits and licences. The licences of the engine and of the font have to travel with every copy of the game.

const AUTHOR := "Juan Casanueva"
const MORE_GAMES := "https://apps.apple.com/developer/juan-casanueva/id427769040"
const PRIVACY := "https://steel-dusk.juancasanueva.com/privacy"  ## App Store Connect names the same address.
const FONT_LICENCE := "res://assets/fonts/OFL.txt"

const CREDITS: Array[Dictionary] = [
	{"title": "Map data", "text": "© OpenStreetMap contributors, ODbL", "link": "https://www.openstreetmap.org/copyright"},
	{"title": "Districts", "text": "© BKG (2026) dl-de/by-2-0, VG2500, changed", "link": "https://www.govdata.de/dl-de/by-2-0"},
	{"title": "Borders, rivers and roads", "text": "Natural Earth", "link": "https://www.naturalearthdata.com"},
	{"title": "Elevation", "text": "Terrain Tiles, Mapzen, AWS open data", "link": "https://registry.opendata.aws/terrain-tiles/"},
	{"title": "Engine", "text": "Godot Engine, MIT licence", "link": "https://godotengine.org"},
	{"title": "Font", "text": "Barlow Semi Condensed, Noto Sans, SIL OFL 1.1", "link": "https://github.com/jpt/barlow"},
]


static func page(licences: Callable, closed: Callable) -> Control:
	var parts := Dialogs.modal("STEEL DUSK")
	var column: VBoxContainer = parts[1]
	column.custom_minimum_size.x = 820
	_centred(column, Words.t("Version %s") % ProjectSettings.get_setting("application/config/version"), 20, UiStyle.AMBER)
	_centred(column, Words.t("Tank battles over real German cities, towns and fields.\nMade by %s.") % AUTHOR, 20, UiStyle.TEXT)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	for credit in CREDITS:
		grid.add_child(_credit(credit))
	_centred(column, "Vehicles, props, icons, sounds and music were made for this game.", 17, UiStyle.MUTED)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	for button: Button in [Dialogs.button(row, "Licences", licences), Dialogs.button(row, "Privacy policy", open_privacy), Dialogs.button(row, "More Games", open_store), Dialogs.button(row, "Done", closed, true)]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return parts[0]


## The other games and apps in the App Store.
static func open_store() -> void:
	OS.shell_open(MORE_GAMES)


static func open_privacy() -> void:
	OS.shell_open(PRIVACY)


static func licences(back: Callable) -> Control:
	var parts := Dialogs.modal("Licences")
	var column: VBoxContainer = parts[1]
	column.custom_minimum_size.x = 820
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 470
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 18)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(texts)
	for text in licence_texts():
		var label := UiStyle.label(text, 16, UiStyle.MUTED, UiStyle.MEDIUM)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(label)
	Dialogs.button(column, "Back", back, true)
	return parts[0]


## The game's own parts first, then everything the engine is built from.
static func licence_texts() -> PackedStringArray:
	var out := PackedStringArray()
	out.append("GODOT ENGINE\n\n" + Engine.get_license_text().strip_edges())
	out.append("BARLOW SEMI CONDENSED\n\n" + FileAccess.get_file_as_string(FONT_LICENCE).strip_edges())
	out.append("PARTS OF GODOT ENGINE")
	for component: Dictionary in Engine.get_copyright_info():
		var lines := PackedStringArray([component.name])
		for part: Dictionary in component.parts:
			for holder: String in part.copyright:
				if not lines.has("© " + holder):
					lines.append("© " + holder)
			if not lines.has("Licence: " + part.license):
				lines.append("Licence: " + part.license)
		out.append("\n".join(lines))
	var known := Engine.get_license_info()
	for id: String in known:
		out.append("%s\n\n%s" % [id, String(known[id]).strip_edges()])
	return out


static func _centred(column: Container, text: String, size: int, colour: Color) -> void:
	var line := UiStyle.label(text, size, colour)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(line)


## A button that opens the source of a credit in the browser.
static func _credit(credit: Dictionary) -> Button:
	var out := Button.new()
	out.custom_minimum_size.y = 66
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.focus_mode = Control.FOCUS_NONE
	out.icon = UiStyle.icon("link")
	out.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	out.add_theme_constant_override("icon_max_width", 20)
	out.add_theme_color_override("icon_normal_color", UiStyle.MUTED)
	out.pressed.connect(func() -> void: OS.shell_open(credit.link))
	var texts := VBoxContainer.new()
	texts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texts.offset_left = 18
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(UiStyle.label(credit.title, 19))
	texts.add_child(UiStyle.label(credit.text, 16, UiStyle.MUTED, UiStyle.MEDIUM))
	out.add_child(texts)
	return out
