extends SceneTree

## FT5b screenshots: the swap dip, a live Y-Y, and the full line.

const OUT_DIR := "/cursor/stores/self/artifacts"
const OUT_DIR_COPY := "/opt/cursor/artifacts"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	var player := arena.get_node("Player") as PlayerController
	var hud := arena.get_node("HUD") as FirstTryHud
	var target := arena.get_node("Targets/Target_1") as TargetDummy
	await _sim(12)

	player.teleport_to_drop(1)
	await _sim(6)
	player.aim_pitch_degrees(-12.0)
	await _shot("ft5b_rifle_idle.png")
	_log("IDLE", player, hud)

	player.swap_pressed()
	player.tick_swap(0.15)
	await _shot("ft5b_swap_dip.png", true)
	_log("DIP", player, hud)
	player.tick_swap(0.20)

	await _air(player)
	_pair(player, 0.10)
	player.tick_swap(0.25)
	player.aim_pitch_degrees(-8.0)
	await _shot("ft5b_yy_live.png")
	_log("LIVE", player, hud)

	await _air(player)
	_pair(player, 0.10)
	player.tick_swap(0.25)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft5b_yy_noscope.png")
	_log("NOSCOPE", player, hud)

	await _air(player)
	player.apply_yaw_degrees(360.0)
	player.apply_yaw_degrees(-360.0)
	_pair(player, 0.10)
	player.tick_swap(0.25)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft5b_full_line.png")
	_log("FULL", player, hud)

	await _air(player)
	player.swap_pressed()
	player.tick_swap(0.15)
	player.aim_pitch_degrees(-8.0)
	await _shot("ft5b_single_tap_no_yy.png", true)
	_log("SINGLE", player, hud)

	player.teleport_to_drop(1)
	await _sim(6)
	player.swap_pressed()
	player.tick_swap(0.10)
	player.swap_pressed()
	player.tick_swap(0.05)
	player.aim_pitch_degrees(-12.0)
	await _shot("ft5b_ground_swap_nothing.png", true)
	_log("GROUND", player, hud)

	player.teleport_to_drop(1)
	await _sim(6)
	player.aim_pitch_degrees(-12.0)
	await _shot("ft5b_after_reset.png")
	_log("RESET", player, hud)
	print("CAPTURE_DONE")
	quit(0)


func _pair(player: PlayerController, gap: float) -> void:
	player.swap_pressed()
	player.tick_swap(gap)
	player.swap_pressed()


func _air(player: PlayerController) -> void:
	player.teleport_to_drop(1)
	await _sim(4)
	Input.action_press("move_forward")
	var guard := 0
	while player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await _sim(1)
		guard += 1
	Input.action_release("move_forward")


func _log(tag: String, player: PlayerController, hud: FirstTryHud) -> void:
	print(tag, " likes=", hud.likes(), " chain=", hud.tape_chain_text(), " math=", hud.tape_math_text(), " locked=", player.swap_locked(), " dip=", player.swap_dip(), " banner=", hud.banner_visible())


func _sim(count: int) -> void:
	RenderingServer.render_loop_enabled = false
	for _i in count:
		await physics_frame


func _shot(file_name: String, hold_pose: bool = false) -> void:
	# A rendered frame can spend longer than one physics step. Hold the pose
	# so the dip screenshot is the middle of the swap, not the frame after it.
	if hold_pose:
		paused = true
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	if hold_pose:
		paused = false
	var image := root.get_texture().get_image()
	var path := OUT_DIR.path_join(file_name)
	var err := image.save_png(path)
	print("FRAME ", path, " ", image.get_width(), "x", image.get_height(), " err=", err)
	var copy_path := OUT_DIR_COPY.path_join(file_name)
	var copy_err := image.save_png(copy_path)
	print("FRAME ", copy_path, " ", image.get_width(), "x", image.get_height(), " err=", copy_err)
