extends SceneTree

## Picker at startup, then the player standing on the spawn they picked.

const OUT_DIR := "/cursor/stores/self/artifacts"
const OUT_DIR_COPY := "/opt/cursor/artifacts"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	change_scene_to_file("res://scenes/test_arena.tscn")
	var arena: Node = null
	for _i in 8:
		await process_frame
		arena = current_scene
		if arena != null and arena.get_node_or_null("HUD") != null:
			var hud := arena.get_node("HUD") as FirstTryHud
			if hud.spawn_picker() != null and hud.spawn_picker().is_open():
				break
	var picker := (arena.get_node("HUD") as FirstTryHud).spawn_picker()
	print("OPEN active=", picker.is_active(), " open=", picker.is_open(), " highlight=", picker.highlighted())
	RenderingServer.render_loop_enabled = true
	for _i in 4:
		await process_frame
	await _shot("ft13a_picker.png")
	_tap(KEY_S)
	_tap(KEY_S)
	_tap(KEY_S)
	await process_frame
	print("HIGHLIGHT ", picker.highlighted())
	_tap(KEY_ENTER)
	await process_frame
	for _i in 12:
		await physics_frame
	var player := arena.get_node("Player") as PlayerController
	player.rotation.y = deg_to_rad(90.0)
	player.aim_pitch_degrees(-28.0)
	print("STOOD drop=", player.get_clip().active_drop, " pos=", player.global_position, " label=", player.drop_label())
	await _shot("ft13a_spawn.png")
	print("CAPTURE_DONE")
	quit(0)


func _tap(code: Key) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = code
	press.keycode = code
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventKey.new()
	release.physical_keycode = code
	release.keycode = code
	release.pressed = false
	Input.parse_input_event(release)


func _shot(file_name: String) -> void:
	var was_paused := paused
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
	paused = was_paused
