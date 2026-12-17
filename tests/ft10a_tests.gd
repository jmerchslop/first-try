extends SceneTree

## Headless checks for the Drop 3 grab ladder and LADDER STALL.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_constants()
	_test_tracker_rows()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	_test_scene()
	await _measure_full_tape()
	await _test_grab()
	await _test_misses()
	await _test_hang_and_timeout()
	await _test_let_go()
	await _test_spin_kill()
	await _test_quick_kill()
	await _test_reset()
	await _test_dead_air()
	print("FT10A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.LADDER_STALL_BASE == 250, "FT10A stall base is 250")
	_expect(TrickTracker.LABEL_LADDER_STALL == "LADDER STALL", "FT10A the label is LADDER STALL")
	_expect(is_equal_approx(PlayerController.LADDER_HANG_MAX_S, 1.2), "FT10A hang max is 1.2s")
	_expect(is_equal_approx(PlayerController.LADDER_HANG_OFFSET_M, 0.55), "FT10A hang offset is 0.55m")


func _test_tracker_rows() -> void:
	var ground := TrickTracker.new()
	_expect(not ground.register_ladder_stall(), "FT10A no stall on the ground")
	var air := _air()
	_expect(air.register_ladder_stall(), "FT10A a stall registers in the air")
	air.settle_kill(1, false, 0.0)
	_expect(air.chain_text() == "LADDER STALL + NO-SCOPE" and air.math_text() == "850 x 2" and air.likes() == 1700, "FT10A LADDER STALL + NO-SCOPE is 850 x 2")
	var spin := _air()
	spin.add_yaw_degrees(360.0)
	spin.register_ladder_stall()
	spin.settle_kill(1, false, 0.0)
	_expect(spin.chain_text() == "360 + LADDER STALL + NO-SCOPE" and spin.math_text() == "1150 x 3" and spin.likes() == 3450, "FT10A 360 + LADDER STALL + NO-SCOPE is 1150 x 3")
	var twice := _air()
	twice.register_ladder_stall()
	twice.register_ladder_stall()
	_expect(twice.base_sum() == 375 and twice.unique_mult() == 1, "FT10A two stalls are 250 + 125 and one category")


func _test_scene() -> void:
	var ladder := _arena.get_node_or_null("GrabLadders/LadderA") as Node3D
	_expect(ladder != null and ladder.is_in_group("grab_ladder"), "FT10A LadderA is a grab ladder")
	_expect(ladder.position.is_equal_approx(Vector3(13.1, 0.0, 8.0)), "FT10A LadderA sits at (13.1, 0, 8)")
	_expect((ladder.get_meta("outward") as Vector3).is_equal_approx(Vector3(-1.0, 0.0, 0.0)), "FT10A the ladder faces outward")
	_expect(not _has_collision(ladder), "FT10A the grab ladder has no collision")
	var geometry := _arena.get_node("ArenaGeometry")
	_expect(geometry.get_node_or_null("LadderARail") == null, "FT10A ArenaGeometry no longer has LadderARail")
	_expect(geometry.get_node_or_null("LadderBRail") != null, "FT10A ArenaGeometry still has LadderBRail")


func _measure_full_tape() -> void:
	var full := _air()
	full.add_yaw_degrees(360.0)
	full.add_yaw_degrees(-90.0)
	full.register_yy()
	full.register_inspect()
	full.register_pause_shot()
	full.register_bounce()
	full.register_wallbang()
	full.register_ladder_stall()
	full.settle_kill(1, false, 0.0)
	_expect(full.unique_mult() == 9, "FT10A all nine categories are 9x (%s)" % full.chain_text())
	var label := Label.new()
	label.text = full.chain_text()
	label.add_theme_font_size_override("font_size", 16)
	root.add_child(label)
	await process_frame
	print("FT10A_TAPE font16_width=%.1f text=%s" % [label.get_minimum_size().x, full.chain_text()])
	label.queue_free()


func _test_grab() -> void:
	await _ready_drop(3)
	_player.global_position = Vector3(16.0, 24.02, 8.55)
	_player.velocity = Vector3.ZERO
	await physics_frame
	_expect(not _player.is_hanging(), "FT10A standing on the Drop 3 platform is not a hang")
	var frames := await _walk("move_left", 60, true)
	_expect(_player.is_hanging() and frames <= 60, "FT10A holding left grabs within 60 frames (%d)" % frames)
	_expect(is_equal_approx(_player.global_position.x, 12.55), "FT10A the hang x is 12.55 (%.3f)" % _player.global_position.x)
	_expect(_player.global_position.z > 7.69 and _player.global_position.z < 8.31, "FT10A the hang z stays by the rail (%.3f)" % _player.global_position.z)
	_expect(_player.global_position.y > 23.5 and _player.global_position.y <= 24.0, "FT10A the hang y is at the lip (%.3f)" % _player.global_position.y)
	_expect(_player.velocity.is_equal_approx(Vector3.ZERO), "FT10A hang velocity is zero")
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "FT10A the clip stays airborne")
	_expect(_player.tape_chain_text() == "LADDER STALL", "FT10A the tape reads LADDER STALL")
	_expect(_player.displayed_unique() == 1, "FT10A the displayed unique count is 1")


