class_name GroupButton
extends Button
## One group of vehicles: its number, who is in it and how healthy they are. A tap calls it, and holding the button changes it.

signal held

const SIZE := Vector2(68, 60)
const HOLD := 0.45  ## Seconds, a little longer than on the map, because it changes something.
const SHOWS := 0.12  ## Before that, it could still be a tap.

var number: int
var control: PlayerControl

var _looks := {}  ## By whether the group is selected.
var _down := -1.0  ## Seconds since it was pressed, or less than 0.


func setup(player: PlayerControl, group: int) -> void:
	control = player
	number = group
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE
	tooltip_text = Words.t("Group %d: click to select it, twice to go there, hold to change it") % number
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_looks[false] = UiStyle.box(UiStyle.GLASS, 14, UiStyle.LINE)
	_looks[true] = UiStyle.box(Color(0.40, 0.31, 0.55, 0.95), 14, UiStyle.AMBER, 2)
	gui_input.connect(_on_touched)
	pressed.connect(func() -> void:
		if _down >= 0.0:
			control.recall(number)
		_down = -1.0)


## Not button_down: it stays silent once after the button was hidden under a finger, like when holding it dissolves the group.
func _on_touched(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_down = 0.0


## A finger that goes up during a pause is never reported.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_down = -1.0


func _process(delta: float) -> void:
	queue_redraw()
	if _down < 0.0:
		return
	if not get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]:
		_down = 0.0
		return
	_down += delta
	if _down > HOLD:
		_down = -1.0
		held.emit()


func _draw() -> void:
	var members := control.groups.of(number)
	if members.is_empty():
		return
	draw_style_box(_looks[control.groups.is_group(number, control.selection)], Rect2(Vector2.ZERO, size))
	draw_texture_rect(UiStyle.portrait(_most(members)), Rect2(11, 6, 57, 38), false)
	if _down > SHOWS:
		draw_rect(Rect2(3, 3, (size.x - 6) * (_down - SHOWS) / (HOLD - SHOWS), size.y - 6), Color(UiStyle.AMBER, 0.35))
	_write(Vector2(7, 23), str(number), HORIZONTAL_ALIGNMENT_LEFT, 24, UiStyle.AMBER)
	if members.size() > 1:
		_write(Vector2(0, 47), "×%d" % members.size(), HORIZONTAL_ALIGNMENT_RIGHT, 16, Color.WHITE)
	var health: float = members.reduce(func(sum: float, unit: Unit) -> float: return sum + unit.health / unit.max_health, 0.0) / members.size()
	draw_rect(Rect2(8, size.y - 9, size.x - 16, 4), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(8, size.y - 9, (size.x - 16) * health, 4), UiStyle.BAD.lerp(UiStyle.GOOD, health))


func _write(at: Vector2, words: String, side: HorizontalAlignment, height: int, colour: Color) -> void:
	draw_string_outline(UiStyle.BOLD, at, words, side, size.x - 8, height, 7, UiStyle.INK)
	draw_string(UiStyle.BOLD, at, words, side, size.x - 8, height, colour)


## The kind of vehicle that there is most of.
static func _most(members: Array[Unit]) -> String:
	var counts := {}
	for unit in members:
		counts[unit.id] = counts.get(unit.id, 0) + 1
	return counts.keys().reduce(func(best: String, id: String) -> String: return id if counts[id] > counts[best] else best)
