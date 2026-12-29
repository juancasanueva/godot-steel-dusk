class_name Main
extends Node
## Switches between the campaign map and battles and owns what both share: sky, camera, sound and settings.

var settings: Settings
var dusk: Dusk
var camera: RtsCamera
var audio: AudioBank
var world: MapWorld
var file: MapFile
var battle: Battle
var control: PlayerControl
var overlay: Overlay
var weather_view: WeatherView
var hud: Hud
var menu: MainMenu
var board: CampaignMap  ## Only there while the menu is open.
var campaign: Campaign

var _stage: Node3D  ## Stops while the game is paused.
var _layer: CanvasLayer
var _curtain: Curtain
var _modal: Control
var _dismiss := Callable()  ## What Escape does to the open panel.
var _changing := false  ## True from closing the curtain until the next map is ready.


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
	await _to_menu()


func _make_buses() -> void:
	for bus: String in ["Music", "Effects"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)


# --- Maps -------------------------------------------------------------------

## Closes the curtain for a change of map. Returns false when another change is already under way.
func _cover(title: String) -> bool:
	if _changing:
		return false
	_changing = true
	get_tree().paused = false
	await _curtain.close(title)
	return true


func _uncover() -> void:
	_curtain.open()
	_changing = false


func _load_map(map: MapFile) -> void:
	_clear_battle()
	await _clear_world()
	file = map
	var data := MapData.from_file(file)
	world = MapWorld.new()
	_stage.add_child(world)
	world.progressed.connect(_curtain.progress)
	await world.load_map(file, data)
	overlay = Overlay.new()
	overlay.show_places = settings.places
	_layer.add_child(overlay)
	_layer.move_child(overlay, 0)
	overlay.setup(data, camera)
	camera.make_current()


func _clear_world() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null
	if world:
		world.queue_free()
		world = null
		await get_tree().process_frame


# --- Campaign ---------------------------------------------------------------

## Opens the campaign map. `fresh` names a place that has just been taken, so the player sees the front move.
func _to_menu(fresh := "") -> void:
	if not await _cover("Steel Dusk"):
		return
	_close_modal()
	_clear_battle()
	await _clear_world()
	board = CampaignMap.new()
	_stage.add_child(board)
	board.setup()
	board.camera.make_current()
	campaign = Campaign.new(board.file.meta, settings.side)
	menu = MainMenu.new()
	_layer.add_child(menu)
	_layer.move_child(menu, 0)
	menu.setup(settings, board)
	menu.attack_requested.connect(_attack)
	menu.side_changed.connect(_change_side)
	menu.restart_requested.connect(_ask_restart)
	menu.settings_requested.connect(_open_settings.bind(func() -> void: pass))
	menu.about_requested.connect(_open_about)
	audio.music("theme")
	board.present(campaign, fresh)
	menu.refresh(settings.map)
	board.settle()
	_uncover()


func _change_side(side: String) -> void:
	settings.store()
	campaign = Campaign.new(board.file.meta, side)
	board.present(campaign)
	menu.refresh("")


func _ask_restart() -> void:
	_open(Dialogs.confirm("Start over?", "This gives back every place you have taken for %s." % UnitCatalog.FACTION_NAMES[campaign.side], "Start over",
		func() -> void:
			_close_modal()
			campaign.reset()
			board.present(campaign)
			menu.refresh(""),
		_close_modal), _close_modal)


func _attack(id: String) -> void:
	if _changing or not campaign.can_attack(id):
		return
	var map := MapFile.open(id)
	if map == null:
		_open(Dialogs.message("Map not found", "The map of this place is missing or damaged. Installing the game again brings it back.", _close_modal), _close_modal)
		return
	settings.map = id
	await _enter_battle(map)


func _enter_battle(map: MapFile) -> void:
	if not await _cover(map.meta.name):
		return
	menu.queue_free()
	menu = null
	board.queue_free()
	board = null
	await _load_map(map)
	_start_battle()
	_uncover()


# --- Battles ----------------------------------------------------------------

