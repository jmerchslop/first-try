extends SceneTree

## Headless checks for a twist counted during a flip.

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
	await _test_front_180()
	await _test_back_180()
	await _test_front_360()
	await _test_key_backflip()
	await _test_net_cancel()
	await _test_turn_before()
	await _test_turn_after()
	await _test_late_twist()
	await _test_aim_and_camera()
	await _test_fire_lock()
	await _test_apply_yaw_not_twist()
	await _test_landing()
	await _test_reset()
	await _test_steady()
	print("FT12C_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(is_equal_approx(TrickTracker.FLIP_TWIST_180_MIN_DEG, 150.0), "FT12C the 180 twist starts at 150 degrees")
	_expect(is_equal_approx(TrickTracker.FLIP_TWIST_360_MIN_DEG, 330.0), "FT12C the 360 twist starts at 330 degrees")
	_expect(TrickTracker.FLIP_TWIST_180_BONUS == 300, "FT12C the 180 bonus is 300")
	_expect(TrickTracker.FLIP_TWIST_360_BONUS == 600, "FT12C the 360 bonus is 600")
	_expect(TrickTracker.FLIP_BASE == 800, "FT12C a plain flip is still 800")
	_expect(not InputMap.has_action("flip_spin") and not InputMap.has_action("spin_left") and not InputMap.has_action("spin_right"), "FT12C there is no twist input action")


func _test_tracker_rows() -> void:
	var plain := _air()
	plain.register_flip(true)
	_expect(plain.chain_text() == "FRONTFLIP" and plain.base_sum() == 800, "FT12C a flip with no twist reads FRONTFLIP at 800")
	var almost := _air()
	almost.register_flip(true, 149.9)
	_expect(almost.chain_text() == "FRONTFLIP" and almost.base_sum() == 800, "FT12C 149.9 degrees is still FRONTFLIP")
	var half := _air()
	half.register_flip(true, 150.0)
	_expect(half.chain_text() == "FRONTFLIP 180" and half.base_sum() == 1100, "FT12C 150 degrees reads FRONTFLIP 180 at 1100")
	var back := _air()
	back.register_flip(false, -200.0)
	_expect(back.chain_text() == "BACKFLIP 180" and back.base_sum() == 1100, "FT12C a twist of -200 on a backflip reads BACKFLIP 180")
	var full := _air()
	full.register_flip(true, 330.0)
	_expect(full.chain_text() == "FRONTFLIP 360" and full.base_sum() == 1400, "FT12C 330 degrees reads FRONTFLIP 360 at 1400")
	var over := _air()
	over.register_flip(false, -700.0)
	_expect(over.chain_text() == "BACKFLIP 360" and over.base_sum() == 1400, "FT12C -700 degrees reads BACKFLIP 360 at 1400")
	var scoped := _air()
	scoped.register_flip(true, 180.0)
	scoped.settle_kill(1, false, 0.0)
	_expect(scoped.chain_text() == "FRONTFLIP 180 + NO-SCOPE" and scoped.math_text() == "1700 x 2" and scoped.likes() == 3400, "FT12C FRONTFLIP 180 + NO-SCOPE is 1700 x 2 and 3400")
	var spun := _air()
	spun.add_yaw_degrees(360.0)
	spun.register_flip(true, 360.0)
	spun.settle_kill(1, false, 0.0)
	_expect(spun.chain_text() == "360 + FRONTFLIP 360 + NO-SCOPE" and spun.math_text() == "2300 x 3" and spun.likes() == 6900, "FT12C 360 + FRONTFLIP 360 + NO-SCOPE is 2300 x 3 and 6900")
	var pair := _air()
	pair.register_flip(true, 360.0)
	pair.register_flip(false, 180.0)
	_expect(pair.base_sum() == 1950 and pair.unique_mult() == 1, "FT12C FRONTFLIP 360 then BACKFLIP 180 is 1950 in one category")
	var halved := _air()
	halved.register_flip(true)
	halved.register_flip(true, 400.0)
	_expect(halved.base_sum() == 1500 and halved.chain_text() == "FRONTFLIP + FRONTFLIP 360", "FT12C a plain FRONTFLIP then a FRONTFLIP 360 is 800 + 700")


func _measure_tape() -> void:
	var text := "360 + LADDER LURCH + FRONTFLIP 360 + NO-SCOPE"
	var wide := Label.new()
	wide.text = text
	wide.add_theme_font_size_override("font_size", 28)
	root.add_child(wide)
	await process_frame
	var at_28 := wide.get_minimum_size().x
	wide.add_theme_font_size_override("font_size", 16)
	await process_frame
	var at_16 := wide.get_minimum_size().x
	print("FT12C_TAPE text=%s font28=%.1f font16=%.1f screen=1920 tape_box=1120" % [text, at_28, at_16])
	wide.queue_free()


func _test_front_180() -> void:
	await _airborne(4)
	_expect(_player.flip_pressed(true), "FT12C the left-twist frontflip starts")
	await _turn(6.0, 30)
	await _wait_flip()
	_expect(_player.tape_chain_text() == "FRONTFLIP 180", "FT12C thirty frames of 6 degrees left reads FRONTFLIP 180")
	_expect(_player.displayed_base() == 1100 and _player.displayed_unique() == 1, "FT12C the 180 frontflip shows base 1100 and one category")
	_expect(is_zero_approx(_player.flip_twist_degrees()), "FT12C the twist counter is 0 after the frontflip")


func _test_back_180() -> void:
	await _airborne(4)
	_expect(_player.flip_pressed(false), "FT12C the right-twist backflip starts")
	await _turn(-6.0, 30)
	await _wait_flip()
	_expect(_player.tape_chain_text() == "BACKFLIP 180", "FT12C the same turn to the right reads BACKFLIP 180")


func _test_front_360() -> void:
	await _airborne(4)
	_expect(_player.flip_pressed(true), "FT12C the full-twist frontflip starts")
	await _turn(12.0, 30)
	await _wait_flip()
	_expect(_player.tape_chain_text() == "360 + FRONTFLIP 360", "FT12C twelve degrees for 30 frames reads 360 + FRONTFLIP 360")
	_expect(_player.displayed_base() == 1700 and _player.displayed_unique() == 2, "FT12C the full twist shows base 1700 and 2 categories")


func _test_key_backflip() -> void:
	await _airborne(4)
	_send_key(KEY_C)
	_expect(_player.is_flipping(), "FT12C the C key starts the twisted backflip")
	await _turn(12.0, 21)
	await _wait_flip()
	var tape := _player.tape_chain_text()
	_expect(tape.contains("BACKFLIP 180") or tape.contains("BACKFLIP 360"), "FT12C a C key backflip with a 252 degree turn reads a twisted name (%s)" % tape)


func _test_net_cancel() -> void:
	await _airborne(4)
	_player.flip_pressed(true)
	await _turn(15.0, 8)
	await _turn(-15.0, 8)
	await _wait_flip()
	_expect(_player.tape_chain_text() == "FRONTFLIP", "FT12C left 120 then right 120 reads plain FRONTFLIP")


func _test_turn_before() -> void:
	await _airborne(4)
	await _turn(10.0, 20)
	_player.flip_pressed(true)
	await _wait_flip()
	_expect(_player.tape_chain_text() == "FRONTFLIP", "FT12C a 200 degree turn before the flip reads plain FRONTFLIP")


func _test_turn_after() -> void:
	await _airborne(4)
	_player.flip_pressed(true)
	await _wait_flip()
	await _turn(10.0, 20)
	_expect(_player.tape_chain_text() == "FRONTFLIP", "FT12C a 200 degree turn after the flip reads plain FRONTFLIP")


func _test_late_twist() -> void:
	await _airborne(4)
	_player.aim_pitch_degrees(-20.0)
	_player.flip_pressed(true)
	var guard := 0
	while _player.is_flipping() and _player.flip_offset_degrees() > -300.0 and guard < 50:
		await physics_frame
		guard += 1
	_expect(_player.is_flipping() and _player.flip_offset_degrees() < -300.0, "FT12C the late twist starts below -300 degrees (%.1f)" % _player.flip_offset_degrees())
	await _turn(30.0, 6)
	await _wait_flip()
	_expect(_player.tape_chain_text() == "FRONTFLIP 180", "FT12C a 180 turn near the end of the flip still counts")


func _test_aim_and_camera() -> void:
	await _airborne(4)
	_player.aim_pitch_degrees(-20.0)
	var pivot := _player.get_node("CameraPivot") as Node3D
	var start_pitch := pivot.rotation_degrees.x
	var start := _forward()
	_player.flip_pressed(true)
	var turned := false
	var clean := true
	for _i in 20:
		_player.rotate_y(deg_to_rad(9.0))
		await physics_frame
		var forward := _forward()
		if not _unit_ok(forward):
			clean = false
		if forward.dot(start) < 0.9:
			turned = true
	await _wait_flip()
	if not _unit_ok(_forward()):
		clean = false
	_expect(absf(pivot.rotation_degrees.x - start_pitch) <= 0.5 and is_zero_approx(_player.flip_offset_degrees()), "FT12C the pitch is restored and the flip offset is 0 (%.2f)" % pivot.rotation_degrees.x)
	_expect(turned, "FT12C the view turned during the twist")
	_expect(clean, "FT12C the camera direction stays a clean unit vector")


func _test_fire_lock() -> void:
	await _airborne(4)
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	var shots := _player.clip_shots()
	_player.flip_pressed(true)
	var fired := false
	while _player.is_flipping():
		_player.rotate_y(deg_to_rad(6.0))
		if _player.fire_sniper():
			fired = true
		await physics_frame
	_expect(not fired and _player.clip_shots() == shots, "FT12C a shot during the twisting flip does not fire")
	for _i in 8:
		await physics_frame
		if _player.fire_sniper():
			fired = true
	_expect(not fired and _player.clip_shots() == shots, "FT12C a shot is still locked 8 frames after the twist")
	for _i in 12:
		await physics_frame
	_expect(not _player.flip_fire_locked(), "FT12C the fire lock is open 0.25s after the twist")
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper() and target.is_down(), "FT12C the shot after the lock drops Target_1")
	var bonus := _player.aim_settle_bonus()
	_expect(_player.tape_chain_text() == "FRONTFLIP 180 + NO-SCOPE" and _player.tape_math_text().begins_with("1700 x 2"), "FT12C the twisted kill math starts 1700 x 2 (%s)" % _player.tape_math_text())
	_expect(_player.likes() == roundi(3400.0 * bonus), "FT12C likes are 3400 times the aim bonus (%d / %.2f)" % [_player.likes(), bonus])


