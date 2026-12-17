extends SceneTree

## Headless checks for the inspect trick.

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
	await _test_ground_and_blocks()
	await _test_airborne_chain()
	await _test_fire_ads_and_swap()
	await _test_drain_and_aim()
	await _test_plain_360()
	_test_hud_text()
	print("FT7A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.INSPECT_BASE == 300, "FT7a INSPECT base is 300")
	_expect(TrickTracker.LABEL_INSPECT == "INSPECT", "FT7a the label is INSPECT")
	_expect(is_equal_approx(PlayerController.INSPECT_ANIM_S, 0.60), "FT7a the inspect lasts 0.60s")
	_expect(is_equal_approx(PlayerController.INSPECT_FIRE_LOCK_S, 0.25), "FT7a the fire lock is 0.25s")
	_expect(is_equal_approx(PlayerController.SWAP_ANIM_S, 0.30), "FT7a the Y-Y fire lock stays 0.30s")


func _test_input_map() -> void:
	_expect(InputMap.has_action("inspect_weapon"), "FT7a inspect_weapon exists")
	var bound := false
	for event in InputMap.action_get_events("inspect_weapon"):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_F:
			bound = true
	_expect(bound, "FT7a inspect_weapon is physical F")
	var owners := 0
	var custom: PackedStringArray = PackedStringArray()
	for action in InputMap.get_actions():
		var name := String(action)
		if not name.begins_with("ui_"):
			custom.append(name)
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_F:
				owners += 1
	custom.sort()
	var expected := PackedStringArray([
		"ads", "drop_1", "drop_2", "drop_3", "drop_4", "fire", "inspect_weapon",
		"jump", "move_back", "move_forward", "move_left", "move_right", "pause",
		"reset_drop", "swap_weapon",
	])
	expected.sort()
	_expect(owners == 1, "FT7a F is not bound to any other action")
	_expect(custom == expected, "FT7a inspect_weapon is the only new action (%s)" % " ".join(custom))


func _test_tracker_rows() -> void:
	var live := _air()
	live.register_inspect()
	_expect(live.chain_text() == "INSPECT" and live.base_sum() == 300 and live.unique_mult() == 1, "FT7a a tracker inspect is 300 at 1x")
	var pair := _air()
	pair.add_yaw_degrees(360.0)
	pair.register_inspect()
	_expect(pair.unique_mult() == 2, "FT7a 360 + INSPECT is 2x")
	pair.register_yy()
	_expect(pair.unique_mult() == 3 and pair.chain_text() == "360 + INSPECT + Y-Y", "FT7a 360 + INSPECT + Y-Y is 3x")
	pair.settle_kill(1, false, 0.0)
	_expect(pair.unique_mult() == 4, "FT7a a no-scope on that line is 4x")
	var full := _air()
	full.add_yaw_degrees(360.0)
	full.add_yaw_degrees(-90.0)
	full.register_yy()
	full.register_inspect()
	full.settle_kill(1, false, 0.0)
	_expect(full.unique_mult() == 5, "FT7a all five categories are 5x (%s / %d)" % [full.chain_text(), full.unique_mult()])
	var plain := _air()
	plain.register_inspect()
	plain.settle_kill(1, false, 0.0)
	_expect(plain.chain_text() == "INSPECT + NO-SCOPE" and plain.math_text() == "900 x 2" and plain.likes() == 1800, "FT7a INSPECT then a 1.0x no-scope pays 1800")
	var triple := _air()
	triple.register_inspect()
	triple.register_inspect()
	triple.register_inspect()
	_expect(triple.base_sum() == 525, "FT7a three inspects pay 300 + 150 + 75")


func _test_ground_and_blocks() -> void:
	await _ready_drop()
	_player.inspect_pressed()
	_expect(_player.inspect_running(), "FT7a F on the platform starts the animation")
	_expect(_player.tape_chain_text() == "" and not _player.tape_visible(), "FT7a a ground inspect adds nothing and hides the tape")
	_expect(_hud.likes() == 0, "FT7a a ground inspect pays nothing")
	_player.get_tree().paused = true
	_player.inspect_pressed()
	_player.get_tree().paused = false
	_expect(_player.inspect_running(), "FT7a F while paused does not start another inspect")
	_player.tick_swap(0.60)
	_expect(not _player.inspect_running(), "FT7a the ground inspect finishes")
	_player.get_tree().paused = true
	_player.inspect_pressed()
	_expect(not _player.inspect_running(), "FT7a paused F does nothing")
	_player.get_tree().paused = false
	_player.set_ads_held(true)
	_player.inspect_pressed()
	_expect(not _player.inspect_running(), "FT7a F while ADS is held does nothing")
	_player.set_ads_held(false)
	await _land()
	_player.inspect_pressed()
	_expect(not _player.inspect_running(), "FT7a F after landing does nothing")
	await _ready_drop()
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT7a the round-over setup shot fires")
	_player.inspect_pressed()
	_expect(not _player.inspect_running() and not _player.tape_chain_text().contains("INSPECT"), "FT7a F after ROUND OVER does nothing")


func _test_airborne_chain() -> void:
	await _airborne()
	_player.inspect_pressed()
	_expect(_player.tape_chain_text() == "INSPECT", "FT7a airborne F adds INSPECT")
	_expect(_player.displayed_base() == 300 and _player.displayed_unique() == 1, "FT7a the live inspect is 300 x 1")
	_player.tick_swap(0.30)
	_player.inspect_pressed()
	_expect(_player.tape_chain_text() == "INSPECT" and _player.inspect_running(), "FT7a a second F during the 0.60s does nothing")
	_player.tick_swap(0.30)
	_expect(not _player.inspect_running(), "FT7a the inspect ends at 0.60s")
	_expect(_pose_is_seated(), "FT7a the rifle is seated when the inspect ends")
	_player.inspect_pressed()
	_expect(_player.tape_chain_text() == "INSPECT + INSPECT" and _player.stored_base_sum() == 450, "FT7a a second inspect after 0.60s pays 150")
	await _airborne()
	_player.inspect_pressed()
	_player.tick_swap(0.60)
	_player.inspect_pressed()
	_player.tick_swap(0.60)
	_player.inspect_pressed()
	_expect(_player.stored_base_sum() == 525 and _player.tape_chain_text() == "INSPECT + INSPECT + INSPECT", "FT7a three airborne inspects pay 300 + 150 + 75")
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_player.inspect_pressed()
	_expect(_player.tape_chain_text() == "360 + INSPECT" and _player.displayed_unique() == 2, "FT7a 360 then F is 2x")


func _test_fire_ads_and_swap() -> void:
	await _airborne()
	_player.inspect_pressed()
	_player.tick_swap(0.24)
	var shots := _player.clip_shots()
	_expect(_player.inspect_fire_locked() and not _player.fire_sniper(), "FT7a fire is blocked 0.24s after F")
	_expect(_player.clip_shots() == shots and _player.inspect_running(), "FT7a the blocked shot does not fire or cancel")
	await _airborne()
	_player.inspect_pressed()
	_player.tick_swap(0.25)
	_player.aim_pitch_degrees(70.0)
	_expect(not _player.inspect_fire_locked() and _player.fire_sniper(), "FT7a fire is allowed at 0.25s")
	_expect(not _player.inspect_running() and _pose_is_seated(), "FT7a the 0.25s shot cancels the inspect")
	_expect(_player.tape_chain_text() == "INSPECT", "FT7a cancelling the shot keeps the paid inspect")
	await _airborne()
	_player.inspect_pressed()
	_player.tick_swap(0.30)
	var rifle := _rifle()
	_expect(rifle.position.is_equal_approx(PlayerController.VIEWMODEL_POSITION + PlayerController.INSPECT_POS), "FT7a 0.30s is the peak inspect position")
	_expect(rifle.rotation_degrees.is_equal_approx(PlayerController.VIEWMODEL_ROTATION_DEG + PlayerController.INSPECT_ROT_DEG), "FT7a 0.30s is the peak inspect rotation")
	_player.aim_pitch_degrees(70.0)
	_expect(_player.fire_sniper(), "FT7a the 0.30s shot fires")
	_expect(not _player.inspect_running() and _pose_is_seated(), "FT7a a shot at 0.30s snaps the rifle back")
	_expect(_player.tape_chain_text() == "INSPECT", "FT7a the 0.30s cancel keeps INSPECT")
	await _airborne()
	_player.inspect_pressed()
	_player.tick_swap(0.10)
	_player.set_ads_held(true)
	_expect(not _player.inspect_running() and _player.is_ads(), "FT7a ADS cancels the inspect and scopes")
	_expect(_player.tape_chain_text() == "INSPECT" and _pose_is_seated(), "FT7a ADS does not remove the paid inspect")
	_player.set_ads_held(false)
	_player.swap_pressed()
	var chain := _player.tape_chain_text()
	_player.inspect_pressed()
	_expect(_player.swap_locked() and not _player.inspect_running() and _player.tape_chain_text() == chain, "FT7a F during a Q swap does nothing")
	_player.tick_swap(0.30)
	await _airborne()
	_player.inspect_pressed()
	_player.swap_pressed()
	_player.tick_swap(0.10)
	_player.swap_pressed()
	_expect(not _player.swap_locked() and not _player.tape_chain_text().contains("Y-Y"), "FT7a Q during an inspect does not start a Y-Y")
	_expect(_player.inspect_running(), "FT7a Q does not cancel the inspect")
	_player.teleport_to_drop(2)
	_expect(not _player.inspect_running() and _pose_is_seated(), "FT7a a drop teleport cancels the inspect")
	await _until_grounded()
	await _airborne()
	_player.inspect_pressed()
	_player.teleport_to_drop(_player.get_clip().active_drop)
	_expect(not _player.inspect_running() and _pose_is_seated() and _player.tape_chain_text() == "", "FT7a R cancels the inspect and resets the clip")


func _test_drain_and_aim() -> void:
	await _airborne()
	_player.apply_yaw_degrees(200.0)
	_player.apply_yaw_degrees(-100.0)
	_player.tick_swap(0.95)
	_expect(_player.drain_active() and _player.displayed_base() == 175, "FT7a the switchback has drained to half")
	_player.inspect_pressed()
	_expect(is_zero_approx(_player.idle_air_timer()) and not _player.drain_active(), "FT7a inspect resets the idle clock and stops the drain")
	_expect(_player.displayed_base() == 475, "FT7a inspect adds its full 300 on top of the drained base")
	await _airborne()
	_player.inspect_pressed()
	_player.tick_swap(0.30)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT7a the 0.30s inspect kill fires")
	_expect(_hud.tape_chain_text() == "INSPECT + NO-SCOPE", "FT7a the kill chain is INSPECT + NO-SCOPE")
	_expect(_hud.tape_math_text() == "900 x 2 x 1.25" and _hud.likes() == 2250, "FT7a 0.30s after F is 900 x 2 x 1.25 (%s / %d)" % [_hud.tape_math_text(), _hud.likes()])
	_expect(is_equal_approx(_player.aim_settle_bonus(), 1.25), "FT7a 0.30s after F is the 1.25x aim-settle tier")
	await _airborne()
	_player.inspect_pressed()
	_player.tick_swap(0.60)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT7a the 0.60s inspect kill fires")
	_expect(is_equal_approx(_player.aim_settle_bonus(), 1.0), "FT7a 0.60s after F is the 1.0x aim-settle bonus")
	await _airborne()
	var guard := 0
	while _player.global_position.y > 1.2 and guard < 400:
		await physics_frame
		guard += 1
	_player.inspect_pressed()
	_expect(_player.inspect_running() and _player.tape_chain_text() == "INSPECT", "FT7a the late inspect is paid before landing")
	guard = 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 120:
		await physics_frame
		guard += 1
	_expect(_player.get_clip().state == ClipState.State.LANDED, "FT7a the clip lands")
	_expect(_player.inspect_running(), "FT7a landing does not cancel the inspect")
	_expect(_hud.likes() == 0, "FT7a landing without a kill still pays 0")


func _test_plain_360() -> void:
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT7a the plain 360 fires")
	_expect(_hud.tape_chain_text() == "360 + NO-SCOPE" and _hud.tape_math_text() == "900 x 2" and _hud.likes() == 1800, "FT7a a 360 no-scope without F is still 1800")


func _test_hud_text() -> void:
	_expect(FirstTryHud.HINT == "1-4 DROP  R RESET  LMB FIRE  RMB ADS  Q SWAP  F INSPECT  ESC SETTINGS", "FT7a the hint lists F INSPECT and keeps Q SWAP")
	_expect(_tree_has_text(_hud, "F INSPECT") and _tree_has_text(_hud, "Q SWAP"), "FT7a the on-screen hint lists F INSPECT and Q SWAP")
	_expect(_tree_has_text(_hud, "F inspect") and _tree_has_text(_hud, "Q swap"), "FT7a the settings list says F inspect and Q swap")
	var hint := _find_label(_hud, "F INSPECT")
	_expect(hint != null and hint.get_minimum_size().x < 1800.0, "FT7a the hint fits on a 1920-wide screen")


func _air() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _rifle() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D


func _pose_is_seated() -> bool:
	var rifle := _rifle()
	return rifle.position.is_equal_approx(PlayerController.VIEWMODEL_POSITION) and rifle.rotation_degrees.is_equal_approx(PlayerController.VIEWMODEL_ROTATION_DEG)


func _find_label(node: Node, text: String) -> Label:
	if node is Label and (node as Label).text.contains(text):
		return node as Label
	for child in node.get_children():
		var found := _find_label(child, text)
		if found != null:
			return found
	return null


func _tree_has_text(node: Node, text: String) -> bool:
	return _find_label(node, text) != null


func _airborne() -> void:
	await _ready_drop()
	await _walk_off()
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "FT7a the clip is airborne")


func _land() -> void:
	await _airborne()
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await physics_frame
		guard += 1


func _ready_drop() -> void:
	Input.action_release("move_forward")
	_player.get_tree().paused = false
	_player.set_ads_held(false)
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
