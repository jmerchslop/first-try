extends SceneTree

## Headless checks for the ladder push-off and LADDER LURCH.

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
	_expect(not _player.ladder_lurch(), "FT10B a lurch while not hanging returns false")
	await _test_lock_and_flight()
	await _test_timeout()
	await _test_kill()
	await _test_order()
	print("FT10B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.LADDER_LURCH_BASE == 500, "FT10B lurch base is 500")
	_expect(TrickTracker.LABEL_LADDER_LURCH == "LADDER LURCH", "FT10B the label is LADDER LURCH")
	_expect(is_equal_approx(PlayerController.LADDER_LURCH_PUSH_MPS, 5.0), "FT10B the push is 5.0 m/s")
	_expect(is_equal_approx(PlayerController.LADDER_LURCH_UP_MPS, 3.0), "FT10B the hop is 3.0 m/s")
	_expect(is_equal_approx(PlayerController.LADDER_LURCH_LOCK_S, 0.10), "FT10B the lock is 0.10s")


func _test_tracker_rows() -> void:
	var upgraded := _air()
	upgraded.register_ladder_stall()
	_expect(upgraded.upgrade_ladder_to_lurch(), "FT10B a stall upgrades to a lurch in place")
	_expect(upgraded.chain_text() == "LADDER LURCH" and upgraded.base_sum() == 500 and upgraded.unique_mult() == 1, "FT10B LADDER LURCH alone is 500 with one category")
	upgraded.settle_kill(1, false, 0.0)
	_expect(upgraded.chain_text() == "LADDER LURCH + NO-SCOPE" and upgraded.math_text() == "1100 x 2" and upgraded.likes() == 2200, "FT10B LADDER LURCH + NO-SCOPE is 1100 x 2")
	var empty := _air()
	_expect(not empty.upgrade_ladder_to_lurch(), "FT10B an upgrade with no stall returns false")
	var spun := _air()
	spun.register_ladder_stall()
	spun.add_yaw_degrees(360.0)
	_expect(spun.upgrade_ladder_to_lurch(), "FT10B a stall after a spin still upgrades")
	spun.settle_kill(1, false, 0.0)
	_expect(spun.chain_text() == "LADDER LURCH + 360 + NO-SCOPE" and spun.math_text() == "1400 x 3" and spun.likes() == 4200, "FT10B LADDER LURCH + 360 + NO-SCOPE is 1400 x 3")


func _test_lock_and_flight() -> void:
	await _grab_from_spawn()
	_expect(not _player.ladder_lurch() and _player.is_hanging() and _player.tape_chain_text() == "LADDER STALL", "FT10B a lurch inside the lock does nothing")
	for _i in 8:
		await physics_frame
	_expect(_player.ladder_lurch(), "FT10B the lurch succeeds after 8 frames")
	_expect(not _player.is_hanging() and _player.ladder_release_reason == "lurch", "FT10B the reason is lurch")
	_expect(_player.velocity.is_equal_approx(Vector3(-5.0, 3.0, 0.0)), "FT10B the push velocity is (-5, 3, 0) (%s)" % _player.velocity)
	_expect(_player.tape_chain_text() == "LADDER LURCH", "FT10B the tape reads LADDER LURCH")
	var peak := _player.global_position.y
	for _i in 30:
		await physics_frame
		peak = maxf(peak, _player.global_position.y)
	_expect(not _player.is_hanging(), "FT10B thirty frames later the lurch has not regrabbed")
	var elapsed := 30.0 / float(Engine.physics_ticks_per_second)
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 220:
		await physics_frame
		elapsed += 1.0 / float(Engine.physics_ticks_per_second)
		peak = maxf(peak, _player.global_position.y)
		guard += 1
	_expect(_player.get_clip().state == ClipState.State.LANDED and not _player.get_clip().round_over, "FT10B the lurch lands with the round still open")
	_expect(_player.global_position.x > -3.0 and _player.global_position.x < 2.0, "FT10B the landing x is over the courtyard (%.2f)" % _player.global_position.x)
	_expect(elapsed > 2.3 and elapsed < 2.8, "FT10B the flight takes between 2.3 and 2.8s (%.2f)" % elapsed)
	_expect(peak > 24.2 and peak < 24.5, "FT10B the hop peaks between 24.2 and 24.5 (%.2f)" % peak)


func _test_timeout() -> void:
	await _grab_from_spawn()
	var guard := 0
	while _player.is_hanging() and guard < 100:
		await physics_frame
		guard += 1
	_expect(not _player.is_hanging() and _player.tape_chain_text() == "LADDER STALL", "FT10B a time-out keeps LADDER STALL")
	_expect(_player.velocity.x > -0.01, "FT10B a time-out has no outward push (vx %.3f)" % _player.velocity.x)


func _test_kill() -> void:
	await _grab_from_spawn()
	for _i in 8:
		await physics_frame
	_expect(_player.ladder_lurch(), "FT10B the kill setup lurches")
	for _i in 12:
		await physics_frame
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper() and target.is_down(), "FT10B the lurch shot drops Target_1")
	var bonus := _player.aim_settle_bonus()
	_expect(_player.tape_chain_text() == "LADDER LURCH + NO-SCOPE" and _hud.tape_math_text().begins_with("1100 x 2"), "FT10B the lurch kill math starts 1100 x 2 (%s)" % _hud.tape_math_text())
	_expect(_hud.likes() == roundi(2200.0 * bonus), "FT10B likes are 2200 times the aim bonus (%d / %.2f)" % [_hud.likes(), bonus])
	_expect(_player.get_clip().round_over and _player.get_clip().killed_airborne, "FT10B the lurch kill is an airborne round end")


func _test_order() -> void:
	await _grab_from_spawn()
	_player.apply_yaw_degrees(360.0)
	for _i in 8:
		await physics_frame
	_expect(_player.ladder_lurch(), "FT10B the spun hang lurches")
	_expect(_player.tape_chain_text() == "LADDER LURCH + 360" and _player.displayed_unique() == 2, "FT10B stall then a 360 then a lurch is LADDER LURCH + 360 at 2x")


func _grab_from_spawn() -> void:
	await _ready_drop(3)
	_player.global_position = Vector3(16.0, 24.02, 8.55)
	_player.velocity = Vector3.ZERO
	_release_move()
	Input.action_press("move_left")
	var frames := 0
	while not _player.is_hanging() and frames < 80:
		await physics_frame
		frames += 1
	_release_move()
	_expect(_player.is_hanging(), "FT10B the Drop 3 step-off grabs the ladder")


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
