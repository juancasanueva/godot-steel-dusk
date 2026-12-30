class_name Minimap
extends Control
## North-up overview. Tap or drag on it to move the camera.

var battle: Battle
var camera: RtsCamera
var control: PlayerControl

var _picture: Texture2D
var _play := 768.0
var _pings: Array[Dictionary] = []
var _dragging := false
var _exit := UiStyle.icon("exit")


func setup(file: MapFile, running: Battle, view: RtsCamera, player: PlayerControl) -> void:
	battle = running
	camera = view
	control = player
	_play = file.meta.play
	_picture = ImageTexture.create_from_image(file.image("minimap"))
	clip_contents = true
	battle.unit_lost.connect(func(unit: Unit, _killer: Unit) -> void:
		if unit.spotted:
			ping(unit.position, UiStyle.BAD if unit.faction == control.side else UiStyle.GOOD))
	battle.point_changed.connect(func(point: CapturePoint, change: String) -> void:
		ping(point.position, UnitCatalog.FACTION_COLOURS.get(change, Color.WHITE)))


func ping(at: Vector3, colour: Color) -> void:
	_pings.append({"at": at, "colour": colour, "age": 0.0})


func _place(p: Vector3) -> Vector2:
	return Vector2((p.x + _play) / (_play * 2.0), (p.z + _play) / (_play * 2.0)) * size


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	if _dragging and event is InputEventMouse:
		var p: Vector2 = (event.position / size).clamp(Vector2.ZERO, Vector2.ONE) * _play * 2.0 - Vector2.ONE * _play
		camera.jump_to(Vector3(p.x, 0, p.y))
		control.acted.emit("camera")
	accept_event()


func _process(delta: float) -> void:
	for i in range(_pings.size() - 1, -1, -1):
		_pings[i].age += delta
		if _pings[i].age > 2.4:
			_pings.remove_at(i)
	queue_redraw()


func _draw() -> void:
	if _picture == null:
		return
	draw_texture_rect(_picture, Rect2(Vector2.ZERO, size), false, Color(0.92, 0.88, 1.0))
	if battle.mission is ConvoyMission:
		_draw_road(battle.mission)
	elif battle.mission is RaidMission:
		_draw_raid(battle.mission)
	for point in battle.points:
		var colour: Color = UnitCatalog.FACTION_COLOURS.get(point.owner, Color(0.85, 0.80, 0.95))
		var at := _place(point.position)
		draw_circle(at, 9.0, Color(UiStyle.INK, 0.8), true, -1.0, true)
		if battle.mission and battle.mission.wants(point):
			draw_arc(at, 10.5, 0, TAU, 28, UiStyle.AMBER, 2.0, true)
		draw_circle(at, 7.5, colour.darkened(0.1), true, -1.0, true)
		draw_string(UiStyle.BOLD, at + Vector2(-4, 5), point.id, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	for unit in battle.units:
		if not unit.alive or not unit.spotted:
			continue
		var at := _place(unit.position)
		var colour: Color = UnitCatalog.FACTION_COLOURS[unit.faction]
		if unit.def.role == "store":
			draw_circle(at, 6.5, UiStyle.INK, true, -1.0, true)
			draw_circle(at, 5.2, UiStyle.AMBER, true, -1.0, true)
			draw_circle(at, 3.0, colour, true, -1.0, true)
			continue
		if unit.fixed:
			var half := Vector2.ONE * (1.5 if unit.inert else 2.4)
			draw_rect(Rect2(at - half, half * 2.0).grow(1.0), Color(UiStyle.INK, 0.9))
			draw_rect(Rect2(at - half, half * 2.0), Color.WHITE if unit.selected else colour)
			continue
		draw_circle(at, 4.6 if unit.selected else 3.8, Color(UiStyle.INK, 0.9), true, -1.0, true)
		draw_circle(at, 3.4 if unit.selected else 2.7, Color.WHITE if unit.selected else colour, true, -1.0, true)
	if battle.mission is ConvoyMission:
		for truck: Unit in battle.mission.trucks:
			draw_circle(_place(truck.position), 5.0, UiStyle.INK, true, -1.0, true)
			draw_circle(_place(truck.position), 3.8, UiStyle.AMBER, true, -1.0, true)
	for flyer in battle.supports.flyers:
		draw_circle(_place(flyer.view.position), 2.6, UnitCatalog.FACTION_COLOURS[flyer.side].lightened(0.4), true, -1.0, true)
	for at in battle.supports.missiles():
		var beat := fmod(battle.clock * 1.6, 1.0)
		draw_circle(_place(at), 5.0, Color(1.0, 0.45, 0.25, 0.75), true, -1.0, true)
		draw_arc(_place(at), 6.0 + beat * 9.0, 0, TAU, 28, Color(1.0, 0.72, 0.45, 1.0 - beat), 2.5, true)
	for p in _pings:
		draw_arc(_place(p.at), 4.0 + p.age * 12.0, 0, TAU, 24, Color(p.colour, 1.0 - p.age / 2.4), 2.0, true)
	if battle.preparing:
		var line := battle.deployment.line(control.side)
		draw_dashed_line(_place(Vector3(line[0].x, 0, line[0].y)), _place(Vector3(line[1].x, 0, line[1].y)), UnitCatalog.FACTION_COLOURS[control.side].lightened(0.4), 2.0, 6.0)
	_draw_view()
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.25), false, 2.0)


## The way out, and what the known enemies can see before the alarm.
func _draw_raid(mission: RaidMission) -> void:
	if not mission.alarm:
		for unit in battle.units:
			if unit.alive and unit.spotted and unit.faction != mission.side and unit.def.vision > 0.0:
				var reach: float = unit.def.vision * battle.weather.sight(battle.data.lamp_at(unit.position)) / (_play * 2.0) * size.x
				draw_circle(_place(unit.position), reach, Color(UiStyle.BAD, 0.10), true, -1.0, true)
				draw_arc(_place(unit.position), reach, 0, TAU, 48, Color(UiStyle.BAD, 0.7), 1.2, true)
	var leaving := mission.stage() == RaidMission.Stage.LEAVE
	var at := _place(mission.way_out).clamp(Vector2.ONE * 11.0, size - Vector2.ONE * 11.0)
	var colour := UiStyle.GOOD if leaving else UiStyle.AMBER
	if leaving:
		var beat := fmod(battle.clock * 0.9, 1.0)
		draw_arc(at, 9.0 + beat * 12.0, 0, TAU, 28, Color(colour, 1.0 - beat), 2.5, true)
	draw_circle(at, 9.0, UiStyle.INK, true, -1.0, true)
	draw_circle(at, 7.6, colour, true, -1.0, true)
	draw_texture_rect(_exit, Rect2(at - Vector2.ONE * 5.0, Vector2.ONE * 10.0), false, UiStyle.INK)


## What the convoy still has before it.
func _draw_road(mission: ConvoyMission) -> void:
	var way := PackedVector2Array()
	for at in mission.ahead():
		way.append(_place(at))
	if way.size() > 1:
		draw_polyline(way, Color(UiStyle.INK, 0.8), 4.5, true)
		draw_polyline(way, UiStyle.AMBER, 2.2, true)


func _draw_view() -> void:
	var screen := camera.rig.screen
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2.ZERO, Vector2(screen.x, 0), screen, Vector2(0, screen.y), Vector2.ZERO]:
		corners.append(_place(camera.rig.ground(corner)))
	draw_polyline(corners, Color(1, 1, 1, 0.75), 1.5, true)
