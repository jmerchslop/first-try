extends SceneTree

## Headless checks for the minimap spawn picker.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _picker: SpawnPicker


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	await _test_inactive()
	SpawnPicker.force_active_for_tests = true
	await _load_arena()
	_test_open()
	_test_markers()
	await _test_keys_and_enter()
	await _test_number_key()
	await _test_tab_and_auto()
	await _test_reset_from_picker()
	print("FT13A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_inactive() -> void:
	SpawnPicker.force_active_for_tests = false
	await _load_arena()
	_expect(_picker != null and not _picker.is_active(), "FT13A the picker stays inactive in a child arena")
	_expect(not paused, "FT13A the tree is not paused")
	_expect(_hud.hint_text() == FirstTryHud.HINT, "FT13A the hint stays the original line")
	var spawn := _arena.get_node("DropPoints/Spawn_1") as Marker3D
	_expect(_player.global_position.distance_to(spawn.global_position) < 0.3, "FT13A the player boots on Spawn_1")
	_arena.free()
	_arena = null


func _test_open() -> void:
	_expect(_picker.is_open() and paused, "FT13A the picker opens on load and pauses")
	_expect(_hud.hint_text() == FirstTryHud.HINT_PICKER, "FT13A the hint switches to the map line")
	_expect(_picker.highlighted() == 1, "FT13A the highlight starts on spawn 1")


func _test_markers() -> void:
	var center := Vector2(SpawnPicker.MAP_HEIGHT_PX, SpawnPicker.MAP_HEIGHT_PX) * 0.5
	var first := _picker.marker_screen_position(1)
	var second := _picker.marker_screen_position(2)
	var third := _picker.marker_screen_position(3)
	var fourth := _picker.marker_screen_position(4)
	print("FT13A_MARKERS 1=%s 2=%s 3=%s 4=%s center=%s" % [first, second, third, fourth, center])
	_expect(first.y > center.y, "FT13A spawn 1 is below the map center")
	_expect(second.x < center.x, "FT13A spawn 2 is left of the map center")
	_expect(third.x > center.x, "FT13A spawn 3 is right of the map center")
	_expect(absf(fourth.x - center.x) <= 4.0, "FT13A spawn 4 is within 4px of the center in x (%.1f)" % fourth.x)
	_expect(_player.spawn_title(4).contains("CRANE") and _player.spawn_title(4).contains("EXPERT"), "FT13A spawn 4 is titled CRANE EXPERT")


func _test_keys_and_enter() -> void:
	await _tap_key(KEY_S)
	_expect(_picker.highlighted() == 2, "FT13A S moves the highlight to 2")
	await _tap_key(KEY_W)
	await _tap_key(KEY_W)
	_expect(_picker.highlighted() == 4, "FT13A W twice wraps the highlight to 4")
	await _tap_key(KEY_ENTER)
	_expect(not _picker.is_open() and not paused, "FT13A Enter closes the picker and unpauses")
	for _i in 10:
		await physics_frame
	var spawn := _arena.get_node("DropPoints/Spawn_4") as Marker3D
	_expect(_player.global_position.distance_to(spawn.global_position) < 0.3 and _player.get_clip().state == ClipState.State.READY, "FT13A the player stands on Spawn_4")


func _test_number_key() -> void:
	var before := _player.global_position
	await _tap_key(KEY_2)
	_expect(_player.global_position.distance_to(before) < 0.05 and _player.get_clip().active_drop == 4, "FT13A key 2 does not change the spawn")


func _test_tab_and_auto() -> void:
	await _tap_key(KEY_TAB)
	_expect(_picker.is_open() and _picker.highlighted() == 4, "FT13A Tab opens the picker on the last spawn")
	await _tap_key(KEY_TAB)
	_expect(not _picker.is_open(), "FT13A Tab closes the picker again")
	_player.teleport_to_drop(1)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	await _tap_key(KEY_TAB)
	_expect(not _picker.is_open(), "FT13A Tab in the air does not open the picker")
	guard = 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 240:
		await physics_frame
		guard += 1
	_expect(not _picker.is_open(), "FT13A the picker is not open on the landing frame")
	var frames := 0
	var stayed_closed := true
	while frames < 120:
		if _picker.is_open():
			stayed_closed = false
			break
		await physics_frame
		frames += 1
	_expect(stayed_closed and frames == 120 and not _picker.is_open(), "FT13A the map stays closed for 120 frames after landing")


func _test_reset_from_picker() -> void:
	_picker.open_picker()
	var press := InputEventAction.new()
	press.action = "reset_drop"
	press.pressed = true
	press.strength = 1.0
	root.push_input(press)
	var release := InputEventAction.new()
	release.action = "reset_drop"
	release.pressed = false
	root.push_input(release)
	await process_frame
	var spawn := _arena.get_node("DropPoints/Spawn_4") as Marker3D
	_expect(not _picker.is_open() and _player.global_position.distance_to(spawn.global_position) < 0.3, "FT13A R from the map retries Spawn_4")


func _load_arena() -> void:
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	await process_frame
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	_picker = _hud.spawn_picker()


func _tap_key(code: Key) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = code
	press.keycode = code
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventKey.new()
	release.physical_keycode = code
	release.keycode = code
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
