class_name UiStyle
extends RefCounted
## Fonts, colours and small factories shared by the whole interface.

const INK := Color(0.105, 0.078, 0.165)
const GLASS := Color(0.125, 0.090, 0.200, 0.82)
const GLASS_SOFT := Color(0.20, 0.155, 0.300, 0.72)
const LINE := Color(0.86, 0.78, 1.0, 0.16)
const TEXT := Color(0.965, 0.945, 1.0)
const MUTED := Color(0.735, 0.675, 0.855)
const AMBER := Color(1.0, 0.765, 0.42)
const GOOD := Color(0.47, 0.93, 0.62)
const BAD := Color(1.0, 0.42, 0.38)

const MEDIUM := preload("res://assets/fonts/BarlowSemiCondensed-Medium.ttf")
const SEMIBOLD := preload("res://assets/fonts/BarlowSemiCondensed-SemiBold.ttf")
const BOLD := preload("res://assets/fonts/BarlowSemiCondensed-Bold.ttf")
const NOTO := {"ru": preload("res://assets/fonts/NotoSans.ttf"), "zh": preload("res://assets/fonts/NotoSansSC.ttf"), "ja": preload("res://assets/fonts/NotoSansJP.ttf"), "ko": preload("res://assets/fonts/NotoSansKR.ttf")}

const KIND_COLOURS := {"worship": Color(0.72, 0.55, 1.0), "culture": Color(1.0, 0.50, 0.66), "transit": Color(0.36, 0.64, 1.0),
	"civic": Color(0.60, 0.68, 0.90), "home": Color(1.0, 0.70, 0.42), "park": Color(0.40, 0.82, 0.52), "health": Color(1.0, 0.44, 0.44),
	"food": Color(1.0, 0.62, 0.30), "shop": Color(0.34, 0.80, 0.80)}

static var _theme: Theme


static func icon(name: String) -> Texture2D:
	return load("res://assets/icons/ui/%s.svg" % name)


## Characters that Barlow lacks. Chinese and Japanese draw many of them differently, so the spoken language comes first.
static func speak(language: String) -> void:
	var others: Array[Font] = []
	for key: String in NOTO:
		others.insert(0 if key == language else others.size(), NOTO[key])
	for font: FontFile in [MEDIUM, SEMIBOLD, BOLD]:
		font.fallbacks = others


static func flag(language: String) -> Texture2D:
	return load("res://assets/icons/flags/%s.svg" % language)


## Both sides use the same models for their defences, but each has pictures in its own colour.
static func portrait(id: String) -> Texture2D:
	var model := UnitCatalog.model_of(id)
	return load("res://assets/icons/units/%s.png" % (model + "_russia" if model != id and UnitCatalog.UNITS[id].faction == "russia" else model))


static func box(colour: Color, radius := 14, border := LINE, width := 1, padding := 0) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = colour
	out.set_corner_radius_all(radius)
	out.corner_detail = 6
	out.border_color = border
	out.set_border_width_all(width)
	out.set_content_margin_all(padding)
	return out


static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	_theme.default_font = SEMIBOLD
	_theme.default_font_size = 20
	_theme.set_color("font_color", "Label", TEXT)
	for state: Array in [["normal", GLASS_SOFT, LINE], ["hover", Color(0.29, 0.23, 0.42, 0.85), Color(1, 1, 1, 0.3)],
			["pressed", Color(0.40, 0.31, 0.55, 0.95), AMBER], ["disabled", Color(0.14, 0.11, 0.20, 0.6), Color(1, 1, 1, 0.06)]]:
		var style := box(state[1], 14, state[2], 1)
		style.content_margin_left = 20
		style.content_margin_right = 20
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		_theme.set_stylebox(state[0], "Button", style)
	_theme.set_stylebox("hover_pressed", "Button", _theme.get_stylebox("pressed", "Button"))
	var focus := box(Color.TRANSPARENT, 14, Color(1, 1, 1, 0.5), 2)
	focus.draw_center = false
	_theme.set_stylebox("focus", "Button", focus)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		_theme.set_color(key, "Button", TEXT)
	_theme.set_color("font_disabled_color", "Button", Color(TEXT, 0.35))
	_theme.set_stylebox("panel", "PanelContainer", box(GLASS, 18, LINE, 1, 16))
	var groove := box(Color(0, 0, 0, 0.4), 5, Color.TRANSPARENT, 0)
	groove.content_margin_top = 5
	groove.content_margin_bottom = 5
	_theme.set_stylebox("slider", "HSlider", groove)
	var fill := box(AMBER, 5, Color.TRANSPARENT, 0)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	_theme.set_stylebox("grabber_area", "HSlider", fill)
	_theme.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := _disc(30, Color.WHITE)
	for key: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_theme.set_icon(key, "HSlider", knob)
	_theme.set_stylebox("background", "ProgressBar", groove)
	_theme.set_stylebox("fill", "ProgressBar", fill)
	return _theme


static func _disc(size: int, colour: Color) -> Texture2D:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * size * 0.5)
			image.set_pixel(x, y, Color(colour, clampf(size * 0.5 - r, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


static func label(text: String, size := 20, colour := TEXT, font: Font = SEMIBOLD) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_override("font", font)
	out.add_theme_font_size_override("font_size", size)
	out.add_theme_color_override("font_color", colour)
	return out


## Primary action: warm like the street lamps.
static func primary(text: String) -> Button:
	var out := Button.new()
	out.text = text
	out.add_theme_font_override("font", BOLD)
	out.add_theme_font_size_override("font_size", 26)
	for state: Array in [["normal", AMBER], ["hover", AMBER.lightened(0.18)], ["pressed", AMBER.darkened(0.15)], ["disabled", Color(AMBER, 0.3)]]:
		var style := box(state[1], 16, Color(1, 1, 1, 0.35), 1, 14)
		style.content_margin_left = 34
		style.content_margin_right = 34
		out.add_theme_stylebox_override(state[0], style)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		out.add_theme_color_override(key, INK)
	return out


static func icon_button(name: String, size := 60, hint := "") -> Button:
	var out := Button.new()
	out.icon = icon(name)
	out.expand_icon = true
	out.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.custom_minimum_size = Vector2(size, size)
	out.tooltip_text = hint
	out.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var style: StyleBoxFlat = theme().get_stylebox(state, "Button").duplicate()
		style.set_content_margin_all(size * 0.23)
		out.add_theme_stylebox_override(state, style)
	return out


## Insets that keep the interface clear of notches and the home bar, in canvas units: left, top, right, bottom.
static func safe_insets(node: Node) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var window := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var factor := node.get_viewport().get_visible_rect().size / window
	return Vector4(maxf(safe.position.x, 0.0) * factor.x, maxf(safe.position.y, 0.0) * factor.y,
		maxf(window.x - safe.end.x, 0.0) * factor.x, maxf(window.y - safe.end.y, 0.0) * factor.y)


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