func _test_apply_yaw_not_twist() -> void:
	await _airborne(4)
	_player.flip_pressed(false)
	for _i in 10:
		await physics_frame
	_player.apply_yaw_degrees(360.0)
	await _wait_flip()
	_expect(_player.tape_chain_text() == "360 + BACKFLIP" and _player.displayed_unique() == 2, "FT12C apply_yaw_degrees(360) during a backflip still reads 360 + BACKFLIP")


func _test_landing() -> void:
	await _airborne(1)
	_player.flip_pressed(true)
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 240:
		_player.rotate_y(deg_to_rad(8.0))
		await physics_frame
		guard += 1
	_expect(not _player.is_flipping() and is_zero_approx(_player.flip_twist_degrees()) and _player.likes() == 0, "FT12C landing clears the flip, the twist, and the likes")


func _test_reset() -> void:
	await _airborne(4)
	_player.flip_pressed(true)
	await _turn(12.0, 8)
	_expect(_player.is_flipping() and absf(_player.flip_twist_degrees()) > 50.0, "FT12C the twist is counting before the teleport")
	_player.teleport_to_drop(4)
	_expect(not _player.is_flipping() and is_zero_approx(_player.flip_twist_degrees()), "FT12C a teleport mid-flip clears the twist")
	await _airborne(4)
	_expect(is_zero_approx(_player.flip_twist_degrees()), "FT12C a fresh flip starts with no leftover twist")
	_player.flip_pressed(true)
	await _wait_flip()
	_expect(_player.tape_chain_text() == "FRONTFLIP", "FT12C the flip after a reset is a plain FRONTFLIP")


