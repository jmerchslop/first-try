extends SceneTree

## Headless checks for the Y-Y swap trick and the Q fire lock.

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
	await _test_timing()
	await _test_gating()
	await _test_fire_lock()
	await _test_animation()
	await _test_arena_yy()
	await _test_dry_landing_and_reset()
	_test_hud_hint()
	print("FT5B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.YY_BASE == 250, "Y-Y base is 250")
	_expect(is_equal_approx(TrickTracker.YY_WINDOW_S, 0.25), "Y-Y window is 0.25s")
	_expect(TrickTracker.LABEL_YY == "Y-Y", "Y-Y label spelling")
	_expect(is_equal_approx(PlayerController.SWAP_ANIM_S, 0.30), "swap animation is 0.30s")
	_expect(TrickTracker.SPIN_360_BASE == 300, "360 base stays 300")
	_expect(TrickTracker.SPIN_720_BASE == 700, "720 base stays 700")
	_expect(TrickTracker.SPIN_1080_BASE == 1200, "1080 base stays 1200")
	_expect(TrickTracker.NO_SCOPE_BASE == 600, "no-scope base stays 600")
	_expect(TrickTracker.QUICKSCOPE_BASE == 400, "quickscope base stays 400")
	_expect(TrickTracker.HARD_SCOPE_BASE == 150, "hard scope base stays 150")
	_expect(is_equal_approx(TrickTracker.STALE_MULT, 0.5), "stale multiplier stays 0.5")
	_expect(is_equal_approx(TrickTracker.QUICKSCOPE_WINDOW_S, 0.30), "quickscope window stays 0.30")
	_expect(is_equal_approx(TrickTracker.SPIN_REVERSE_DEADZONE_DEG, 20.0), "reverse deadzone stays 20")
	_expect(TrickTracker.SWITCHBACK_BASE == 350, "switchback base stays 350")
	_expect(is_equal_approx(TrickTracker.SWITCHBACK_MIN_PRIOR_DEG, 180.0), "switchback prior stays 180")
	_expect(is_equal_approx(TrickTracker.SWITCHBACK_REVERSE_DEG, 90.0), "switchback reverse stays 90")
	_expect(TrickTracker.NO_SCOPE_BASE > TrickTracker.QUICKSCOPE_BASE and TrickTracker.QUICKSCOPE_BASE > TrickTracker.HARD_SCOPE_BASE, "no-scope still beats quickscope beats hard scope")


func _test_input_map() -> void:
	_expect(InputMap.has_action("swap_weapon"), "swap_weapon action exists")
	var swap_events := InputMap.action_get_events("swap_weapon")
	var swap_key := swap_events[0] as InputEventKey
	_expect(swap_key != null and swap_key.physical_keycode == KEY_Q, "swap_weapon is physical Q")
	var q_owners := 0
	for action in InputMap.get_actions():
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_Q:
				q_owners += 1
	_expect(q_owners == 1, "Q is bound only to swap_weapon")
	_expect(_key_is("move_forward", KEY_W), "W still moves forward")
	_expect(_key_is("move_back", KEY_S), "S still moves back")
	_expect(_key_is("move_left", KEY_A), "A still moves left")
	_expect(_key_is("move_right", KEY_D), "D still moves right")
	_expect(_key_is("jump", KEY_SPACE), "Space still jumps")
	_expect(_key_is("drop_1", KEY_1), "1 still drops")
	_expect(_key_is("drop_2", KEY_2), "2 still drops")
	_expect(_key_is("drop_3", KEY_3), "3 still drops")
	_expect(_key_is("drop_4", KEY_4), "4 still drops")
	_expect(_key_is("reset_drop", KEY_R), "R still resets")
	_expect(_key_is("pause", KEY_ESCAPE), "Esc still opens settings")
	_expect(_mouse_is("fire", MOUSE_BUTTON_LEFT), "LMB still fires")
	_expect(_mouse_is("ads", MOUSE_BUTTON_RIGHT), "RMB still aims")


func _test_tracker_rows() -> void:
	var air := _air()
	_expect(air.register_yy(), "an airborne Y-Y registers")
	var grounded := TrickTracker.new()
	grounded.set_airborne(false)
	_expect(not grounded.register_yy(), "a grounded Y-Y is refused")
	var settled := _air()
	settled.settle_kill(1, false, 0.0)
	_expect(not settled.register_yy(), "a Y-Y after the kill is refused")
	var live := _air()
	live.register_yy()
	_expect(live.chain_text() == "Y-Y", "a live Y-Y chain is Y-Y")
	_expect(live.math_text() == "250 x 1", "a live Y-Y math is 250 x 1")
	_expect(live.likes() == 0, "a live Y-Y pays nothing until the kill")
	var triple := _air()
	triple.register_yy()
	triple.register_yy()
	triple.register_yy()
	_expect(triple.base_sum() == 438, "three Y-Ys in a row pay 250 + 125 + 63")
	var upgrade := _air()
	upgrade.add_yaw_degrees(360.0)
	upgrade.register_yy()
	upgrade.add_yaw_degrees(360.0)
	_expect(upgrade.chain_text() == "720 + Y-Y", "a spin keeps its slot across a Y-Y")
	_expect_yy([], false, 0.0, 1, "Y-Y + NO-SCOPE", "850 x 2", 850, 2, 1700, "Y-Y no-scope")
	_expect_yy([], true, 0.10, 1, "Y-Y + QUICKSCOPE", "650 x 2", 650, 2, 1300, "Y-Y quickscope")
	_expect_yy([], true, 0.50, 1, "Y-Y + HARD-SCOPE", "400 x 2", 400, 2, 800, "Y-Y hard scope")
	_expect_yy([360.0], false, 0.0, 1, "360 + Y-Y + NO-SCOPE", "1150 x 3", 1150, 3, 3450, "360 then Y-Y")
	_expect_row(_spin_yy_spin(), "720 + Y-Y + NO-SCOPE", "1550 x 3", 1550, 3, 4650, "360, Y-Y, 360 more")
	_expect_row(_yy_then_reverse(), "360 + Y-Y + SWITCHBACK + 360 + NO-SCOPE", "1800 x 4", 1800, 4, 7200, "360, Y-Y, reverse")
	_expect_yy([360.0, -360.0], false, 0.0, 1, "360 + SWITCHBACK + 360 + Y-Y + NO-SCOPE", "1800 x 4", 1800, 4, 7200, "360 reverse then Y-Y")
	_expect_yy([360.0, -360.0], true, 0.10, 1, "360 + SWITCHBACK + 360 + Y-Y + QUICKSCOPE", "1600 x 4", 1600, 4, 6400, "full line quickscope")
	_expect_yy([360.0, -360.0], true, 0.50, 1, "360 + SWITCHBACK + 360 + Y-Y + HARD-SCOPE", "1350 x 4", 1350, 4, 5400, "full line hard scope")
	_expect_row(_two_yy(), "Y-Y + Y-Y + NO-SCOPE", "975 x 2", 975, 2, 1950, "two Y-Ys")
	_expect_row(_yy_spin_yy(), "Y-Y + 360 + Y-Y + NO-SCOPE", "1400 x 3", 1400, 3, 4200, "Y-Y around a 360")
	_expect_yy([], false, 0.0, 3, "Y-Y + NO-SCOPE", "850 x 2 x 3", 850, 2, 5100, "Y-Y with 3 kills")
	_expect(1700 > 1300 and 1300 > 800, "no-scope beats quickscope beats hard scope on a Y-Y")


func _test_timing() -> void:
	await _airborne()
	_pair(0.10)
	_expect(_player.tape_chain_text() == "Y-Y", "a second tap at 0.10s pays a Y-Y")
	await _airborne()
	_pair(0.25)
	_expect(_player.tape_chain_text() == "Y-Y", "a second tap at 0.25s pays a Y-Y")
	await _airborne()
	_pair(0.26)
	_expect(_player.tape_chain_text() == "", "a second tap at 0.26s pays nothing")
	_expect(_player.swap_locked(), "a 0.26s tap does not start a new pair")
	await _airborne()
	_player.swap_pressed()
	_player.tick_swap(0.31)
	_player.swap_pressed()
	_expect(_player.tape_chain_text() == "", "a tap at 0.31s is a new first tap")
	_expect(_player.swap_locked(), "the 0.31s tap starts an animation")
	await _airborne()
	_player.swap_pressed()
	_expect(_player.tape_chain_text() == "", "a single tap pays nothing")
	await _airborne()
	_player.swap_pressed()
	_player.tick_swap(0.05)
	_player.swap_pressed()
	_player.tick_swap(0.05)
	_player.swap_pressed()
	_player.tick_swap(0.05)
	_player.swap_pressed()
	_expect(_player.tape_chain_text() == "Y-Y + Y-Y", "four taps 0.05s apart pay two Y-Ys")
	await _airborne()
	_player.swap_pressed()
	_player.tick_swap(0.10)
	_player.swap_pressed()
	_player.tick_swap(0.21)
	_player.swap_pressed()
	_player.tick_swap(0.10)
	_player.swap_pressed()
	_expect(_player.tape_chain_text() == "Y-Y + Y-Y", "a fresh pair 0.31s later pays a second Y-Y")
	_expect(_player.tape_math_text() == "375 x 1", "the second Y-Y is stale at 125")


func _test_gating() -> void:
	await _ready_drop()
	_player.swap_pressed()
	_player.tick_swap(0.10)
	_player.swap_pressed()
	_expect(_player.tape_chain_text() == "", "a platform double tap pays nothing")
	_expect(_player.swap_locked(), "a platform double tap still plays the animation")
	_expect(_hud.likes() == 0, "a platform swap pays 0 likes")
	_expect(_player.get_clip().state == ClipState.State.READY, "a platform swap stays READY")
	_expect(_player.clip_kills() == 0, "a platform swap does not change kills")
	_player.tick_swap(0.30)
	_player.set_ads_held(true)
	_player.swap_pressed()
	_player.tick_swap(0.10)
	_player.swap_pressed()
	_expect(not _player.swap_locked(), "ADS ignores the swap and never starts the animation")
	_expect(_player.tape_chain_text() == "", "ADS pays no Y-Y")
	_player.set_ads_held(false)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "gating kill fires")
	var likes_before := _hud.likes()
	var shots_before := _player.clip_shots()
	_player.swap_pressed()
	_player.tick_swap(0.10)
	_player.swap_pressed()
	_expect(not _player.swap_locked(), "a swap after the kill is ignored")
	_expect(_hud.likes() == likes_before, "a swap after the kill does not change likes")
	_expect(_player.clip_shots() == shots_before, "a swap after the kill does not change shots")
	await _airborne()
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await physics_frame
		guard += 1
	_player.swap_pressed()
	_expect(not _player.swap_locked(), "a swap after landing is ignored")
	_expect(_player.get_clip().state == ClipState.State.LANDED, "landing stays LANDED")
	_expect(_hud.likes() == 0, "landing still pays 0")


