extends SceneTree

## Headless checks for the Switchback trick and net-turn spins.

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
	_test_boundaries()
	_test_cancel_and_wobble()
	_test_ignored_yaw()
	_test_shake_and_drift()
	_test_order_and_upgrade()
	_test_worked_rows()
	_test_compounding()
	_test_id_lists()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	await _test_smooth_input()
	await _test_arena_switchbacks()
	await _test_long_chain_font()
	await _test_dry_landing_and_reset()
	print("FT5A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.SWITCHBACK_BASE == 350, "switchback base is 350")
	_expect(is_equal_approx(TrickTracker.SWITCHBACK_MIN_PRIOR_DEG, 180.0), "switchback prior is 180")
	_expect(is_equal_approx(TrickTracker.SWITCHBACK_REVERSE_DEG, 90.0), "switchback reverse is 90")
	_expect(TrickTracker.LABEL_SWITCHBACK == "SWITCHBACK", "switchback label spelling")
	_expect(TrickTracker.SPIN_360_BASE == 300, "360 base stays 300")
	_expect(TrickTracker.SPIN_720_BASE == 700, "720 base stays 700")
	_expect(TrickTracker.SPIN_1080_BASE == 1200, "1080 base stays 1200")
	_expect(TrickTracker.NO_SCOPE_BASE == 600, "no-scope base stays 600")
	_expect(TrickTracker.QUICKSCOPE_BASE == 400, "quickscope base stays 400")
	_expect(TrickTracker.HARD_SCOPE_BASE == 150, "hard scope base stays 150")
	_expect(is_equal_approx(TrickTracker.STALE_MULT, 0.5), "stale multiplier stays 0.5")
	_expect(is_equal_approx(TrickTracker.QUICKSCOPE_WINDOW_S, 0.30), "quickscope window stays 0.30")
	_expect(is_equal_approx(TrickTracker.SPIN_REVERSE_DEADZONE_DEG, 20.0), "reverse deadzone stays 20")
	_expect(is_equal_approx(TrickTracker.COLLATERAL_EXTRA_MULT, 1.0), "collateral multiplier stays 1")
	_expect(TrickTracker.NO_SCOPE_BASE > TrickTracker.QUICKSCOPE_BASE and TrickTracker.QUICKSCOPE_BASE > TrickTracker.HARD_SCOPE_BASE, "no-scope still beats quickscope beats hard scope")


func _test_boundaries() -> void:
	_expect(_has_switchback([180.0, -90.0]), "180 then -90 pays a switchback")
	_expect(not _has_switchback([180.0, -89.9]), "180 then -89.9 pays nothing")
	_expect(_chain_of([180.0, -89.9], true) == "NO-SCOPE", "180 then -89.9 is only a no-scope")
	_expect(not _has_switchback([179.9, -200.0]), "179.9 then -200 pays nothing")
	_expect(_chain_of([179.9, -200.0], true) == "NO-SCOPE", "179.9 then -200 is only a no-scope")
	_expect(not _has_switchback([90.0, -90.0]), "90 then -90 pays nothing")
	_expect(_has_switchback([360.0, -90.0]), "360 then -90 pays a switchback")
	_expect(_switchback_count([200.0, -90.0, -300.0]) == 1, "200, -90, -300 pays exactly one switchback")
	var almost := _moved([200.0, -89.0])
	_expect(almost.chain_ids().is_empty(), "200 then -89 has an empty chain")
	almost.add_yaw_degrees(-1.0)
	_expect(almost.chain_text() == "SWITCHBACK", "one more degree makes the chain SWITCHBACK")


func _test_cancel_and_wobble() -> void:
	_expect(not _has_switchback([200.0, -50.0, 25.0, -60.0]), "a second reverse before 90 cancels the switchback")
	_expect(_switchback_count([200.0, -50.0, 10.0, -50.0]) == 1, "a wobble inside the turn back still pays one switchback")


func _test_ignored_yaw() -> void:
	var grounded := TrickTracker.new()
	grounded.set_airborne(false)
	grounded.add_yaw_degrees(400.0)
	grounded.add_yaw_degrees(-400.0)
	grounded.settle_kill(1, false, 0.0)
	_expect_row(grounded, "NO-SCOPE", "600 x 1", 600, 1, 600, "ground yaw pays nothing")
	var after := _moved([200.0, -100.0])
	after.settle_kill(1, false, 0.0)
	var frozen := after.chain_text()
	after.add_yaw_degrees(720.0)
	after.add_yaw_degrees(-720.0)
	_expect(after.chain_text() == frozen, "yaw after the killing shot does not add tricks")


func _test_shake_and_drift() -> void:
	_expect(_chain_of(_pairs(15.0, -15.0, 200), false) == "", "plus and minus 15 two hundred times banks nothing")
	_expect(_chain_of(_pairs(3.0, -3.0, 200), false) == "", "plus and minus 3 two hundred times banks nothing")
	_expect(_chain_of([100.0, -15.0, 15.0, 260.0], false) == "360", "a recovered wobble still reaches a 360")
	_expect(_chain_of([100.0, -15.0, 260.0], false) == "", "an unrecovered wobble stays under 360")
	var drift := _moved([200.0])
	for _i in 100:
		drift.add_yaw_degrees(-10.0)
		drift.add_yaw_degrees(2.0)
	_expect(drift.chain_text() == "SWITCHBACK + 720", "a slow real drift earns one switchback then a 720")


func _test_order_and_upgrade() -> void:
	var line := _moved([360.0, -360.0, 360.0])
	_expect(line.chain_text() == "360 + SWITCHBACK + 360 + SWITCHBACK + 360", "360, back, 360 keeps five entries in order")
	var upgrade := _air()
	upgrade.add_yaw_degrees(360.0)
	upgrade.add_yaw_degrees(360.0)
	_expect(upgrade.chain_ids() == PackedStringArray(["720"]), "another 360 the same way upgrades the live entry")
	_expect(upgrade.chain_ids().size() == 1, "the upgrade does not add a second entry")


func _test_worked_rows() -> void:
	_expect_move([200.0, -100.0], false, 0.0, 1, "SWITCHBACK + NO-SCOPE", "950 x 2", 950, 2, 1900, "switchback no-scope")
	_expect_move([200.0, -100.0], true, 0.10, 1, "SWITCHBACK + QUICKSCOPE", "750 x 2", 750, 2, 1500, "switchback quickscope")
	_expect_move([200.0, -100.0], true, 0.50, 1, "SWITCHBACK + HARD-SCOPE", "500 x 2", 500, 2, 1000, "switchback hard scope")
	_expect_move([180.0, -90.0], false, 0.0, 1, "SWITCHBACK + NO-SCOPE", "950 x 2", 950, 2, 1900, "exact 180 and 90")
	_expect_move([180.0, -89.9], false, 0.0, 1, "NO-SCOPE", "600 x 1", 600, 1, 600, "89.9 back is not a switchback")
	_expect_move([179.9, -200.0], false, 0.0, 1, "NO-SCOPE", "600 x 1", 600, 1, 600, "179.9 prior is not a switchback")
	_expect_move([90.0, -90.0], false, 0.0, 1, "NO-SCOPE", "600 x 1", 600, 1, 600, "a 90 prior is not a switchback")
	_expect_move([360.0, -360.0], false, 0.0, 1, "360 + SWITCHBACK + 360 + NO-SCOPE", "1550 x 3", 1550, 3, 4650, "360 then 360 back")
	_expect_move([400.0, -20.0, -700.0], false, 0.0, 1, "360 + SWITCHBACK + 720 + NO-SCOPE", "1950 x 3", 1950, 3, 5850, "400 then -20 then -700")
	_expect_move([360.0, -360.0, 360.0], false, 0.0, 1, "360 + SWITCHBACK + 360 + SWITCHBACK + 360 + NO-SCOPE", "2200 x 3", 2200, 3, 6600, "360 back and forth")
	_expect_move([200.0, -200.0, -160.0], false, 0.0, 1, "SWITCHBACK + 360 + NO-SCOPE", "1250 x 3", 1250, 3, 3750, "200 then -200 then -160")
	_expect_move([400.0, -50.0, 20.0, 340.0], false, 0.0, 1, "360 + 360 + NO-SCOPE", "1050 x 2", 1050, 2, 2100, "small reverse stays two 360s")
	_expect_move([400.0, -50.0, 20.0, 700.0], false, 0.0, 1, "360 + 720 + NO-SCOPE", "1600 x 2", 1600, 2, 3200, "small reverse then a 720")
	_expect_move([400.0, -50.0, 20.0, 400.0, -50.0, 20.0, 340.0], false, 0.0, 1, "360 + 360 + 360 + NO-SCOPE", "1125 x 2", 1125, 2, 2250, "three 360s")
	_expect_move([360.0, -360.0], false, 0.0, 3, "360 + SWITCHBACK + 360 + NO-SCOPE", "1550 x 3 x 3", 1550, 3, 13950, "360 switchback 360 with 3 kills")
	_expect(1900 > 1500 and 1500 > 1000, "no-scope beats quickscope beats hard scope on a switchback")


func _test_compounding() -> void:
	var triple := _moved([400.0, -50.0, 20.0, 400.0, -50.0, 20.0, 340.0])
	_expect(triple.base_sum() == 525, "three 360s in a row pay 300 + 150 + 75")
	var split := _moved([360.0, -360.0])
	_expect(split.base_sum() == 950, "a switchback between two 360s keeps both at full base")


func _test_id_lists() -> void:
	var tracker := _moved([400.0, -20.0, -700.0])
	_expect(tracker.spin_ids() == PackedStringArray(["360", "720"]), "spin ids skip the switchback")
	_expect(tracker.chain_ids() == PackedStringArray(["360", "SWITCHBACK", "720"]), "chain ids keep every entry")
	_expect(tracker.has_spin() and tracker.has_trick(), "spin and trick flags follow the chain")


func _test_smooth_input() -> void:
	await _ready_drop()
	await _walk_off()
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "smooth input starts airborne")
	for _i in 140:
		_player.apply_yaw_degrees(3.0)
	for _i in 130:
		_player.apply_yaw_degrees(-3.0)
	_expect(_player.tape_chain_text() == "360 + SWITCHBACK + 360", "smooth 3 degree steps read 360 + SWITCHBACK + 360")


