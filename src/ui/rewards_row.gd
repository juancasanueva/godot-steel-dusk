class_name RewardsRow
extends PanelContainer
## What the places of the campaign give in this battle, each as a sign and a number.


static func of(rewards: Dictionary) -> RewardsRow:
	var out := RewardsRow.new()
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.size_flags_horizontal = Control.SIZE_SHRINK_END
	var style := UiStyle.box(UiStyle.GLASS, 14, UiStyle.LINE, 1, 7)
	style.content_margin_left = 12
	style.content_margin_right = 14
	out.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	out.add_child(row)
	for kind: String in Rewards.KINDS:
		if rewards.has(kind):
			var chip := HBoxContainer.new()
			chip.add_theme_constant_override("separation", 5)
			chip.add_child(sign_of(kind, 18.0))
			chip.add_child(UiStyle.label(Rewards.amount(kind, rewards[kind]), 17, UiStyle.TEXT))
			row.add_child(chip)
	return out


static func sign_of(kind: String, size_: float) -> TextureRect:
	var out := TextureRect.new()
	out.texture = UiStyle.icon(Rewards.KINDS[kind].icon) if kind != "" else null
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.custom_minimum_size = Vector2(size_, size_)
	out.modulate = UiStyle.GOOD
	return out
