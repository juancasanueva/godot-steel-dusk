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
var medals: Medals

var _stage: Node3D  ## Stops while the game is paused.
var _layer: CanvasLayer
var _curtain: Curtain
var _modal: Control
var _dismiss := Callable()  ## What Escape does to the open panel.
var _waiting := {}  ## The battle that was left and can be resumed, see BattleSave.
var _kind := "attack"  ## Or "defend" or "skirmish": what the present battle is about.
var _plan: Array[Dictionary] = []  ## How the player set up, for fighting the same battle again.
var _changing := false  ## True from closing the curtain until the next map is ready.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	settings = Settings.restore()
	Words.apply(settings.language)
	UiStyle.speak(Words.spoken(settings.language))
	medals = Medals.new()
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


## Opens a map. When that fails it returns null and tells the player, with a button for what to do then.
func _map_of(id: String, act := _close_modal, label := "Back") -> MapFile:
	var map := MapFile.open(id)
	if map == null:
		_open(Dialogs.message("Map not found", "The map of this place is missing or damaged. Installing the game again brings it back.", act, label), act)
	return map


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


## The menu is still open when another language replaces it.
func _clear_menu() -> void:
	for node: Node in [menu, board]:
		if node:
			node.queue_free()
	menu = null
	board = null


# --- Campaign ---------------------------------------------------------------

## Opens the campaign map. The places in `fresh` have just changed hands, so the player sees the front move.
func _to_menu(fresh: Array[String] = []) -> void:
	if not await _cover("Steel Dusk"):
		return
	_close_modal()
	_clear_menu()
	_clear_battle()
	await _clear_world()
	var land := _map_of(CampaignMap.FILE, _to_menu, "Try again")
	if land == null:
		camera.make_current()
		_uncover()
		return
	board = CampaignMap.new()
	_stage.add_child(board)
	board.setup(land)
	board.camera.make_current()
	campaign = Campaign.new(board.file.meta, settings.side)
	menu = MainMenu.new()
	_layer.add_child(menu)
	_layer.move_child(menu, 0)
	menu.setup(settings, board)
	menu.attack_requested.connect(_attack)
	menu.resume_requested.connect(_resume_battle)
	menu.abandon_requested.connect(_ask_abandon)
	menu.side_changed.connect(_change_side)
	menu.mode_changed.connect(func() -> void: _change_side(settings.side))
	menu.restart_requested.connect(_ask_restart)
	menu.settings_requested.connect(_open_settings.bind(func() -> void: pass))
	menu.languages_requested.connect(func() -> void: _open(LanguagesView.page(Words.spoken(settings.language), _speak, _close_modal), _close_modal))
	menu.about_requested.connect(_open_about)
	menu.medals_requested.connect(func() -> void: _open(MedalsView.page(medals, _close_modal), _close_modal))
	audio.music("theme")
	board.skirmish = settings.skirmish
	board.present(campaign, fresh)
	_waiting = BattleSave.waiting()
	menu.waiting = _waiting
	menu.refresh(_wish(settings.map))
	board.settle()
	_uncover()


func _change_side(side: String) -> void:
	settings.store()
	campaign = Campaign.new(board.file.meta, side)
	board.skirmish = settings.skirmish
	board.present(campaign)
	menu.refresh(_wish(board.chosen if settings.skirmish else ""))


## The place to propose: where a battle waits for this side, where the enemy attacks, or else `other`.
func _wish(other: String) -> String:
	if _waiting and _waiting.side == campaign.side and (_waiting.kind == "skirmish") == settings.skirmish:
		return _waiting.map
	return campaign.threat if campaign.threat and not settings.skirmish else other


func _ask_restart() -> void:
	_open(Dialogs.confirm("Start over?", Words.t("This gives back every place you have taken for %s.") % UnitCatalog.side_name(campaign.side), "Start over",
		func() -> void:
			_close_modal()
			campaign.reset()
			if _waiting and _waiting.side == campaign.side and _waiting.kind != "skirmish":
				_forget_battle()
			board.present(campaign)
			menu.refresh(""),
		_close_modal), _close_modal)


func _attack(id: String) -> void:
	if _changing or not (settings.skirmish or campaign.can_fight(id)):
		return
	var map := _map_of(id)
	if map == null:
		return
	var start := func() -> void:
		_close_modal()
		settings.map = id
		_enter_battle(map, "skirmish" if settings.skirmish else "defend" if id == campaign.threat else "attack")
	var price := PackedStringArray()
	if _waiting:
		price.append(Words.t("This gives up the battle for %s that you left.") % campaign.title(_waiting.map))
	if not campaign.threat in ["", id] and not settings.skirmish:
		price.append(Words.t("%s is marching on %s. It falls if you fight here first.") % [UnitCatalog.side_name(UnitCatalog.opponent(campaign.side)), campaign.title(campaign.threat)])
		if Rewards.at(campaign.threat) != "":
			price.append(Words.t("You would lose its reward: %s.") % Rewards.title(campaign.threat))
	if price.is_empty():
		start.call()
	else:
		_open(Dialogs.confirm("Start a new battle?", " ".join(price), "Start new battle", start, _close_modal, "Back"), _close_modal)


func _resume_battle() -> void:
	if _changing:
		return
	var map := _map_of(_waiting.map)
	if map == null:
		return
	for key: String in ["map", "side", "difficulty", "window", "sky"]:
		settings.set(key, _waiting[key])
	settings.mission = _waiting.get("mission", false)
	await _enter_battle(map, _waiting.kind, _waiting)