func _test_misses() -> void:
	await _ready_drop(3)
	await _walk("move_forward", 240, false)
	_expect(not _player.is_hanging() and _player.get_clip().state == ClipState.State.LANDED and _hud.likes() == 0, "FT10A walking forward off Drop 3 never hangs")
	await _ready_drop(3)
	await _walk("move_back", 240, false)
	_expect(not _player.is_hanging() and _player.get_clip().state == ClipState.State.LANDED and _hud.likes() == 0, "FT10A walking backward off Drop 3 never hangs")
	await _ready_drop(3)
	_player.global_position = Vector3(13.7, 24.02, 8.0)
	_player.velocity = Vector3.ZERO
	for _i in 30:
		await physics_frame
	_expect(not _player.is_hanging() and _player.get_clip().state == ClipState.State.READY, "FT10A standing beside the ladder does not grab")
	await _ready_drop(3)
	_player.global_position = Vector3(16.0, 24.02, 7.0)
	_player.velocity = Vector3.ZERO
	await _walk("move_left", 240, false)
	_expect(not _player.is_hanging() and _player.get_clip().state == ClipState.State.LANDED, "FT10A walking left from z 7.0 misses")
	await _ready_drop(1)
	await _walk("move_forward", 240, false)
	_expect(not _player.is_hanging(), "FT10A walking off Drop 1 never hangs")


func _test_hang_and_timeout() -> void:
	await _grab_from_spawn()
	var hang_y := _player.global_position.y
	for _i in 60:
		await physics_frame
	_expect(_player.is_hanging() and absf(_player.global_position.y - hang_y) <= 0.001, "FT10A one second of hang does not move y")
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE and not _player.get_clip().round_over, "FT10A the clip stays open while hanging")
	var guard := 0
	while _player.is_hanging() and guard < 40:
		await physics_frame
		guard += 1
	_expect(not _player.is_hanging() and _player.ladder_release_reason == "time", "FT10A at 1.2s you let go with reason time")
	var hang_x := 12.55
	var fell := true
	guard = 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 220:
		if absf(_player.global_position.x - hang_x) > 0.01:
			fell = false
		await physics_frame
		guard += 1
	_expect(fell and absf(_player.global_position.x - hang_x) <= 0.01, "FT10A the drop falls straight down")
	_expect(_player.get_clip().state == ClipState.State.LANDED and _hud.likes() == 0 and not _player.get_clip().round_over, "FT10A landing pays 0 and the round continues")
	_expect(_player.tape_chain_text() == "", "FT10A the tape clears on landing")