func _test_arena_switchbacks() -> void:
	await _kill_switchback(200.0, -100.0, false, 0.0)
	_expect(_hud.tape_chain_text() == "SWITCHBACK + NO-SCOPE", "arena switchback chain")
	_expect(_hud.tape_math_text() == "950 x 2 x 3.0", "arena switchback math")
	var text := _hud.banner_text()
	_expect(text.contains("LIKES 5700") and text.contains("MID-AIR"), "arena switchback banner (%s)" % text.replace("\n", " | "))
	await _kill_switchback(360.0, -360.0, false, 0.0)
	_expect(_hud.tape_chain_text() == "360 + SWITCHBACK + 360 + NO-SCOPE", "arena 360 switchback chain")
	_expect(_hud.tape_math_text() == "1550 x 3 x 3.0", "arena 360 switchback math")
	_expect(_hud.banner_text().contains("LIKES 13950"), "arena 360 switchback likes")
	await _kill_switchback(200.0, -100.0, true, 0.10)
	_expect(_hud.likes() == 4500, "arena quickscope switchback likes")
	_expect(_hud.tape_chain_text() == "SWITCHBACK + QUICKSCOPE", "arena quickscope chain")
	await _kill_switchback(200.0, -100.0, true, 0.50)
	_expect(_hud.likes() == 3000, "arena hard scope switchback likes")
	_expect(_hud.tape_chain_text() == "SWITCHBACK + HARD-SCOPE", "arena hard scope chain")


