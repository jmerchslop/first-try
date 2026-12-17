extends SceneTree

## Headless checks for the pause-shot menu tap.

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
	_test_input_map()
	_test_tracker_rows()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	await _test_platform_pause()
	await _test_airborne_flash()
	await _test_window_and_kills()
	await _test_not_a_trick_input()
	await _test_plain_360()
	_test_settings_text()
	print("FT7B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.PAUSE_SHOT_BASE == 500, "FT7b pause shot base is 500")
	_expect(TrickTracker.LABEL_PAUSE_SHOT == "PAUSE SHOT", "FT7b the label is PAUSE SHOT")
	_expect(is_equal_approx(TrickTracker.PAUSE_SHOT_WINDOW_S, 0.35), "FT7b the window is 0.35s")
	_expect(is_equal_approx(PlayerController.PAUSE_TAP_FLASH_S, 0.15), "FT7b the flash lasts 0.15s")
	_expect(TrickTracker.INSPECT_BASE == 300, "FT7b inspect base stays 300")


func _test_input_map() -> void:
	var actions_before := PackedStringArray([
		"ads", "drop_1", "drop_2", "drop_3", "drop_4", "fire", "inspect_weapon",
		"jump", "move_back", "move_forward", "move_left", "move_right", "pause",
		"reset_drop", "swap_weapon",
	])
	var custom: PackedStringArray = PackedStringArray()
	var has_esc := false
	var has_start := false
	for action in InputMap.get_actions():
		var name := String(action)
		if not name.begins_with("ui_"):
			custom.append(name)
		if name != "pause":
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
				has_esc = true
			if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_START:
				has_start = true
	custom.sort()
	actions_before.sort()
	_expect(custom == actions_before, "FT7b no new input action was added")
	_expect(has_esc, "FT7b pause is still Esc")
	_expect(has_start, "FT7b pause also has joypad Start")


func _test_tracker_rows() -> void:
	var once := _air()
	once.register_pause_shot()
	once.register_pause_shot()
	_expect(once.base_sum() == 750, "FT7b two pause shots are 500 + 250")
	once.register_pause_shot()
	_expect(once.base_sum() == 875, "FT7b three pause shots are 500 + 250 + 125")
	var spin := _air()
	spin.add_yaw_degrees(360.0)
	spin.register_pause_shot()
	_expect(spin.unique_mult() == 2, "FT7b 360 + PAUSE SHOT is 2x before the scope")
	spin.settle_kill(1, false, 0.0)
	_expect(spin.unique_mult() == 3 and spin.chain_text() == "360 + PAUSE SHOT + NO-SCOPE", "FT7b a no-scope on that line is 3x")
	var inspect := _air()
	inspect.register_inspect()
	inspect.register_pause_shot()
	inspect.settle_kill(1, false, 0.0)
	_expect(inspect.unique_mult() == 3 and inspect.chain_text() == "INSPECT + PAUSE SHOT + NO-SCOPE", "FT7b INSPECT + PAUSE SHOT + NO-SCOPE is 3x")
	var full := _air()
	full.add_yaw_degrees(360.0)
	full.add_yaw_degrees(-90.0)
	full.register_yy()
	full.register_inspect()
	full.register_pause_shot()
	full.settle_kill(1, false, 0.0)
	_expect(full.unique_mult() == 6, "FT7b all six categories are 6x (%s / %d)" % [full.chain_text(), full.unique_mult()])
	var plain := _air()
	plain.register_pause_shot()
	plain.settle_kill(1, false, 0.0)
	_expect(plain.math_text() == "1100 x 2" and plain.likes() == 2200, "FT7b PAUSE SHOT + NO-SCOPE at 1.0x is 2200")


func _test_platform_pause() -> void:
	await _ready_drop()
	_press_pause()
	_expect(_player.get_tree().paused and _hud.settings_visible(), "FT7b Esc on the platform opens SETTINGS")
	_expect(_player.tape_chain_text() == "", "FT7b a platform pause adds nothing")
	_expect(not _player.fire_sniper(), "FT7b fire_sniper returns false while SETTINGS is open")
	_press_pause()
	_expect(not _player.get_tree().paused and not _hud.settings_visible(), "FT7b Esc closes SETTINGS")


func _test_airborne_flash() -> void:
	await _airborne()
	_press_pause()
	await process_frame
	_expect(not _player.get_tree().paused, "FT7b a mid-air tap does not pause the tree")
	_expect(not _hud.settings_visible() and _hud.tap_flash_visible(), "FT7b a mid-air tap shows the style flash, not SETTINGS")
	_expect(not _player.tape_chain_text().contains("PAUSE SHOT"), "FT7b the tap alone does not add PAUSE SHOT")
	_player.tick_swap(0.10)
	_press_pause()
	await process_frame
	_expect(not _player.pause_flash_active() and not _hud.settings_visible() and not _player.get_tree().paused, "FT7b a second Esc during the flash closes it and does not open SETTINGS")
	_player.tick_swap(0.30)
	_kill_noscope()
	_expect(not _player.tape_chain_text().contains("PAUSE SHOT"), "FT7b closing the flash does not rearm the tap")
	_press_pause()
	await process_frame
	_expect(_player.get_tree().paused and _hud.settings_visible(), "FT7b Esc after ROUND OVER still opens SETTINGS")
	_press_pause()


func _test_window_and_kills() -> void:
	await _airborne()
	_press_pause()
	_player.tick_swap(0.35)
	_kill_noscope()
	_expect(_player.tape_chain_text() == "PAUSE SHOT + NO-SCOPE", "FT7b a kill at 0.35s adds PAUSE SHOT")
	_expect(_hud.tape_math_text() == "1100 x 2" and _hud.likes() == 2200, "FT7b that kill is 1100 x 2 = 2200 (%s / %d)" % [_hud.tape_math_text(), _hud.likes()])
	await _airborne()
	_press_pause()
	_player.tick_swap(0.36)
	_kill_noscope()
	_expect(_player.tape_chain_text() == "PAUSE + NO-SCOPE", "FT7b a kill at 0.36s does not add PAUSE SHOT")
	await _airborne()
	_press_pause()
	_player.aim_pitch_degrees(70.0)
	_expect(_player.fire_sniper(), "FT7b the miss fires")
	_expect(_hud.likes() == 0 and not _player.tape_chain_text().contains("PAUSE SHOT"), "FT7b a miss does not add PAUSE SHOT")
	await _ready_drop()
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT7b the grounded kill fires")
	_expect(_player.tape_chain_text() == "NO-SCOPE", "FT7b a grounded kill does not add PAUSE SHOT")
	await _airborne()
	_press_pause()
	_player.tick_swap(0.20)
	_press_pause()
	_player.tick_swap(0.10)
	_kill_noscope()
	_expect(_player.tape_chain_text() == "PAUSE SHOT + NO-SCOPE" and _hud.likes() == 2200, "FT7b two taps pay one PAUSE SHOT from the latest tap")
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_press_pause()
	_player.tick_swap(0.05)
	_kill_noscope()
	_expect(_player.tape_chain_text() == "360 + PAUSE SHOT + NO-SCOPE" and _hud.tape_math_text() == "1400 x 3", "FT7b 360 then a pause shot is 3x with the scope")
	await _airborne()
	_press_pause()
	_player.teleport_to_drop(2)
	_expect(not _player.pause_tap_armed() and not _player.pause_flash_active(), "FT7b a drop teleport clears the armed tap")
	await _until_grounded()
	await _airborne()
	_press_pause()
	_player.teleport_to_drop(_player.get_clip().active_drop)
	_expect(not _player.pause_tap_armed() and not _player.pause_flash_active(), "FT7b R clears the armed tap")
	await _until_grounded()
	await _airborne()
	_press_pause()
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await physics_frame
		guard += 1
	_expect(not _player.pause_tap_armed() and not _player.pause_flash_active(), "FT7b landing clears the armed tap and the flash")


func _test_not_a_trick_input() -> void:
	await _airborne()
	_player.apply_yaw_degrees(200.0)
	_player.apply_yaw_degrees(-100.0)
	_player.tick_swap(0.20)
	var before := _player.idle_air_timer()
	_press_pause()
	_player.tick_swap(0.10)
	_expect(not _player.get_tree().paused, "FT7b the tree stays unpaused across the flash")
	_expect(is_equal_approx(_player.idle_air_timer(), before + 0.10), "FT7b the idle clock advances across the flash")
	await _airborne()
	_player.apply_yaw_degrees(200.0)
	_player.apply_yaw_degrees(-100.0)
	_player.tick_swap(0.95)
	_expect(_player.displayed_base() == 175 and _player.drain_active(), "FT7b the switchback is draining before the tap")
	var idle_before := _player.idle_air_timer()
	_press_pause()
	_player.tick_swap(0.10)
	_expect(_player.drain_active() and _player.displayed_base() < 175 + TrickTracker.PAUSE_BASE, "FT7b the tap does not stop or reset the drain")
	_expect(_player.idle_air_timer() > idle_before, "FT7b the tap does not reset the idle clock")
	await _airborne()
	_press_pause()
	_player.tick_swap(0.30)
	_kill_noscope()
	_expect(is_equal_approx(_player.aim_settle_bonus(), 1.0), "FT7b a pause tap does not start the aim-settle timer")
	_expect(_hud.tape_math_text() == "1100 x 2" and _hud.likes() == 2200, "FT7b a pause-only kill stays at 1.0x aim-settle")


func _test_plain_360() -> void:
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_kill_noscope()
	_expect(_player.tape_chain_text() == "360 + NO-SCOPE" and _hud.tape_math_text() == "900 x 2" and _hud.likes() == 1800, "FT7b a 360 no-scope without a tap is still 1800")


func _test_settings_text() -> void:
	_expect(FirstTryHud.HINT.contains("ESC SETTINGS") and not FirstTryHud.HINT.contains("menu tap"), "FT7b the ready hint still says ESC SETTINGS")
	_expect(_tree_has_text(_hud, "Esc settings") and _tree_has_text(_hud, "F inspect"), "FT7b settings still lists Esc settings and F inspect")
	_expect(_tree_has_text(_hud, "Esc or Start is a menu tap"), "FT7b settings mentions the mid-air menu tap")


func _press_pause() -> void:
	var event := InputEventAction.new()
	event.action = "pause"
	event.pressed = true
	_hud._unhandled_input(event)


func _kill_noscope() -> void:
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT7b the no-scope kill fires")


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
	await _walk_off()
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "FT7b the clip is airborne")


func _ready_drop() -> void:
	Input.action_release("move_forward")
	if _player.get_tree().paused:
		_hud.set_paused(false)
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