func _test_let_go() -> void:
	await _grab_from_spawn()
	_player.ladder_let_go()
	_expect(not _player.is_hanging() and _player.velocity.is_equal_approx(Vector3.ZERO) and _player.ladder_release_reason == "let go", "FT10A ladder_let_go drops with zero velocity")
	for _i in 30:
		await physics_frame
	_expect(not _player.is_hanging() and _player.tape_chain_text() == "LADDER STALL", "FT10A a released ladder is not grabbed again")
	await _ready_drop(3)
	await _grab_from_spawn()
	_expect(_player.is_hanging() and _player.tape_chain_text() == "LADDER STALL", "FT10A a fresh teleport can grab again")


func _test_spin_kill() -> void:
	await _grab_from_spawn()
	_player.apply_yaw_degrees(360.0)
	_expect(_player.tape_chain_text() == "LADDER STALL + 360", "FT10A a 360 while hanging joins the stall")
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper(), "FT10A the hanging shot fires")
	_expect(target.is_down() and _player.get_clip().round_over and _player.get_clip().killed_airborne, "FT10A the hanging kill ends an airborne round")
	_expect(_player.tape_chain_text() == "LADDER STALL + 360 + NO-SCOPE" and _hud.tape_math_text().begins_with("1150 x 3"), "FT10A the spin kill math starts 1150 x 3 (%s)" % _hud.tape_math_text())
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 220:
		await physics_frame
		guard += 1
	_expect(_player.ladder_release_reason == "round over" and _player.get_clip().state == ClipState.State.LANDED, "FT10A the kill lets go and you still land")


func _test_quick_kill() -> void:
	await _grab_from_spawn()
	for _i in 6:
		await physics_frame
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper(), "FT10A the quick hanging shot fires")
	var bonus := _player.aim_settle_bonus()
	_expect(_player.tape_chain_text() == "LADDER STALL + NO-SCOPE" and _hud.tape_math_text().begins_with("850 x 2"), "FT10A the quick kill math starts 850 x 2 (%s)" % _hud.tape_math_text())
	_expect(_hud.likes() == roundi(1700.0 * bonus), "FT10A likes are 1700 times the aim bonus (%d / %.2f)" % [_hud.likes(), bonus])


func _test_reset() -> void:
	await _grab_from_spawn()
	_player.teleport_to_drop(3)
	_expect(not _player.is_hanging(), "FT10A teleport ends the hang")
	for _i in 20:
		await physics_frame
	_expect(_player.is_on_floor() and _player.get_clip().state == ClipState.State.READY and not _player.is_hanging(), "FT10A twenty frames later the clip is ready on the floor")


func _test_dead_air() -> void:
	await _grab_from_spawn()
	_expect(not _player.drain_warning(), "FT10A the grab has not started the dead-air warning")
	for _i in 30:
		await physics_frame
	_expect(_player.is_hanging() and _player.drain_warning(), "FT10A half a second later the warning runs while hanging")


func _grab_from_spawn() -> void:
	await _ready_drop(3)
	_player.global_position = Vector3(16.0, 24.02, 8.55)
	_player.velocity = Vector3.ZERO
	await _walk("move_left", 80, true)
	_expect(_player.is_hanging(), "FT10A the Drop 3 step-off grabs the ladder")


func _walk(action: String, max_frames: int, stop_on_hang: bool) -> int:
	_release_move()
	Input.action_press(action)
	var frames := 0
	while frames < max_frames:
		await physics_frame
		frames += 1
		if stop_on_hang and _player.is_hanging():
			break
		if not stop_on_hang and _player.get_clip().state == ClipState.State.LANDED:
			break
	_release_move()
	return frames


func _ready_drop(index: int) -> void:
	_release_move()
	_player.teleport_to_drop(index)
	for _i in 40:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return
		await physics_frame


func _release_move() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")


func _has_collision(node: Node) -> bool:
	if node is CollisionObject3D or node is CollisionShape3D:
		return true
	for child in node.get_children():
		if _has_collision(child):
			return true
	return false


func _air() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
