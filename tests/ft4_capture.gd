extends SceneTree

## FT4 screenshots: likes for a no-scope, a 360, scope tiers, and a collateral.

const OUT_DIR := "/cursor/stores/self/artifacts"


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
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft4_ground_noscope.png")
	_log("GROUND", player, hud)

	await _air_spin(player)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft4_360_noscope.png")
	_log("360", player, hud)

	await _air_spin(player)
	player.set_scope_for_test(true, 0.10)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft4_360_quickscope.png")
	_log("QUICK", player, hud)

	await _air_spin(player)
	player.set_scope_for_test(true, 0.50)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _shot("ft4_360_hardscope.png")
	_log("HARD", player, hud)

	player.teleport_to_drop(1)
	await _sim(4)
	player.aim_at_world(Vector3(0.0, 1.3, -13.0))
	player.fire_sniper()
	await _shot("ft4_collateral_likes.png")
	_log("COLLATERAL", player, hud)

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
	await _shot("ft4_clip_over_no_likes.png")
	_log("CLIP_OVER", player, hud)

	player.teleport_to_drop(1)
	await _sim(6)
	player.aim_pitch_degrees(-14.0)
	await _shot("ft4_after_reset.png")
	_log("RESET", player, hud)
	print("CAPTURE_DONE")
	quit(0)


func _air_spin(player: PlayerController) -> void:
	player.teleport_to_drop(1)
	await _sim(4)
	Input.action_press("move_forward")
	var guard := 0
	while player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await _sim(1)
		guard += 1
	Input.action_release("move_forward")
	player.apply_yaw_degrees(360.0)


func _log(tag: String, player: PlayerController, hud: FirstTryHud) -> void:
	print(tag, " likes=", hud.likes(), " chain=", hud.tape_chain_text(), " math=", hud.tape_math_text(), " banner=", hud.banner_text().replace("\n", " | "))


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
	print("FRAME ", file_name, " ", image.get_width(), "x", image.get_height(), " err=", err)
