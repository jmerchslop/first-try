extends SceneTree

## Headless checks for spin and scope likes.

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
	_test_scope_classify()
	_test_spin_steps()
	_test_reverse()
	_test_ground_yaw()
	_test_worked_payouts()
	_test_live_tape()
	_test_scope_retap()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	await _test_arena_noscope()
	await _test_arena_360_noscope()
	await _test_arena_collateral()
	await _test_clip_over_and_reset()
	print("FT4_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.SPIN_360_BASE == 300, "360 base is 300")
	_expect(TrickTracker.SPIN_720_BASE == 700, "720 base is 700")
	_expect(TrickTracker.SPIN_1080_BASE == 1200, "1080 base is 1200")
	_expect(TrickTracker.NO_SCOPE_BASE == 600, "no-scope base is 600")
	_expect(TrickTracker.QUICKSCOPE_BASE == 400, "quickscope base is 400")
	_expect(TrickTracker.HARD_SCOPE_BASE == 150, "hard scope base is 150")
	_expect(is_equal_approx(TrickTracker.STALE_MULT, 0.5), "stale multiplier is 0.5")
	_expect(is_equal_approx(TrickTracker.QUICKSCOPE_WINDOW_S, 0.30), "quickscope window is 0.30s")
	_expect(is_equal_approx(TrickTracker.SPIN_REVERSE_DEADZONE_DEG, 20.0), "reverse deadzone is 20 degrees")
	_expect(is_equal_approx(TrickTracker.COLLATERAL_EXTRA_MULT, 1.0), "collateral extra multiplier is 1")
	_expect(TrickTracker.NO_SCOPE_BASE > TrickTracker.QUICKSCOPE_BASE and TrickTracker.QUICKSCOPE_BASE > TrickTracker.HARD_SCOPE_BASE, "no-scope beats quickscope beats hard scope")


func _test_scope_classify() -> void:
	var tracker := TrickTracker.new()
	_expect(tracker.classify_scope(false, 5.0) == "NO-SCOPE", "released ADS is a no-scope even with a long hold")
	_expect(tracker.classify_scope(true, 0.0) == "QUICKSCOPE", "a same-frame scope is a quickscope")
	_expect(tracker.classify_scope(true, 0.30) == "QUICKSCOPE", "0.30s is still a quickscope")
	_expect(tracker.classify_scope(true, 0.3001) == "HARD-SCOPE", "just past 0.30s is a hard scope")
	_expect(tracker.classify_scope(true, 1.0) == "HARD-SCOPE", "a 1s hold is a hard scope")


func _test_spin_steps() -> void:
	_expect_spin(359.0, PackedStringArray(), "359 banks nothing")
	_expect_spin(360.0, PackedStringArray(["360"]), "360 banks a 360")
	_expect_spin(400.0, PackedStringArray(["360"]), "400 banks a 360")
	_expect_spin(719.0, PackedStringArray(["360"]), "719 banks a 360")
	_expect_spin(720.0, PackedStringArray(["720"]), "720 banks a 720")
	_expect_spin(1079.0, PackedStringArray(["720"]), "1079 banks a 720")
	_expect_spin(1080.0, PackedStringArray(["1080+"]), "1080 banks one 1080+")
	_expect_spin(1440.0, PackedStringArray(["1080+"]), "1440 banks one 1080+")
	var tracker := _air_tracker()
	tracker.add_yaw_degrees(400.0)
	tracker.add_yaw_degrees(320.0)
	_expect(tracker.spin_ids() == PackedStringArray(["720"]), "a 720 upgrades in place")


func _test_reverse() -> void:
	var tracker := _air_tracker()
	tracker.add_yaw_degrees(400.0)
	tracker.add_yaw_degrees(-19.0)
	_expect(tracker.spin_ids() == PackedStringArray(["360"]), "a 19 degree wobble keeps the 360")
	tracker.add_yaw_degrees(-1.0)
	_expect(tracker.spin_ids() == PackedStringArray(["360"]), "20 degrees of reverse banks the 360")
	var fresh := _air_tracker()
	fresh.add_yaw_degrees(200.0)
	fresh.add_yaw_degrees(-200.0)
	fresh.add_yaw_degrees(-160.0)
	fresh.settle_kill(1, false, 0.0)
	_expect_row(fresh, "SWITCHBACK + 360 + NO-SCOPE", "1250 x 3", 1250, 3, 3750, "reverse into a switchback and a 360")


func _test_ground_yaw() -> void:
	var tracker := TrickTracker.new()
	tracker.set_airborne(false)
	tracker.add_yaw_degrees(720.0)
	tracker.settle_kill(1, false, 0.0)
	_expect_row(tracker, "NO-SCOPE", "600 x 1", 600, 1, 600, "ground yaw does not bank a spin")


func _test_worked_payouts() -> void:
	_expect_row(_scoped(true, 1.0, 1), "HARD-SCOPE", "150 x 1", 150, 1, 150, "ground hard scope")
	_expect_row(_scoped(true, 0.10, 1), "QUICKSCOPE", "400 x 1", 400, 1, 400, "ground quickscope")
	_expect_row(_scoped(false, 0.0, 1), "NO-SCOPE", "600 x 1", 600, 1, 600, "ground no-scope")
	_expect_row(_spin_scope(359.0, false, 0.0, 1), "NO-SCOPE", "600 x 1", 600, 1, 600, "359 no-scope")
	_expect_row(_spin_scope(360.0, true, 0.50, 1), "360 + HARD-SCOPE", "450 x 2", 450, 2, 900, "360 hard scope")
	_expect_row(_spin_scope(360.0, true, 0.10, 1), "360 + QUICKSCOPE", "700 x 2", 700, 2, 1400, "360 quickscope")
	_expect_row(_spin_scope(360.0, false, 0.0, 1), "360 + NO-SCOPE", "900 x 2", 900, 2, 1800, "360 no-scope")
	_expect_row(_spin_scope(720.0, false, 0.0, 1), "720 + NO-SCOPE", "1300 x 2", 1300, 2, 2600, "720 no-scope")
	_expect_row(_spin_scope(1080.0, false, 0.0, 1), "1080+ + NO-SCOPE", "1800 x 2", 1800, 2, 3600, "1080 no-scope")
	_expect_row(_spin_scope(1440.0, false, 0.0, 1), "1080+ + NO-SCOPE", "1800 x 2", 1800, 2, 3600, "1440 no-scope")
	_expect_row(_stale_360s(), "360 + 360 + NO-SCOPE", "1050 x 2", 1050, 2, 2100, "stale 360 plus 360")
	_expect_row(_360_then_720(), "360 + 720 + NO-SCOPE", "1600 x 2", 1600, 2, 3200, "360 then 720")
	_expect_row(_spin_scope(360.0, false, 0.0, 2), "360 + NO-SCOPE", "900 x 2 x 2", 900, 2, 3600, "360 no-scope x2")
	_expect_row(_spin_scope(360.0, false, 0.0, 3), "360 + NO-SCOPE", "900 x 2 x 3", 900, 2, 5400, "360 no-scope x3")


func _test_live_tape() -> void:
	var tracker := _air_tracker()
	tracker.add_yaw_degrees(360.0)
	_expect(tracker.chain_text() == "360", "live chain is 360")
	_expect(tracker.math_text() == "300 x 1", "live math is 300 x 1")
	_expect(tracker.likes() == 0, "likes wait for the killing shot")


func _test_scope_retap() -> void:
	var hard := _air_tracker()
	hard.add_yaw_degrees(360.0)
	hard.settle_kill(1, true, 0.50)
	_expect_row(hard, "360 + HARD-SCOPE", "450 x 2", 450, 2, 900, "a fresh long hold after a tap is a hard scope")
	var quick := _air_tracker()
	quick.add_yaw_degrees(360.0)
	quick.settle_kill(1, true, 0.10)
	_expect_row(quick, "360 + QUICKSCOPE", "700 x 2", 700, 2, 1400, "a 0.10s re-tap is a quickscope")


func _test_arena_noscope() -> void:
	await _ready_drop()
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper(), "grounded no-scope fires")
	_expect(_hud.likes() == 600, "grounded no-scope pays 600")
	_expect(_hud.tape_chain_text() == "NO-SCOPE", "grounded tape is NO-SCOPE")
	_expect(_hud.tape_math_text() == "600 x 1", "grounded math is 600 x 1")
	var text := _hud.banner_text()
	_expect(text.contains("ROUND OVER") and text.contains("1 KILL") and text.contains("ON THE GROUND") and text.contains("LIKES 600"), "grounded banner lists the no-scope likes")


