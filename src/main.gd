class_name Main
extends Node
## Switches between the menu and battles and owns what both share: sky, camera, sound and settings.

const MAP_ORDER: Array[String] = ["berlin", "hamburg", "cologne", "frankfurt", "dresden", "fulda", "boerde"]

var settings: Settings
var dusk: Dusk
var camera: RtsCamera
var audio: AudioBank
var world: MapWorld
var file: MapFile
var battle: Battle
var control: PlayerControl
var overlay: Overlay
var hud: Hud
var menu: MainMenu

var _stage: Node3D  ## Stops while the game is paused.
var _layer: CanvasLayer
var _curtain: Curtain
var _modal: Control
var _loading := false
var _wanted := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	settings = Settings.restore()
	dusk = Dusk.new()
	add_child(dusk)
	_stage = Node3D.new()
	_stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_stage)
	camera = RtsCamera.new()
	_stage.add_child(camera)
	camera.make_current()
	audio = AudioBank.new()
	audio.listener = func() -> Array: return [camera.focus_point(), camera.distance()]
	add_child(audio)
	_layer = CanvasLayer.new()
	add_child(_layer)
	_curtain = Curtain.new()
	_layer.add_child(_curtain)
	settings.apply(get_viewport(), dusk)
	if not settings.map in MapFile.list_ids():
		settings.map = MAP_ORDER[0]
	await _to_menu()


func _make_buses() -> void:
	for bus: String in ["Music", "Effects"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)


func _headers() -> Array[Dictionary]:
	var ids := Array(MapFile.list_ids())
	ids.sort_custom(func(a: String, b: String) -> bool: return MAP_ORDER.find(a) < MAP_ORDER.find(b))
	var out: Array[Dictionary] = []
	for id: String in ids:
		var map := MapFile.open(id)
		if map == null:
			continue
		var picture := map.image("minimap")
		picture.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		out.append({"id": id, "name": map.meta.name, "subtitle": map.meta.subtitle, "attribution": map.meta.attribution, "picture": ImageTexture.create_from_image(picture)})
	return out


# --- Maps -------------------------------------------------------------------

## Swaps the ground under whatever is on screen: the menu stays open while the player tries maps.
func _load_map(id: String) -> void:
	_clear_battle()
	if world:
		world.queue_free()
		world = null
		await get_tree().process_frame
	file = MapFile.open(id)
	var data := MapData.from_file(file)
	world = MapWorld.new()
	_stage.add_child(world)
	world.progressed.connect(_curtain.progress)
	await world.load_map(file, data)
	if overlay:
		overlay.queue_free()
	overlay = Overlay.new()
	overlay.show_places = settings.places
	_layer.add_child(overlay)
	_layer.move_child(overlay, 0)
	overlay.setup(data, camera)
	overlay.left_margin = 500.0


func _show_off() -> void:
	var points: Array = file.meta.objectives
	var star: Dictionary = points[mini(2, points.size() - 1)]
	camera.frame(world.data, Vector3(star.x, 0, star.z), 0.7, 340.0)
	camera.orbit = 0.045


func _to_menu() -> void:
	get_tree().paused = false
	await _curtain.close("Steel Dusk")
	_close_modal()
	_clear_battle()
	await _load_map(settings.map)
	_show_off()
	menu = MainMenu.new()
	_layer.add_child(menu)
	_layer.move_child(menu, 1)
	menu.setup(settings, _headers())
	menu.map_chosen.connect(_on_map_chosen)
	menu.battle_requested.connect(_start_battle)
	menu.settings_requested.connect(_open_settings.bind(func() -> void: pass))
	audio.music("theme")
	_curtain.open()


## Quick taps on several maps only load the last one.
func _on_map_chosen(id: String) -> void:
	_wanted = id
	if _loading or menu == null:
		return
	_loading = true
	menu.set_ready(false)
	while _wanted != "":
		var next := _wanted
		_wanted = ""
		await _curtain.close(_name_of(next))
		await _load_map(next)
		_show_off()
	await _curtain.open()
	_loading = false
	if menu:
		menu.set_ready(true)


