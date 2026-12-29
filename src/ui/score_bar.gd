class_name ScoreBar
extends Control
## Tickets of both sides, battle clock and who holds which point.

var battle: Battle
var _flash := {"nato": 0.0, "russia": 0.0}
var _seen := {"nato": 0.0, "russia": 0.0}


func setup(running: Battle) -> void:
	battle = running
	custom_minimum_size = Vector2(500, 84)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	for side: String in _flash:
		var now: float = battle.sides[side].tickets
		if _seen[side] - now > 3.0:
			_flash[side] = 1.0
		_seen[side] = now
		_flash[side] = move_toward(_flash[side], 0.0, delta * 1.6)
	queue_redraw()


func _draw() -> void:
	var wide := size.x
	draw_style_box(UiStyle.box(UiStyle.GLASS, 16), Rect2(0, 0, wide, 50))
	var middle := wide * 0.5
	var reach := middle - 118.0
	for side: String in ["nato", "russia"]:
		var left := side == "nato"
		var state: SideState = battle.sides[side]
		var colour: Color = UnitCatalog.FACTION_COLOURS[side]
		var share := clampf(state.tickets / SideState.START_TICKETS, 0.0, 1.0)
		var from := Vector2(16.0 if left else middle + 102.0, 31)
		draw_style_box(UiStyle.box(Color(0, 0, 0, 0.45), 4, Color.TRANSPARENT, 0), Rect2(from, Vector2(reach, 8)))
		var length := maxf(reach * share, 6.0)
		draw_style_box(UiStyle.box(colour.lightened(_flash[side] * 0.6), 4, Color.TRANSPARENT, 0), Rect2(from + Vector2(reach - length if left else 0.0, 0), Vector2(length, 8)))
		var mine := side == battle.player
		var title: String = UnitCatalog.side_name(side) + ("  ·  " + Words.t("YOU") if mine else "")
		draw_string(UiStyle.SEMIBOLD, Vector2(from.x, 24), title, HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, reach, 16, colour.lightened(0.45))
		var number := "%d" % ceilf(state.tickets)
		draw_string(UiStyle.BOLD, Vector2(middle - 98.0 if left else middle + 34.0, 36), number, HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT, 62, 28, Color.WHITE.lerp(UiStyle.BAD, _flash[side]))
	draw_string(UiStyle.SEMIBOLD, Vector2(middle - 40, 31), UiStyle.clock(battle.clock), HORIZONTAL_ALIGNMENT_CENTER, 80, 17, UiStyle.MUTED)
	var count := battle.points.size()
	for i in count:
		var point := battle.points[i]
		var at := Vector2(middle + (i - (count - 1) * 0.5) * 38.0, 66)
		var colour: Color = UnitCatalog.FACTION_COLOURS.get(point.owner, Color(0.45, 0.39, 0.56))
		draw_circle(at, 16.5, Color(UiStyle.INK, 0.8), true, -1.0, true)
		draw_circle(at, 13.5, colour.darkened(0.12), true, -1.0, true)
		if point.taking != "" and point.progress < 1.0 and point.progress > 0.0:
			draw_arc(at, 15.0, -PI / 2, -PI / 2 + TAU * point.progress, 32, UnitCatalog.FACTION_COLOURS[point.taking].lightened(0.3), 3.0, true)
		if point.contested:
			draw_arc(at, 18.0, 0, TAU, 32, Color(UiStyle.AMBER, 0.5 + 0.5 * sin(battle.clock * 7.0)), 2.0, true)
		draw_string(UiStyle.BOLD, at + Vector2(-12, 6), point.id, HORIZONTAL_ALIGNMENT_CENTER, 24, 17, Color.WHITE)
