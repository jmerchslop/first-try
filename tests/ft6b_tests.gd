extends SceneTree

## Headless checks for the dead-air drain.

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
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	await _test_not_airborne()
	await _test_grace()
	await _test_half_and_multiplier()
	await _test_new_trick_keeps_the_loss()
	await _test_shot_freezes()
	await _test_aim_bonus_is_not_drained()
	await _test_pause_and_landing()
	print("FT6B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(is_equal_approx(TrickTracker.DEAD_AIR_GRACE_S, 0.45), "FT6b grace stays 0.45s")
	_expect(is_equal_approx(TrickTracker.DRAIN_HALVE_S, 0.50), "FT6b base halves every 0.50s of drain")
	_expect(is_equal_approx(PlayerController.SWAP_ANIM_S, 0.30), "FT6b the Y-Y fire lock stays 0.30s")


func _test_not_airborne() -> void:
	await _ready_drop()
	var before := _player.idle_air_timer()
	_player.tick_swap(1.0)
	_expect(is_zero_approx(before) and is_zero_approx(_player.idle_air_timer()), "FT6b the idle clock does not run on the platform")
	_expect(not _player.drain_warning() and not _player.drain_active(), "FT6b the platform does not warn or drain")
	await process_frame
	_expect(not _hud.tape_visible() and not _hud.tape_pulse_active(), "FT6b the platform tape stays hidden")


func _test_grace() -> void:
	await _airborne()
	_player.tick_swap(0.44)
	_expect(not _player.drain_warning() and not _player.drain_active(), "FT6b 0.44s with no trick does not warn or drain")
	_expect(not _player.tape_visible(), "FT6b no trick keeps the tape hidden")
	_player.tick_swap(0.01)
	_expect(_player.drain_warning() and _player.drain_active(), "FT6b 0.45s idle warns and starts the drain")
	await process_frame
	_expect(not _hud.tape_visible() and not _hud.tape_pulse_active(), "FT6b a hidden tape is not forced on just to pulse")
	await _arm_switchback()
	_player.tick_swap(0.44)
	_expect(not _player.drain_warning(), "FT6b 0.44s after a trick does not warn")
	_expect(_player.displayed_base() == 350, "FT6b 0.44s does not drain the base")
	_player.tick_swap(0.01)
	_expect(_player.drain_warning() and _player.drain_active(), "FT6b 0.45s after a trick warns and starts the drain")
	_expect(_player.displayed_base() == 350, "FT6b the base is still whole at the instant drain starts")
	await process_frame
	await process_frame
	_expect(_hud.tape_visible() and _hud.tape_pulse_active(), "FT6b the visible tape pulses (visible=%s pulse=%s)" % [_hud.tape_visible(), _hud.tape_pulse_active()])
	var color := (_hud.get_node("TrickTape").get_child(0) as Label).get_theme_color("font_color")
	_expect(color.r > 0.97 and color.b < 0.90, "FT6b the pulse is red/orange")


func _test_half_and_multiplier() -> void:
	await _arm_line()
	_player.tick_swap(0.70)
	_expect(_player.displayed_base() == 460, "FT6b 0.25s of drain follows the smooth half curve (650 -> 460)")
	_expect(_player.displayed_unique() == 2, "FT6b the multiplier has not stepped down before 0.50s")
	await _arm_line()
	_player.tick_swap(0.95)
	_expect(_player.displayed_base() == 325, "FT6b 0.50s of drain cuts the base in half")
	_expect(_player.displayed_unique() == 1, "FT6b 0.50s of drain drops the multiplier by 1")
	await _arm_switchback()
	_player.tick_swap(0.45 + 2.0)
	_expect(_player.displayed_unique() == 1, "FT6b the multiplier does not fall below 1")
	_expect(_player.displayed_base() == 22, "FT6b a long drain keeps a rounded positive base")
	_player.tick_swap(8.0)
	_expect(_player.displayed_base() == 0, "FT6b the displayed base does not go below 0")


func _test_new_trick_keeps_the_loss() -> void:
	await _arm_line()
	_player.tick_swap(0.95)
	_expect(_player.displayed_base() == 325 and _player.displayed_unique() == 1, "FT6b the line is half base and one multiplier lower")
	_player.note_airborne_yaw_speed(90.0)
	_expect(is_zero_approx(_player.idle_air_timer()), "FT6b a trick input resets the idle clock")
	_expect(not _player.drain_active(), "FT6b a trick input stops the drain")
	_expect(_player.displayed_base() == 325, "FT6b stopping the drain does not restore lost points")
	await _arm_line()
	_player.tick_swap(0.95)
	_player.swap_pressed()
	_player.swap_pressed()
	_expect(_player.tape_chain_text() == "360 + SWITCHBACK + Y-Y", "FT6b the new Y-Y is stored in full")
	_expect(_player.displayed_base() == 575, "FT6b the new trick adds its full base on top of the drained base")
	_expect(_player.displayed_unique() == 2, "FT6b the new category is not removed by the old multiplier step")
	_player.tick_swap(0.95)
	_expect(_player.displayed_base() == 288, "FT6b a later idle period drains what is left, including the new trick's points")
	_expect(_player.displayed_unique() == 1, "FT6b the later period drops another multiplier step")


func _test_shot_freezes() -> void:
	await _arm_line()
	_player.tick_swap(0.95)
	_player.aim_pitch_degrees(70.0)
	_expect(_player.fire_sniper(), "FT6b the miss fires")
	_expect(_hud.likes() == 0, "FT6b a miss does not pay likes")
	_expect(_player.displayed_base() == 325, "FT6b the miss freezes the drained base")
	_player.tick_swap(1.0)
	_expect(_player.displayed_base() == 325 and _player.displayed_unique() == 1, "FT6b coasting after a miss does not keep draining")
	_expect(not _player.drain_warning(), "FT6b a shot stops the warning")
	for _i in 42:
		await physics_frame
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT6b the later killing shot fires")
	_expect(_hud.tape_math_text() == "925 x 2", "FT6b the kill pays the frozen drained base plus the full scope (%s)" % _hud.tape_math_text())
	_expect(_hud.likes() == 1850, "FT6b the kill uses the frozen drained values")
	_expect(is_equal_approx(_player.aim_settle_bonus(), 1.0), "FT6b a late kill's aim-settle bonus is still its own tier")
	await _arm_line()
	_player.tick_swap(0.95)
	_player.aim_pitch_degrees(70.0)
	_expect(_player.fire_sniper(), "FT6b the setup miss fires")
	_player.swap_pressed()
	_player.swap_pressed()
	_expect(_player.displayed_base() == 575, "FT6b a trick after the miss adds full points onto the frozen base")
	_player.tick_swap(0.95)
	_expect(_player.displayed_base() == 288, "FT6b another idle period after that trick drains further")


func _test_aim_bonus_is_not_drained() -> void:
	await _arm_switchback()
	_player.tick_swap(0.20)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT6b the clean-window shot fires")
	_expect(is_equal_approx(_player.aim_settle_bonus(), 2.0), "FT6b aim-settle stays 2.0x before the grace (bonus=%s math=%s likes=%d)" % [_player.aim_settle_bonus(), _hud.tape_math_text(), _hud.likes()])
	_expect(_hud.likes() == 3800 and _hud.tape_math_text() == "950 x 2 x 2.0", "FT6b likes before the grace are undrained times the aim bonus (%s / %d)" % [_hud.tape_math_text(), _hud.likes()])
	await _arm_switchback()
	_player.tick_swap(0.50)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT6b the draining 1.25x shot fires")
	_expect(is_equal_approx(_player.aim_settle_bonus(), 1.25), "FT6b the drain does not reduce the aim-settle bonus")
	_expect(_hud.tape_math_text() == "927 x 2 x 1.25", "FT6b the drained base is multiplied by the full 1.25x (%s)" % _hud.tape_math_text())
	_expect(_hud.likes() == 2318, "FT6b likes round the drained base times the full aim bonus once")


func _test_pause_and_landing() -> void:
	await _arm_switchback()
	_player.tick_swap(0.20)
	_player.get_tree().paused = true
	for _i in 20:
		await physics_frame
	_expect(is_equal_approx(_player.idle_air_timer(), 0.20), "FT6b paused time does not advance the idle clock")
	_player.get_tree().paused = false
	await _arm_switchback()
	_player.tick_swap(0.60)
	_expect(_player.drain_warning(), "FT6b the warning is on before the landing")
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await physics_frame
		guard += 1
	await process_frame
	_expect(_player.clip_status_text() == "CLIP OVER", "FT6b a dry landing is CLIP OVER")
	_expect(_hud.likes() == 0, "FT6b landing without a kill pays 0")
	_expect(not _hud.tape_visible(), "FT6b landing hides the tape")
	_expect(not _player.drain_warning() and not _hud.tape_pulse_active(), "FT6b landing stops the warning")


func _arm_switchback() -> void:
	await _airborne()
	_player.apply_yaw_degrees(200.0)
	_player.apply_yaw_degrees(-100.0)
	_expect(_player.had_aim_trick() and is_zero_approx(_player.idle_air_timer()), "FT6b a Switchback resets idle")
	_expect(_player.displayed_base() == 350 and _player.displayed_unique() == 1, "FT6b a fresh Switchback shows 350 x 1")


func _arm_line() -> void:
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_player.apply_yaw_degrees(-90.0)
	_expect(_player.tape_chain_text() == "360 + SWITCHBACK", "FT6b the line is 360 + SWITCHBACK")
	_expect(is_zero_approx(_player.idle_air_timer()), "FT6b the Switchback in the line resets idle")
	_expect(_player.displayed_base() == 650 and _player.displayed_unique() == 2, "FT6b the fresh line shows 650 x 2")


func _airborne() -> void:
	await _ready_drop()
	await _walk_off()
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "FT6b the clip is airborne")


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
