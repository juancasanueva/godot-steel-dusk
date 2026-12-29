class_name UnitCard
extends Button
## Buys one vehicle. Fills up from the bottom while supply is being saved.

var id: String
var battle: Battle

var _portrait: Texture2D
var _shine := 0.0


func setup(unit_id: String, running: Battle) -> void:
	id = unit_id
	battle = running
	_portrait = UiStyle.portrait(id)
	custom_minimum_size = Vector2(88, 104)
	focus_mode = Control.FOCUS_NONE
	var def: Dictionary = UnitCatalog.UNITS[id]
	tooltip_text = "%s\n%s" % [def.name, Words.t(UnitCatalog.ROLE_NAMES[def.role])]
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pressed.connect(_buy)


func _buy() -> void:
	if battle.deploy(id):
		_shine = 1.0
		battle.sound.ui("deploy", -6.0)
	else:
		battle.sound.ui("denied", -10.0)


func _process(delta: float) -> void:
	_shine = move_toward(_shine, 0.0, delta * 2.5)
	queue_redraw()


func _draw() -> void:
	var def: Dictionary = UnitCatalog.UNITS[id]
	var supply: float = battle.sides[def.faction].supply
	var ready_ := battle.can_deploy(id)
	var frame := Rect2(Vector2.ZERO, size)
	var lift := 0.10 if is_hovered() and ready_ else 0.0
	draw_style_box(UiStyle.box(Color(0.21, 0.165, 0.31, 0.9).lightened(lift + _shine * 0.4) if ready_ else Color(0.12, 0.09, 0.18, 0.84), 13,
		Color(UiStyle.AMBER, 0.75) if ready_ else UiStyle.LINE, 2 if ready_ else 1), frame)
	var share := clampf(supply / def.cost, 0.0, 1.0)
	if share < 1.0:
		draw_style_box(UiStyle.box(Color(1, 1, 1, 0.06), 12, Color.TRANSPARENT, 0), Rect2(2, 2 + (size.y - 4) * (1.0 - share), size.x - 4, (size.y - 4) * share))
	var width := size.x + 6.0
	draw_texture_rect(_portrait, Rect2(Vector2(-3, 9), Vector2(width, width * 2.0 / 3.0)), false, Color(1, 1, 1, 1.0 if ready_ else 0.42))
	var font := UiStyle.BOLD
	var cost := str(def.cost)
	var tone := UiStyle.AMBER if ready_ else (UiStyle.MUTED if supply >= def.cost else Color(1.0, 0.55, 0.5, 0.8))
	var cost_width := font.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 19.0
	var left := (size.x - cost_width) * 0.5
	draw_texture_rect(UiStyle.icon("supply"), Rect2(left, size.y - 25, 15, 15), false, tone)
	draw_string(font, Vector2(left + 19, size.y - 11), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, tone)
	var short: String = def.name.split(" ")[0] if def.name.length() > 12 else def.name
	draw_string(UiStyle.SEMIBOLD, Vector2(0, 17), short, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, UiStyle.TEXT if ready_ else UiStyle.MUTED)
