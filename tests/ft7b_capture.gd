extends SceneTree

## Mid-air pause flash, then a PAUSE SHOT kill.

const OUT_DIR := "/cursor/stores/self/artifacts"
const OUT_DIR_COPY := "/opt/cursor/artifacts"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	var player := arena.get_node("Player") as PlayerController
	var hud := arena.get_node("HUD") as FirstTryHud
	var target := arena.get_node("Targets/Target_1") as TargetDummy
	await _sim(12)
	await _air(player)
	_press_pause(hud)
	await _sim(1)
	print("FLASH paused=", paused, " settings=", hud.settings_visible(), " flash=", hud.tap_flash_visible(), " chain=", player.tape_chain_text())
	await _shot("ft7b_pause_flash.png")
	await _air(player)
	_press_pause(hud)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _sim(2)
	print("KILL chain=", hud.tape_chain_text(), " math=", hud.tape_math_text(), " likes=", hud.likes(), " banner=", hud.banner_text().replace("\n", " | "))
	await _shot("ft7b_pause_shot_kill.png")
	print("CAPTURE_DONE")
	quit(0)


func _press_pause(hud: FirstTryHud) -> void:
	var event := InputEventAction.new()
	event.action = "pause"
	event.pressed = true
	hud._unhandled_input(event)


func _air(player: PlayerController) -> void:
	player.teleport_to_drop(1)
	await _sim(4)
	Input.action_press("move_forward")
	var guard := 0
	while player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await _sim(1)
		guard += 1
	Input.action_release("move_forward")


func _sim(count: int) -> void:
	RenderingServer.render_loop_enabled = false
	for _i in count:
		await physics_frame


func _shot(file_name: String) -> void:
	paused = true
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	paused = false
	var image := root.get_texture().get_image()
	var path := OUT_DIR.path_join(file_name)
	var err := image.save_png(path)
	print("FRAME ", path, " ", image.get_width(), "x", image.get_height(), " err=", err)
	var copy_path := OUT_DIR_COPY.path_join(file_name)
	var copy_err := image.save_png(copy_path)
	print("FRAME ", copy_path, " ", image.get_width(), "x", image.get_height(), " err=", copy_err)
