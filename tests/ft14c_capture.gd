extends SceneTree

## First-person knife, then the same knife stuck in a wall.

const OUT_DIR := "/cursor/stores/self/artifacts"
const OUT_DIR_COPY := "/opt/cursor/artifacts"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	change_scene_to_file("res://scenes/maps/shipyard.tscn")
	var yard: Node = null
	var picker: SpawnPicker = null
	for _i in 10:
		await process_frame
		yard = current_scene
		if yard != null and yard.get_node_or_null("HUD") != null:
			picker = (yard.get_node("HUD") as FirstTryHud).spawn_picker()
			if picker != null and picker.is_open():
				break
	RenderingServer.render_loop_enabled = true
	_tap(KEY_S)
	await process_frame
	_tap(KEY_ENTER)
	await process_frame
	for _i in 20:
		await physics_frame
	var player := yard.get_node("Player") as PlayerController
	player.gadget_pressed()
	player.tick_swap(0.25)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	for _i in 3:
		await process_frame
	print("HAND state=", player.gadget_state(), " visible=", player.gadget_node().visible)
	await _shot("ft14c_knife_hand.png")
	player.rotate_y(0.55)
	player.aim_pitch_degrees(-12.0)
	player.throw_knife()
	var knife: ThrownKnife = null
	var guard := 0
	while guard < 180:
		await physics_frame
		guard += 1
		knife = _world_knife(yard)
		if knife != null and knife.is_stuck():
			break
	print("STUCK flying=", knife.is_flying() if knife != null else true, " hit=", knife.hit_point if knife != null else Vector3.ZERO, " frames=", guard)
	if knife != null and knife.is_stuck():
		var into := -knife.global_basis.z
		player.global_position = knife.hit_point - into * 1.8 + Vector3(0.0, 0.25, 0.0)
		player.velocity = Vector3.ZERO
		player.aim_at_world(knife.global_position)
		paused = true
	await _shot("ft14c_knife_stuck.png")
	print("CAPTURE_DONE")
	quit(0)


func _world_knife(yard: Node) -> ThrownKnife:
	for node in yard.get_children():
		if node is ThrownKnife:
			return node as ThrownKnife
	return null


func _tap(code: Key) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = code
	press.keycode = code
	press.pressed = true
	root.push_input(press)
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release)


func _shot(file_name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := OUT_DIR.path_join(file_name)
	print("FRAME ", path, " ", image.get_width(), "x", image.get_height(), " err=", image.save_png(path))
	var copy_path := OUT_DIR_COPY.path_join(file_name)
	print("FRAME ", copy_path, " err=", image.save_png(copy_path))
