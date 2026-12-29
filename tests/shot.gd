extends Node3D
## Development camera: godot --path . res://tests/shot.tscn -- map out.png x z distance pitch yaw
## Several shots can be queued by separating them with a comma argument.
## WEATHER="hour kind[,hour kind...]" in the environment takes every shot under each of these; {} in a file name becomes "hour-kind".


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var file := MapFile.open(args[0])
	var data := MapData.from_file(file)
	var dusk := Dusk.new()
	add_child(dusk)
	var world := MapWorld.new()
	add_child(world)
	var camera := Camera3D.new()
	camera.fov = 38
	camera.far = 5000
	camera.near = 1
	add_child(camera)
	var started := Time.get_ticks_msec()
	await world.load_map(file, data)
	print("loaded in ", Time.get_ticks_msec() - started, " ms")
	for sky in OS.get_environment("WEATHER").split(","):
		for shot in " ".join(args.slice(1)).split(","):
			var v := shot.strip_edges().split(" ")
			var target := data.on_ground(Vector3(float(v[1]), 0, float(v[2])))
			var basis_ := Basis.from_euler(Vector3(deg_to_rad(-float(v[4])), deg_to_rad(float(v[5])), 0))
			camera.global_transform = Transform3D(basis_, target + basis_.z * float(v[3]))
			dusk.settle()
			if sky != "":
				var weather := Weather.new(float(sky.get_slice(" ", 0)), sky.get_slice(" ", 1), sky.get_slice(" ", 1) in ["snow", "blizzard"] or sky.get_slice(" ", 2) == "cold", 1)
				dusk.follow(weather, 1.0, float(v[3]))
			var name_ := v[0].replace("{}", sky.replace(" ", "-"))
			for i in 12:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(name_)
			print(name_, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				" tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
