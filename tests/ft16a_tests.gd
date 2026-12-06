extends SceneTree

## A Y-Y counts only when Q is released and pressed again.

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
	await _test_one_press()
	await _test_echo()
	await _test_no_release()
	await _test_same_frame()
	await _test_bounce()
	await _test_double()
	await _test_slow_pair()
	await _test_four_taps()
	await _test_direct_calls()
	await _test_kills()
	print("FT16A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(is_equal_approx(PlayerController.SWAP_BOUNCE_S, 0.04), "FT16A the bounce gap is 0.04s")
	_expect(TrickTracker.YY_BASE == 250, "FT16A Y-Y still pays 250")
	_expect(is_equal_approx(TrickTracker.YY_WINDOW_S, 0.25), "FT16A the Y-Y window is still 0.25s")
	_expect(is_equal_approx(PlayerController.SWAP_ANIM_S, 0.30), "FT16A the swap animation is still 0.30s")


func _test_one_press() -> void:
	await _fresh_air()
	_q(true)
	_q(false)
	for _i in 30:
		await physics_frame
	_expect(_player.tape_chain_text() == "" and _player.swap_presses_accepted == 1 and _player.swap_presses_dropped == 0, "FT16A one press plays the swap and pays nothing")


func _test_echo() -> void:
	await _fresh_air()
	_q(true)
	for _i in 8:
		_q(true, true)
	_q(false)
	await physics_frame
	_expect(_player.tape_chain_text() == "", "FT16A key repeat does not count as a second press")


func _test_no_release() -> void:
	await _fresh_air()
	_q(true)
	for _i in 4:
		await physics_frame
	_q(true)
	await physics_frame
	_expect(_player.tape_chain_text() == "" and _player.swap_presses_dropped == 1, "FT16A a second press with no release pays nothing")


func _test_same_frame() -> void:
	await _fresh_air()
	_q(true)
	_q(false)
	_q(true)
	_q(false)
	await physics_frame
	_expect(_player.tape_chain_text() == "" and _player.swap_presses_dropped == 1, "FT16A a press and release stuffed into one frame pays nothing")


func _test_bounce() -> void:
	await _fresh_air()
	_q(true)
	_q(false)
	for _i in 2:
		await physics_frame
	_q(true)
	_q(false)
	await physics_frame
	_expect(_player.tape_chain_text() == "" and _player.swap_presses_accepted == 1 and _player.swap_presses_dropped == 1, "FT16A a second press 0.033s later is chatter")


func _test_double() -> void:
	await _fresh_air()
	_q(true)
	for _i in 2:
		await physics_frame
	_q(false)
	for _i in 4:
		await physics_frame
	_q(true)
	_q(false)
	await physics_frame
	_expect(_player.tape_chain_text() == "Y-Y" and _player.swap_presses_accepted == 2 and _player.swap_presses_dropped == 0, "FT16A a real double tap pays Y-Y")


func _test_slow_pair() -> void:
	await _fresh_air()
	_q(true)
	_q(false)
	for _i in 20:
		await physics_frame
	_q(true)
	_q(false)
	await physics_frame
	_expect(_player.tape_chain_text() == "", "FT16A two presses 0.33s apart pay nothing")


func _test_four_taps() -> void:
	await _fresh_air()
	for _i in 4:
		_q(true)
		_q(false)
		for _frame in 4:
			await physics_frame
	_expect(_player.tape_chain_text() == "Y-Y + Y-Y", "FT16A four quick taps pay two Y-Ys")


func _test_direct_calls() -> void:
	await _fresh_air()
	_player.swap_pressed()
	_player.tick_swap(0.10)
	_player.swap_pressed()
	_expect(_player.tape_chain_text() == "Y-Y", "FT16A a direct second swap_pressed still pays Y-Y")
	await _fresh_air()
	_player.swap_pressed()
	_expect(_player.tape_chain_text() == "", "FT16A one direct swap_pressed pays nothing")


func _test_kills() -> void:
	await _fresh_air()
	_q(true)
	_q(false)
	for _i in 20:
		await physics_frame
	var shots := _player.clip_shots()
	var held := _player.get_node("CameraPivot/Camera3D/Pistol") as Node3D
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	var fired := _player.fire_sniper()
	_expect(not fired and _player.clip_shots() == shots and held.visible and _player.tape_chain_text() == "", "FT16A one press leaves the pistol out and does not fire")
	await _fresh_air()
	_q(true)
	for _i in 2:
		await physics_frame
	_q(false)
	for _i in 4:
		await physics_frame
	_q(true)
	_q(false)
	for _i in 12:
		await physics_frame
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	fired = _player.fire_sniper()
	_expect(fired and _player.tape_chain_text() == "Y-Y + NO-SCOPE", "FT16A a real double tap then a no-scope reads Y-Y + NO-SCOPE")


func _fresh_air() -> void:
	_q(false)
	Input.action_release("move_forward")
	_player.teleport_to_drop(1)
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
	await physics_frame
	_player.swap_presses_accepted = 0
	_player.swap_presses_dropped = 0


func _q(down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_Q
	event.keycode = KEY_Q
	event.pressed = down
	event.echo = echo
	Input.parse_input_event(event)


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