func _test_fire_lock() -> void:
	await _ready_drop()
	var shots := _player.clip_shots()
	_player.swap_pressed()
	_expect(not _player.fire_sniper(), "the rifle cannot fire during the swap")
	_expect(_player.clip_shots() == shots, "a locked trigger does not count a shot")
	_player.tick_swap(0.15)
	_player.swap_pressed()
	_player.tick_swap(0.15)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "the rifle fires once the swap and the bolt are ready")
	await _ready_drop()
	_player.aim_pitch_degrees(70.0)
	_expect(_player.fire_sniper(), "a miss starts the bolt")
	var after_miss := _player.clip_shots()
	_player.swap_pressed()
	_expect(not _player.fire_sniper(), "the lock blocks a shot that is also on cooldown")
	_expect(_player.clip_shots() == after_miss, "the blocked shot still does not count")
	_player.tick_swap(0.30)
	_expect(not _player.fire_sniper(), "ending the swap does not clear the 0.70s bolt")


func _test_animation() -> void:
	await _ready_drop()
	var rifle := _rifle()
	_expect(_pose_is_seated(rifle), "an idle rifle sits on the viewmodel constants")
	_expect(not _player.swap_locked() and is_zero_approx(_player.swap_dip()), "an idle swap has no dip")
	_player.swap_pressed()
	_player.tick_swap(0.15)
	_expect(is_equal_approx(_player.swap_dip(), 1.0), "the dip peaks halfway through the swap")
	_expect(absf(rifle.position.y - (PlayerController.VIEWMODEL_POSITION.y - PlayerController.SWAP_DIP_Y_M)) <= 0.01, "the halfway dip drops by SWAP_DIP_Y_M")
	_expect(absf(rifle.rotation_degrees.x - (PlayerController.VIEWMODEL_ROTATION_DEG.x - PlayerController.SWAP_DIP_PITCH_DEG)) <= 0.5, "the halfway dip pitches by SWAP_DIP_PITCH_DEG")
	_player.tick_swap(0.20)
	var pistol := _player.get_node("CameraPivot/Camera3D/Pistol") as Node3D
	_expect(not rifle.visible and pistol.visible and is_equal_approx(_player.swap_dip(), 1.0), "one tap leaves the pistol out")
	_expect(not _player.swap_locked(), "the swap is idle after 0.30s")
	_player.swap_pressed()
	_player.tick_swap(0.15)
	_player.teleport_to_drop(1)
	rifle = _rifle()
	_expect(_pose_is_seated(rifle), "reset snaps the rifle back to its seat")
	_expect(not _player.swap_locked() and is_zero_approx(_player.swap_dip()), "reset clears the swap")


