extends SceneTree

## FT2b screenshots: the viewmodel framing. Run windowed (not --headless):
## godot --path . --resolution 1920x1080 --script res://tests/ft2b_capture.gd -- <out_dir>

var _out_dir := "user://ft2b_shots"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	var player := arena.get_node("Player") as PlayerController
	var target := arena.get_node("Targets/Target_1") as TargetDummy
	var settings := FirstTrySettings.live
	await _sim(12)
	var rifle := player.get_node("CameraPivot/Camera3D/Rifle") as Node3D
	print("RIFLE pos=%s rot_deg=%s scale=%s" % [rifle.position, rifle.rotation_degrees, rifle.scale])

	for fov in [90.0, 70.0, 120.0]:
		settings.set_fov(fov)
		player.teleport_to_drop(1)
		await _sim(4)
		player.aim_pitch_degrees(-12.0)
		await _shot("ft2b_hip_fov%d.png" % int(fov))
	settings.set_fov(90.0)

	player.teleport_to_drop(1)
	await _sim(4)
	player.aim_at_world(target.aim_point())
	Input.action_press("ads")
	await _shot("ft2b_ads.png")
	print("ADS fov=%s rifle_visible=%s" % [player.camera_fov(), rifle.visible])
	Input.action_release("ads")
	await _shot("ft2b_ads_released.png")
	print("RELEASED fov=%s rifle_visible=%s" % [player.camera_fov(), rifle.visible])

	# Nose into the west face of EastBlock (x = 19), walking forward until the capsule stops.
	await _wall_shot(player, -90.0, 0.0, "ft2b_wall.png")
	# Same wall at a 40 degree angle, looking a little down, so the barrel lies along it.
	await _wall_shot(player, -50.0, -10.0, "ft2b_wall_angle.png")

	player.teleport_to_drop(1)
	await _sim(4)
	Input.action_press("move_forward")
	var guard := 0
	while player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await _sim(1)
		guard += 1
	Input.action_release("move_forward")
	await _sim(8)
	player.aim_pitch_degrees(-20.0)
	print("AIR state=%s rifle_visible=%s" % [player.clip_status_text(), rifle.visible])
	await _shot("ft2b_airborne.png")
	print("CAPTURE_DONE")
	quit(0)


func _wall_shot(player: PlayerController, yaw_deg: float, pitch_deg: float, file_name: String) -> void:
	player.teleport_to_drop(1)
	await _sim(2)
	player.global_position = Vector3(17.6, 0.05, 2.0)
	player.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	player.aim_pitch_degrees(pitch_deg)
	Input.action_press("move_forward")
	for _i in 40:
		await _sim(1)
	Input.action_release("move_forward")
	await _sim(2)
	var camera := player.get_node("CameraPivot/Camera3D") as Camera3D
	print("WALL %s camera_x=%.3f gap_to_wall=%.3f" % [file_name, camera.global_position.x, 19.0 - camera.global_position.x])
	await _shot(file_name)


func _sim(count: int) -> void:
	RenderingServer.render_loop_enabled = false
	for _i in count:
		await physics_frame


func _shot(file_name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for _i in 3:
		await process_frame
	var image := root.get_texture().get_image()
	var path := _out_dir.path_join(file_name)
	var err := image.save_png(path)
	print("FRAME ", file_name, " ", image.get_width(), "x", image.get_height(), " err=", err)
