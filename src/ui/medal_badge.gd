class_name MedalBadge
extends Control
## A medal on its ribbon: bronze, silver or gold, or an empty outline while it is not earned.

const METALS: Array[Color] = [Color(0.36, 0.30, 0.47), Color(0.85, 0.54, 0.33), Color(0.80, 0.84, 0.92), Color(1.0, 0.80, 0.36)]

var level := 0

var _picture: Texture2D


static func of(id: String, at_level: int, size_ := 64.0) -> MedalBadge:
	var out := MedalBadge.new()
	out.level = at_level
	out._picture = UiStyle.icon(Medals.LIST[id].icon)
	out.custom_minimum_size = Vector2(size_ * 0.8, size_)
	out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


func _draw() -> void:
	var tall := custom_minimum_size.y
	var middle := Vector2(size.x * 0.5, tall * 0.62)
	var radius := tall * 0.36
	var metal := METALS[level]
	var half := tall * 0.19
	for i in 3:
		var tone: Color = [UnitCatalog.FACTION_COLOURS.nato, UiStyle.TEXT, UnitCatalog.FACTION_COLOURS.russia][i]
		draw_rect(Rect2(middle.x - half + i * half * 2.0 / 3.0, 0, half * 2.0 / 3.0 + 0.5, middle.y), tone.darkened(0.12) if level > 0 else Color(tone, 0.13))
	draw_circle(middle, radius, metal.darkened(0.45), true, -1.0, true)
	draw_circle(middle, radius * 0.92, metal if level > 0 else metal.darkened(0.35), true, -1.0, true)
	draw_circle(middle, radius * 0.75, metal.darkened(0.16 if level > 0 else 0.45), true, -1.0, true)
	if level > 0:
		draw_arc(middle, radius * 0.84, PI * 1.05, PI * 1.6, 16, Color(1, 1, 1, 0.65), radius * 0.09, true)
	var reach := radius * 0.5
	draw_texture_rect(_picture, Rect2(middle - Vector2.ONE * reach, Vector2.ONE * reach * 2.0), false, UiStyle.INK if level > 0 else Color(1, 1, 1, 0.3))
