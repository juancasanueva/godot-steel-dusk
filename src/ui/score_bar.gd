class_name ScoreBar
extends Control
## Tickets of both sides, battle clock and who holds which point. In a mission its goal and the countdown take the place of the tickets.

const CONVOY := {"gathers": "The convoy sets off soon", "drives": "The convoy is on its way", "waits": "The convoy sees enemies ahead", "shut": "Take %s for the convoy", "halted": "The convoy waits for your order"}

var battle: Battle
var _truck := UiStyle.icon("truck")
var _flash := {"nato": 0.0, "russia": 0.0}
var _seen := {"nato": 0.0, "russia": 0.0}


func setup(running: Battle) -> void:
	battle = running
	custom_minimum_size = Vector2(500, 84)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if battle.mission is ConvoyMission:
		custom_minimum_size.y = 98
		var button := ConvoyButton.new()
		add_child(button)
		button.setup(battle.mission)
		button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)


func _process(delta: float) -> void:
	for side: String in _flash:
		var now: float = battle.sides[side].tickets
		if _seen[side] - now > 3.0:
			_flash[side] = 1.0
		_seen[side] = now
		_flash[side] = move_toward(_flash[side], 0.0, delta * 1.6)
	queue_redraw()


func _draw() -> void:
	draw_style_box(UiStyle.box(UiStyle.GLASS, 16), Rect2(0, 0, size.x, 50))
	if battle.mission is BridgeMission:
		_draw_bridge(battle.mission)
	elif battle.mission is ConvoyMission:
		_draw_convoy(battle.mission)
	else:
		_draw_tickets()
	_draw_points()


## What to do now, how much time is left for it, and when the next waves come.
func _draw_bridge(mission: BridgeMission) -> void:
	var lost := mission.goal.owner != mission.side
	var struggle := lost or mission.goal.contested or mission.goal.progress < 1.0
	var beat := 0.5 + 0.5 * sin(battle.clock * 7.0)
	var text := "Take the bridge back" if lost else "The bridge is under attack" if struggle else "Hold the bridge until help arrives"
	var time := mission.grace if mission.lost() else mission.left
	var tone: Color = UiStyle.BAD if lost else UiStyle.AMBER if struggle else UiStyle.TEXT
	var reach := _reach()
	draw_string(UiStyle.SEMIBOLD, Vector2(18, 25), Words.t(text), HORIZONTAL_ALIGNMENT_LEFT, reach, fitting(Words.t(text)), tone.lerp(Color.WHITE, beat * 0.4 if lost else 0.0))
	draw_string(UiStyle.BOLD, Vector2(size.x - 98.0, 36), UiStyle.clock(ceilf(time)), HORIZONTAL_ALIGNMENT_RIGHT, 82, 30, UiStyle.BAD.lerp(Color.WHITE, beat) if mission.lost() else Color.WHITE)
	var from := Vector2(18, 34)
	var share := mission.grace / BridgeMission.GRACE if mission.lost() else 1.0 - mission.left / BridgeMission.TIME
	draw_style_box(UiStyle.box(Color(0, 0, 0, 0.45), 4, Color.TRANSPARENT, 0), Rect2(from, Vector2(reach, 8)))
	draw_style_box(UiStyle.box(UiStyle.BAD if mission.lost() else UnitCatalog.FACTION_COLOURS[mission.side], 4, Color.TRANSPARENT, 0), Rect2(from, Vector2(maxf(reach * share, 6.0), 8)))
	if not mission.lost():
		for wave in BridgeMission.WAVES:
			if wave.time > BridgeMission.TIME - mission.left:
				draw_circle(from + Vector2(reach * wave.time / BridgeMission.TIME, 4), 4.0, UnitCatalog.FACTION_COLOURS[UnitCatalog.opponent(mission.side)].lightened(0.15), true, -1.0, true)


