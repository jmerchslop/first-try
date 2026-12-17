extends SceneTree

## Peak inspect pose on drop 1.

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
	await _sim(12)
	player.teleport_to_drop(1)
	await _sim(8)
	player.inspect_pressed()
	player.tick_swap(0.30)
	player.aim_pitch_degrees(-8.0)
	await _shot("ft7a_inspect_peak.png")
	print("INSPECT dip=", player.inspect_dip(), " running=", player.inspect_running(), " chain=", player.tape_chain_text())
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
