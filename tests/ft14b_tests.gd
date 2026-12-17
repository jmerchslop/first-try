extends SceneTree

## A left click throws the knife. It sticks, does no damage, and upgrades the tape to KNIFE THROW.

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
	_test_world_model()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	for _i in 8:
		await physics_frame
	await _test_flight()
	await _test_gates()
	await _test_flow()
	await _test_fire_lock()
	await _test_platform_then_air()
	await _test_cleanup()
	await _test_click()
	print("FT14B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.GADGET_THROW_BASE == 450, "FT14B knife throw base is 450")
	_expect(TrickTracker.LABEL_GADGET_THROW == "KNIFE THROW", "FT14B the label is KNIFE THROW")
	_expect(is_equal_approx(ThrownKnife.SPEED_MPS, 28.0), "FT14B the knife flies at 28 m/s")
	_expect(is_equal_approx(ThrownKnife.MAX_FLIGHT_S, 4.0), "FT14B a missed knife lasts 4.0s")
	_expect(is_equal_approx(ThrownKnife.MAX_RANGE_M, 150.0), "FT14B a missed knife lasts 150m")
	_expect(is_equal_approx(ThrownKnife.STICK_DEPTH_M, 0.06), "FT14B the knife sticks 0.06m in")
	_expect(is_equal_approx(PlayerController.GADGET_THROW_LOCK_S, 0.45), "FT14B the rifle lock is 0.45s")
	_expect(ThrownKnife.WORLD_PATH == "res://assets/models/gadgets/throwing_knife_world.glb" and ThrownKnife.ROOT_NODE == "KnifeWorld", "FT14B the world knife path and root name")
	_expect(is_equal_approx(PlayerController.GADGET_RAISE_S, 0.25) and is_equal_approx(PlayerController.GADGET_LOWER_S, 0.20) and is_equal_approx(PlayerController.GADGET_HOLD_MAX_S, 2.0), "FT14B the pull-out timings are unchanged")


func _test_tracker_rows() -> void:
	var swapped := _air()
	swapped.register_gadget_swap()
	_expect(swapped.register_gadget_throw() and swapped.chain_text() == "KNIFE THROW" and swapped.base_sum() == 450 and swapped.unique_mult() == 1, "FT14B a throw replaces GADGET SWAP in place")
	_expect(not swapped.register_gadget_throw() and not swapped.register_gadget_swap(), "FT14B a second throw or swap pays nothing")
	swapped.settle_kill(1, false, 0.0)
	_expect(swapped.math_text() == "1050 x 2" and swapped.likes() == 2100, "FT14B KNIFE THROW + NO-SCOPE is 1050 x 2 and 2100")
	var spun := _air()
	spun.add_yaw_degrees(360.0)
	spun.register_gadget_throw()
	spun.settle_kill(1, false, 0.0)
	_expect(spun.math_text() == "1350 x 3" and spun.likes() == 4050, "FT14B 360 + KNIFE THROW + NO-SCOPE is 1350 x 3 and 4050")
	var bare := _air()
	_expect(bare.register_gadget_throw() and bare.chain_text() == "KNIFE THROW" and bare.base_sum() == 450, "FT14B a throw with no swap appends KNIFE THROW")
	var ground := TrickTracker.new()
	_expect(not ground.register_gadget_throw(), "FT14B a throw does not register on the ground")
	_expect(not swapped.register_gadget_throw(), "FT14B a throw does not register after the kill")
	var ordered := _air()
	ordered.register_gadget_throw()
	ordered.register_inspect()
	_expect(ordered.chain_text() == "KNIFE THROW + INSPECT", "FT14B KNIFE THROW + INSPECT keeps its order")


func _test_world_model() -> void:
	var grey := ThrownKnife.model_from("res://assets/models/gadgets/missing_knife_world.glb")
	var handle := grey.get_node_or_null("Knife_Handle") as Node3D
	_expect(grey.name == "KnifeWorld" and handle != null and is_equal_approx(handle.position.z, 0.1835), "FT14B a missing world model is a greybox pivoted at the tip")
	grey.free()


func _test_flight() -> void:
	var speed := ThrownKnife.new()
	_arena.add_child(speed)
	speed.launch(Vector3(0, 40, 0), Vector3(1, 0, 0), 9.8, _player.get_rid())
	speed.step(1.0 / 60.0)
	_expect(is_equal_approx(speed.velocity.y, -9.8 / 60.0), "FT14B each step loses 9.8/60 of vertical speed (%.5f)" % speed.velocity.y)
	speed.free()
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	var shots := _player.clip_shots()
	var knife := ThrownKnife.new()
	_arena.add_child(knife)
	var start := target.global_position + Vector3(6, 0, 0)
	knife.launch(start, target.global_position - start, 9.8, _player.get_rid())
	var guard := 0
	while knife.is_flying() and guard < 120:
		knife.step(1.0 / 60.0)
		guard += 1
	var stuck_at := knife.global_position
	knife.step(1.0 / 60.0)
	var along := (knife.global_position - knife.hit_point).normalized()
	_expect(knife.is_stuck() and knife.hit_name == "Target_1" and not target.is_down() and not _player.get_clip().round_over, "FT14B the knife sticks in Target_1 and the dummy stays up")
	_expect(knife.global_position.is_equal_approx(stuck_at) and is_equal_approx(knife.global_position.distance_to(knife.hit_point), 0.06), "FT14B a stuck knife stays put, 0.06m past the hit")
	_expect(along.dot(-knife.global_basis.z) > 0.99, "FT14B the blade points the way the knife flew")
	_expect(_player.clip_shots() == shots, "FT14B the throw does not count as a shot")
	knife.free()
	var sky := ThrownKnife.new()
	_arena.add_child(sky)
	sky.launch(Vector3(0, 80, 0), Vector3.UP, 9.8, _player.get_rid())
	for _i in 240:
		sky.step(1.0 / 60.0)
	_expect(sky.state() == ThrownKnife.State.LOST and not sky.visible, "FT14B a knife thrown at the sky is lost and hidden by 4.0s")
	sky.free()


func _test_gates() -> void:
	await _ready_drop(1)
	var shots := _player.clip_shots()
	_click()
	_expect(_world_knife() == null and _player.clip_shots() == shots, "FT14B a click with the knife away does not throw or add a shot")
	_player.gadget_pressed()
	_click()
	_expect(not _player.gadget_spent() and _player.gadget_state() == "RAISING", "FT14B a click while the knife is rising does nothing")
	_player.tick_swap(0.25)
	_player.set_ads_held(true)
	_player.throw_knife()
	_expect(not _player.gadget_spent() and _world_knife() == null, "FT14B ADS blocks the throw")
	_player.set_ads_held(false)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.gadget_pressed()
	_click()
	_expect(not _player.gadget_spent() and _player.gadget_state() == "LOWERING", "FT14B a click while the knife is lowering does nothing")
	_player.tick_swap(0.20)


func _test_flow() -> void:
	await _airborne(4)
	var shots := _player.clip_shots()
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.aim_pitch_degrees(-55.0)
	_player.throw_knife()
	_expect(_player.tape_chain_text() == "KNIFE THROW" and _player.tape_math_text() == "450 x 1", "FT14B the throw upgrades the tape to KNIFE THROW at 450 x 1")
	_expect(_player.gadget_spent() and _player.gadget_state() == "LOWERING" and not _player.gadget_node().visible, "FT14B the hand is empty and the knife is spent")
	_player.gadget_pressed()
	_player.throw_knife()
	_expect(_player.gadget_spent() and _player.tape_chain_text() == "KNIFE THROW", "FT14B G and a second throw do nothing")
	_player.tick_swap(0.20)
	var rifle := _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D
	_expect(_player.gadget_state() == "NONE" and rifle.visible and rifle.position.is_equal_approx(PlayerController.VIEWMODEL_POSITION), "FT14B the rifle is back and seated after 0.20s")
	var knife := _world_knife()
	var guard := 0
	while knife != null and knife.is_flying() and guard < 180:
		await physics_frame
		guard += 1
	_expect(knife != null and knife.is_stuck() and not _player.get_clip().round_over and _player.clip_shots() == shots, "FT14B the knife sticks in the world without a kill (%d frames)" % guard)


func _test_fire_lock() -> void:
	await _airborne(4)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.throw_knife()
	_player.tick_swap(0.20)
	_expect(_player.gadget_fire_locked(), "FT14B the rifle is locked 0.20s after the throw")
	_player.tick_swap(0.24)
	_expect(_player.gadget_fire_locked(), "FT14B the rifle is locked 0.44s after the throw")
	_player.tick_swap(0.02)
	_expect(not _player.gadget_fire_locked(), "FT14B the rifle lock is open at 0.46s")
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	var fired := _player.fire_sniper()
	_expect(fired and target.is_down() and _player.get_clip().round_over and _player.tape_chain_text() == "KNIFE THROW + NO-SCOPE" and _player.aim_settle_bonus() <= 1.25, "FT14B the rifle kill after the throw ends the round at no more than 1.25x")


func _test_platform_then_air() -> void:
	await _ready_drop(1)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.aim_pitch_degrees(-40.0)
	_player.throw_knife()
	var platform_knife := _world_knife()
	var platform_frames := 0
	while platform_knife != null and platform_knife.is_flying() and platform_frames < 180:
		await physics_frame
		platform_frames += 1
	_expect(_player.tape_chain_text() == "" and _player.gadget_spent() and platform_knife != null and platform_knife.is_stuck(), "FT14B a platform throw pays nothing and the knife sticks")
	_player.teleport_to_drop(1)
	await _until_grounded()
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	await _walk_off()
	_player.aim_pitch_degrees(-50.0)
	_player.throw_knife()
	_expect(_player.tape_chain_text() == "KNIFE THROW" and _player.stored_base_sum() == 450, "FT14B a platform pull-out thrown in the air pays KNIFE THROW")


func _test_cleanup() -> void:
	var knife := _world_knife()
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 300:
		await physics_frame
		guard += 1
	_expect(knife != null and is_instance_valid(knife) and knife.is_stuck(), "FT14B landing keeps the knife in the world")
	_player.teleport_to_drop(4)
	_expect(_world_knife() == null and not _player.gadget_spent(), "FT14B R frees the knife and arms a new one")
	await _until_grounded()
	await _walk_off()
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.throw_knife()
	_expect(_player.tape_chain_text() == "KNIFE THROW", "FT14B the next clip pays KNIFE THROW again")


func _test_click() -> void:
	_player.teleport_to_drop(4)
	await _until_grounded()
	await _walk_off()
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_click()
	_expect(_player.gadget_spent() and _player.tape_chain_text() == "KNIFE THROW", "FT14B a left click throws the ready knife")


func _click() -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	_player._unhandled_input(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	_player._unhandled_input(release)


func _world_knife() -> ThrownKnife:
	for node in _arena.get_children():
		if node is ThrownKnife and not node.is_queued_for_deletion():
			return node as ThrownKnife
	return null


func _air() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _ready_drop(index: int) -> void:
	Input.action_release("move_forward")
	Input.action_release("fire")
	_player.set_ads_held(false)
	_player.teleport_to_drop(index)
	for _i in 30:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return
		await physics_frame


func _walk_off() -> void:
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 240:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _airborne(index: int) -> void:
	await _ready_drop(index)
	await _walk_off()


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