func _test_arena_yy() -> void:
	await _score_yy(false, 0.0)
	_expect(_hud.tape_chain_text() == "Y-Y + NO-SCOPE", "arena Y-Y chain")
	_expect(_hud.tape_math_text() == "850 x 2 x 1.25", "arena Y-Y math")
	var text := _hud.banner_text()
	_expect(text.contains("LIKES 2125") and text.contains("MID-AIR"), "arena Y-Y banner (%s)" % text.replace("\n", " | "))
	await _score_yy(true, 0.10)
	_expect(_hud.likes() == 1625, "arena Y-Y quickscope likes")
	_expect(_hud.tape_chain_text() == "Y-Y + QUICKSCOPE", "arena Y-Y quickscope chain")
	await _score_yy(true, 0.50)
	_expect(_hud.likes() == 1000, "arena Y-Y hard scope likes")
	_expect(_hud.tape_chain_text() == "Y-Y + HARD-SCOPE", "arena Y-Y hard scope chain")
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_player.apply_yaw_degrees(-360.0)
	_pair(0.10)
	_player.tick_swap(0.35)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "full line shot fires")
	_expect(_hud.tape_chain_text() == "360 + SWITCHBACK + 360 + Y-Y + NO-SCOPE", "full line chain")
	_expect(_hud.tape_math_text() == "1800 x 4 x 1.25", "full line math")
	_expect(_hud.banner_text().contains("LIKES 9000"), "full line likes")


