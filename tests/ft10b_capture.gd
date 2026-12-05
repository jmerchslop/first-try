extends SceneTree

## Mid-lurch off the Drop 3 ladder, with the LADDER LURCH tape.

const OUT_DIR := "/cursor/stores/self/artifacts"
const OUT_DIR_COPY := "/opt/cursor/artifacts"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	var player := arena.get_node("Player") as PlayerController
	await _sim(12)
	player.teleport_to_drop(3)
	await _sim(6)
	Input.action_press("move_left")
	var frames := 0
	while not player.is_hanging() and frames < 90:
		await _sim(1)
		frames += 1
	Input.action_release("move_left")
	for _i in 8:
		await _sim(1)
	var lurched := player.ladder_lurch()
	for _i in 18:
		await _sim(1)
	player.aim_at_world(Vector3(16.0, 22.0, 8.0))
	print("LURCH ok=", lurched, " chain=", player.tape_chain_text(), " math=", player.tape_math_text(), " pos=", player.global_position, " vel=", player.velocity)
	await _shot("ft10b_lurch.png")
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
