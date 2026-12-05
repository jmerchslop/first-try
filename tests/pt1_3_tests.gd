extends SceneTree

## A mid-air Esc tap puts PAUSE on the tape. A kill inside 0.35 s upgrades it to PAUSE SHOT.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _likes_040 := -1
var _likes_035 := -1
var _likes_080 := -1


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
	await _test_tap()
	await _test_windows()
	await _test_resets()
	await _test_ground_and_round()
	await _test_not_a_trick_input()
	_test_settings_text()
	print("PT1_3_LIKES t040=%d t035=%d t080=%d" % [_likes_040, _likes_035, _likes_080])
	print("PT1_3_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.PAUSE_BASE == 300, "PT1-3 PAUSE base is 300")
	_expect(TrickTracker.PAUSE_SHOT_BASE == 500, "PT1-3 PAUSE SHOT base stays 500")
	_expect(is_equal_approx(TrickTracker.PAUSE_SHOT_WINDOW_S, 0.35), "PT1-3 the window stays 0.35s")


func _test_tracker_rows() -> void:
	var once := _air()
	_expect(once.register_pause() and once.base_sum() == 300 and once.chain_text() == "PAUSE", "PT1-3 one PAUSE is base 300")
	_expect(not once.register_pause() and once.base_sum() == 300, "PT1-3 a second PAUSE in the same clip is refused")
	_expect(once.upgrade_pause_to_shot() and once.base_sum() == 500 and once.chain_text() == "PAUSE SHOT", "PT1-3 the upgrade turns PAUSE into PAUSE SHOT at 500")
	_expect(not once.register_pause(), "PT1-3 PAUSE cannot be added after PAUSE SHOT")
	var plain := _air()
	plain.register_pause()
	plain.settle_kill(1, false, 0.0)
	_expect(plain.math_text() == "900 x 2" and plain.likes() == 1800, "PT1-3 PAUSE + NO-SCOPE is 900 x 2 and 1800")
	var shot := _air()
	shot.register_pause()
	shot.upgrade_pause_to_shot()
	shot.settle_kill(1, false, 0.0)
	_expect(shot.math_text() == "1100 x 2" and shot.likes() == 2200, "PT1-3 PAUSE SHOT + NO-SCOPE is 1100 x 2 and 2200")
	var spun := _air()
	spun.add_yaw_degrees(360.0)
	spun.register_pause()
	spun.settle_kill(1, false, 0.0)
	_expect(spun.chain_text() == "360 + PAUSE + NO-SCOPE" and spun.unique_mult() == 3, "PT1-3 360 + PAUSE + NO-SCOPE is 3 categories")
	var ground := TrickTracker.new()
	_expect(not ground.register_pause(), "PT1-3 PAUSE does not register on the ground")
	var legacy := _air()
	legacy.register_pause_shot()
	legacy.register_pause_shot()
	_expect(legacy.base_sum() == 750, "PT1-3 two old pause shots are still 750")


func _test_tap() -> void:
	await _airborne()
	_press_pause()
	await process_frame
	_expect(_player.tape_chain_text() == "PAUSE" and _player.tape_visible() and _player.tape_math_text() == "300 x 1", "PT1-3 a mid-air tap puts PAUSE on the tape at 300 x 1")
	_expect(not _player.get_tree().paused and not _hud.settings_visible() and _hud.tap_flash_visible(), "PT1-3 the tap flashes and does not open SETTINGS")
	_player.tick_swap(0.10)
	_press_pause()
	_expect(_player.tape_chain_text() == "PAUSE" and _player.stored_base_sum() == 300 and not _player.pause_flash_active(), "PT1-3 the closing Esc adds nothing")
	for _i in 5:
		_player.tick_swap(0.20)
		_press_pause()
		_player.tick_swap(0.05)
		_press_pause()
	_expect(_player.tape_chain_text() == "PAUSE" and _player.stored_base_sum() == 300, "PT1-3 ten more taps still leave one PAUSE at base 300")


func _test_windows() -> void:
	await _airborne()
	_press_pause()
	_player.tick_swap(0.40)
	_kill_noscope()
	_likes_040 = _player.likes()
	_expect(_player.tape_chain_text() == "PAUSE + NO-SCOPE" and _likes_040 == 1800, "PT1-3 a kill 0.40s after the tap is PAUSE + NO-SCOPE at 1800")
	await _airborne()
	_press_pause()
	_player.tick_swap(0.35)
	_kill_noscope()
	_likes_035 = _player.likes()
	_expect(_player.tape_chain_text() == "PAUSE SHOT + NO-SCOPE" and _likes_035 == 2200, "PT1-3 a kill at 0.35s is PAUSE SHOT + NO-SCOPE at 2200")
	await _airborne()
	_press_pause()
	_player.tick_swap(0.36)
	_kill_noscope()
	_expect(_player.tape_chain_text() == "PAUSE + NO-SCOPE", "PT1-3 a kill at 0.36s stays PAUSE + NO-SCOPE")
	await _airborne()
	_press_pause()
	_player.tick_swap(0.80)
	_kill_noscope()
	_likes_080 = _player.likes()
	_expect(_player.tape_chain_text() == "PAUSE + NO-SCOPE" and _likes_080 > 0 and _likes_080 < 1800, "PT1-3 a tap 0.80s before the kill drains below 1800 (%d)" % _likes_080)
	await _airborne()
	_press_pause()
	_player.tick_swap(1.00)
	_press_pause()
	_player.tick_swap(0.10)
	_press_pause()
	_player.tick_swap(0.10)
	_press_pause()
	_player.tick_swap(0.20)
	_kill_noscope()
	_expect(_player.tape_chain_text() == "PAUSE SHOT + NO-SCOPE", "PT1-3 a fresh tap before the kill still upgrades to PAUSE SHOT")
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_press_pause()
	_player.tick_swap(0.05)
	_kill_noscope()
	_expect(_player.tape_chain_text() == "360 + PAUSE SHOT + NO-SCOPE" and _player.tape_math_text() == "1400 x 3", "PT1-3 360 then a pause shot is 1400 x 3")
	await _airborne()
	_press_pause()
	_player.aim_pitch_degrees(70.0)
	_player.fire_sniper()
	_expect(_player.tape_chain_text() == "PAUSE" and _player.likes() == 0, "PT1-3 a miss keeps PAUSE and pays no likes")


func _test_resets() -> void:
	await _airborne()
	_press_pause()
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await physics_frame
		guard += 1
	_expect(_player.tape_chain_text() == "" and not _player.pause_tap_armed(), "PT1-3 landing clears the chain and the armed tap")
	await _airborne()
	_press_pause()
	_expect(_player.tape_chain_text() == "PAUSE", "PT1-3 the next clip pays PAUSE again")
	_player.teleport_to_drop(2)
	_expect(_player.tape_chain_text() == "" and not _player.pause_tap_armed(), "PT1-3 a drop teleport clears PAUSE")
	await _until_grounded()
	await _airborne()
	_press_pause()
	_player.teleport_to_drop(_player.get_clip().active_drop)
	_expect(_player.tape_chain_text() == "" and not _player.pause_tap_armed(), "PT1-3 R clears PAUSE")
	await _until_grounded()


func _test_ground_and_round() -> void:
	await _ready_drop()
	var before := _player.tape_chain_text()
	_press_pause()
	_expect(_player.get_tree().paused and _hud.settings_visible() and _player.tape_chain_text() == before, "PT1-3 Esc on the pad opens SETTINGS and adds nothing")
	_press_pause()
	await _airborne()
	_press_pause()
	_player.tick_swap(0.40)
	_kill_noscope()
	var tape := _player.tape_chain_text()
	_press_pause()
	await process_frame
	_expect(_player.get_tree().paused and _hud.settings_visible() and _player.tape_chain_text() == tape, "PT1-3 Esc after ROUND OVER opens SETTINGS and the tape does not change")
	_press_pause()


func _test_not_a_trick_input() -> void:
	await _airborne()
	var before := _player.idle_air_timer()
	_press_pause()
	_player.tick_swap(0.10)
	_expect(_player.idle_air_timer() > before, "PT1-3 the idle clock keeps running across a tap")
	_player.tick_swap(0.20)
	_kill_noscope()
	_expect(is_equal_approx(_player.aim_settle_bonus(), 1.0), "PT1-3 a tap-only kill stays at a 1.0 aim bonus")
	await _airborne()
	_player.apply_yaw_degrees(200.0)
	_player.apply_yaw_degrees(-100.0)
	_player.tick_swap(0.95)
	_expect(_player.drain_active(), "PT1-3 the switchback is draining before the tap")
	_press_pause()
	_player.tick_swap(0.10)
	_expect(_player.drain_active() and _player.displayed_base() >= 300, "PT1-3 a draining switchback keeps draining after the tap")


func _test_settings_text() -> void:
	_expect(_tree_has_text(_hud, "Esc or Start is a menu tap") and _tree_has_text(_hud, "PAUSE trick"), "PT1-3 settings calls the tap a PAUSE trick")
	_expect(FirstTryHud.HINT.contains("ESC SETTINGS"), "PT1-3 the HINT still says ESC SETTINGS")


func _press_pause() -> void:
	var event := InputEventAction.new()
	event.action = "pause"
	event.pressed = true
	_hud._unhandled_input(event)


func _kill_noscope() -> void:
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_player.fire_sniper()


func _air() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _tree_has_text(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text.contains(text):
		return true
	for child in node.get_children():
		if _tree_has_text(child, text):
			return true
	return false


func _airborne() -> void:
	await _ready_drop()
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _ready_drop() -> void:
	Input.action_release("move_forward")
	if _player.get_tree().paused:
		_hud.set_paused(false)
	_player.teleport_to_drop(1)
	await _until_grounded()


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
