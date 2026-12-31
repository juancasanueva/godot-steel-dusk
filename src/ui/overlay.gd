class_name Overlay
extends Control
## Everything drawn over the world: place names, capture points, unit bars, orders, damage numbers and the selection box.

const LABEL_REACH := 760.0
const BADGE_HEIGHT := 25.0  ## Metres above the ground at which a point shows its letter.
const BADGE_SIZE := 27.0
const CHEVRONS := 3  ## Every so many places of its road, the way of a convoy is marked.
const FAR_ICONS := 300.0  ## Camera distance from which vehicles get a badge.

var battle: Battle  ## Null until the battle starts.
var control: PlayerControl
var camera: RtsCamera
var data: MapData
var show_places := true

var _places: Array[Dictionary] = []
var _floats: Array[Dictionary] = []
var _wait := 0.0
var _badges := {}
var _exit := UiStyle.icon("exit")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func setup(map: MapData, view: RtsCamera) -> void:
	data = map
	camera = view
	_places.clear()
	var taken := {}
	for entry: Dictionary in map.meta.objectives:
		taken[entry.name] = true
	for entry: Dictionary in map.meta.labels:
		if taken.has(entry.name):
			continue
		var at := data.on_ground(Vector3(entry.x, 0, entry.z))
		var id := data.building_at(at)
		at.y += minf(data.building_value(id, MapData.Building.TOP), 60.0) + 7.0 if id > 0 else 9.0
		_places.append({"name": entry.name, "at": at, "icon": UiStyle.icon(entry.kind), "colour": UiStyle.KIND_COLOURS[entry.kind],
			"alpha": 0.0, "wanted": 0.0, "width": UiStyle.SEMIBOLD.get_string_size(entry.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x})
	for id: String in UnitCatalog.UNITS:
		_badges[id] = UiStyle.icon("helicopter" if UnitCatalog.UNITS[id].get("air", false) else "truck" if UnitCatalog.UNITS[id].has("cargo") else "fuel" if UnitCatalog.UNITS[id].role == "store" else "shield" if UnitCatalog.UNITS[id].get("fixed", false) else "tank")


func join(running: Battle, player: PlayerControl) -> void:
	battle = running
	control = player
	battle.floated.connect(func(at: Vector3, text: String, colour: Color) -> void:
		if _floats.size() < 24:
			_floats.append({"at": at + Vector3.UP * 3.0, "text": text, "colour": colour, "age": 0.0}))


func _process(delta: float) -> void:
	if data == null:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.14
		_choose_places()
	for place in _places:
		place.alpha = move_toward(place.alpha, place.wanted, delta * 4.0)
	for i in range(_floats.size() - 1, -1, -1):
		_floats[i].age += delta
		if _floats[i].age > 1.3:
			_floats.remove_at(i)
	queue_redraw()


func _screen(at: Vector3) -> Vector2:
	return camera.unproject_position(at) if not camera.is_position_behind(at) else Vector2.INF


## Nearest names win; the others wait until there is room.
func _choose_places() -> void:
	var used: Array[Rect2] = []
	if battle:
		for point in battle.points:
			var at := _screen(point.position + Vector3.UP * 26.0)
			if at != Vector2.INF:
				used.append(Rect2(at - Vector2(70, 30), Vector2(140, 74)))
	var focus := camera.focus_point()
	var reach := clampf(camera.distance() * 1.9, 210.0, LABEL_REACH)
	var order := _places.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(focus) < b.at.distance_squared_to(focus))
	var view := Rect2(Vector2.ZERO, size).grow(-10)
	for place: Dictionary in order:
		place.wanted = 0.0
		var gap: float = place.at.distance_to(focus)
		if not show_places or gap > reach or used.size() > 22:
			continue
		var at := _screen(place.at)
		if at == Vector2.INF or not view.has_point(at):
			continue
		var frame := Rect2(at - Vector2(17, 17), Vector2(place.width + 50, 34)).grow(5)
		if used.any(func(r: Rect2) -> bool: return r.intersects(frame)):
			continue
		used.append(frame)
		place.wanted = clampf((reach - gap) / (reach * 0.35), 0.0, 1.0)


