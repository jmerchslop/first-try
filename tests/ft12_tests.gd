extends SceneTree

## Headless checks for frontflip and backflip.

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
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	for _i in 8:
		await physics_frame
	await _measure_tape()
	await _test_gates()
	await _test_front_motion()
	await _test_back_motion()
	await _test_fire_lock()
	await _test_two_flips()
	await _test_idle_clock()
	await _test_landing()
	await _test_mouse_during_flip()
	await _test_reset()
	await _test_hang()
	print("FT12_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.FLIP_BASE == 800, "FT12 flip base is 800")
	_expect(TrickTracker.LABEL_FRONTFLIP == "FRONTFLIP" and TrickTracker.LABEL_BACKFLIP == "BACKFLIP", "FT12 the labels are FRONTFLIP and BACKFLIP")
	_expect(is_equal_approx(PlayerController.FLIP_DURATION_S, 0.60), "FT12 a flip lasts 0.60s")
	_expect(is_equal_approx(PlayerController.FLIP_RECOVER_S, 0.25), "FT12 the fire recovery is 0.25s")
	_expect(PlayerController.FLIPS_UNLOCKED, "FT12 flips are unlocked")
	_expect(not InputMap.has_action("flip_front") and not InputMap.has_action("flip_back"), "FT12 there is no flip input action")


func _test_tracker_rows() -> void:
	var ground := TrickTracker.new()
	_expect(not ground.register_flip(true), "FT12 a flip does not register on the ground")
	var front := _air()
	front.register_flip(true)
	front.settle_kill(1, false, 0.0)
	_expect(front.chain_text() == "FRONTFLIP + NO-SCOPE" and front.math_text() == "1400 x 2" and front.likes() == 2800, "FT12 FRONTFLIP + NO-SCOPE is 1400 x 2")
	var back := _air()
	back.register_flip(false)
	back.settle_kill(1, false, 0.0)
	_expect(back.chain_text() == "BACKFLIP + NO-SCOPE" and back.math_text() == "1400 x 2" and back.likes() == 2800, "FT12 BACKFLIP + NO-SCOPE is 1400 x 2")
	var spun := _air()
	spun.add_yaw_degrees(360.0)
	spun.register_flip(true)
	spun.settle_kill(1, false, 0.0)
	_expect(spun.chain_text() == "360 + FRONTFLIP + NO-SCOPE" and spun.math_text() == "1700 x 3" and spun.likes() == 5100, "FT12 360 + FRONTFLIP + NO-SCOPE is 1700 x 3")
	var twice := _air()
	twice.register_flip(true)
	twice.register_flip(false)
	_expect(twice.base_sum() == 1200 and twice.unique_mult() == 1, "FT12 two flips are 1200 base and one category")
	twice.register_flip(true)
	_expect(twice.base_sum() == 1400, "FT12 three flips are 1400 base")
	var split := _air()
	split.register_flip(true)
	split.add_yaw_degrees(360.0)
	split.register_flip(false)
	_expect(split.base_sum() == 1500, "FT12 flip then spin then flip is 800 + 300 + 400")


func _measure_tape() -> void:
	var full := _air()
	full.add_yaw_degrees(360.0)
	full.register_ladder_stall()
	full.register_flip(true)
	full.settle_kill(1, false, 0.0)
	var label := Label.new()
	label.text = full.chain_text()
	label.add_theme_font_size_override("font_size", 16)
	root.add_child(label)
	await process_frame
	print("FT12_TAPE font16_width=%.1f text=%s" % [label.get_minimum_size().x, full.chain_text()])
	label.queue_free()


func _test_gates() -> void:
	await _ready_drop(1)
	_expect(_player.flips_unlocked(), "FT12 flips_unlocked is true")
	_expect(not _player.flip_pressed(true) and not _player.is_flipping(), "FT12 a flip on the ground does nothing")
	_send_key(KEY_E)
	_expect(not _player.is_flipping(), "FT12 the E key does nothing on the ground")
	await _airborne(1)
	_player.set_ads_held(true)
	_expect(not _player.flip_pressed(true), "FT12 ADS blocks the flip")
	_player.set_ads_held(false)
	_send_key(KEY_E)
	_expect(_player.is_flipping(), "FT12 the E key starts a frontflip in the air")
	_expect(not _player.flip_pressed(false), "FT12 a second flip does not start while one is running")
	_player.teleport_to_drop(1)


func _test_front_motion() -> void:
	await _airborne(4)
	_player.aim_pitch_degrees(-20.0)
	var start := _forward()
	_expect(_player.flip_pressed(true), "FT12 the Drop 4 frontflip starts")
	var frames := 0
	var lowest := 0.0
	var stayed_negative := true
	var halfway_dot := 0.0
	while _player.is_flipping() and frames < 50:
		await physics_frame
		frames += 1
		var offset := _player.flip_offset_degrees()
		if offset > 0.01 or offset < -360.01:
			stayed_negative = false
		lowest = minf(lowest, offset)
		if frames == 18:
			halfway_dot = _forward().dot(start)
	_expect(stayed_negative and lowest < -330.0 and lowest >= -360.0, "FT12 the frontflip offset stays between 0 and -360 (low %.1f)" % lowest)
	_expect(frames >= 35 and frames <= 38, "FT12 the frontflip takes 35 to 38 frames (%d)" % frames)
	_expect(halfway_dot < -0.8, "FT12 halfway through, the camera faces away (dot %.3f)" % halfway_dot)
	_expect(is_zero_approx(_player.flip_offset_degrees()) and _forward().dot(start) > 0.9999, "FT12 the aim is restored when the frontflip ends")
	_expect(_player.tape_chain_text() == "FRONTFLIP" and _player.displayed_unique() == 1, "FT12 the tape reads FRONTFLIP")


func _test_back_motion() -> void:
	await _airborne(4)
	_player.aim_pitch_degrees(-20.0)
	_send_key(KEY_C)
	_expect(_player.is_flipping(), "FT12 the C key starts a backflip")
	var highest := 0.0
	var stayed_positive := true
	while _player.is_flipping():
		await physics_frame
		var offset := _player.flip_offset_degrees()
		if offset < -0.01 or offset > 360.01:
			stayed_positive = false
		highest = maxf(highest, offset)
	_expect(stayed_positive and highest > 330.0 and highest <= 360.0, "FT12 the backflip offset stays between 0 and 360 (high %.1f)" % highest)
	_expect(_player.tape_chain_text() == "BACKFLIP", "FT12 the tape reads BACKFLIP")


func _test_fire_lock() -> void:
	await _airborne(4)
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	var shots := _player.clip_shots()
	_expect(_player.flip_pressed(true), "FT12 the locked flip starts")
	await physics_frame
	_expect(not _player.fire_sniper() and _player.clip_shots() == shots, "FT12 a shot during the flip does not fire")
	while _player.is_flipping():
		await physics_frame
	for _i in 8:
		await physics_frame
	_expect(not _player.fire_sniper() and _player.clip_shots() == shots, "FT12 a shot is still locked 8 frames after the flip")
	for _i in 12:
		await physics_frame
	_expect(not _player.flip_fire_locked(), "FT12 the fire lock is open 0.25s after the flip")
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper() and target.is_down(), "FT12 the shot after the lock drops Target_1")
	var bonus := _player.aim_settle_bonus()
	_expect(_player.tape_chain_text() == "FRONTFLIP + NO-SCOPE" and _player.tape_math_text().begins_with("1400 x 2"), "FT12 the flip kill math starts 1400 x 2 (%s)" % _player.tape_math_text())
	_expect(_player.likes() == roundi(2800.0 * bonus), "FT12 likes are 2800 times the aim bonus (%d / %.2f)" % [_player.likes(), bonus])
	_expect(bonus <= 1.25 and _player.get_clip().round_over and _player.get_clip().killed_airborne, "FT12 the bonus is at most 1.25 and the kill is airborne")