func _test_arena_360_noscope() -> void:
	await _ready_drop()
	await _walk_off()
	_player.apply_yaw_degrees(360.0)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "airborne 360 shot fires")
	_expect(_player.get_clip().round_over and _player.get_clip().killed_airborne, "the 360 kill is mid-air")
	_expect(_hud.tape_chain_text() == "360 + NO-SCOPE", "360 tape chain")
	_expect(_hud.tape_math_text() == "900 x 2", "360 tape math")
	var text := _hud.banner_text()
	_expect(text.contains("MID-AIR") and text.contains("LIKES 1800"), "360 banner likes (%s)" % text.replace("\n", " | "))


func _test_arena_collateral() -> void:
	await _ready_drop()
	_player.aim_at_world(Vector3(0.0, 1.3, -13.0))
	_expect(_player.fire_sniper(), "collateral shot fires")
	_expect(_hud.tape_chain_text() == "NO-SCOPE", "collateral chain is NO-SCOPE")
	_expect(_hud.tape_math_text() == "600 x 1 x 3", "collateral math is 600 x 1 x 3")
	var text := _hud.banner_text()
	_expect(text.contains("COLLATERAL x3") and text.contains("LIKES 1800"), "collateral banner likes")


func _test_clip_over_and_reset() -> void:
	await _ready_drop()
	await _walk_off()
	_player.apply_yaw_degrees(360.0)
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await physics_frame
		guard += 1
	_expect(_player.clip_status_text() == "CLIP OVER", "a dry landing is CLIP OVER")
	_expect(not _hud.tape_visible(), "a dry landing hides the tape")
	_expect(_hud.likes() == 0, "a dry landing pays 0")
	_expect(not _hud.banner_visible(), "a dry landing hides the banner")
	await _ready_drop()
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "reset setup kill fires")
	_player.teleport_to_drop(1)
	await _until_grounded()
	_expect(not _hud.tape_visible(), "reset hides the tape")
	_expect(_hud.likes() == 0, "reset zeroes likes")
	_expect(_player.get_clip().state == ClipState.State.READY, "reset returns to READY")
	_expect(not _hud.banner_visible(), "reset hides the banner")