func _draw() -> void:
	if data == null:
		return
	_draw_places()
	if battle == null:
		return
	if battle.mission is ConvoyMission:
		_draw_road(battle.mission)
	elif battle.mission is RaidMission:
		_draw_raid(battle.mission)
	_draw_orders()
	_draw_points()
	_draw_units()
	for f in _floats:
		var at := _screen(f.at + Vector3.UP * f.age * 5.0)
		if at != Vector2.INF:
			_centred(at, f.text, 21, Color(f.colour, clampf(2.4 - f.age * 1.9, 0.0, 1.0)), UiStyle.BOLD)
	if control and control.boxing:
		draw_rect(control.box, Color(0.5, 0.8, 1.0, 0.14))
		draw_rect(control.box, Color(0.75, 0.9, 1.0, 0.9), false, 2.0)


func _text(at: Vector2, text: String, font_size: int, colour: Color, font: Font = UiStyle.SEMIBOLD) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, Color(UiStyle.INK, colour.a * 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)


func _centred(at: Vector2, text: String, font_size: int, colour: Color, font: Font = UiStyle.SEMIBOLD) -> void:
	_text(at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5, 0), text, font_size, colour, font)


func _disc(at: Vector2, radius: float, colour: Color, symbol: Texture2D, alpha := 1.0) -> void:
	draw_circle(at + Vector2(0, 1.5), radius + 2.0, Color(UiStyle.INK, 0.55 * alpha), true, -1.0, true)
	draw_circle(at, radius, Color(colour, alpha), true, -1.0, true)
	var half := radius * 0.62
	draw_texture_rect(symbol, Rect2(at - Vector2.ONE * half, Vector2.ONE * half * 2.0), false, Color(1, 1, 1, alpha))


func _draw_places() -> void:
	for place in _places:
		if place.alpha < 0.02:
			continue
		var at := _screen(place.at)
		if at == Vector2.INF:
			continue
		_disc(at, 14.0, place.colour, place.icon, place.alpha)
		_text(at + Vector2(21, 6), place.name, 17, Color(place.colour.lerp(Color.WHITE, 0.62), place.alpha))


## Chevrons on the ground show the way that the convoy still has to go. They light up one after the other in its direction.
func _draw_road(mission: ConvoyMission) -> void:
	var way := mission.ahead()
	var far := clampf(camera.distance() / 260.0, 1.0, 2.2)
	var view := Rect2(Vector2.ZERO, size).grow(20)
	var start := mission.road.size() - way.size()
	for i in range(1, way.size() - 1):
		if (start + i) % CHEVRONS != 0:
			continue
		var on := (way[i + 1] - way[i - 1]).normalized() * far
		var aside := on.cross(Vector3.UP)
		var tip := _screen(way[i] + on * 1.6 + Vector3.UP * 0.4)
		var left := _screen(way[i] - on * 1.2 - aside * 2.4 + Vector3.UP * 0.4)
		var right := _screen(way[i] - on * 1.2 + aside * 2.4 + Vector3.UP * 0.4)
		if tip == Vector2.INF or left == Vector2.INF or right == Vector2.INF or not view.has_point(tip):
			continue
		var light := 0.5 + 0.5 * sin((start + i) * 0.35 - battle.clock * 4.0)
		draw_polyline(PackedVector2Array([left, tip, right]), Color(UiStyle.INK, 0.45), 6.0, true)
		draw_polyline(PackedVector2Array([left, tip, right]), Color(UiStyle.AMBER, 0.45 + 0.5 * light), 3.2, true)


