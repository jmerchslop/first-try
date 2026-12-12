extends SceneTree

## Steady flips is off by default. On, the flip is a 12 degree nod.

const TEST_PATH := "user://ft16b_test_settings.cfg"

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _real_path := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_isolate_settings()
	_test_default()
	_test_save_load()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	_test_ui()
	await _test_default_motion()
	await _test_steady_motion()
	await _test_switch_back()
	await _test_mid_flip()
	await _test_clamp()
	await _test_scoring(false)
	await _test_scoring(true)
	_finish_settings()
	print("FT16B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_default() -> void:
	var fresh := FirstTrySettings.new()
	_expect(not fresh.steady_flips, "FT16B a fresh settings object starts with steady flips off")
	_expect(not FirstTrySettings.live.steady_flips, "FT16B the live setting starts off")
	var bare := ConfigFile.new()
	bare.set_value("settings", "mouse_sensitivity", FirstTrySettings.DEFAULT_SENS)
	bare.set_value("settings", "ads_sensitivity_multiplier", FirstTrySettings.DEFAULT_ADS)
	bare.set_value("settings", "fov", FirstTrySettings.DEFAULT_FOV)
	bare.save(TEST_PATH)
	var loaded := FirstTrySettings.new()
	loaded.save_path = TEST_PATH
	loaded.steady_flips = true
	loaded.load_settings()
	_expect(not loaded.steady_flips, "FT16B a settings file with no steady_flips key loads as off")
	FirstTrySettings.live.set_steady_flips(true)
	FirstTrySettings.live.restore_defaults()
	var again := FirstTrySettings.new()
	again.save_path = TEST_PATH
	again.load_settings()
	_expect(not again.steady_flips and not FirstTrySettings.live.steady_flips, "FT16B restore_defaults turns steady flips off and saves that")


func _test_save_load() -> void:
	FirstTrySettings.live.set_steady_flips(true)
	var loaded := FirstTrySettings.new()
	loaded.save_path = TEST_PATH
	loaded.load_settings()
	_expect(loaded.steady_flips, "FT16B set_steady_flips(true) loads back as on")
	FirstTrySettings.live.set_steady_flips(false)


func _test_ui() -> void:
	var boxes: Array[CheckButton] = []
	_collect_checks(_hud, boxes)
	_expect(boxes.size() == 1 and boxes[0].text.contains("Steady flips") and not boxes[0].button_pressed, "FT16B the settings panel has one unticked Steady flips checkbox")
	var box := boxes[0]
	box.button_pressed = true
	_expect(FirstTrySettings.live.steady_flips, "FT16B ticking the checkbox turns the setting on")
	box.button_pressed = false
	_expect(not FirstTrySettings.live.steady_flips, "FT16B unticking the checkbox turns the setting off")
	FirstTrySettings.live.set_steady_flips(true)
	_hud.set_paused(true)
	_expect(box.button_pressed, "FT16B opening settings shows the saved tick")
	FirstTrySettings.live.restore_defaults()
	_hud.set_paused(false)
	_hud.set_paused(true)
	_expect(not box.button_pressed, "FT16B restore_defaults shows the checkbox unticked the next time settings opens")
	_hud.set_paused(false)
	var column := box.get_parent() as Control
	var height := column.get_combined_minimum_size().y + 52.0
	_expect(height <= 720.0, "FT16B the settings panel fits a 720 px window (%.0f)" % height)


func _test_default_motion() -> void:
	FirstTrySettings.live.set_steady_flips(false)
	var front := await _sample_flip(true)
	var back := await _sample_flip(false)
	_expect(_matches_roll(front, -1.0) and _matches_roll(back, 1.0), "FT16B with the setting off the flip offsets match today's roll")
	_expect(_extreme(front) < -330.0 and _extreme(back, true) > 330.0, "FT16B the default frontflip goes past -330 and the backflip past 330")
	_expect(front["tape"] == "FRONTFLIP" and back["tape"] == "BACKFLIP", "FT16B the default tapes read FRONTFLIP and BACKFLIP")
	_expect(front["locked"] and back["locked"] and _tail_ok(front) and _tail_ok(back), "FT16B the default fire lock covers the flip and the recovery")


func _test_steady_motion() -> void:
	FirstTrySettings.live.set_steady_flips(true)
	var front := await _sample_flip(true)
	var back := await _sample_flip(false)
	_expect(_matches_nod(front, -1.0) and _matches_nod(back, 1.0), "FT16B a steady flip follows the 12 degree nod")
	var low := _extreme(front)
	var high := _extreme(back, true)
	_expect(low <= -11.0 and low >= -12.01 and _extreme(front, true) <= 0.01, "FT16B the steady frontflip nods down about 12 degrees and never up")
	_expect(high >= 11.0 and high <= 12.01, "FT16B the steady backflip nods up about 12 degrees")
	_expect(is_zero_approx(front["end"]) and is_zero_approx(back["end"]), "FT16B the nod is back to zero when the flip ends")
	_expect(front["tape"] == "FRONTFLIP" and back["tape"] == "BACKFLIP", "FT16B the steady tapes still read FRONTFLIP and BACKFLIP")
	_expect(front["locked"] and back["locked"] and _tail_ok(front) and _tail_ok(back), "FT16B the steady fire lock matches the full roll")
	FirstTrySettings.live.set_steady_flips(false)


func _test_switch_back() -> void:
	FirstTrySettings.live.set_steady_flips(true)
	FirstTrySettings.live.set_steady_flips(false)
	var front := await _sample_flip(true)
	_expect(_extreme(front) < -330.0, "FT16B turning the setting off brings the full roll back")


func _test_mid_flip() -> void:
	FirstTrySettings.live.set_steady_flips(false)
	await _airborne(4)
	_player.flip_pressed(true)
	for _i in 6:
		await physics_frame
		await process_frame
	FirstTrySettings.live.set_steady_flips(true)
	var lowest := _player.flip_offset_degrees()
	var guard := 0
	while _player.is_flipping() and guard < 80:
		await physics_frame
		await process_frame
		guard += 1
		if _player.is_flipping():
			lowest = minf(lowest, _player.flip_offset_degrees())
	_expect(lowest < -330.0, "FT16B turning the setting on mid-flip does not change the flip already running")
	FirstTrySettings.live.set_steady_flips(false)


func _test_clamp() -> void:
	FirstTrySettings.live.set_steady_flips(true)
	await _airborne(4)
	_player.aim_pitch_degrees(89.0)
	_player.flip_pressed(false)
	var over := false
	var guard := 0
	var pivot := _player.get_node("CameraPivot") as Node3D
	while _player.is_flipping() and guard < 80:
		await physics_frame
		await process_frame
		guard += 1
		if rad_to_deg(pivot.rotation.x) > 89.05:
			over = true
	_expect(not over, "FT16B a steady backflip at the top of the look stays within 89 degrees")
	await _airborne(4)
	_player.aim_pitch_degrees(-89.0)
	_player.flip_pressed(true)
	var under := false
	guard = 0
	while _player.is_flipping() and guard < 80:
		await physics_frame
		await process_frame
		guard += 1
		if rad_to_deg(pivot.rotation.x) < -89.05:
			under = true
	_expect(not under, "FT16B a steady frontflip at the bottom of the look stays within -89 degrees")
	FirstTrySettings.live.set_steady_flips(false)


func _test_scoring(steady: bool) -> void:
	FirstTrySettings.live.set_steady_flips(steady)
	await _airborne(4)
	_player.flip_pressed(true)
	var guard := 0
	while (_player.is_flipping() or _player.flip_fire_locked()) and guard < 80:
		await physics_frame
		await process_frame
		guard += 1
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	var fired := _player.fire_sniper()
	var mode := "steady" if steady else "default"
	_expect(fired and _player.tape_chain_text() == "FRONTFLIP + NO-SCOPE" and _player.tape_math_text().begins_with("1400 x 2"), "FT16B a %s FRONTFLIP no-scope is still 1400 x 2 (%s)" % [mode, _player.tape_math_text()])
	FirstTrySettings.live.set_steady_flips(false)


func _sample_flip(front: bool) -> Dictionary:
	await _airborne(4)
	_player.flip_pressed(front)
	var frames: Array[float] = []
	var locked := true
	frames.append(_player.flip_offset_degrees())
	if not _player.flip_fire_locked():
		locked = false
	var guard := 0
	while _player.is_flipping() and guard < 80:
		await physics_frame
		guard += 1
		if not _player.is_flipping():
			break
		frames.append(_player.flip_offset_degrees())
		if not _player.flip_fire_locked():
			locked = false
	var tail := 0
	while _player.flip_fire_locked() and tail < 40:
		tail += 1
		await physics_frame
	return {
		"frames": frames,
		"locked": locked,
		"tail": tail,
		"tape": _player.tape_chain_text(),
		"end": _player.flip_offset_degrees(),
	}


func _matches_roll(sample: Dictionary, sign: float) -> bool:
	var frames: Array = sample["frames"]
	if frames.size() < 35 or frames.size() > 38:
		return false
	for k in frames.size():
		var expected := sign * 360.0 * _smooth(float(k) / 36.0)
		if absf(float(frames[k]) - expected) > 0.05:
			print("ROLL k=", k, " got=", frames[k], " exp=", expected)
			return false
	return true


func _matches_nod(sample: Dictionary, sign: float) -> bool:
	var frames: Array = sample["frames"]
	if frames.size() < 35 or frames.size() > 38:
		return false
	for k in frames.size():
		var expected := sign * 12.0 * sin(PI * float(k) / 36.0)
		if absf(float(frames[k]) - expected) > 0.05:
			return false
	return true


func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _extreme(sample: Dictionary, highest := false) -> float:
	var frames: Array = sample["frames"]
	var value := float(frames[0])
	for entry in frames:
		var sample_value := float(entry)
		value = maxf(value, sample_value) if highest else minf(value, sample_value)
	return value


func _tail_ok(sample: Dictionary) -> bool:
	return int(sample["tail"]) >= 14 and int(sample["tail"]) <= 16


func _isolate_settings() -> void:
	var settings := FirstTrySettings.live
	_real_path = settings.save_path
	settings.save_path = TEST_PATH
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _finish_settings() -> void:
	var settings := FirstTrySettings.live
	settings.steady_flips = false
	settings.save_path = _real_path


func _airborne(index: int) -> void:
	_release_move()
	_player.teleport_to_drop(index)
	for _i in 40:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			break
		await physics_frame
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


func _collect_checks(node: Node, found: Array[CheckButton]) -> void:
	if node is CheckButton:
		found.append(node)
	for child in node.get_children():
		_collect_checks(child, found)


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