func _test_long_chain_font() -> void:
	await _ready_drop()
	await _walk_off()
	var steps: Array[float] = [360.0, -360.0, 360.0, -360.0, 360.0, -360.0]
	for step in steps:
		_player.apply_yaw_degrees(step)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "long chain kill fires")
	await process_frame
	await process_frame
	var full := "360 + SWITCHBACK + 360 + SWITCHBACK + 360 + SWITCHBACK + 360 + SWITCHBACK + 360 + SWITCHBACK + 360 + NO-SCOPE"
	_expect(_hud.tape_chain_text() == full, "long chain text is unshortened (%s)" % _hud.tape_chain_text())
	_expect(_hud.tape_chain_font_size() < 28, "long chain font shrinks below 28 (size %d)" % _hud.tape_chain_font_size())
	var label := _hud.get_node("TrickTape").get_child(0) as Label
	var width := (_hud.get_node("TrickTape") as Control).offset_right - (_hud.get_node("TrickTape") as Control).offset_left
	_expect(label.get_minimum_size().x <= width, "long chain fits the 1120 px tape (%.1f <= %.1f)" % [label.get_minimum_size().x, width])


func _test_dry_landing_and_reset() -> void:
	await _ready_drop()
	await _walk_off()
	_player.apply_yaw_degrees(200.0)
	_player.apply_yaw_degrees(-100.0)
	_expect(_player.tape_chain_text() == "SWITCHBACK", "a switchback is live before the dry landing")
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await physics_frame
		guard += 1
	await process_frame
	_expect(_player.clip_status_text() == "CLIP OVER", "a dry landing after a switchback is CLIP OVER")
	_expect(not _hud.tape_visible(), "a dry landing hides the tape")
	_expect(_hud.likes() == 0, "a dry landing pays 0")
	await _ready_drop()
	await _walk_off()
	_player.apply_yaw_degrees(200.0)
	_player.apply_yaw_degrees(-100.0)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "reset setup kill fires")
	_player.teleport_to_drop(_player.get_clip().active_drop)
	await _until_grounded()
	await process_frame
	_expect(not _hud.tape_visible(), "R hides the tape")
	_expect(_hud.likes() == 0, "R zeroes likes")
	_expect(_player.tape_chain_text() == "", "R clears the chain")
	_expect(_player.get_clip().state == ClipState.State.READY, "R returns to READY")
	_expect(_player.fire_sniper(), "R lets the player fire again")