## Where the raiders have to leave, and how far the enemies that they know of can see as long as the raid is a secret.
func _draw_raid(mission: RaidMission) -> void:
	var danger := mission.danger()
	for unit: Unit in danger:
		_circle(unit.position, danger[unit], Color(UiStyle.BAD, 0.75), 2.0, true)
	var leaving := mission.stage() == RaidMission.Stage.LEAVE
	var beat := 0.5 + 0.5 * sin(battle.clock * 4.0) if leaving else 0.0
	var colour := UiStyle.GOOD if leaving else UiStyle.AMBER
	_circle(mission.way_out, RaidMission.OUT, Color(colour, 0.95 if leaving else 0.6), 3.0 + beat * 2.0)
	var at := _screen(mission.way_out + Vector3.UP * BADGE_HEIGHT)
	if at == Vector2.INF:
		return
	if leaving:
		draw_arc(at, 24.0 + beat * 8.0, 0, TAU, 40, Color(colour, 1.0 - beat * 0.7), 3.0, true)
	_disc(at, 21.0, colour.darkened(0.35), _exit)
	_centred(at + Vector2(0, 43), Words.t("Way out"), 18, UiStyle.TEXT)


## Raiders cannot build at flags.
func _is_raider() -> bool:
	return battle.mission != null and battle.mission.forbids_building(control.side) != ""


## A circle on the ground.
func _circle(centre: Vector3, radius: float, colour: Color, width: float, dashed := false) -> void:
	var parts := clampi(int(radius * 0.4), 24, 72)
	var previous := Vector2.INF
	for i in parts + 1:
		var a := TAU * i / parts
		var at := _screen(data.on_ground(centre + Vector3(cos(a), 0, sin(a)) * radius) + Vector3.UP * 0.6)
		if at != Vector2.INF and previous != Vector2.INF and (i % 2 == 0 or not dashed):
			draw_line(previous, at, colour, width, true)
		previous = at


func _draw_points() -> void:
	for point in battle.points:
		var at := _screen(point.position + Vector3.UP * BADGE_HEIGHT)
		if at == Vector2.INF:
			continue
		var neutral := Color(0.62, 0.56, 0.74)
		var colour: Color = UnitCatalog.FACTION_COLOURS.get(point.owner, neutral)
		var wanted := battle.mission != null and battle.mission.wants(point)
		draw_circle(at + Vector2(0, 2), 30.0 if wanted else 25.0, Color(UiStyle.INK, 0.6), true, -1.0, true)
		if wanted:
			draw_arc(at, 27.5, 0, TAU, 40, UiStyle.AMBER, 3.0, true)
		draw_circle(at, 21.0, colour.darkened(0.18), true, -1.0, true)
		if point.taking != "" and point.progress > 0.0:
			draw_arc(at, 22.5, -PI / 2, -PI / 2 + TAU * point.progress, 40, UnitCatalog.FACTION_COLOURS[point.taking].lightened(0.25), 4.0, true)
		if point.contested:
			draw_arc(at, 33.0 if wanted else 27.5, 0, TAU, 40, Color(UiStyle.AMBER, 0.5 + 0.5 * sin(battle.clock * 7.0)), 2.5, true)
		_centred(at + Vector2(0, 9), point.id, 26, Color.WHITE, UiStyle.BOLD)
		if control and point.belongs_to(control.side) and not point.contested and not battle.preparing and not _is_raider():
			_plus(at + Vector2(18, -17), control.site == point)
		_centred(at + Vector2(0, 43), point.title, 18, UiStyle.TEXT)


## Defences can be built at this flag.
func _plus(at: Vector2, active: bool) -> void:
	draw_circle(at, 10.5, UiStyle.INK, true, -1.0, true)
	draw_circle(at, 9.0, Color.WHITE if active else UiStyle.AMBER, true, -1.0, true)
	for arm: Vector2 in [Vector2(5, 0), Vector2(0, 5)]:
		draw_line(at - arm, at + arm, UiStyle.INK, 2.6, true)


## How far the work on a defence has come.
func _dial(at: Vector2, share: float, alpha: float) -> void:
	draw_circle(at, 11.0, Color(UiStyle.INK, 0.85 * alpha), true, -1.0, true)
	draw_arc(at, 7.0, 0, TAU, 28, Color(1, 1, 1, 0.18 * alpha), 4.0, true)
	draw_arc(at, 7.0, -PI / 2, -PI / 2 + TAU * share, 28, Color(UiStyle.AMBER, alpha), 4.0, true)


