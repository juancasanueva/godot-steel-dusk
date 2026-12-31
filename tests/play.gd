extends Node
## Plays the real game with injected input and takes pictures.
##   godot --path . res://tests/play.tscn -- "wait 2; shot menu.png; start; tap own; tap 700 300; shot battle.png"
## The variable SPEAK sets the language, English is the default.
## Steps: wait s | shot file | start [kind] | setup [kind] (without starting) | place id place [degrees] | tap x y | tap own [n] | tap enemy | hold own | drag x1 y1 x2 y2 | twist degrees |
##        pinch factor | box x1 y1 x2 y2 | click x y | rclick x y | key NAME | run s (fast forward) | set key value | press text | say |
##        map id (for start, wherever the front is) | choose id | take id... | threaten id | veterans id... | win | lose |
##        go place | follow unit | zoom d | yaw degrees | lens tilt | fight point | spawn place unit... | strike side id place | tickets side n | left s (of a mission) | crush radius |
##        weather hour kind [cold] | turn kind | lightning | own point [side] | supply side n | card id | hover x y | autopilot |
##        group n first last (own vehicles, counted from 0) | alarm | wreck n (both of a raid) | blast metres place (an explosion with this splash) | frames s (how long they take, with --disable-vsync)

var main: Main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(5)
	var settings := Settings.restore()
	settings.language = OS.get_environment("SPEAK") if OS.has_environment("SPEAK") else "en"
	settings.store()
	main = load("res://src/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	while main.menu == null:
		await get_tree().process_frame
	await get_tree().create_timer(0.7).timeout
	for step in " ".join(OS.get_cmdline_user_args()).split(";", false):
		await _run(step.strip_edges().split(" ", false))
	get_tree().quit()


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _real(at: Vector2) -> Vector2:
	return at * Vector2(get_window().size) / _size()


func _touch(index: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = _real(at)
	event.pressed = down
	Input.parse_input_event(event)


func _slide(index: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = _real(to)
	event.relative = _real(to - from)
	event.velocity = event.relative * 60.0
	Input.parse_input_event(event)


func _button(at: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = _real(at)
	event.global_position = event.position
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)


func _find(who: String, number := 0) -> Vector2:
	var found: Array[Unit] = []
	for unit in main.battle.units:
		if (unit.faction == main.control.side) == (who == "own") and unit.spotted:
			found.append(unit)
	if found.is_empty():
		print("nobody to tap: ", who)
		return Vector2.INF
	var unit := found[mini(number, found.size() - 1)]
	if who != "own" or number > 0:
		main.camera.jump_to(unit.position)
		await get_tree().create_timer(0.8).timeout
	return main.camera.unproject_position(unit.aim_point())


## A place by control point number, by the side whose base it is, by coordinates such as 120,-45, or "store" and "out" of a raid.
func _place(name_or_number: String) -> Vector3:
	if name_or_number.contains(","):
		var at := name_or_number.split_floats(",")
		return main.battle.data.on_ground(Vector3(at[0], 0, at[1]))
	if name_or_number == "store":
		return main.battle.mission.stores.front().position
	if name_or_number == "out":
		return main.battle.mission.way_out
	return main.battle.points[int(name_or_number)].position if name_or_number.is_valid_int() else main.battle.bases[name_or_number]


func _run(step: PackedStringArray) -> void:
	match step[0]:
		"wait":
			await get_tree().create_timer(float(step[1])).timeout
		"shot":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(step[1])
			print("%s  %d draw calls  %.0f fps" % [step[1].get_file(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Engine.get_frames_per_second()])
		"start", "setup":
			await main._enter_battle(MapFile.open(main.settings.map), step[1] if step.size() > 1 else "attack")
			if step[0] == "start":
				main.battle.deployment.auto(main.settings.side)
				main.battle.start()
			await get_tree().create_timer(0.8).timeout
		"place":
			main.battle.deployment.place(step[1], _place(step[2]), deg_to_rad(float(step[3])) if step.size() > 3 else INF)
		"map":
			main.settings.map = step[1]
		"choose":
			main.board.pick(main.board.screen_of(step[1]))
			await get_tree().create_timer(0.8).timeout
		"take":
			for id in step.slice(1):
				main.campaign.conquer(id)
			main.board.present(main.campaign)
			main.menu.refresh("")
			await get_tree().create_timer(0.8).timeout
		"threaten":
			main.campaign.threat = step[1]
			main.board.present(main.campaign)
			main.menu.refresh(step[1])
		"veterans":
			main.campaign.keep_veterans(Array(step.slice(1)).map(func(id: String) -> Dictionary: return {"id": id, "rank": 1 + randi() % 3, "dealt": 1000.0}))
			main.menu.refresh(main.board.chosen)
		"win", "lose":
			main.battle.finish(main.settings.side if step[0] == "win" else UnitCatalog.opponent(main.settings.side))
			await get_tree().create_timer(3.4).timeout
		"set":
			main.settings.set(step[1], str_to_var(step[2]))
			main.settings.apply(get_viewport(), main.dusk)
			Words.apply(main.settings.language)
		"run":
			for i in int(float(step[1]) * 20.0):
				main.battle._process(0.05)
				if i % 20 == 0:
					await get_tree().process_frame
		"group":
			main.control.groups.put(int(step[1]), main.control.own_units().slice(int(step[2]), int(step[3]) + 1))
		"go":
			main.camera.jump_to(_place(step[1]))
			await get_tree().create_timer(0.8).timeout
		"follow":
			for unit in main.battle.units:
				if unit.id == step[1] and unit.spotted:
					main.camera.jump_to(unit.position)
			await get_tree().create_timer(0.7).timeout
		"fight":
			# Put two groups face to face near a point.
			var at := main.battle.points[int(step[1])].position
			for side: String in ["nato", "russia"]:
				var slots := main.battle.navigator.formation(at + Vector3(-55 if side == "nato" else 55, 0, 0), 7, 13.0)
				for i in 7:
					main.battle.spawn(UnitCatalog.roster(side)[i], slots[i])
			main.camera.jump_to(at)
			await get_tree().create_timer(0.7).timeout
		"spawn":
			for id in step.slice(2):
				main.battle.spawn(id, main.battle.navigator.formation(_place(step[1]), 12, 14.0)[main.battle.units.size() % 12])
		"crush":
			main.world.props.crush(main.camera.rig.focus, float(step[1]), Vector3.RIGHT)
			await get_tree().create_timer(1.5).timeout
		"weather":
			main.battle.weather.begin(float(step[1]), step[2], step[2] in ["snow", "blizzard"] or step.size() > 3)
			await get_tree().create_timer(0.6).timeout
		"turn":
			main.battle.weather.turn(step[1])
		"lightning":
			main.battle.weather.struck.emit()
		"own":
			var side: String = step[2] if step.size() > 2 else main.settings.side
			main.battle.points[int(step[1])].from_save({"owner": side, "taking": side, "progress": 1.0})
		"card":
			for card: UnitCard in main.hud.find_children("*", "UnitCard", true, false):
				if card.id == step[1] and card.is_visible_in_tree():
					card.pressed.emit()
			await get_tree().create_timer(0.3).timeout
		"hover":
			var motion := InputEventMouseMotion.new()
			motion.position = _real(Vector2(float(step[1]), float(step[2])))
			motion.global_position = motion.position
			Input.parse_input_event(motion)
			await get_tree().create_timer(0.3).timeout
		"frames":
			var times := PackedFloat32Array()
			var until := Time.get_ticks_msec() + int(float(step[1]) * 1000.0)
			while Time.get_ticks_msec() < until:
				var from := Time.get_ticks_usec()
				await get_tree().process_frame
				times.append((Time.get_ticks_usec() - from) / 1000.0)
			times.sort()
			print("%d frames, middle %.1f ms, slowest hundredth %.1f ms" % [times.size(), times[times.size() / 2], times[int(times.size() * 0.99)]])
		"blast":
			main.battle.burst(_place(step[2]), {"damage": 300, "penetration": 480, "splash": float(step[1])}, null, "")
		"autopilot":
			main.battle.commanders.append(Commander.new(main.battle, main.settings.side, 1))
		"supply":
			main.battle.sides[step[1]].supply = float(step[2])
		"alarm":
			main.battle.mission.raise_alarm()
		"wreck":  # Destroys the first stores of a raid.
			for store: Unit in main.battle.mission.stores.slice(0, int(step[1])):
				store.suffer(9999.0, null)
		"left":
			main.battle.mission.left = float(step[1])
		"tickets":
			main.battle.sides[step[1]].tickets = float(step[2])
		"lens":
			main.camera.rig.tilt = float(step[1])
			await get_tree().create_timer(0.5).timeout
		"yaw":
			main.camera.rig.yaw = deg_to_rad(float(step[1]))
			await get_tree().create_timer(0.5).timeout
		"strike":
			main.battle.sides[step[1]].supply = 1500.0
			main.battle.supports.call_in(step[1], step[2], _place(step[3]))
		"zoom":
			main.camera.rig.distance = float(step[1])
			await get_tree().create_timer(0.5).timeout
		"tap", "hold":
			var at := Vector2(float(step[1]), float(step[2])) if step.size() > 2 and step[1].is_valid_float() else await _find(step[1], int(step[2]) if step.size() > 2 else 0)
			if at == Vector2.INF:
				return
			_touch(0, at, true)
			await get_tree().create_timer(0.07 if step[0] == "tap" else 0.5).timeout
			_touch(0, at, false)
			await get_tree().create_timer(0.4).timeout
		"drag", "box":
			var from := Vector2(float(step[1]), float(step[2]))
			var to := Vector2(float(step[3]), float(step[4]))
			_touch(0, from, true)
			if step[0] == "box":
				await get_tree().create_timer(0.5).timeout
			for i in 15:
				_slide(0, from.lerp(to, i / 15.0), from.lerp(to, (i + 1) / 15.0))
				await get_tree().process_frame
			await get_tree().create_timer(0.1).timeout
			_touch(0, to, false)
			await get_tree().create_timer(0.3).timeout
		"twist", "pinch":
			var middle := _size() * 0.5
			var arm := Vector2(130, 0)
			_touch(0, middle - arm, true)
			_touch(1, middle + arm, true)
			for i in 20:
				var share := (i + 1) / 20.0
				var next := Vector2(130, 0).rotated(deg_to_rad(float(step[1])) * share) if step[0] == "twist" else Vector2(130 * lerpf(1.0, float(step[1]), share), 0)
				_slide(0, middle - arm, middle - next)
				_slide(1, middle + arm, middle + next)
				arm = next
				await get_tree().process_frame
			_touch(0, middle - arm, false)
			_touch(1, middle + arm, false)
			await get_tree().create_timer(0.5).timeout
		"click", "rclick":
			var button := MOUSE_BUTTON_LEFT if step[0] == "click" else MOUSE_BUTTON_RIGHT
			var at := Vector2(float(step[1]), float(step[2]))
			_button(at, button, true)
			await get_tree().process_frame
			_button(at, button, false)
			await get_tree().create_timer(0.3).timeout
		"key":
			for down: bool in [true, false]:
				var event := InputEventKey.new()
				event.physical_keycode = OS.find_keycode_from_string(step[1])
				event.keycode = event.physical_keycode
				event.pressed = down
				Input.parse_input_event(event)
				await get_tree().create_timer(0.15).timeout
		"press":
			if not _press(main._layer, " ".join(step.slice(1))):
				print("no button ", " ".join(step.slice(1)))
			await get_tree().create_timer(0.8).timeout
		"say":
			var c := main.control
			print("selected ", c.selection.map(func(u: Unit) -> String: return "%s:%s" % [u.id, Unit.Order.keys()[u.order]]) if c else [],
				" units %d supply %d flyers %s" % [main.battle.count(main.settings.side), main.battle.sides[main.settings.side].supply, main.battle.supports.flyers.map(func(f: Flyer) -> String: return "%s:%s" % [f.kind, f.alive])] if main.battle else "",
				" yaw %.2f distance %.0f focus %s" % [main.camera.rig.yaw, main.camera.rig.distance, main.camera.rig.focus.round()], " mode '", c.mode if c else "", "'")


func _press(node: Node, text: String) -> bool:
	if node is Button and text in [node.text, node.tooltip_text] and node.is_visible_in_tree():
		node.pressed.emit()
		return true
	for child in node.get_children():
		if _press(child, text):
			return true
	return false
