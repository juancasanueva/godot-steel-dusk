class_name UnitCard
extends Button
## Buys one vehicle. Fills up from the bottom while supply is being saved.
## Before the battle it only arms the pointer, and the next tap on the map says where. Defences always do that.

var id: String
var battle: Battle
var control: PlayerControl

var _placed := false  ## Needs a place on the map.
var _portrait: Texture2D
var _shine := 0.0


func setup(unit_id: String, running: Battle, player: PlayerControl) -> void:
	id = unit_id
	battle = running
	control = player
	_portrait = UiStyle.portrait(id)
	_placed = battle.preparing or UnitCatalog.UNITS[id].get("fixed", false)
	battle.started.connect(func() -> void: _placed = UnitCatalog.UNITS[id].get("fixed", false))
	custom_minimum_size = Vector2(88, 104)
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "%s\n%s" % [UnitCatalog.title(id), UnitCatalog.about(id)]
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pressed.connect(_buy)


func _buy() -> void:
	if _placed:
		control.choose(id)
	elif battle.deploy(id):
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
	var price: float = battle.sides[def.faction].price(id)
	var ready_ := battle.deployment.refusal(id) == "" if _placed else battle.can_deploy(id)
	var armed := control.mode == id
	var frame := Rect2(Vector2.ZERO, size)
	var lift := 0.10 if is_hovered() and ready_ else 0.0
	draw_style_box(UiStyle.box(Color(0.21, 0.165, 0.31, 0.9).lightened(0.25 if armed else lift + _shine * 0.4) if ready_ or armed else Color(0.12, 0.09, 0.18, 0.84), 13,
		UiStyle.AMBER if armed else Color(UiStyle.AMBER, 0.75) if ready_ else UiStyle.LINE, 4 if armed else 2 if ready_ else 1), frame)
	var share := clampf(supply / price, 0.0, 1.0)
	if share < 1.0:
		draw_style_box(UiStyle.box(Color(1, 1, 1, 0.06), 12, Color.TRANSPARENT, 0), Rect2(2, 2 + (size.y - 4) * (1.0 - share), size.x - 4, (size.y - 4) * share))
	var width := size.x + 6.0
	draw_texture_rect(_portrait, Rect2(Vector2(-3, 9), Vector2(width, width * 2.0 / 3.0)), false, Color(1, 1, 1, 1.0 if ready_ else 0.42))
	var font := UiStyle.BOLD
	var cost := "%d" % price
	var tone := (UiStyle.GOOD if price < def.cost else UiStyle.AMBER) if ready_ else (UiStyle.MUTED if supply >= price else Color(1.0, 0.55, 0.5, 0.8))
	var cost_width := font.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 19.0
	var left := (size.x - cost_width) * 0.5
	draw_texture_rect(UiStyle.icon("supply"), Rect2(left, size.y - 25, 15, 15), false, tone)
	draw_string(font, Vector2(left + 19, size.y - 11), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, tone)
	var short := UnitCatalog.title(id)
	if short.length() > 12 and not def.get("fixed", false):
		short = short.split(" ")[0]
	var points := 13
	while points > 9 and UiStyle.SEMIBOLD.get_string_size(short, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > size.x - 8.0:
		points -= 1
	draw_string(UiStyle.SEMIBOLD, Vector2(4, 17), short, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8.0, points, UiStyle.TEXT if ready_ else UiStyle.MUTED)
	var number := battle.deployment.placed(id) if _placed else 0
	if number > 0:
		draw_string_outline(UiStyle.BOLD, Vector2(0, size.y - 32), "×%d" % number, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 7.0, 18, 6, UiStyle.INK)
		draw_string(UiStyle.BOLD, Vector2(0, size.y - 32), "×%d" % number, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 7.0, 18, Color.WHITE)