func _test_steady() -> void:
	if FirstTrySettings.live == null or not _has_property(FirstTrySettings.live, "steady_flips"):
		print("FT12C skip steady flips (setting not present)")
		return
	var settings := FirstTrySettings.live
	var previous: bool = settings.get("steady_flips")
	settings.set("steady_flips", true)
	await _airborne(4)
	_player.flip_pressed(true)
	await _turn(6.0, 30)
	await _wait_flip()
	_expect(_player.tape_chain_text() == "FRONTFLIP 180", "FT12C a 180 twist still reads FRONTFLIP 180 with steady flips")
	settings.set("steady_flips", previous)


func _has_property(object: Object, prop_name: String) -> bool:
	for prop in object.get_property_list():
		if String(prop["name"]) == prop_name:
			return true
	return false


func _turn(degrees: float, frames: int) -> void:
	for _i in frames:
		_player.rotate_y(deg_to_rad(degrees))
		await physics_frame


func _wait_flip() -> void:
	var guard := 0
	while _player.is_flipping() and guard < 80:
		await physics_frame
		guard += 1


func _forward() -> Vector3:
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	camera.force_update_transform()
	return -camera.global_basis.z


func _unit_ok(forward: Vector3) -> bool:
	return forward.is_finite() and is_equal_approx(forward.length(), 1.0)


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