func _expect_spin(degrees: float, ids: PackedStringArray, label: String) -> void:
	var tracker := _air_tracker()
	tracker.add_yaw_degrees(degrees)
	tracker.settle_kill(1, false, 0.0)
	_expect(tracker.spin_ids() == ids, label)


func _air_tracker() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _scoped(held: bool, hold_s: float, kills: int) -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.settle_kill(kills, held, hold_s)
	return tracker


func _spin_scope(degrees: float, held: bool, hold_s: float, kills: int) -> TrickTracker:
	var tracker := _air_tracker()
	tracker.add_yaw_degrees(degrees)
	tracker.settle_kill(kills, held, hold_s)
	return tracker


func _stale_360s() -> TrickTracker:
	var tracker := _air_tracker()
	tracker.add_yaw_degrees(400.0)
	tracker.add_yaw_degrees(-50.0)
	tracker.add_yaw_degrees(20.0)
	tracker.add_yaw_degrees(340.0)
	tracker.settle_kill(1, false, 0.0)
	return tracker


func _360_then_720() -> TrickTracker:
	var tracker := _air_tracker()
	tracker.add_yaw_degrees(400.0)
	tracker.add_yaw_degrees(-50.0)
	tracker.add_yaw_degrees(20.0)
	tracker.add_yaw_degrees(700.0)
	tracker.settle_kill(1, false, 0.0)
	return tracker


func _expect_row(tracker: TrickTracker, chain: String, math: String, base: int, mult: int, score: int, label: String) -> void:
	_expect(tracker.chain_text() == chain, "%s chain (%s)" % [label, tracker.chain_text()])
	_expect(tracker.math_text() == math, "%s math (%s)" % [label, tracker.math_text()])
	_expect(tracker.base_sum() == base, "%s base" % label)
	_expect(tracker.unique_mult() == mult, "%s multiplier" % label)
	_expect(tracker.likes() == score, "%s likes" % label)


func _ready_drop() -> void:
	Input.action_release("move_forward")
	_player.teleport_to_drop(1)
	await _until_grounded()


func _walk_off() -> void:
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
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