func _test_two_flips() -> void:
	await _airborne(4)
	_expect(_player.flip_pressed(true), "FT12 the first of two flips starts")
	while _player.is_flipping():
		await physics_frame
	_expect(_player.flip_pressed(false), "FT12 a second flip can start as soon as the first ends")
	while _player.is_flipping():
		await physics_frame
	_expect(_player.tape_chain_text() == "FRONTFLIP + BACKFLIP" and _player.displayed_base() == 1200 and _player.displayed_unique() == 1, "FT12 two flips read FRONTFLIP + BACKFLIP at 1200 and one category")


func _test_idle_clock() -> void:
	await _airborne(4)
	_expect(_player.flip_pressed(true), "FT12 the idle-clock flip starts")
	var warned := false
	while _player.is_flipping():
		await physics_frame
		if _player.drain_warning():
			warned = true
	_expect(not warned and _player.idle_air_timer() < 0.05, "FT12 the idle clock stays quiet through the flip (%.3f)" % _player.idle_air_timer())
	for _i in 20:
		await physics_frame
	_expect(not _player.drain_warning(), "FT12 the warning is still off 20 frames after the flip")
	for _i in 12:
		await physics_frame
	_expect(_player.drain_warning(), "FT12 the warning starts once the grace after the flip runs out")


