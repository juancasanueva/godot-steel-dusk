class_name VeteransRow
extends HBoxContainer
## The vehicles that join the next battle, each with the stars of its rank.


static func of(veterans: Array[Dictionary]) -> VeteransRow:
	var out := VeteransRow.new()
	out.add_theme_constant_override("separation", 12)
	out.alignment = BoxContainer.ALIGNMENT_CENTER
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for veteran in veterans:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 1)
		for i: int in veteran.rank:
			var star := TextureRect.new()
			star.texture = UiStyle.icon("rank")
			star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			star.custom_minimum_size = Vector2(13, 13)
			star.modulate = UiStyle.AMBER
			chip.add_child(star)
		chip.add_child(UiStyle.label(" " + UnitCatalog.UNITS[veteran.id].name, 15, UiStyle.TEXT))
		out.add_child(chip)
	return out
