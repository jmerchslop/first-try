extends SceneTree

## FT5a screenshots: a live Switchback, scope tiers, a long chain, a shake, and reset.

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

	await _air(player)
	player.apply_yaw_degrees(200.0)
	player.apply_yaw_degrees(-100.0)
	player.aim_pitch_degrees(-8.0)
	await _shot("ft5a_switchback_live.png")
	_log("LIVE", player, hud)

	await _air(player)
	player.apply_yaw_degrees(200.0)
	player.apply_yaw_degrees(-100.0)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft5a_switchback_noscope.png")
	_log("NOSCOPE", player, hud)

	await _air(player)
	player.apply_yaw_degrees(360.0)
	player.apply_yaw_degrees(-360.0)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft5a_360_sb_360_noscope.png")
	_log("360", player, hud)

	await _air(player)
	player.apply_yaw_degrees(200.0)
	player.apply_yaw_degrees(-100.0)
	player.set_scope_for_test(true, 0.10)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft5a_sb_quickscope.png")
	_log("QUICK", player, hud)

	await _air(player)
	player.apply_yaw_degrees(200.0)
	player.apply_yaw_degrees(-100.0)
	player.set_scope_for_test(true, 0.50)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft5a_sb_hardscope.png")
	_log("HARD", player, hud)

	await _air(player)
	for step in [360.0, -360.0, 360.0, -360.0, 360.0, -360.0]:
		player.apply_yaw_degrees(step)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft5a_long_chain.png")
	_log("LONG", player, hud)

	await _air(player)
	for _i in 40:
		player.apply_yaw_degrees(15.0)
		player.apply_yaw_degrees(-15.0)
	player.aim_pitch_degrees(-8.0)
	await _shot("ft5a_shake_nothing.png")
	_log("SHAKE", player, hud)

	player.teleport_to_drop(1)
	await _sim(6)
	player.aim_pitch_degrees(-14.0)
	await _shot("ft5a_after_reset.png")
	_log("RESET", player, hud)
	print("CAPTURE_DONE")
	quit(0)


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
	print(tag, " likes=", hud.likes(), " chain=", hud.tape_chain_text(), " math=", hud.tape_math_text(), " font=", hud.tape_chain_font_size(), " banner=", hud.banner_text().replace("\n", " | "))


func _sim(count: int) -> void:
	RenderingServer.render_loop_enabled = false
	for _i in count:
		await physics_frame


func _shot(file_name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := OUT_DIR.path_join(file_name)
	var err := image.save_png(path)
	print("FRAME ", path, " ", image.get_width(), "x", image.get_height(), " err=", err)
	var copy_path := OUT_DIR_COPY.path_join(file_name)
	var copy_err := image.save_png(copy_path)
	print("FRAME ", copy_path, " ", image.get_width(), "x", image.get_height(), " err=", copy_err)