func _test_landing() -> void:
	await _airborne(1)
	_player.aim_pitch_degrees(10.0)
	_expect(_player.flip_pressed(true), "FT12 the Drop 1 flip starts")
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 200:
		await physics_frame
		guard += 1
	var pivot := _player.get_node("CameraPivot") as Node3D
	_expect(not _player.is_flipping() and is_zero_approx(_player.flip_offset_degrees()), "FT12 landing clears the flip")
	_expect(_player.likes() == 0 and not _player.fire_sniper() and not _player.flip_pressed(true), "FT12 a landed flip pays nothing and cannot start another")
	_expect(absf(pivot.rotation_degrees.x - 10.0) <= 0.5, "FT12 the pivot pitch is back to 10 degrees (%.2f)" % pivot.rotation_degrees.x)


func _test_mouse_during_flip() -> void:
	await _airborne(4)
	_expect(_player.flip_pressed(false), "FT12 the mouse-look backflip starts")
	for _i in 10:
		await physics_frame
	_player.aim_pitch_degrees(15.0)
	_player.apply_yaw_degrees(360.0)
	while _player.is_flipping():
		await physics_frame
	var pivot := _player.get_node("CameraPivot") as Node3D
	_expect(absf(pivot.rotation_degrees.x - 15.0) <= 0.5, "FT12 the pitch set during the flip remains (%.2f)" % pivot.rotation_degrees.x)
	_expect(_player.tape_chain_text() == "360 + BACKFLIP" and _player.displayed_unique() == 2, "FT12 a 360 during the flip reads 360 + BACKFLIP at 2x")


func _test_reset() -> void:
	await _airborne(4)
	_expect(_player.flip_pressed(true), "FT12 the reset flip starts")
	await physics_frame
	_player.teleport_to_drop(4)
	_expect(not _player.is_flipping() and is_zero_approx(_player.flip_offset_degrees()) and not _player.flip_fire_locked(), "FT12 a teleport clears the flip, the offset, and the lock")


func _test_hang() -> void:
	await _ready_drop(3)
	_player.global_position = Vector3(16.0, 24.02, 8.55)
	_player.velocity = Vector3.ZERO
	Input.action_press("move_left")
	var frames := 0
	while not _player.is_hanging() and frames < 80:
		await physics_frame
		frames += 1
	Input.action_release("move_left")
	_expect(_player.is_hanging() and _player.flip_pressed(true), "FT12 a flip starts while hanging")
	while _player.is_flipping():
		await physics_frame
	_expect(_player.tape_chain_text() == "LADDER STALL + FRONTFLIP", "FT12 the hang tape reads LADDER STALL + FRONTFLIP")


func _forward() -> Vector3:
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	camera.force_update_transform()
	return -camera.global_basis.z


func _send_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.echo = false
	_player._unhandled_input(event)


func _air() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _ready_drop(index: int) -> void:
	_release_move()
	_player.teleport_to_drop(index)
	for _i in 40:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return
		await physics_frame


func _airborne(index: int) -> void:
	await _ready_drop(index)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _release_move() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
