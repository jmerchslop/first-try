extends SceneTree

## A stick or trigger motion must not crash the picker or the flip check, and must not do anything.

const AXES: Array[JoyAxis] = [
	JOY_AXIS_LEFT_X,
	JOY_AXIS_LEFT_Y,
	JOY_AXIS_RIGHT_X,
	JOY_AXIS_RIGHT_Y,
	JOY_AXIS_TRIGGER_LEFT,
	JOY_AXIS_TRIGGER_RIGHT,
]

var _passed := 0
var _failed := 0
var _player: PlayerController
var _picker: SpawnPicker


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	SpawnPicker.force_active_for_tests = true
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	await process_frame
	_player = arena.get_node("Player") as PlayerController
	_picker = (arena.get_node("HUD") as FirstTryHud).spawn_picker()
	_test_open()
	_test_closed()
	_test_flip_press()
	await _test_airborne_motion()
	print("HOTFIX_JOYPAD_MOTION_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_open() -> void:
	_expect(_picker.is_open(), "HOTFIX the picker is open")
	var highlight := _picker.highlighted()
	for axis in AXES:
		_picker._input(_motion(axis, 0.85))
		_picker._input(_motion(axis, -0.65))
	_expect(_picker.is_open() and _picker.highlighted() == highlight, "HOTFIX stick and trigger motion does nothing while the picker is open")


func _test_closed() -> void:
	_picker.choose(1)
	_expect(not _picker.is_open(), "HOTFIX the picker closed")
	var highlight := _picker.highlighted()
	for axis in AXES:
		_picker._input(_motion(axis, 1.0))
		_picker._input(_motion(axis, -1.0))
	_expect(not _picker.is_open() and _picker.highlighted() == highlight, "HOTFIX stick and trigger motion does nothing while the picker is closed")


func _test_flip_press() -> void:
	var started := false
	for axis in AXES:
		var motion := _motion(axis, 0.9)
		if _player._is_flip_press(motion, KEY_E, JOY_BUTTON_DPAD_UP):
			started = true
		if _player._is_flip_press(motion, KEY_C, JOY_BUTTON_DPAD_DOWN):
			started = true
	_expect(not started, "HOTFIX a stick or trigger is not a flip press")


func _test_airborne_motion() -> void:
	await _airborne()
	for axis in AXES:
		_player._unhandled_input(_motion(axis, 0.7))
		_player._unhandled_input(_motion(axis, -0.7))
	_expect(not _player.is_flipping(), "HOTFIX stick and trigger motion in the air does not start a flip")


func _motion(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var motion := InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = value
	return motion


func _airborne() -> void:
	_player.teleport_to_drop(4)
	for _i in 20:
		await physics_frame
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
