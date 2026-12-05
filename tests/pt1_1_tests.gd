extends SceneTree

## The spawn map opens by itself only at the start. After that it opens when the player asks.

var _passed := 0
var _failed := 0
var _yard: Node
var _player: PlayerController
var _hud: FirstTryHud
var _picker: SpawnPicker


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	SpawnPicker.force_active_for_tests = true
	_yard = (load("res://scenes/maps/shipyard.tscn") as PackedScene).instantiate()
	root.add_child(_yard)
	await process_frame
	_player = _yard.get_node("Player") as PlayerController
	_hud = _yard.get_node("HUD") as FirstTryHud
	_picker = _hud.spawn_picker()
	await _test_start()
	await _test_tab_ground()
	await _test_pause_button_ground()
	await _test_air_kill()
	await _test_pad_kill()
	await _test_jump_and_retry()
	await _test_idle()
	await _test_pause_button_air()
	print("PT1_1_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_start() -> void:
	_expect(_picker.is_open(), "PT1-1 the map is open at the start")
	_picker.choose(4)
	for _i in 8:
		await physics_frame
	var spawn := (_yard.get_node("DropPoints/Spawn_4") as Node3D).global_position
	_expect(not _picker.is_open() and _player.get_clip().active_drop == 4 and _player.get_clip().state == ClipState.State.READY and _player.global_position.distance_to(spawn) < 0.3, "PT1-1 choosing a spawn closes the map and starts that drop")


func _test_tab_ground() -> void:
	await _tap(KEY_TAB)
	_expect(_picker.is_open(), "PT1-1 Tab opens the map on the ground")
	await _tap(KEY_TAB)
	_expect(not _picker.is_open(), "PT1-1 Tab closes the map on the ground")


func _test_pause_button_ground() -> void:
	var button := _spawn_button()
	var names := _button_names()
	_expect(button != null and names == PackedStringArray(["RESUME", "SPAWN MAP", "QUIT"]), "PT1-1 the pause menu has a SPAWN MAP button between Resume and Quit")
	_hud.set_paused(true)
	_expect(_hud.settings_visible() and not button.disabled, "PT1-1 SPAWN MAP is enabled while standing in the pause menu")
	button.pressed.emit()
	_expect(_picker.is_open() and not _hud.settings_visible(), "PT1-1 SPAWN MAP on the ground closes the pause menu and opens the map")
	await _tap(KEY_TAB)
	_expect(not _picker.is_open(), "PT1-1 Tab closes the map that the pause button opened")


func _test_air_kill() -> void:
	await _ready_drop(4)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 400:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	await _tap(KEY_TAB)
	_expect(not _picker.is_open() and _player.get_clip().state == ClipState.State.AIRBORNE, "PT1-1 Tab is ignored while alive in the air")
	var target := _yard.get_node("Targets/Target_6") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_player.fire_sniper()
	var opened := false
	guard = 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		if _picker.is_open():
			opened = true
			break
		await physics_frame
		guard += 1
	if not opened:
		for _i in 600:
			if _picker.is_open():
				opened = true
				break
			await physics_frame
	_expect(not opened and _player.get_clip().state == ClipState.State.LANDED, "PT1-1 a kill off the boom never opens the map, including 600 frames after landing")


func _test_pad_kill() -> void:
	await _ready_drop(2)
	var target := _yard.get_node("Targets/Target_6") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_player.fire_sniper()
	_expect(_player.get_clip().round_over and _player.get_clip().state == ClipState.State.READY, "PT1-1 the pad kill finishes the clip while standing")
	_expect(not await _opened_within(600), "PT1-1 a kill from the pad does not open the map")


func _test_jump_and_retry() -> void:
	await _ready_drop(1)
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 180:
		await physics_frame
		guard += 1
	_expect(_player.get_clip().state == ClipState.State.LANDED and not await _opened_within(600), "PT1-1 landing from a jump does not open the map")
	_player.teleport_to_drop(_player.get_clip().active_drop)
	_expect(_player.get_clip().state == ClipState.State.READY and not await _opened_within(600), "PT1-1 a retry does not open the map")


func _test_idle() -> void:
	for index in 4:
		await _ready_drop(index + 1)
		var opened := await _opened_within(600)
		_expect(not opened and not _picker.is_open() and _player.get_clip().state == ClipState.State.READY, "PT1-1 standing on spawn %d does not open the map" % (index + 1))


func _test_pause_button_air() -> void:
	await _ready_drop(1)
	Input.action_press("jump")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 40:
		await physics_frame
		guard += 1
	Input.action_release("jump")
	_hud.set_paused(true)
	var button := _spawn_button()
	_expect(button.disabled, "PT1-1 SPAWN MAP is disabled while alive in the air")
	button.pressed.emit()
	_expect(not _picker.is_open() and _hud.settings_visible(), "PT1-1 SPAWN MAP opens nothing while alive in the air")
	_hud.set_paused(false)


func _ready_drop(index: int) -> void:
	_release_move()
	if _picker.is_open():
		_picker.choose(index)
	else:
		_player.teleport_to_drop(index)
	for _i in 25:
		await physics_frame
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY and not _picker.is_open():
			return


func _opened_within(frames: int) -> bool:
	for _i in frames:
		if _picker.is_open():
			return true
		await physics_frame
	return _picker.is_open()


func _spawn_button() -> Button:
	return _find_button(_hud, "SPAWN MAP")


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func _button_names() -> PackedStringArray:
	var names := PackedStringArray()
	var button := _spawn_button()
	if button == null:
		return names
	for child in button.get_parent().get_children():
		if child is Button:
			names.append((child as Button).text)
	return names


func _tap(code: Key) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = code
	press.keycode = code
	press.pressed = true
	root.push_input(press)
	var release := InputEventKey.new()
	release.physical_keycode = code
	release.keycode = code
	release.pressed = false
	root.push_input(release)
	await process_frame


func _release_move() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")
	Input.action_release("jump")


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
