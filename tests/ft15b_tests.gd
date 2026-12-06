extends SceneTree

## The killcam slows into the shot, pops each trick, and flashes on the kill.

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
	PlayerController.force_killcam_auto_for_tests = true
	SpawnPicker.force_active_for_tests = true
	_yard = (load("res://scenes/maps/shipyard.tscn") as PackedScene).instantiate()
	root.add_child(_yard)
	await process_frame
	_player = _yard.get_node("Player") as PlayerController
	_hud = _yard.get_node("HUD") as FirstTryHud
	_picker = _hud.spawn_picker()
	await _ready_drop(4)
	await _test_boom()
	await _test_skip_slow()
	await _test_pad()
	print("FT15B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_boom() -> void:
	await _flip_kill()
	var freeze_pos := _player.global_position
	var guard := 0
	while _player.is_hit_stopping() and guard < 40:
		await physics_frame
		guard += 1
	await process_frame
	_expect(_player.is_replaying() and _hud.letterbox_visible() and _hud.replay_title().contains("KILLCAM"), "FT15B the killcam opens with black bars and a KILLCAM tag")
	_expect(not _hud.badge_visible() and is_equal_approx(_player.replay_speed(), 1.0), "FT15B the run-up starts at full speed with no badge")
	var slow := 0
	var slow_hidden := 0
	var pre_slow := 0
	var pre_moved := 0
	var saw_front := false
	var saw_scope := false
	var kill_tick := -1
	var flash_tick := -1
	var tracer_miss := 0
	var tracer_ticks := 0
	var previous := _player.global_position
	var tick := 0
	var tracer := _player.get_node("Tracer") as Node3D
	while _player.is_replaying() and tick < 2000:
		await physics_frame
		await process_frame
		if not _player.is_replaying():
			break
		tick += 1
		var speed := _player.replay_speed()
		var moved := _player.global_position.distance_to(previous) > 0.0001
		previous = _player.global_position
		if speed < 1.0:
			slow += 1
			if not _hud.badge_visible():
				slow_hidden += 1
			if not _player.replay_kill_reached():
				pre_slow += 1
				if moved:
					pre_moved += 1
		if _hud.pop_text().begins_with("FRONTFLIP"):
			saw_front = true
		if _hud.pop_text() == "NO-SCOPE":
			saw_scope = true
		if _player.replay_kill_reached() and kill_tick < 0:
			kill_tick = tick
		if _hud.flash_visible() and flash_tick < 0:
			flash_tick = tick
		if _player.replay_kill_reached():
			tracer_ticks += 1
			if tracer == null or not tracer.visible:
				tracer_miss += 1
	var expected_slow := roundi(float(PlayerController.REPLAY_SLOW_BEFORE_FRAMES + PlayerController.REPLAY_SLOW_AFTER_FRAMES) / PlayerController.REPLAY_SLOW_SPEED)
	_expect(absi(slow - expected_slow) <= 3, "FT15B slow motion lasts about %d ticks (got %d)" % [expected_slow, slow])
	_expect(slow_hidden <= 2, "FT15B the 0.25x badge shows through the slow window (hidden %d)" % slow_hidden)
	_expect(pre_slow > 0 and pre_moved >= pre_slow - 4, "FT15B the camera eases through the frames before the shot (%d/%d)" % [pre_moved, pre_slow])
	_expect(saw_front and saw_scope, "FT15B FRONTFLIP and NO-SCOPE each pop")
	_expect(kill_tick >= 0 and flash_tick >= 0 and absi(flash_tick - kill_tick) <= 2, "FT15B the white flash lands on the kill (kill %d flash %d)" % [kill_tick, flash_tick])
	_expect(tracer_ticks > 0 and tracer_miss == 0, "FT15B the kill tracer stays up after the shot")
	_expect(not _player.is_replaying() and _player.global_position.distance_to(freeze_pos) < 0.01, "FT15B the killcam ends on the freeze pose")
	await process_frame
	_expect(not _hud.letterbox_visible() and not _hud.badge_visible() and not _hud.pop_visible() and not _hud.flash_visible() and _hud.banner_visible(), "FT15B the bars, badge, pop and flash clear back on the banner")


func _test_skip_slow() -> void:
	_key(KEY_K)
	var guard := 0
	while _player.is_replaying() and _player.replay_speed() >= 1.0 and guard < 800:
		await physics_frame
		await process_frame
		guard += 1
	_expect(_player.is_replaying() and _player.replay_speed() < 1.0, "FT15B a rewatch reaches slow motion")
	_key(KEY_SPACE)
	await process_frame
	_expect(not _player.is_replaying() and not _hud.letterbox_visible() and not _hud.badge_visible() and not _hud.pop_visible() and not _hud.flash_visible() and _hud.banner_visible(), "FT15B Space during slow motion returns to the banner")
	_expect(is_equal_approx(Engine.time_scale, 1.0) and not paused, "FT15B slow motion does not change time scale or pause the tree")


func _test_pad() -> void:
	await _ready_drop(2)
	for _i in 30:
		await physics_frame
	var target := _yard.get_node("Targets/Target_6") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_player.fire_sniper()
	await physics_frame
	var guard := 0
	while not _player.is_replaying() and guard < 50:
		await physics_frame
		guard += 1
	var slow := 0
	var total := 0
	while _player.is_replaying() and total < 500:
		await physics_frame
		await process_frame
		if not _player.is_replaying():
			break
		total += 1
		if _player.replay_speed() < 1.0:
			slow += 1
	_expect(slow > 150 and total < 400, "FT15B a pad killcam has %d slow ticks and finishes in %d" % [slow, total])


func _flip_kill() -> void:
	await _ready_drop(4)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 400:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	_player.flip_pressed(true)
	for _i in 60:
		await physics_frame
	var target := _yard.get_node("Targets/Target_6") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_player.fire_sniper()
	await physics_frame
	await process_frame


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


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	_hud._unhandled_input(event)


func _release_move() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")
	Input.action_release("jump")
	Input.action_release("fire")


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
