extends SceneTree

## Headless checks for the Q-swap pistol. It cannot fire.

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
	_test_nodes()
	_test_idle()
	await _test_swap_timing()
	await _test_yy()
	await _test_fire_lock_and_kill()
	_test_ads()
	_test_inspect()
	_test_reset()
	_test_platform_swap()
	print("FT11_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(is_equal_approx(PlayerController.SWAP_ANIM_S, 0.30), "FT11 the swap is still 0.30s")
	_expect(is_equal_approx(TrickTracker.YY_WINDOW_S, 0.25), "FT11 the Y-Y window is still 0.25s")
	_expect(TrickTracker.YY_BASE == 250, "FT11 Y-Y base is still 250")
	_expect(PlayerController.PISTOL_VIEWMODEL_SCENE.resource_path == "res://assets/models/weapons/pistol_viewmodel.glb", "FT11 the pistol scene is the packed glb")
	_expect(is_equal_approx(PlayerController.VIEWMODEL_SCALE, 1.0), "FT11 viewmodel scale is still 1")
	_expect(FileAccess.file_exists("res://assets/models/weapons/pistol_viewmodel.glb"), "FT11 the pistol glb is in the project")


func _test_nodes() -> void:
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	var rifle := camera.get_node_or_null("Rifle") as Node3D
	var pistol := camera.get_node_or_null("Pistol") as Node3D
	var viewmodel := camera.get_node_or_null("Pistol/PistolViewmodel") as Node3D
	_expect(pistol != null and viewmodel != null and rifle != null and pistol.get_parent() == rifle.get_parent() and pistol.get_parent() != rifle, "FT11 Pistol is a sibling of Rifle")
	_expect(pistol.scale.is_equal_approx(Vector3.ONE), "FT11 the pistol node uses scale 1")
	_expect(viewmodel.transform.is_equal_approx(Transform3D.IDENTITY), "FT11 PistolViewmodel stays at identity")
	var names := ["Pistol_Frame", "Pistol_Slide", "Pistol_Magazine", "Pistol_Suppressor", "Pistol_Trigger", "Muzzle", "SightEye"]
	var missing := false
	for part_name in names:
		if viewmodel.get_node_or_null(part_name) == null:
			missing = true
	_expect(not missing, "FT11 the pistol has its frame, slide, magazine, suppressor, trigger, muzzle, and sight")
	_expect(viewmodel.find_children("Muzzle", "", true, false).size() == 1, "FT11 there is one Muzzle under the pistol")
	var suppressor := viewmodel.get_node_or_null("Pistol_Suppressor") as Node3D
	_expect(suppressor != null and suppressor.visible, "FT11 the suppressor stays visible")
	_expect(not _blocked(pistol), "FT11 nothing under Pistol is collision, an area, or CSG")
	_expect(_flags_ok(viewmodel), "FT11 every pistol mesh uses the viewmodel draw flags")


func _test_idle() -> void:
	var pistol := _pistol()
	var rifle := _rifle()
	_expect(pistol != null and not pistol.visible, "FT11 the pistol is holstered at idle")
	_expect(rifle.position.is_equal_approx(PlayerController.VIEWMODEL_POSITION), "FT11 the rifle is seated at idle")


func _test_swap_timing() -> void:
	await _ready_drop(1)
	_player.swap_pressed()
	_player.tick_swap(0.15)
	var pistol := _pistol()
	_expect(pistol.visible and pistol.position.is_equal_approx(PlayerController.PISTOL_POSITION), "FT11 at 0.15s the pistol is up at PISTOL_POSITION")
	_player.tick_swap(0.16)
	_expect(pistol.visible and not _rifle().visible, "FT11 at 0.31s the pistol stays out")
	_player.teleport_to_drop(1)
	_player.swap_pressed()
	_player.tick_swap(0.05)
	var dropped := pistol.position.y - PlayerController.PISTOL_POSITION.y
	_expect(is_equal_approx(_player.swap_dip(), 0.5) and absf(dropped + 0.20) <= 0.01, "FT11 at 0.05s the pistol is 0.20m below its raised pose")
	_player.tick_swap(0.30)


func _test_yy() -> void:
	await _ready_drop(1)
	await _walk_off()
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "FT11 the clip is airborne for the Y-Y")
	_player.swap_pressed()
	_player.tick_swap(0.10)
	_player.swap_pressed()
	_expect(_player.tape_chain_text() == "Y-Y" and _player.tape_math_text() == "250 x 1", "FT11 two taps pay exactly one Y-Y")
	_player.tick_swap(0.05)
	_expect(_pistol().visible, "FT11 the pistol shows once during the Y-Y")
	_expect(_player.swap_locked(), "FT11 the swap is still locked before 0.30s")
	_player.tick_swap(0.15)
	_expect(not _player.swap_locked() and not _pistol().visible, "FT11 the swap lock still ends 0.30s after the first tap")


