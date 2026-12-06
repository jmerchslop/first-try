extends SceneTree

## Ship Deck, looking down at the pale floor so the crosshair outline is visible.

const OUT_DIR := "/cursor/stores/self/artifacts"
const OUT_DIR_COPY := "/opt/cursor/artifacts"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	change_scene_to_file("res://scenes/maps/shipyard.tscn")
	var yard: Node = null
	var picker: SpawnPicker = null
	for _i in 8:
		await process_frame
		yard = current_scene
		if yard != null and yard.get_node_or_null("HUD") != null:
			picker = (yard.get_node("HUD") as FirstTryHud).spawn_picker()
			if picker != null and picker.is_open():
				break
	RenderingServer.render_loop_enabled = true
	for _i in 4:
		await process_frame
	var press := InputEventKey.new()
	press.physical_keycode = KEY_S
	press.keycode = KEY_S
	press.pressed = true
	root.push_input(press)
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release)
	await process_frame
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter)
	var enter_up := enter.duplicate() as InputEventKey
	enter_up.pressed = false
	root.push_input(enter_up)
	await process_frame
	for _i in 16:
		await physics_frame
	var player := yard.get_node("Player") as PlayerController
	player.aim_pitch_degrees(-48.0)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	for _i in 3:
		await process_frame
	print("STOOD drop=", player.get_clip().active_drop, " pos=", player.global_position, " open=", picker.is_open(), " window=", root.size)
	await _shot("pt1_2_crosshair.png")
	print("CAPTURE_DONE")
	quit(0)


func _shot(file_name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := OUT_DIR.path_join(file_name)
	print("FRAME ", path, " ", image.get_width(), "x", image.get_height(), " err=", image.save_png(path))
	var copy_path := OUT_DIR_COPY.path_join(file_name)
	print("FRAME ", copy_path, " err=", image.save_png(copy_path))