func _kill_switchback(first: float, second: float, held: bool, hold_s: float) -> void:
	await _ready_drop()
	await _walk_off()
	_player.apply_yaw_degrees(first)
	_player.apply_yaw_degrees(second)
	if held:
		_player.set_scope_for_test(true, hold_s)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "switchback shot fires")


func _expect_move(steps: Array, held: bool, hold_s: float, kills: int, chain: String, math: String, base: int, mult: int, score: int, label: String) -> void:
	var tracker := _moved(steps)
	tracker.settle_kill(kills, held, hold_s)
	_expect_row(tracker, chain, math, base, mult, score, label)


func _moved(steps: Array) -> TrickTracker:
	var tracker := _air()
	for step in steps:
		tracker.add_yaw_degrees(float(step))
	return tracker


func _pairs(left: float, right: float, count: int) -> Array:
	var steps: Array = []
	for _i in count:
		steps.append(left)
		steps.append(right)
	return steps


func _chain_of(steps: Array, settle: bool) -> String:
	var tracker := _moved(steps)
	if settle:
		tracker.settle_kill(1, false, 0.0)
	return tracker.chain_text()


func _has_switchback(steps: Array) -> bool:
	return _switchback_count(steps) > 0


func _switchback_count(steps: Array) -> int:
	var count := 0
	for label in _moved(steps).chain_ids():
		if label == TrickTracker.LABEL_SWITCHBACK:
			count += 1
	return count


func _air() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _expect_row(tracker: TrickTracker, chain: String, math: String, base: int, mult: int, score: int, label: String) -> void:
	_expect(tracker.chain_text() == chain, "%s chain (%s)" % [label, tracker.chain_text()])
	_expect(tracker.math_text() == math, "%s math (%s)" % [label, tracker.math_text()])
	_expect(tracker.base_sum() == base, "%s base (%d)" % [label, tracker.base_sum()])
	_expect(tracker.unique_mult() == mult, "%s multiplier" % label)
	_expect(tracker.likes() == score, "%s likes (%d)" % [label, tracker.likes()])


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
