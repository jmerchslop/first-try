extends SceneTree

## Headless checks for the post-spin aim-settle bonus.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_tiers_and_rounding()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	await _test_no_trick()
	await _test_boundaries()
	await _test_still_turning()
	await _test_yaw_speed()
	await _test_yy_and_switchback()
	await _test_ads_and_pause()
	await _test_miss_keeps_the_clock()
	print("FT6A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_tiers_and_rounding() -> void:
	_expect(is_equal_approx(TrickTracker.AIM_YAW_DPS, 90.0), "FT6a yaw speed threshold is 90 degrees per second")
	_expect(is_equal_approx(TrickTracker.AIM_TIER_INSTANT_S, 0.05), "FT6a instant tier ends at 0.05s")
	_expect(is_equal_approx(TrickTracker.AIM_TIER_CLEAN_S, 0.20), "FT6a clean tier ends at 0.20s")
	_expect(is_equal_approx(TrickTracker.AIM_TIER_HOLD_S, 0.50), "FT6a partial tier ends at 0.50s")
	_expect(TrickTracker.AIM_CALLOUT_INSTANT == "NO HESITATION! 3.0x", "FT6a 3.0x callout is NO HESITATION")
	_expect(TrickTracker.AIM_CALLOUT_CLEAN == "CLEAN! 2.0x", "FT6a 2.0x callout is CLEAN")
	_expect(is_equal_approx(TrickTracker.aim_settle_multiplier(true, true, 0.0), 3.0), "FT6a t_settle 0 is 3.0x")
	_expect(is_equal_approx(TrickTracker.aim_settle_multiplier(true, true, 0.05), 3.0), "FT6a t_settle 0.05 is 3.0x")
	_expect(is_equal_approx(TrickTracker.aim_settle_multiplier(true, true, 0.06), 2.0), "FT6a t_settle 0.06 is 2.0x")
	_expect(is_equal_approx(TrickTracker.aim_settle_multiplier(true, true, 0.20), 2.0), "FT6a t_settle 0.20 is 2.0x")
	_expect(is_equal_approx(TrickTracker.aim_settle_multiplier(true, true, 0.21), 1.25), "FT6a t_settle 0.21 is 1.25x")
	_expect(is_equal_approx(TrickTracker.aim_settle_multiplier(true, true, 0.50), 1.25), "FT6a t_settle 0.50 is 1.25x")
	_expect(is_equal_approx(TrickTracker.aim_settle_multiplier(true, true, 0.51), 1.0), "FT6a t_settle 0.51 is 1.0x")
	_expect(is_equal_approx(TrickTracker.aim_settle_multiplier(false, true, 0.0), 1.0), "FT6a no trick input is 1.0x")
	_expect(is_equal_approx(TrickTracker.aim_settle_multiplier(true, false, 0.0), 1.0), "FT6a a grounded kill is 1.0x")
	var settled := TrickTracker.new()
	settled.set_airborne(true)
	settled.settle_kill(1, false, 0.0)
	_expect(settled.chain_text() == "NO-SCOPE" and settled.likes() == 600, "FT6a settle_kill still settles the killing shot")
	_expect(is_equal_approx(settled.aim_settle_bonus(), 1.0), "FT6a settle_kill without a committed bonus pays 1.0x")
	var rounded := _air_tracker()
	rounded.add_yaw_degrees(200.0)
	rounded.add_yaw_degrees(-200.0)
	rounded.add_yaw_degrees(-160.0)
	rounded.commit_aim_settle(TrickTracker.AIM_BONUS_HOLD)
	rounded.settle_kill(1, false, 0.0)
	_expect(rounded.likes() == 4688, "FT6a likes round once at the end (4687.5 -> 4688, not 4689)")
	_expect(rounded.math_text() == "1250 x 3 x 1.25", "FT6a 1.25x is written 1.25")
	_expect(rounded.aim_settle_callout() == "", "FT6a 1.25x has no callout")


func _test_no_trick() -> void:
	await _ready_drop()
	_player.note_airborne_yaw_speed(400.0)
	_expect(not _player.had_aim_trick(), "FT6a ground yaw speed is not a trick input")
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT6a grounded no-scope fires")
	_expect(_hud.likes() == 600, "FT6a a grounded kill pays 600")
	_expect(_hud.tape_math_text() == "600 x 1", "FT6a 1.0x does not add x 1.0")
	_expect(_player.aim_settle_callout() == "", "FT6a a grounded kill has no callout")
	await _airborne()
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT6a a fast airborne shot with no trick fires")
	_expect(not _player.had_aim_trick(), "FT6a leaving the platform is not a trick input")
	_expect(_hud.likes() == 600, "FT6a no trick input stays 1.0x")
	_expect(_hud.tape_math_text() == "600 x 1", "FT6a no trick math has no bonus")
	_expect(_player.aim_settle_callout() == "", "FT6a no trick has no callout")


func _test_boundaries() -> void:
	await _expect_switchback_bonus(0.05, 3.0, 5700, "950 x 2 x 3.0", "NO HESITATION! 3.0x", "0.05s")
	await _expect_switchback_bonus(0.06, 2.0, 3800, "950 x 2 x 2.0", "CLEAN! 2.0x", "0.06s")
	await _expect_switchback_bonus(0.20, 2.0, 3800, "950 x 2 x 2.0", "CLEAN! 2.0x", "0.20s")
	await _expect_switchback_bonus(0.21, 1.25, 2375, "950 x 2 x 1.25", "", "0.21s")
	await _expect_switchback_bonus(0.50, 1.25, 2375, "950 x 2 x 1.25", "", "0.50s")
	await _expect_switchback_bonus(0.51, 1.0, 1900, "950 x 2", "", "0.51s")


func _test_still_turning() -> void:
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_expect(not _player.had_aim_trick(), "FT6a a scripted 360 is not yet a yaw-speed trick")
	_player.rotation.y = wrapf(_player.rotation.y + deg_to_rad(20.0), -PI, PI)
	await physics_frame
	_expect(_player.had_aim_trick(), "FT6a turning at 90 degrees per second or more is a trick input")
	_expect(is_zero_approx(_player.aim_settle_seconds()), "FT6a still turning keeps the settle clock at 0")
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT6a a shot while still turning fires")
	_expect(_hud.tape_chain_text() == "360 + NO-SCOPE", "FT6a still-turning chain keeps the 360")
	_expect(_hud.tape_math_text() == "900 x 2 x 3.0", "FT6a still turning pays 3.0x")
	_expect(_hud.likes() == 5400, "FT6a still turning triples the 360 no-scope likes")
	_expect(_player.aim_settle_callout() == "NO HESITATION! 3.0x", "FT6a still turning shows NO HESITATION")
	_expect(_hud.banner_text().contains("NO HESITATION! 3.0x"), "FT6a the banner shows the 3.0x callout")


func _test_yaw_speed() -> void:
	await _arm_switchback()
	_player.tick_swap(0.30)
	_expect(is_equal_approx(_player.aim_settle_seconds(), 0.30), "FT6a the clock runs after the trick")
	_player.note_airborne_yaw_speed(89.9)
	_expect(is_equal_approx(_player.aim_settle_seconds(), 0.30), "FT6a yaw under 90 degrees per second does not reset the clock")
	_player.note_airborne_yaw_speed(90.0)
	_expect(is_zero_approx(_player.aim_settle_seconds()), "FT6a yaw at 90 degrees per second keeps the clock at 0")
	_player.tick_swap(0.12)
	_expect(is_zero_approx(_player.aim_settle_seconds()), "FT6a more fast yaw still keeps the clock at 0")
	_player.note_airborne_yaw_speed(0.0)
	_expect(is_zero_approx(_player.aim_settle_seconds()), "FT6a stopping the turn starts the clock at 0")
	_player.tick_swap(0.06)
	_expect(is_equal_approx(_player.aim_settle_seconds(), 0.06), "FT6a time after the turn stops is t_settle")


func _test_yy_and_switchback() -> void:
	await _arm_switchback()
	_player.tick_swap(0.40)
	_player.swap_pressed()
	_expect(is_equal_approx(_player.aim_settle_seconds(), 0.40), "FT6a a single Q tap does not reset the clock")
	_player.tick_swap(0.10)
	_player.swap_pressed()
	_expect(_player.tape_chain_text().contains("Y-Y"), "FT6a the second tap scores a Y-Y")
	_expect(is_zero_approx(_player.aim_settle_seconds()), "FT6a a scored Y-Y resets the clock")
	_player.tick_swap(0.40)
	_player.apply_yaw_degrees(-100.0)
	_player.apply_yaw_degrees(120.0)
	_expect(is_zero_approx(_player.aim_settle_seconds()), "FT6a a Switchback resets the clock")


func _test_ads_and_pause() -> void:
	await _arm_switchback()
	_player.tick_swap(0.22)
	_player.set_ads_held(true)
	_expect(is_equal_approx(_player.aim_settle_seconds(), 0.22), "FT6a ADS does not reset the clock")
	_player.tick_swap(0.05)
	_expect(is_equal_approx(_player.aim_settle_seconds(), 0.27), "FT6a ADS does not freeze the clock")
	_player.set_ads_held(false)
	_player.get_tree().paused = true
	var frozen := _player.aim_settle_seconds()
	for _i in 20:
		await physics_frame
	_expect(is_equal_approx(_player.aim_settle_seconds(), frozen), "FT6a paused time does not advance the clock")
	_player.get_tree().paused = false


func _test_miss_keeps_the_clock() -> void:
	await _arm_switchback()
	_player.tick_swap(0.10)
	_player.aim_pitch_degrees(70.0)
	_expect(_player.fire_sniper(), "FT6a the miss fires")
	_expect(_hud.likes() == 0, "FT6a a miss does not pay the bonus")
	_expect(_player.aim_settle_callout() == "", "FT6a a miss does not show a callout")
	_expect(is_equal_approx(_player.aim_settle_seconds(), 0.10), "FT6a a miss does not reset the clock")
	for _i in 42:
		await physics_frame
	_expect(_player.aim_settle_seconds() > 0.75, "FT6a the killing shot still counts time from the trick, not the miss")
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT6a the later killing shot fires")
	_expect(_hud.tape_math_text() == "950 x 2", "FT6a a late kill after a miss has no bonus")
	_expect(_hud.likes() == 1900, "FT6a a late kill after a miss pays the unbonused likes")
	_expect(_player.aim_settle_callout() == "", "FT6a a 1.0x kill has no callout")


func _expect_switchback_bonus(gap: float, bonus: float, score: int, math: String, callout: String, label: String) -> void:
	await _arm_switchback()
	_player.tick_swap(gap)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT6a %s shot fires" % label)
	_expect(is_equal_approx(_player.aim_settle_bonus(), bonus), "FT6a %s bonus is %s" % [label, bonus])
	_expect(_hud.tape_math_text() == math, "FT6a %s math (%s)" % [label, _hud.tape_math_text()])
	_expect(_hud.likes() == score, "FT6a %s likes (%d)" % [label, _hud.likes()])
	_expect(_player.aim_settle_callout() == callout, "FT6a %s callout (%s)" % [label, _player.aim_settle_callout()])


func _arm_switchback() -> void:
	await _airborne()
	_player.apply_yaw_degrees(200.0)
	_player.apply_yaw_degrees(-100.0)
	_expect(_player.had_aim_trick(), "FT6a a Switchback counts as a trick input")
	_expect(is_zero_approx(_player.aim_settle_seconds()), "FT6a a Switchback starts t_settle at 0")


func _air_tracker() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _airborne() -> void:
	await _ready_drop()
	await _walk_off()
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "FT6a the clip is airborne")


func _ready_drop() -> void:
	Input.action_release("move_forward")
	_player.get_tree().paused = false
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
