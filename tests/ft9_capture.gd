extends SceneTree

## Plate, then a BOUNCE kill with both tracer legs and the callout.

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
	var plate := arena.get_node("RicochetCover/RicochetPlate_1") as StaticBody3D
	await _sim(12)
	player.teleport_to_drop(1)
	await _sim(6)
	player.global_position = Vector3(5.6, 1.85, 7.4)
	player.velocity = Vector3.ZERO
	player.aim_at_world(plate.global_position + Vector3(0.0, 0.2, 0.0))
	await _shot("ft9_ricochet_plate.png")
	player.teleport_to_drop(1)
	await _sim(6)
	player.aim_at_world(plate.global_position)
	player.fire_sniper()
	paused = true
	# The firing view looks down the first leg, so the camera steps aside after
	# the shot. Both tracers stay put and the callout stays on the HUD.
	player.global_position = Vector3(12.6, 3.7, 4.0)
	player.velocity = Vector3.ZERO
	player.aim_at_world(player.last_bounce_point)
	print("KILL chain=", hud.tape_chain_text(), " math=", hud.tape_math_text(), " likes=", hud.likes(), " bounced=", player.shot_bounced)
	await _shot("ft9_bounce_kill.png")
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