func _draw_units() -> void:
	var far := clampf((camera.distance() - FAR_ICONS) / 90.0, 0.0, 1.0)
	var bars := clampf((520.0 - camera.distance()) / 80.0, 0.0, 1.0)
	for unit in battle.units:
		if not unit.alive or not unit.spotted:
			continue
		var at := _screen(unit.position + Vector3.UP * 7.4)
		if at == Vector2.INF or not Rect2(-40, -40, size.x + 80, size.y + 80).has_point(at):
			continue
		var colour: Color = UnitCatalog.FACTION_COLOURS[unit.faction]
		var mine := control and unit.faction == control.side
		if unit.inert and not unit.selected and unit.health >= unit.max_health:
			continue
		if unit.def.role == "store":
			_disc(at + Vector2(0, -20 * bars), 15.0, colour.darkened(0.12), _badges[unit.id])
			draw_arc(at + Vector2(0, -20 * bars), 18.0, 0, TAU, 32, UiStyle.AMBER, 2.5, true)
		elif far > 0.0 and not unit.inert:
			_disc(at + Vector2(0, -20 * bars), 13.0, colour.darkened(0.12), _badges[unit.id], far)
			if unit.selected:
				draw_arc(at + Vector2(0, -20 * bars), 16.5, 0, TAU, 28, Color(1, 1, 1, far), 2.0, true)
		if unit.building > 0.0 and bars > 0.0:
			_dial(at + Vector2(0, -18), unit.work_done(), bars * (1.0 - far))
		if bars > 0.0 and (unit.selected or unit.health < unit.max_health or not mine):
			var width := 50.0 if unit.selected else 38.0
			var frame := Rect2(at - Vector2(width * 0.5, 3), Vector2(width, 7.0 if unit.selected else 5.0))
			draw_rect(frame.grow(2.0), Color(UiStyle.INK, 0.8 * bars))
			var share := unit.health / unit.max_health
			var tone := colour if not mine else UiStyle.BAD.lerp(UiStyle.AMBER, share * 2.0) if share < 0.5 else UiStyle.AMBER.lerp(UiStyle.GOOD, share * 2.0 - 1.0)
			draw_rect(Rect2(frame.position, Vector2(width * share, frame.size.y)), Color(tone, bars))
		if mine:
			_draw_groups(at + Vector2(-31 if unit.selected else -25, 6).lerp(Vector2(-18, 6 - 20 * bars), far), unit)
		if unit.rank > 0 and far < 1.0:
			for i in unit.rank:
				var tip := at + Vector2(33 if unit.selected else 27, -4 - i * 5)
				var chevron := PackedVector2Array([tip + Vector2(-6, 5), tip, tip + Vector2(6, 5)])
				draw_polyline(chevron, Color(UiStyle.INK, 0.8 * (1.0 - far)), 5.0, true)
				draw_polyline(chevron, Color(UiStyle.AMBER, 1.0 - far), 2.5, true)


## The numbers of its groups end where the bar or the badge of a vehicle begins.
func _draw_groups(at: Vector2, unit: Unit) -> void:
	var numbers := control.groups.numbers_of(unit)
	if numbers.is_empty():
		return
	var text := "·".join(numbers.map(str))
	_text(at - Vector2(UiStyle.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 0), text, 18, UiStyle.AMBER, UiStyle.BOLD)


func _draw_orders() -> void:
	if control == null:
		return
	for unit in control.selection:
		if not is_instance_valid(unit) or not unit.is_moving():
			continue
		var colour := Color(1.0, 0.62, 0.30, 0.5) if unit.order != Unit.Order.MOVE else Color(0.55, 1.0, 0.70, 0.42)
		var previous := _screen(unit.position)
		var path := unit.remaining_path()
		var last := unit.position
		for i in path.size():
			if last.distance_to(path[i]) < 9.0 and i < path.size() - 1:
				continue
			last = path[i]
			var at := _screen(path[i] + Vector3.UP * 0.8)
			if at != Vector2.INF and previous != Vector2.INF:
				draw_line(previous, at, colour, 2.0, true)
			previous = at
		if previous != Vector2.INF:
			draw_circle(previous, 4.0, Color(colour, 0.9), true, -1.0, true)