func _test_fire_lock_and_kill() -> void:
	await _ready_drop(1)
	var shots := _player.clip_shots()
	_player.swap_pressed()
	_player.tick_swap(0.15)
	_expect(_pistol().visible and not _player.fire_sniper() and _player.clip_shots() == shots, "FT11 a shot while the pistol is up does not fire")
	_player.swap_pressed()
	_player.tick_swap(0.15)
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper() and target.is_down() and _player.likes() > 0, "FT11 a kill after the swap still pays")


func _test_ads() -> void:
	await _ready_drop(1)
	_player.teleport_to_drop(1)
	_player.swap_pressed()
	_player.tick_swap(0.15)
	_player.set_ads_held(true)
	_expect(_pistol().visible and not _player.is_ads(), "FT11 ADS does nothing while the pistol is out")
	_player.set_ads_held(false)
	_player.teleport_to_drop(1)
	_player.set_ads_held(true)
	_player.swap_pressed()
	_expect(not _pistol().visible and not _player.swap_locked(), "FT11 Q while ADS shows no pistol")
	_player.set_ads_held(false)


func _test_inspect() -> void:
	await _ready_drop(1)
	_player.inspect_pressed()
	_player.tick_swap(0.20)
	_expect(_player.inspect_running() and not _pistol().visible, "FT11 inspect on the ground shows no pistol")
	_player.swap_pressed()
	_expect(not _pistol().visible and not _player.swap_locked(), "FT11 Q during an inspect shows no pistol")


func _test_reset() -> void:
	await _ready_drop(1)
	_player.swap_pressed()
	_player.tick_swap(0.10)
	_player.teleport_to_drop(1)
	_expect(not _pistol().visible and _rifle_seated(), "FT11 a reset hides the pistol and seats the rifle")


func _test_platform_swap() -> void:
	await _ready_drop(1)
	_player.swap_pressed()
	_player.tick_swap(0.30)
	_expect(_player.likes() == 0 and _player.clip_kills() == 0 and _player.get_clip().state == ClipState.State.READY, "FT11 a swap on the platform does not change likes or kills")


func _flags_ok(node: Node) -> bool:
	var ok := true
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			ok = false
		if mesh.mesh != null:
			for surface in mesh.mesh.get_surface_count():
				var mat := mesh.get_surface_override_material(surface) as BaseMaterial3D
				if mat == null or not mat.use_fov_override or not is_equal_approx(mat.fov_override, PlayerController.VIEWMODEL_FOV):
					ok = false
				if mat == null or not mat.use_z_clip_scale or not is_equal_approx(mat.z_clip_scale, PlayerController.VIEWMODEL_Z_CLIP_SCALE):
					ok = false
	for child in node.get_children():
		if not _flags_ok(child):
			ok = false
	return ok


func _blocked(node: Node) -> bool:
	if node is CollisionObject3D or node is Area3D or node is CSGShape3D or node is CSGCombiner3D:
		return true
	for child in node.get_children():
		if _blocked(child):
			return true
	return false


func _pistol() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Pistol") as Node3D


func _rifle() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D


func _rifle_seated() -> bool:
	var rifle := _rifle()
	return rifle.position.is_equal_approx(PlayerController.VIEWMODEL_POSITION) and rifle.rotation_degrees.is_equal_approx(PlayerController.VIEWMODEL_ROTATION_DEG)


func _ready_drop(index: int) -> void:
	_player.teleport_to_drop(index)
	for _i in 40:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return
		await physics_frame


func _walk_off() -> void:
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
