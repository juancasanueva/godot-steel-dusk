extends Node3D
## Development camera: godot --path . res://tests/shot.tscn -- map out.png x z distance pitch yaw
## Several shots can be queued by separating them with a comma argument.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var file := MapFile.open(args[0])
	var data := MapData.from_file(file)
	add_child(Dusk.new())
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
	for shot in " ".join(args.slice(1)).split(","):
		var v := shot.strip_edges().split(" ")
		var target := data.on_ground(Vector3(float(v[1]), 0, float(v[2])))
		var basis_ := Basis.from_euler(Vector3(deg_to_rad(-float(v[4])), deg_to_rad(float(v[5])), 0))
		camera.global_transform = Transform3D(basis_, target + basis_.z * float(v[3]))
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(v[0])
		print(v[0], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
