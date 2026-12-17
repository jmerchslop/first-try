extends SceneTree

## Headless checks that the rifle leaves the screen during the Q swap.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_constants()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	for _i in 8:
		await physics_frame
	_test_idle()
	_test_handover_and_peak()
	_test_ads()
	_test_reset()
	await _test_platform_swap()
	print("FT11B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(is_equal_approx(PlayerController.SWAP_DIP_Y_M, 0.50), "FT11B the rifle drop is 0.50m")
	_expect(is_equal_approx(PlayerController.SWAP_DIP_PITCH_DEG, 32.0), "FT11B the swap pitch is still 32 degrees")
	_expect(is_equal_approx(PlayerController.SWAP_ANIM_S, 0.30), "FT11B the swap is still 0.30s")
	_expect(is_equal_approx(PlayerController.SWAP_RIFLE_HIDE_DIP, 0.80), "FT11B the rifle hides at dip 0.80")
	_expect(is_equal_approx(TrickTracker.YY_WINDOW_S, 0.25), "FT11B the Y-Y window is still 0.25s")
	_expect(TrickTracker.YY_BASE == 250, "FT11B Y-Y base is still 250")
	_expect(PlayerController.PISTOL_POSITION.is_equal_approx(Vector3(0.14, -0.15, -0.52)), "FT11B the pistol seat is unchanged")
	_expect(is_equal_approx(PlayerController.PISTOL_HOLSTER_DROP_M, 0.40), "FT11B the pistol holster drop is unchanged")


func _test_idle() -> void:
	var rifle := _rifle()
	_expect(rifle.visible and rifle.position.is_equal_approx(PlayerController.VIEWMODEL_POSITION), "FT11B the rifle is visible and seated")
	_expect(not _pistol().visible, "FT11B the pistol is hidden at idle")


func _test_handover_and_peak() -> void:
	_player.swap_pressed()
	_player.tick_swap(0.05)
	var rifle := _rifle()
	_expect(is_equal_approx(_player.swap_dip(), 0.5), "FT11B the dip is 0.5 at 0.05s")
	_expect(rifle.visible and _pistol().visible, "FT11B both guns are on screen at the handover")
	_expect(absf(rifle.position.y - (PlayerController.VIEWMODEL_POSITION.y - 0.25)) <= 0.01, "FT11B the rifle has dropped 0.25m at 0.05s")
	_expect(absf(rifle.rotation_degrees.x - (PlayerController.VIEWMODEL_ROTATION_DEG.x - 16.0)) <= 0.5, "FT11B the rifle has pitched 16 degrees at 0.05s")
	_player.tick_swap(0.10)
	_expect(is_equal_approx(_player.swap_dip(), 1.0), "FT11B the dip is 1.0 at 0.15s")
	_expect(not rifle.visible and _pistol().visible and _pistol().position.is_equal_approx(PlayerController.PISTOL_POSITION), "FT11B only the pistol is up at 0.15s")
	_expect(absf(rifle.position.y - (PlayerController.VIEWMODEL_POSITION.y - 0.50)) <= 0.01, "FT11B the rifle has dropped 0.50m at 0.15s")
	_expect(absf(rifle.rotation_degrees.x - (PlayerController.VIEWMODEL_ROTATION_DEG.x - 32.0)) <= 0.5, "FT11B the rifle has pitched 32 degrees at 0.15s")
	_expect(rifle.position.is_equal_approx(Vector3(0.26, -0.78, -0.85)), "FT11B the peak rifle position is (0.26, -0.78, -0.85)")
	_player.force_update_transform()
	var rifle_on_screen := _on_screen_count(rifle)
	var pistol_on_screen := _on_screen_count(_pistol())
	_expect(rifle_on_screen == 0, "FT11B no rifle vertex is inside the viewmodel frustum (%d)" % rifle_on_screen)
	_expect(pistol_on_screen > 0, "FT11B the pistol has a vertex on screen (%d)" % pistol_on_screen)
	_player.tick_swap(0.15)
	_expect(not rifle.visible and not _rifle_seated() and _pistol().visible, "FT11B at 0.30s the pistol stays out")


func _test_ads() -> void:
	_player.teleport_to_drop(1)
	_player.swap_pressed()
	_player.tick_swap(0.05)
	_player.set_ads_held(true)
	_expect(not _rifle().visible and not _pistol().visible, "FT11B ADS hides both guns during the handover")
	_player.set_ads_held(false)
	_expect(_rifle().visible and _player.swap_dip() < PlayerController.SWAP_RIFLE_HIDE_DIP, "FT11B releasing ADS shows the rifle again before the hide")
	_player.tick_swap(0.30)


func _test_reset() -> void:
	_player.swap_pressed()
	_player.tick_swap(0.15)
	_player.teleport_to_drop(1)
	_expect(_rifle().visible and _rifle_seated() and not _pistol().visible, "FT11B a reset snap-shows the seated rifle and hides the pistol")


func _test_platform_swap() -> void:
	_player.teleport_to_drop(1)
	for _i in 20:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			break
		await physics_frame
	_player.swap_pressed()
	_player.tick_swap(0.30)
	_expect(_player.likes() == 0 and _player.clip_kills() == 0 and _player.get_clip().state == ClipState.State.READY, "FT11B a platform swap still pays nothing")


func _on_screen_count(root: Node3D) -> int:
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	var half := tan(deg_to_rad(PlayerController.VIEWMODEL_FOV * 0.5))
	var aspect := 1920.0 / 1080.0
	var count := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var to_camera := camera.global_transform.affine_inverse() * mesh_node.global_transform
		for surface in mesh_node.mesh.get_surface_count():
			var arrays: Array = mesh_node.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for vertex in verts:
				var point: Vector3 = to_camera * vertex
				if point.z >= -0.001:
					count += 1
					continue
				var ndc_y := point.y / ((-point.z) * half)
				var ndc_x := point.x / ((-point.z) * half * aspect)
				if ndc_y >= -1.0 and ndc_y <= 1.0 and absf(ndc_x) <= 1.0:
					count += 1
	return count


func _pistol() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Pistol") as Node3D


func _rifle() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D


func _rifle_seated() -> bool:
	var rifle := _rifle()
	return rifle.position.is_equal_approx(PlayerController.VIEWMODEL_POSITION) and rifle.rotation_degrees.is_equal_approx(PlayerController.VIEWMODEL_ROTATION_DEG)


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
