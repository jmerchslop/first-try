extends SceneTree

## One Q tap swaps to the other gun and leaves it there. QQ in the air is a Y-Y.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	for _i in 8:
		await physics_frame
	await _test_one_tap()
	await _test_second_tap()
	await _test_qq_air()
	await _test_qq_ground()
	await _test_qq_from_pistol()
	await _test_fire()
	await _test_gadget_and_retry()
	await _test_kill()
	await _test_held_and_chatter()
	print("FT16A2_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_one_tap() -> void:
	await _fresh_air()
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	for _i in 10:
		await physics_frame
	var pistol := _pistol()
	var rifle := _rifle()
	_expect(pistol.visible and pistol.position.is_equal_approx(PlayerController.PISTOL_POSITION) and not rifle.visible and is_equal_approx(_player.swap_dip(), 1.0), "FT16A2 one tap leaves the pistol fully up")
	for _i in 60:
		await physics_frame
	_expect(pistol.visible and not rifle.visible and _player.tape_chain_text() == "", "FT16A2 the pistol stays out and the tape stays empty")


func _test_second_tap() -> void:
	await _fresh_air()
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	for _i in 36:
		await physics_frame
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	for _i in 12:
		await physics_frame
	_expect(_rifle().visible and not _pistol().visible and _player.tape_chain_text() == "", "FT16A2 a second tap 0.6s later brings the rifle back and pays nothing")


func _test_qq_air() -> void:
	await _fresh_air()
	await _qq()
	for _i in 12:
		await physics_frame
	_expect(_player.tape_chain_text() == "Y-Y" and _rifle().visible and not _pistol().visible, "FT16A2 an airborne QQ pays Y-Y and ends on the rifle")


func _test_qq_ground() -> void:
	_key(KEY_Q, false)
	Input.action_release("move_forward")
	_player.teleport_to_drop(1)
	await _ready_drop()
	_player.swap_presses_accepted = 0
	_player.swap_presses_dropped = 0
	await _qq()
	for _i in 12:
		await physics_frame
	_expect(_player.tape_chain_text() == "" and _rifle().visible and not _pistol().visible and _player.get_clip().state == ClipState.State.READY, "FT16A2 a QQ on the ground ends on the rifle and pays nothing")


func _test_qq_from_pistol() -> void:
	await _fresh_air()
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	for _i in 40:
		await physics_frame
	await _qq()
	for _i in 20:
		await physics_frame
	_expect(_player.tape_chain_text() == "" and _pistol().visible and not _rifle().visible, "FT16A2 a QQ that starts on the pistol pays nothing and ends on the pistol")


func _test_fire() -> void:
	await _fresh_air()
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	for _i in 12:
		await physics_frame
	var shots := _player.clip_shots()
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	var fired := _player.fire_sniper()
	var tracer := _player.get_node("Tracer") as Node3D
	_expect(not fired and _player.clip_shots() == shots and not target.is_down() and not tracer.visible, "FT16A2 the pistol cannot fire")
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	for _i in 12:
		await physics_frame
	_player.aim_at_world(target.aim_point())
	fired = _player.fire_sniper()
	_expect(fired and target.is_down(), "FT16A2 the rifle fires again after swapping back")


func _test_gadget_and_retry() -> void:
	await _fresh_air()
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	for _i in 12:
		await physics_frame
	_key(KEY_G, true)
	_key(KEY_G, false)
	await physics_frame
	_expect(_player.gadget_state() == "NONE", "FT16A2 G does nothing while the pistol is out")
	_key(KEY_R, true)
	_key(KEY_R, false)
	await physics_frame
	_expect(_rifle().visible and not _pistol().visible and is_zero_approx(_player.swap_dip()) and not _player.swap_locked(), "FT16A2 R snaps the rifle back out")


func _test_kill() -> void:
	await _fresh_air()
	await _qq()
	for _i in 12:
		await physics_frame
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	var fired := _player.fire_sniper()
	_expect(fired and _player.tape_chain_text() == "Y-Y + NO-SCOPE", "FT16A2 a QQ then a no-scope reads Y-Y + NO-SCOPE")


func _test_held_and_chatter() -> void:
	await _fresh_air()
	_key(KEY_Q, true)
	for _i in 30:
		await physics_frame
	_key(KEY_Q, true)
	await physics_frame
	_expect(_player.swap_presses_accepted == 1 and _player.swap_presses_dropped == 1 and _player.tape_chain_text() == "" and _pistol().visible, "FT16A2 holding Q does not swap again")
	await _fresh_air()
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	for _i in 2:
		await physics_frame
	_key(KEY_Q, true)
	_key(KEY_Q, false)
	await physics_frame
	_expect(_player.swap_presses_accepted == 1 and _player.swap_presses_dropped == 1 and _player.tape_chain_text() == "", "FT16A2 a press 0.033s later is still chatter")


func _qq() -> void:
	_key(KEY_Q, true)
	for _i in 2:
		await physics_frame
	_key(KEY_Q, false)
	for _i in 4:
		await physics_frame
	_key(KEY_Q, true)
	_key(KEY_Q, false)


func _fresh_air() -> void:
	_key(KEY_Q, false)
	Input.action_release("move_forward")
	_player.teleport_to_drop(1)
	await _ready_drop()
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	await physics_frame
	_player.swap_presses_accepted = 0
	_player.swap_presses_dropped = 0


func _ready_drop() -> void:
	for _i in 40:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return
		await physics_frame


func _pistol() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Pistol") as Node3D


func _rifle() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