func _ask_abandon() -> void:
	_open(Dialogs.confirm("Give up this battle?", "You can fight it again from the beginning." if settings.skirmish else "The front line stays where it is. You can fight it again from the beginning.", "Give up",
		func() -> void:
			_close_modal()
			_forget_battle()
			menu.refresh(settings.map),
		_close_modal, "Keep it"), _close_modal)


func _forget_battle() -> void:
	BattleSave.erase()
	_waiting = {}
	if menu:
		menu.waiting = _waiting


## With `saved`, from _keep_battle(), an earlier battle goes on. It opens paused.
func _enter_battle(map: MapFile, kind := "attack", saved := {}) -> void:
	if not await _cover(map.meta.name):
		return
	_kind = kind
	_plan.assign(saved.get("plan", []))
	_clear_menu()
	await _load_map(map)
	_start_battle(saved)
	if saved:
		# A few frames let the units and the fog of war settle behind the curtain.
		for i in 3:
			await get_tree().process_frame
	_uncover()
	if saved:
		_pause()
	elif battle.mission:
		_open(Dialogs.briefing(battle, _close_modal), _close_modal)


## Attacking some places is a mission, and in a skirmish the player can choose it there.
func _has_mission() -> bool:
	return Mission.at(settings.map) != "" and (_kind == "attack" or (_kind == "skirmish" and settings.mission))


# --- Battles ----------------------------------------------------------------

func _start_battle(saved := {}) -> void:
	settings.store()
	if not saved:
		_forget_battle()
	battle = Battle.new()
	_stage.add_child(battle)
	var skirmish := _kind == "skirmish"
	var weather := Weather.chosen(settings.sky, settings.window, randi()) if skirmish else Weather.expected(settings.map, campaign.taken(), settings.window, randi())
	var mission := _has_mission()
	battle.begin(world, settings.side, settings.difficulty, audio, weather, saved.get("battle", {}),
		{"defender": settings.side if _kind == "defend" or mission else "", "mission": mission, "veterans": [] if skirmish else campaign.veterans, "rewards": {} if skirmish else {settings.side: campaign.rewards()}})
	battle.fx.shake = camera.add_shake
	weather_view = WeatherView.new()
	_stage.add_child(weather_view)
	weather_view.setup(battle, dusk, camera, camera.distance, audio)
	_tune_weather()
	battle.ended.connect(_on_ended)
	battle.started.connect(func() -> void:
		_plan = battle.deployment.plan(settings.side)
		audio.ui("start", -4.0))
	if _plan and not saved:
		battle.deployment.repeat(settings.side, _plan)
	control = PlayerControl.new()
	control.edge_scroll = settings.edge_scroll
	_stage.add_child(control)
	control.setup(battle, camera, settings.side)
	control.groups.from_save(saved.get("groups", {}), battle.units)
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
	if battle.preparing:
		camera.frame(world.data, battle.deployment.front(settings.side), camera.rig.yaw, 430.0)
		camera.rig.distance = 310.0
	if saved:
		camera.frame(world.data, saved.camera.focus, saved.camera.yaw, saved.camera.distance)
		camera.rig.tilt = saved.camera.tilt
	audio.music("battle", -17.0)


## Stores the battle, so that it can go on even if the system closes the game.
func _keep_battle() -> void:
	if battle == null or battle.over or _changing:
		return
	var rig := camera.rig
	BattleSave.keep({
		"kind": _kind, "map": settings.map, "side": settings.side, "difficulty": settings.difficulty, "window": settings.window, "sky": settings.sky, "mission": settings.mission, "battle": battle.to_save(), "plan": _plan, "groups": control.groups.to_save(battle.units),
		"camera": {"focus": rig.focus, "yaw": rig.yaw, "distance": rig.distance, "tilt": rig.tilt},
	})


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
	var report := {"taken": "", "lost": "", "threat": "", "back": []}
	if _kind != "skirmish":
		report = campaign.settle(settings.map, won, Campaign.STRIKES[settings.difficulty])
		report.back = campaign.keep_veterans(battle.survivors(battle.player), battle.fallen(battle.player))
	var earned := medals.record(Medals.facts(battle, winner, _kind, settings, campaign, report))
	_forget_battle()
	audio.ui("victory" if won else "defeat", -2.0)
	await get_tree().create_timer(2.6).timeout
	if battle != finished or _modal or _changing:
		return
	hud.visible = false
	_show_result(winner, report, earned)


func _show_result(winner: String, report: Dictionary, earned: Array[Dictionary]) -> void:
	var fresh: Array[String] = []
	fresh.assign([report.taken, report.lost].filter(func(id: String) -> bool: return id != ""))
	var back := _show_result.bind(winner, report, earned)
	_open(Dialogs.finished(battle, winner, campaign, _kind, report, earned, {"restart": _restart, "leave": _to_menu.bind(fresh),
		"report": func() -> void: _open(LedgerView.page(battle, back), back)}))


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
	_keep_battle()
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


## Everything on the map is written anew in the new language.
func _speak(language: String) -> void:
	if _changing:
		return
	var known := language == Words.spoken(settings.language)
	settings.language = language
	settings.store()
	if known:
		_close_modal()
		return
	Words.apply(language)
	UiStyle.speak(language)
	_to_menu()


func _open_about() -> void:
	_open(AboutView.page(_open_licences, _close_modal), _close_modal)


func _open_licences() -> void:
	_open(AboutView.licences(_open_about), _open_about)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or (what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("mobile")):
		_pause()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_keep_battle()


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
