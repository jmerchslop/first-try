extends SceneTree

## Drop 3 ladder, then a mid-hang with the LADDER STALL tape.

const OUT_DIR := "/cursor/stores/self/artifacts"
const OUT_DIR_COPY := "/opt/cursor/artifacts"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	var player := arena.get_node("Player") as PlayerController
	var ladder := arena.get_node("GrabLadders/LadderA") as Node3D
	await _sim(12)
	player.teleport_to_drop(3)
	await _sim(8)
	player.global_position = Vector3(12.2, 20.0, 8.0)
	player.velocity = Vector3.ZERO
	player.aim_at_world(Vector3(13.1, 14.0, 8.0))
	await _shot("ft10a_ladder.png")
	player.teleport_to_drop(3)
	await _sim(6)
	Input.action_press("move_left")
	var frames := 0
	while not player.is_hanging() and frames < 90:
		await _sim(1)
		frames += 1
	Input.action_release("move_left")
	player.aim_at_world(Vector3(13.15, 21.2, 8.0))
	print("HANG frames=", frames, " chain=", player.tape_chain_text(), " pos=", player.global_position, " hanging=", player.is_hanging())
	await _shot("ft10a_ladder_stall.png")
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
