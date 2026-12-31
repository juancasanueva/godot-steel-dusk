class_name SupportButton
extends Button
## Arms a support strike. The next tap on the map says where.

var id: String
var battle: Battle
var control: PlayerControl

var _icon: Texture2D


func setup(support_id: String, running: Battle, player: PlayerControl) -> void:
	id = support_id
	battle = running
	control = player
	_icon = UiStyle.icon(id)
	custom_minimum_size = Vector2(76, 76)
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "%s\n%s" % [Words.t(UnitCatalog.SUPPORTS[id].name), Words.t(UnitCatalog.SUPPORTS[id].hint)]
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pressed.connect(func() -> void:
		if battle.supports.can_call(control.side, id):
			control.set_mode("" if control.mode == id else id)
			if control.mode == id:
				control.hinted.emit(Words.t("%s: choose a place on the map") % Words.t(UnitCatalog.SUPPORTS[id].name))
		else:
			battle.sound.ui("denied", -10.0))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var def: Dictionary = UnitCatalog.SUPPORTS[id]
	var price: float = battle.sides[control.side].price(id)
	var wait := battle.supports.ready_in(control.side, id)
	var ready_ := battle.supports.can_call(control.side, id)
	var armed := control.mode == id
	var middle := size * 0.5
	var radius := size.x * 0.5 - 2.0
	draw_circle(middle, radius, UiStyle.AMBER if armed else (Color(0.23, 0.18, 0.34, 0.92) if ready_ else Color(0.13, 0.10, 0.19, 0.84)), true, -1.0, true)
	draw_arc(middle, radius, 0, TAU, 48, Color(UiStyle.AMBER, 0.8) if ready_ else UiStyle.LINE, 2.0, true)
	var tone := UiStyle.INK if armed else Color(1, 1, 1, 1.0 if ready_ else 0.35)
	draw_texture_rect(_icon, Rect2(middle - Vector2(17, 23), Vector2(34, 34)), false, tone)
	if wait > 0.0:
		draw_arc(middle, radius - 5.0, -PI / 2, -PI / 2 + TAU * (1.0 - wait / def.cooldown), 48, Color(1, 1, 1, 0.55), 4.0, true)
		draw_string(UiStyle.BOLD, Vector2(0, size.y - 13), "%d" % ceilf(wait), HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, UiStyle.TEXT)
	else:
		draw_string(UiStyle.BOLD, Vector2(0, size.y - 13), "%d" % price, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, UiStyle.INK if armed else UiStyle.GOOD if price < def.cost else UiStyle.AMBER)
