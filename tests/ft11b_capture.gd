extends SceneTree

## Handover at 0.05s, then the 0.15s peak with only the pistol.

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
	player.teleport_to_drop(1)
	await _sim(6)
	player.aim_pitch_degrees(-6.0)
	player.swap_pressed()
	player.tick_swap(0.05)
	var rifle := player.get_node("CameraPivot/Camera3D/Rifle") as Node3D
	var pistol := player.get_node("CameraPivot/Camera3D/Pistol") as Node3D
	print("HAND dip=", player.swap_dip(), " rifle=", rifle.visible, " pistol=", pistol.visible, " rifle_pos=", rifle.position)
	await _shot("ft11b_handover.png")
	player.tick_swap(0.10)
	print("PEAK dip=", player.swap_dip(), " rifle=", rifle.visible, " pistol=", pistol.visible, " rifle_pos=", rifle.position, " pistol_pos=", pistol.position)
	await _shot("ft11b_peak.png")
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
