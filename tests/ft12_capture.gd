extends SceneTree

## Halfway through a frontflip, then the FRONTFLIP tape after it ends.

const OUT_DIR := "/cursor/stores/self/artifacts"
const OUT_DIR_COPY := "/opt/cursor/artifacts"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	var player := arena.get_node("Player") as PlayerController
	await _sim(10)
	player.teleport_to_drop(4)
	await _sim(8)
	Input.action_press("move_forward")
	var guard := 0
	while player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await _sim(1)
		guard += 1
	Input.action_release("move_forward")
	player.aim_pitch_degrees(-20.0)
	player.flip_pressed(true)
	await _sim(18)
	print("MID flipping=", player.is_flipping(), " offset=", player.flip_offset_degrees(), " chain=", player.tape_chain_text())
	await _shot("ft12_frontflip_mid.png")
	while player.is_flipping():
		await _sim(1)
	player.aim_pitch_degrees(-25.0)
	print("DONE chain=", player.tape_chain_text(), " math=", player.tape_math_text(), " offset=", player.flip_offset_degrees())
	await _shot("ft12_frontflip_tape.png")
	print("CAPTURE_DONE")
	quit(0)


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
