extends SceneTree

## Amber wallbang panels, then a WALLBANG kill.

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
	var target := arena.get_node("Targets/Target_3") as TargetDummy
	await _sim(12)
	player.teleport_to_drop(1)
	await _sim(4)
	player.global_position = Vector3(0.0, 1.8, 6.5)
	player.velocity = Vector3.ZERO
	player.aim_at_world(Vector3(-1.0, 1.1, -0.2))
	await _shot("ft8_amber_panels.png")
	player.teleport_to_drop(1)
	await _sim(4)
	player.aim_at_world(target.aim_point())
	player.fire_sniper()
	await _sim(2)
	print("KILL chain=", hud.tape_chain_text(), " math=", hud.tape_math_text(), " likes=", hud.likes())
	await _shot("ft8_wallbang_kill.png")
	print("CAPTURE_DONE")
	quit(0)


func _sim(count: int) -> void:
	RenderingServer.render_loop_enabled = false
	for _i in count:
		await physics_frame


func _shot(file_name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for _i in 3:
		await process_frame
	var image := root.get_texture().get_image()
	var path := OUT_DIR.path_join(file_name)
	var err := image.save_png(path)
	print("FRAME ", path, " ", image.get_width(), "x", image.get_height(), " err=", err)
	var copy_path := OUT_DIR_COPY.path_join(file_name)
	var copy_err := image.save_png(copy_path)
	print("FRAME ", copy_path, " ", image.get_width(), "x", image.get_height(), " err=", copy_err)
