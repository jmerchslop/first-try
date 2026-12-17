extends SceneTree

## FT3 screenshots: the lineup, collaterals, a grounded kill, and a dry landing.

const OUT_DIR := "/cursor/stores/self/artifacts"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	var player := arena.get_node("Player") as PlayerController
	await _sim(12)
	player.teleport_to_drop(1)
	await _sim(6)
	player.aim_pitch_degrees(-14.0)
	await _shot("ft3_lineup_ready.png")

	player.teleport_to_drop(1)
	await _sim(4)
	player.aim_at_world(Vector3(0.0, 1.3, -13.0))
	player.fire_sniper()
	await _shot("ft3_collateral_x3.png")
	print("X3 kills=", player.last_shot_kill_names, " end=", player.last_shot_end, " banner=", (arena.get_node("HUD") as FirstTryHud).banner_text().replace("\n", " | "))

	player.teleport_to_drop(1)
	await _sim(4)
	player.aim_at_world(Vector3(0.0, 0.5, -13.0))
	player.fire_sniper()
	await _shot("ft3_collateral_x2.png")

	player.teleport_to_drop(1)
	await _sim(4)
	player.aim_at_world((arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	player.fire_sniper()
	await _shot("ft3_single_kill.png")

	player.teleport_to_drop(1)
	await _sim(4)
	Input.action_press("move_forward")
	var guard := 0
	while player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await _sim(1)
		guard += 1
	Input.action_release("move_forward")
	guard = 0
	while player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await _sim(1)
		guard += 1
	player.aim_pitch_degrees(-8.0)
	await _shot("ft3_clip_over_no_kill.png")

	player.teleport_to_drop(1)
	await _sim(6)
	player.aim_pitch_degrees(-14.0)
	await _shot("ft3_after_reset.png")
	print("CAPTURE_DONE")
	quit(0)


func _sim(count: int) -> void:
	RenderingServer.render_loop_enabled = false
	for _i in count:
		await physics_frame


func _shot(file_name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_save(file_name, image)


func _save(file_name: String, image: Image) -> void:
	var path := OUT_DIR.path_join(file_name)
	var err := image.save_png(path)
	print("FRAME ", file_name, " ", image.get_width(), "x", image.get_height(), " err=", err)
