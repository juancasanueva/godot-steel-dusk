class_name SelectionPanel
extends PanelContainer
## What is selected, grouped by type. Tapping a type keeps only those vehicles.

var control: PlayerControl

var _row: HBoxContainer
var _title: Label
var _groups := {}


func setup(player: PlayerControl) -> void:
	control = player
	add_theme_stylebox_override("panel", UiStyle.box(UiStyle.GLASS, 16, UiStyle.LINE, 1, 9))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	add_child(column)
	_title = UiStyle.label("", 16, UiStyle.MUTED)
	column.add_child(_title)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	column.add_child(_row)
	control.selection_changed.connect(refresh)
	refresh()


func refresh() -> void:
	visible = not control.selection.is_empty()
	for child in _row.get_children():
		child.queue_free()
	_groups.clear()
	for unit in control.selection:
		if not _groups.has(unit.id):
			_groups[unit.id] = []
		_groups[unit.id].append(unit)
	if _groups.size() == 1:
		var id: String = _groups.keys()[0]
		_title.text = UnitCatalog.title(id) if UnitCatalog.UNITS[id].get("fixed", false) else "%s  ·  %s" % [UnitCatalog.title(id), UnitCatalog.about(id)]
	else:
		_title.text = Words.t("%d vehicles") % control.selection.size()
	for id: String in _groups:
		var units: Array = _groups[id]
		var chip := Button.new()
		chip.custom_minimum_size = Vector2(74, 54)
		chip.focus_mode = Control.FOCUS_NONE
		chip.pressed.connect(func() -> void:
			var only: Array[Unit] = []
			only.assign(units.filter(func(u: Variant) -> bool: return is_instance_valid(u) and u.alive))
			control.select(only))
		chip.draw.connect(_draw_chip.bind(chip, id, units))
		_row.add_child(chip)


func _process(_delta: float) -> void:
	for chip in _row.get_children():
		chip.queue_redraw()


func _draw_chip(chip: Button, id: String, units: Array) -> void:
	chip.draw_texture_rect(UiStyle.portrait(id), Rect2(2, 0, 70, 46.7), false)
	var health := 0.0
	var alive := 0
	for unit: Variant in units:
		if is_instance_valid(unit) and unit.alive:
			health += unit.health / unit.max_health
			alive += 1
	if alive == 0:
		return
	health /= alive
	chip.draw_rect(Rect2(7, 45, 60, 4), Color(0, 0, 0, 0.55))
	chip.draw_rect(Rect2(7, 45, 60 * health, 4), UiStyle.BAD.lerp(UiStyle.GOOD, health))
	if alive > 1:
		chip.draw_string_outline(UiStyle.BOLD, Vector2(0, 18), "×%d" % alive, HORIZONTAL_ALIGNMENT_RIGHT, 68, 17, 6, UiStyle.INK)
		chip.draw_string(UiStyle.BOLD, Vector2(0, 18), "×%d" % alive, HORIZONTAL_ALIGNMENT_RIGHT, 68, 17, Color.WHITE)