func _name_of(id: String) -> String:
	var map := MapFile.open(id)
	return map.meta.name if map else id


# --- Battles ----------------------------------------------------------------

func _start_battle() -> void:
	settings.store()
	if menu:
		menu.queue_free()
		menu = null
	camera.orbit = 0.0
	battle = Battle.new()
	_stage.add_child(battle)
	battle.begin(world, settings.side, settings.difficulty, audio)
	battle.fx.shake = camera.add_shake
	battle.ended.connect(_on_ended)
	control = PlayerControl.new()
	control.edge_scroll = settings.edge_scroll
	_stage.add_child(control)
	control.setup(battle, camera, settings.side)
	control.pause_requested.connect(_pause)
	overlay.join(battle, control)
	overlay.left_margin = 0.0
	hud = Hud.new()
	_layer.add_child(hud)
	_layer.move_child(hud, 1)
	hud.setup(battle, control, file, camera, settings)
	hud.pause_pressed.connect(_pause)
	var home: Vector3 = battle.bases[settings.side]
	camera.frame(world.data, home, -PI / 2 + 0.35 if settings.side == "nato" else PI / 2 - 0.35, 330.0)
	camera.rig.distance = 165.0
	audio.music("battle", -17.0)
	audio.ui("start", -4.0)


func _clear_battle() -> void:
	for node: Node in [hud, control, battle]:
		if is_instance_valid(node):
			node.queue_free()
	hud = null
	control = null
	battle = null
	if overlay:
		overlay.battle = null
		overlay.control = null


func _restart() -> void:
	get_tree().paused = false
	await _curtain.close(file.meta.name)
	_close_modal()
	await _load_map(settings.map)
	_start_battle()
	_curtain.open()


func _on_ended(winner: String) -> void:
	var finished := battle
	audio.ui("victory" if winner == battle.player else "defeat", -2.0)
	await get_tree().create_timer(2.6).timeout
	if battle != finished or _modal:
		return
	hud.visible = false
	_open(Dialogs.finished(battle, winner, {"restart": _restart, "leave": _to_menu}))


# --- Panels -----------------------------------------------------------------

func _open(panel: Control) -> void:
	_close_modal()
	_modal = panel
	_layer.add_child(panel)
	_layer.move_child(_curtain, -1)


func _close_modal() -> void:
	if is_instance_valid(_modal):
		_modal.queue_free()
	_modal = null


func _pause() -> void:
	if battle == null or battle.over or _modal:
		return
	get_tree().paused = true
	_open(Dialogs.pause({"resume": _resume, "settings": _open_settings.bind(_pause_again), "restart": _restart, "leave": _to_menu}, file.meta.attribution))


func _pause_again() -> void:
	_modal = null
	_pause()


func _resume() -> void:
	_close_modal()
	get_tree().paused = false


func _open_settings(closed: Callable) -> void:
	_open(Dialogs.settings(settings, func() -> void:
		settings.apply(get_viewport(), dusk)
		overlay.show_places = settings.places
		if control:
			control.edge_scroll = settings.edge_scroll,
		func() -> void:
			_modal = null
			closed.call()))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or (what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("mobile")):
		_pause()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused and _modal and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_resume()


func _process(delta: float) -> void:
	if world == null or world.damage == null:
		return
	world.damage.cut_away(camera.global_position, camera.focus_point())
	if battle == null:
		world.damage.tick(delta)
		return
	var noise := 0.0
	for unit in battle.units:
		if unit.spotted and absf(unit.speed) > 1.0:
			noise += clampf(1.0 - unit.position.distance_to(camera.focus_point()) / 160.0, 0.0, 1.0) * (1.8 if unit.airborne else 1.0)
	audio.engines(clampf(noise * 0.34, 0.0, 1.0) * clampf(1.25 - camera.distance() / 420.0, 0.0, 1.0) if not get_tree().paused else 0.0, delta)
