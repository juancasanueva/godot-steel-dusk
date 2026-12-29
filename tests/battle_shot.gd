extends Node3D
## Pictures from a running battle: ... res://tests/battle_shot.tscn -- map seconds [out.png focus distance pitch yaw , ...]
## WEATHER="hour kind" in the environment sets the weather. `focus` is a unit id, "jet", "drone" or "point0". The battle runs at high speed until the time is reached.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 7)
	var file := MapFile.open(args[0])
	var data := MapData.from_file(file)
	var world := MapWorld.new()
	add_child(world)
	var dusk := Dusk.new()
	add_child(dusk)
	await world.load_map(file, data)
	var camera := Camera3D.new()
	camera.far = 4000.0
	camera.fov = 38.0
	add_child(camera)
	camera.make_current()
	var battle := Battle.new()
	add_child(battle)
	var audio := AudioBank.new()
	add_child(audio)
	var sky := OS.get_environment("WEATHER").split(" ", false)
	var weather: Weather = null
	if sky.size() > 1:
		weather = Weather.new(float(sky[0]), sky[1], sky.size() > 2 or sky[1] in ["snow", "blizzard"], 3)
		weather.changing = false
	battle.begin(world, "", 1, audio, weather)
	var view := WeatherView.new()
	add_child(view)
	var gap := [150.0]
	view.setup(battle, dusk, camera, func() -> float: return gap[0], audio)
	var shots: Array[PackedStringArray] = []
	var rest := " ".join(args.slice(2)).split(",", false)
	for part in rest:
		shots.append(part.strip_edges().split(" ", false))
	Engine.time_scale = 1.0
	battle.set_process(false)
	while battle.clock < float(args[1]):
		for i in 12:
			battle._process(0.05)
		await get_tree().process_frame
	battle.set_process(true)
	for shot in shots:
		if shot[1] == "jet":
			battle.sides.nato.supply = 999.0
			battle.supports.call_in("nato", "airstrike", battle.points[4].position)
			await get_tree().create_timer(1.6).timeout
		await get_tree().create_timer(1.2).timeout
		var at := Vector3.ZERO
		if shot[1].begins_with("point"):
			at = battle.points[int(shot[1].substr(5))].position
		for flyer in battle.supports.flyers:
			if flyer.kind == shot[1]:
				at = flyer.view.position
		for unit in battle.units:
			if unit.id == shot[1]:
				at = unit.position
				if unit.target:
					break
		var pitch := deg_to_rad(float(shot[3]))
		var yaw := deg_to_rad(float(shot[4]))
		var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
		camera.position = at + back * float(shot[2])
		camera.look_at(at + Vector3.UP * 2.0)
		gap[0] = float(shot[2])
		for i in 8:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot[0])
		print("%s at %s, %d draw calls, %.1f ms" % [shot[1], at, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), 1000.0 / Engine.get_frames_per_second()])
	get_tree().quit()