## What the convoy is doing, how much time is left for it, where it is on its road, and how its trucks fare.
func _draw_convoy(mission: ConvoyMission) -> void:
	var state := mission.state()
	var text := Words.t(CONVOY[state])
	if state == "shut":
		text = text % mission.focus().title
	elif mission.will == ConvoyMission.Will.DASH:
		text = Words.t("The convoy breaks through")
	var beat := 0.5 + 0.5 * sin(battle.clock * 7.0)
	var late := mission.left < ConvoyMission.SOON
	var reach := _reach()
	draw_string(UiStyle.SEMIBOLD, Vector2(18, 25), text, HORIZONTAL_ALIGNMENT_LEFT, reach, fitting(text), UiStyle.TEXT if state in ["gathers", "drives"] else UiStyle.AMBER)
	draw_string(UiStyle.BOLD, Vector2(size.x - 98.0, 36), UiStyle.clock(ceilf(mission.leaves if state == "gathers" else mission.left)), HORIZONTAL_ALIGNMENT_RIGHT, 82, 30,
		UiStyle.MUTED if state == "gathers" else UiStyle.BAD.lerp(Color.WHITE, beat) if late else Color.WHITE)
	var from := Vector2(18, 34)
	var whole := float(mission.road.size() - 1)
	draw_style_box(UiStyle.box(Color(0, 0, 0, 0.45), 4, Color.TRANSPARENT, 0), Rect2(from, Vector2(reach, 8)))
	if not mission.trucks.is_empty():
		var come := mission.place_at(mission.trucks[0].position) / whole
		draw_style_box(UiStyle.box(Color(UnitCatalog.FACTION_COLOURS[mission.side], 0.7), 4, Color.TRANSPARENT, 0), Rect2(from, Vector2(maxf(reach * come, 6.0), 8)))
	for flag in mission.flags:
		var at := from + Vector2(reach * mission.place_of(flag) / whole, 4)
		draw_circle(at, 7.0, UiStyle.INK, true, -1.0, true)
		draw_circle(at, 5.5, UnitCatalog.FACTION_COLOURS.get(flag.owner, Color(0.62, 0.56, 0.74)), true, -1.0, true)
	for truck in mission.trucks:
		var at := from + Vector2(reach * mission.place_at(truck.position) / whole, 4)
		draw_circle(at, 4.5, UiStyle.INK, true, -1.0, true)
		draw_circle(at, 3.2, Color.WHITE, true, -1.0, true)
	draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.8), 14, Color.TRANSPARENT, 0), Rect2(0, 56, 150, 34))
	for i in ConvoyMission.TRUCKS:
		var tone := UiStyle.GOOD if i < mission.arrived else Color.WHITE if i < mission.arrived + mission.trucks.size() else Color(UiStyle.BAD, 0.55)
		draw_texture_rect(_truck, Rect2(9 + i * 22.5, 62, 20, 20), false, tone)


## The room for the goal of a mission, beside the countdown.
func _reach() -> float:
	return size.x - 122.0


## The size of the letters, smaller when the language needs more room.
func fitting(text: String) -> int:
	var height := 19
	while height > 11 and UiStyle.SEMIBOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x > _reach():
		height -= 1
	return height


func _draw_tickets() -> void:
	var wide := size.x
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


func _draw_points() -> void:
	var middle := size.x * 0.5
	var count := battle.points.size()
	for i in count:
		var point := battle.points[i]
		var at := Vector2(middle + (i - (count - 1) * 0.5) * 38.0, 66)
		var colour: Color = UnitCatalog.FACTION_COLOURS.get(point.owner, Color(0.45, 0.39, 0.56))
		draw_circle(at, 16.5, Color(UiStyle.INK, 0.8), true, -1.0, true)
		if battle.mission and battle.mission.wants(point):
			draw_arc(at, 18.0, 0, TAU, 32, UiStyle.AMBER, 2.5, true)
		draw_circle(at, 13.5, colour.darkened(0.12), true, -1.0, true)
		if point.taking != "" and point.progress < 1.0 and point.progress > 0.0:
			draw_arc(at, 15.0, -PI / 2, -PI / 2 + TAU * point.progress, 32, UnitCatalog.FACTION_COLOURS[point.taking].lightened(0.3), 3.0, true)
		if point.contested:
			draw_arc(at, 18.0, 0, TAU, 32, Color(UiStyle.AMBER, 0.5 + 0.5 * sin(battle.clock * 7.0)), 2.0, true)
		draw_string(UiStyle.BOLD, at + Vector2(-12, 6), point.id, HORIZONTAL_ALIGNMENT_CENTER, 24, 17, Color.WHITE)
