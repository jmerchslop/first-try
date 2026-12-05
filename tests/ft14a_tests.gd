extends SceneTree

## G pulls a throwing knife out in the air and pays GADGET SWAP once. It cannot be thrown yet.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_constants()
	_test_tracker_rows()
	_test_loader()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	for _i in 8:
		await physics_frame
	_test_viewmodel()
	await _test_platform()
	await _test_raise_and_lower()
	await _test_locks()
	await _test_blocks()
	await _test_once_and_hold()
	await _test_cancels()
	await _test_kill()
	await _test_inputs()
	print("FT14A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.GADGET_SWAP_BASE == 300, "FT14A gadget swap base is 300")
	_expect(is_equal_approx(PlayerController.GADGET_RAISE_S, 0.25), "FT14A the knife rises in 0.25s")
	_expect(is_equal_approx(PlayerController.GADGET_LOWER_S, 0.20), "FT14A the knife lowers in 0.20s")
	_expect(is_equal_approx(PlayerController.GADGET_HOLD_MAX_S, 2.0), "FT14A the knife stays up for 2.0s")
	_expect(PlayerController.GADGET_POSITION.is_equal_approx(Vector3(0.14, -0.12, -0.42)), "FT14A the knife seat is (0.14, -0.12, -0.42)")
	_expect(PlayerController.GADGET_ROTATION_DEG.is_equal_approx(Vector3(14.0, 12.0, -10.0)), "FT14A the knife rotation is (14, 12, -10)")
	_expect(is_equal_approx(PlayerController.GADGET_HOLSTER_DROP_M, 0.40), "FT14A the knife rises 0.40m")
	_expect(PlayerController.GADGET_VIEWMODEL_PATH == "res://assets/models/gadgets/throwing_knife_viewmodel.glb", "FT14A the knife model path is the gadget viewmodel")
	_expect(PlayerController.GADGET_ROOT_NODE == "KnifeViewmodel", "FT14A the knife root node is KnifeViewmodel")
	_expect(not InputMap.has_action("gadget"), "FT14A there is no gadget input action")
	_expect(is_equal_approx(PlayerController.SWAP_ANIM_S, 0.30) and is_equal_approx(PlayerController.SWAP_DIP_Y_M, 0.50) and is_equal_approx(PlayerController.SWAP_DIP_PITCH_DEG, 32.0) and is_equal_approx(PlayerController.SWAP_RIFLE_HIDE_DIP, 0.80), "FT14A the Q swap constants are unchanged")


func _test_tracker_rows() -> void:
	var ground := TrickTracker.new()
	_expect(not ground.register_gadget_swap(), "FT14A a gadget swap does not register on the ground")
	var air := _air()
	_expect(air.register_gadget_swap() and air.chain_text() == "GADGET SWAP" and air.base_sum() == 300, "FT14A a gadget swap registers in the air")
	_expect(not air.register_gadget_swap() and air.base_sum() == 300, "FT14A a second gadget swap pays nothing")
	air.settle_kill(1, false, 0.0)
	_expect(air.math_text() == "900 x 2" and air.likes() == 1800, "FT14A GADGET SWAP + NO-SCOPE is 900 x 2 and 1800")
	_expect(not air.register_gadget_swap(), "FT14A nothing registers after the kill")
	var spun := _air()
	spun.add_yaw_degrees(360.0)
	spun.register_gadget_swap()
	spun.settle_kill(1, false, 0.0)
	_expect(spun.math_text() == "1200 x 3" and spun.likes() == 3600 and spun.unique_mult() == 3, "FT14A 360 + GADGET SWAP + NO-SCOPE is 1200 x 3 and 3600")
	var both := _air()
	both.register_inspect()
	both.register_gadget_swap()
	_expect(both.unique_mult() == 2, "FT14A INSPECT and GADGET SWAP are two categories")


func _test_loader() -> void:
	var root_node := Node3D.new()
	root_node.name = "Scene"
	var child := Node3D.new()
	child.name = "KnifeViewmodel"
	child.position = Vector3(4, 5, 6)
	root_node.add_child(child)
	child.owner = root_node
	var packed := PackedScene.new()
	packed.pack(root_node)
	var path := "user://ft14a_knife_probe.tscn"
	ResourceSaver.save(packed, path)
	var loaded := PlayerController.gadget_viewmodel_from(path)
	_expect(loaded.name == "KnifeViewmodel" and loaded.position.is_equal_approx(Vector3.ZERO) and loaded.rotation.is_equal_approx(Vector3.ZERO) and loaded.scale.is_equal_approx(Vector3.ONE), "FT14A a KnifeViewmodel child is pulled out and re-seated")
	loaded.free()
	var grey := PlayerController.gadget_viewmodel_from("res://assets/models/gadgets/missing_knife.glb")
	var meshes := 0
	for node in grey.get_children():
		if node is MeshInstance3D:
			meshes += 1
	_expect(grey.name == "KnifeViewmodel" and meshes >= 3, "FT14A a missing model falls back to the greybox")
	grey.free()


func _test_viewmodel() -> void:
	var gadget := _player.get_node("CameraPivot/Camera3D/Gadget") as Node3D
	var knife := gadget.get_node("KnifeViewmodel") as Node3D
	var meshes := 0
	var fov_ok := false
	for node in knife.get_children():
		if node is MeshInstance3D:
			meshes += 1
			var mat := (node as MeshInstance3D).get_surface_override_material(0) as BaseMaterial3D
			if mat != null and mat.use_fov_override and is_equal_approx(mat.fov_override, 50.0):
				fov_ok = true
	_expect(gadget == _player.gadget_node() and knife != null and meshes >= 3, "FT14A the camera holds a KnifeViewmodel with at least three meshes")
	_expect(not gadget.visible and fov_ok, "FT14A the knife is hidden at idle and drawn at FOV 50")


func _test_platform() -> void:
	await _ready_drop(1)
	_player.gadget_pressed()
	_expect(_player.gadget_state() == "RAISING" and _player.tape_chain_text() == "", "FT14A G on the platform shows the knife and pays nothing")
	_player.tick_swap(0.125)
	_expect(_player.gadget_out() and _player.gadget_node().visible, "FT14A the platform knife is visible once it has started to rise")
	_player.tick_swap(0.125)
	_player.gadget_pressed()
	_player.tick_swap(0.20)


func _test_raise_and_lower() -> void:
	await _airborne(4)
	_player.gadget_pressed()
	_expect(_player.tape_chain_text() == "GADGET SWAP" and _player.tape_math_text() == "300 x 1", "FT14A G in the air pays GADGET SWAP at once")
	_player.tick_swap(0.125)
	_expect(is_equal_approx(_player.gadget_dip(), 0.5), "FT14A the knife is halfway up at 0.125s (%.3f)" % _player.gadget_dip())
	_player.tick_swap(0.125)
	var rifle := _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D
	var pistol := _player.get_node("CameraPivot/Camera3D/Pistol") as Node3D
	_expect(_player.gadget_state() == "READY" and _player.gadget_node().position.is_equal_approx(PlayerController.GADGET_POSITION), "FT14A the knife is seated at 0.25s")
	_expect(not rifle.visible and is_equal_approx(rifle.position.y, PlayerController.VIEWMODEL_POSITION.y - 0.50), "FT14A the rifle is hidden and 0.50m down while the knife is up")
	_expect(not pistol.visible, "FT14A the pistol stays hidden for the knife")
	_player.gadget_pressed()
	_expect(_player.gadget_state() == "LOWERING", "FT14A G again starts lowering")
	var dip_at_lower := _player.gadget_dip()
	_player.gadget_pressed()
	_expect(_player.gadget_state() == "LOWERING" and is_equal_approx(_player.gadget_dip(), dip_at_lower), "FT14A G during lowering does nothing")
	_player.tick_swap(0.10)
	_expect(is_equal_approx(_player.gadget_dip(), 0.5), "FT14A the knife is halfway down after 0.10s (%.3f)" % _player.gadget_dip())
	_player.tick_swap(0.10)
	_expect(_player.gadget_state() == "NONE" and rifle.position.is_equal_approx(PlayerController.VIEWMODEL_POSITION) and rifle.visible, "FT14A the rifle is back after 0.20s of lowering")


func _test_locks() -> void:
	await _ready_drop(1)
	_player.gadget_pressed()
	_expect(not _player.fire_sniper(), "FT14A the rifle cannot fire while the knife is rising")
	_player.tick_swap(0.25)
	_expect(not _player.fire_sniper(), "FT14A the rifle cannot fire while the knife is ready")
	_player.gadget_pressed()
	_expect(not _player.fire_sniper(), "FT14A the rifle cannot fire while the knife is lowering")
	_player.tick_swap(0.20)
	_expect(_player.fire_sniper(), "FT14A the rifle can fire once the knife is away")


func _test_blocks() -> void:
	await _ready_drop(1)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.swap_pressed()
	_player.inspect_pressed()
	_expect(_player.gadget_state() == "READY" and not _player.inspect_running() and not _player.swap_locked(), "FT14A Q and F do nothing while the knife is up")
	_player.gadget_pressed()
	_player.tick_swap(0.20)
	_player.swap_pressed()
	_player.gadget_pressed()
	_expect(_player.gadget_state() == "NONE", "FT14A G does nothing during a Q swap")
	_player.tick_swap(0.30)
	_player.inspect_pressed()
	_player.gadget_pressed()
	_expect(_player.gadget_state() == "NONE", "FT14A G does nothing during an inspect")
	_player.tick_swap(0.60)
	await _airborne(4)
	_player.flip_pressed(true)
	_player.gadget_pressed()
	_expect(_player.gadget_state() == "NONE" and _player.is_flipping(), "FT14A G does nothing during a flip")
	_player.teleport_to_drop(1)
	await _until_grounded()
	_player.set_ads_held(true)
	_player.gadget_pressed()
	_expect(_player.gadget_state() == "NONE", "FT14A G does nothing while ADS is held")
	_player.set_ads_held(false)


func _test_once_and_hold() -> void:
	await _airborne(4)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.gadget_pressed()
	_player.tick_swap(0.20)
	_player.gadget_pressed()
	_expect(_player.gadget_out() and _player.tape_chain_text() == "GADGET SWAP" and _player.stored_base_sum() == 300, "FT14A a second pull-out in the same clip adds nothing")
	_player.tick_swap(0.25)
	_player.tick_swap(2.0)
	_expect(_player.gadget_state() == "LOWERING", "FT14A the knife lowers itself after 2.0s")
	_player.tick_swap(0.20)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.set_ads_held(true)
	_expect(_player.gadget_state() == "NONE" and not _player.gadget_node().visible, "FT14A ADS puts the knife away at once")
	_player.set_ads_held(false)


func _test_cancels() -> void:
	await _airborne(1)
	_player.gadget_pressed()
	_player.tick_swap(0.10)
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 240:
		await physics_frame
		guard += 1
	_expect(_player.gadget_state() == "NONE", "FT14A landing puts the knife away")
	await _airborne(4)
	_player.gadget_pressed()
	_player.teleport_to_drop(_player.get_clip().active_drop)
	_expect(_player.gadget_state() == "NONE" and _player.tape_chain_text() == "", "FT14A R puts the knife away and clears the tape")
	await _until_grounded()
	await _airborne(4)
	_player.gadget_pressed()
	_expect(_player.tape_chain_text() == "GADGET SWAP", "FT14A the next clip pays GADGET SWAP again")


func _test_kill() -> void:
	await _airborne(4)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.gadget_pressed()
	_player.tick_swap(0.20)
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	var fired := _player.fire_sniper()
	var bonus := _player.aim_settle_bonus()
	_expect(fired and _player.tape_chain_text() == "GADGET SWAP + NO-SCOPE" and _player.likes() == roundi(1800.0 * bonus), "FT14A a kill after putting the knife away is 1800 times the aim bonus (%d / %.2f)" % [_player.likes(), bonus])


func _test_inputs() -> void:
	await _airborne(4)
	_send_key(KEY_G)
	_expect(_player.gadget_state() == "RAISING", "FT14A the G key pulls the knife out")
	_player.teleport_to_drop(4)
	await _until_grounded()
	await _airborne(4)
	_send_button(JOY_BUTTON_X)
	_expect(_player.gadget_state() == "RAISING", "FT14A controller X pulls the knife out")
	_player.teleport_to_drop(4)
	await _until_grounded()
	var before := _player.gadget_state()
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 0.8
	_player._unhandled_input(motion)
	var look := InputEventMouseMotion.new()
	look.relative = Vector2(4, -3)
	_player._unhandled_input(look)
	_send_button(JOY_BUTTON_A)
	_expect(_player.gadget_state() == before, "FT14A stick motion, mouse motion, and controller A do not pull the knife")


func _send_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.echo = false
	_player._unhandled_input(event)


func _send_button(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	_player._unhandled_input(event)


func _air() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _ready_drop(index: int) -> void:
	Input.action_release("move_forward")
	_player.set_ads_held(false)
	_player.teleport_to_drop(index)
	for _i in 30:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return
		await physics_frame


func _airborne(index: int) -> void:
	await _ready_drop(index)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 240:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _until_grounded() -> void:
	for _i in 40:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return
		await physics_frame


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