func _start_battle() -> void:
	settings.store()
	battle = Battle.new()
	_stage.add_child(battle)
	battle.begin(world, settings.side, settings.difficulty, audio, Weather.expected(settings.map, campaign.taken(), settings.window, randi()))
	battle.fx.shake = camera.add_shake
	weather_view = WeatherView.new()
	_stage.add_child(weather_view)
	weather_view.setup(battle, dusk, camera, camera.distance, audio)
	_tune_weather()
	battle.ended.connect(_on_ended)
	control = PlayerControl.new()
	control.edge_scroll = settings.edge_scroll
	_stage.add_child(control)
	control.setup(battle, camera, settings.side)
	control.pause_requested.connect(_pause)
	overlay.join(battle, control)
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


func _tune_weather() -> void:
	if weather_view:
		weather_view.quality = settings.quality
		weather_view.flashes = settings.lightning


func _clear_battle() -> void:
	if weather_view:
		weather_view.set_process(false)
		dusk.settle()
	for node: Node in [weather_view, hud, control, battle]:
		if is_instance_valid(node):
			node.queue_free()
	weather_view = null
	hud = null
	control = null
	battle = null
	if overlay:
		overlay.battle = null
		overlay.control = null


func _restart() -> void:
	if not await _cover(file.meta.name):
		return
	_close_modal()
	await _load_map(file)
	_start_battle()
	_uncover()


func _on_ended(winner: String) -> void:
	var finished := battle
	var won := winner == battle.player
	if won:
		campaign.conquer(settings.map)
	audio.ui("victory" if won else "defeat", -2.0)
	await get_tree().create_timer(2.6).timeout
	if battle != finished or _modal or _changing:
		return
	hud.visible = false
	_open(Dialogs.finished(battle, winner, campaign, {"restart": _restart, "leave": _to_menu.bind(settings.map if won else "")}))


# --- Panels -----------------------------------------------------------------

## Shows a panel. `dismiss` is what Escape does, nothing when it is left out.
func _open(panel: Control, dismiss := Callable()) -> void:
	_close_modal()
	_modal = panel
	_dismiss = dismiss
	_layer.add_child(panel)
	_layer.move_child(_curtain, -1)


func _close_modal() -> void:
	if is_instance_valid(_modal):
		_modal.queue_free()
	_modal = null


func _pause() -> void:
	if battle == null or battle.over or _modal or _changing:
		return
	get_tree().paused = true
	_open(Dialogs.pause({"resume": _resume, "settings": _open_settings.bind(_pause), "restart": _restart, "leave": _to_menu}, file.meta.attribution), _resume)


func _resume() -> void:
	_close_modal()
	get_tree().paused = false


func _open_settings(closed: Callable) -> void:
	var done := func() -> void:
		settings.store()
		_close_modal()
		closed.call()
	_open(Dialogs.settings(settings, func() -> void:
		settings.apply(get_viewport(), dusk)
		_tune_weather()
		if overlay:
			overlay.show_places = settings.places
		if control:
			control.edge_scroll = settings.edge_scroll,
		done), done)


func _open_about() -> void:
	_open(AboutView.page(_open_licences, _close_modal), _close_modal)


func _open_licences() -> void:
	_open(AboutView.licences(_open_about), _open_about)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or (what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("mobile")):
		_pause()


func _unhandled_input(event: InputEvent) -> void:
	if _modal and _dismiss.is_valid() and not _changing and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_dismiss.call()


func _process(delta: float) -> void:
	audio.engines(_engine_noise(), delta)
	if world == null or world.damage == null:
		return
	world.damage.cut_away(camera.global_position, camera.focus_point())
	if battle == null:
		world.damage.tick(delta)


## How loud the vehicles near the middle of the screen are, 0 to 1.
func _engine_noise() -> float:
	if battle == null or get_tree().paused:
		return 0.0
	var noise := 0.0
	for unit in battle.units:
		if unit.spotted and absf(unit.speed) > 1.0:
			noise += clampf(1.0 - unit.position.distance_to(camera.focus_point()) / 160.0, 0.0, 1.0) * (1.8 if unit.airborne else 1.0)
	return clampf(noise * 0.34, 0.0, 1.0) * clampf(1.25 - camera.distance() / 420.0, 0.0, 1.0)
