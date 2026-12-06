extends SceneTree

## 1920x1080 hip plus and ADS brackets, both on the shot.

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
	await _sim(12)
	player.teleport_to_drop(1)
	await _sim(6)
	player.aim_pitch_degrees(-10.0)
	_log("HIP", player, hud)
	await _shot("ft_crosshair_hip.png")
	Input.action_press("ads")
	player.set_ads_held(true)
	await _sim(4)
	_log("ADS", player, hud)
	await _shot("ft_crosshair_ads.png")
	Input.action_release("ads")
	print("CAPTURE_DONE")
	quit(0)


func _log(tag: String, player: PlayerController, hud: FirstTryHud) -> void:
	var view := hud.get_viewport().get_visible_rect()
	var center := view.position + view.size * 0.5
	var horizontal := _bar(hud, Vector2(18, 2)).get_global_rect().get_center()
	var vertical := _bar(hud, Vector2(2, 18)).get_global_rect().get_center()
	var plus := Vector2(vertical.x, horizontal.y)
	var camera := player.get_node("CameraPivot/Camera3D") as Camera3D
	var forward := -camera.global_transform.basis.z
	var unprojected := camera.unproject_position(camera.global_position + forward * 200.0)
	print(tag, " plus=", plus, " view=", center, " unproject=", unprojected)


func _bar(node: Node, bar_size: Vector2) -> ColorRect:
	if node is ColorRect:
		var rect := node as ColorRect
		if rect.size.is_equal_approx(bar_size):
			return rect
	for child in node.get_children():
		var found := _bar(child, bar_size)
		if found != null:
			return found
	return null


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