func _test_dry_landing_and_reset() -> void:
	await _airborne()
	_pair(0.10)
	_expect(_player.tape_chain_text() == "Y-Y", "a Y-Y is live before the dry landing")
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await physics_frame
		guard += 1
	await process_frame
	_expect(_player.clip_status_text() == "CLIP OVER", "a dry landing after a Y-Y is CLIP OVER")
	_expect(not _hud.tape_visible(), "a dry landing hides the tape")
	_expect(_hud.likes() == 0, "a dry landing pays 0")
	await _score_yy(false, 0.0)
	_player.teleport_to_drop(_player.get_clip().active_drop)
	await _until_grounded()
	await process_frame
	_expect(not _hud.tape_visible(), "R hides the tape")
	_expect(_hud.likes() == 0, "R zeroes likes")
	_expect(not _player.swap_locked(), "R leaves the swap idle")
	_expect(_pose_is_seated(_rifle()), "R seats the rifle")
	_expect(_player.get_clip().state == ClipState.State.READY, "R returns to READY")
	_expect(_player.fire_sniper(), "R lets the player fire again")


func _test_hud_hint() -> void:
	_expect(FirstTryHud.HINT.contains("Q SWAP"), "the HUD hint lists Q SWAP")
	_expect(_tree_has_text(_hud, "Q SWAP"), "the on-screen hint lists Q SWAP")
	_expect(_tree_has_text(_hud, "Q swap"), "the settings panel lists Q swap")


func _score_yy(held: bool, hold_s: float) -> void:
	await _airborne()
	_pair(0.10)
	_player.tick_swap(0.35)
	if held:
		_player.set_scope_for_test(true, hold_s)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "Y-Y shot fires")


func _pair(gap: float) -> void:
	_player.swap_pressed()
	_player.tick_swap(gap)
	_player.swap_pressed()


func _airborne() -> void:
	await _ready_drop()
	await _walk_off()
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "the clip is airborne")


func _expect_yy(spins: Array, held: bool, hold_s: float, kills: int, chain: String, math: String, base: int, mult: int, score: int, label: String) -> void:
	var tracker := _air()
	for step in spins:
		tracker.add_yaw_degrees(float(step))
	tracker.register_yy()
	tracker.settle_kill(kills, held, hold_s)
	_expect_row(tracker, chain, math, base, mult, score, label)


func _spin_yy_spin() -> TrickTracker:
	var tracker := _air()
	tracker.add_yaw_degrees(360.0)
	tracker.register_yy()
	tracker.add_yaw_degrees(360.0)
	tracker.settle_kill(1, false, 0.0)
	return tracker


func _yy_then_reverse() -> TrickTracker:
	var tracker := _air()
	tracker.add_yaw_degrees(360.0)
	tracker.register_yy()
	tracker.add_yaw_degrees(-360.0)
	tracker.settle_kill(1, false, 0.0)
	return tracker


func _two_yy() -> TrickTracker:
	var tracker := _air()
	tracker.register_yy()
	tracker.register_yy()
	tracker.settle_kill(1, false, 0.0)
	return tracker


func _yy_spin_yy() -> TrickTracker:
	var tracker := _air()
	tracker.register_yy()
	tracker.add_yaw_degrees(360.0)
	tracker.register_yy()
	tracker.settle_kill(1, false, 0.0)
	return tracker


func _air() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _rifle() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D


func _pose_is_seated(rifle: Node3D) -> bool:
	return rifle.position.is_equal_approx(PlayerController.VIEWMODEL_POSITION) and rifle.rotation_degrees.is_equal_approx(PlayerController.VIEWMODEL_ROTATION_DEG)


func _key_is(action: String, keycode: Key) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == keycode:
			return true
	return false


func _mouse_is(action: String, button: MouseButton) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == button:
			return true
	return false


func _tree_has_text(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text.contains(text):
		return true
	for child in node.get_children():
		if _tree_has_text(child, text):
			return true
	return false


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
