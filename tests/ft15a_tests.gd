extends SceneTree

## Killcam part 1: freeze on the kill, then play the clip back from the player's eyes.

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
	await _test_no_kill()
	await _test_flip_playback()
	await _test_skip_and_rewatch()
	await _test_keys()
	await _test_pause_menu()
	await _test_ring()
	await _test_pad_kill()
	print("FT15A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_no_kill() -> void:
	_expect(not _player.is_frozen() and not _player.can_replay() and not _hud.banner_text().contains("K REPLAY"), "FT15A with no kill there is no freeze and no K REPLAY")
	_key(KEY_K)
	_expect(not _player.is_replaying() and not _player.is_hit_stopping(), "FT15A K does nothing before a kill")
	var watch := _hud.watch_replay_button()
	_hud.set_paused(true)
	_expect(watch != null and watch.disabled and watch.custom_minimum_size == Vector2(240, 44), "FT15A WATCH REPLAY is disabled with no replay")
	_hud.set_paused(false)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 400:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	var froze := false
	guard = 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 500:
		if _player.is_frozen() or _player.can_replay():
			froze = true
			break
		await physics_frame
		guard += 1
	await process_frame
	_expect(not froze and _player.get_clip().state == ClipState.State.LANDED and not _player.can_replay() and not _player.is_frozen() and not _hud.banner_text().contains("K REPLAY"), "FT15A landing without a kill offers no replay")
	_key(KEY_K)
	_expect(not _player.is_replaying(), "FT15A K does nothing after a wipeout")


func _test_flip_playback() -> void:
	await _ready_drop(4)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 400:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	_expect(_player.flip_pressed(true), "FT15A the boom frontflip starts")
	for _i in 60:
		await physics_frame
	var target := _yard.get_node("Targets/Target_6") as TargetDummy
	_player.aim_at_world(target.aim_point())
	var fired := _player.fire_sniper()
	var shots := _player.clip_shots()
	await physics_frame
	await process_frame
	var freeze_pos := _player.global_position
	var freeze_yaw := _player.rotation.y
	_expect(fired and _player.get_clip().round_over and _player.is_hit_stopping() and not _player.is_replaying(), "FT15A the kill freezes on the shot")
	_expect(not paused and is_equal_approx(Engine.time_scale, 1.0), "FT15A the freeze does not pause the tree or change time scale")
	_expect(_hud.banner_visible() and _hud.banner_text().contains("R RETRY   TAB MAP   K REPLAY"), "FT15A the banner stays up and offers K REPLAY")
	_expect(not _player.killcam_recording() and _player.can_replay() and _player.killcam_frame_count() > 60 and _player.killcam_frame_count() <= 600, "FT15A recording stops on the kill and stays inside the ring")
	var moved := false
	var ticks := 0
	while _player.is_hit_stopping() and ticks < 40:
		var before := _player.global_position
		await physics_frame
		ticks += 1
		if _player.is_hit_stopping() and before.distance_to(_player.global_position) > 0.001:
			moved = true
	_expect(not moved, "FT15A the body does not move during the freeze")
	_expect(ticks >= 28 and ticks <= 32 and _player.is_replaying() and not _player.is_hit_stopping(), "FT15A auto-play starts after 30 ticks")
	await process_frame
	_expect(not _hud.banner_visible() and _hud.replay_visible() and _hud.replay_title() == "● KILLCAM" and _hud.replay_hint() == "K / SPACE / ESC  SKIP     R RETRY", "FT15A the replay hides the banner and shows the tag")
	_expect(not target.is_down() and _player.global_position.distance_to(freeze_pos) > 3.0, "FT15A the replay starts with Target_6 standing, far from the freeze")
	var origin := _player.replay_index()
	var span := _player.killcam_frame_count() - origin
	var saw_pitch := false
	var saw_flip := false
	var saw_drop := false
	var played := 0
	var previous := origin
	var steps := 0
	for _i in 10:
		await physics_frame
		await process_frame
		played += 1
		var now := _player.replay_index()
		if now == previous + 1:
			steps += 1
		previous = now
		saw_pitch = saw_pitch or _pitched()
		saw_flip = saw_flip or _player.tape_chain_text().contains("FRONTFLIP")
		saw_drop = saw_drop or target.is_down()
	_expect(steps == 10, "FT15A the replay index advances by 1 per tick at the start")
	while _player.is_replaying() and played < 800:
		await physics_frame
		played += 1
		if _player.is_replaying():
			saw_pitch = saw_pitch or _pitched()
			saw_flip = saw_flip or _player.tape_chain_text().contains("FRONTFLIP")
			saw_drop = saw_drop or target.is_down()
	_expect(played >= span, "FT15A the replay covers at least the kept frames")
	_expect(saw_pitch and saw_flip and saw_drop, "FT15A playback shows the flip, the FRONTFLIP tape, and Target_6 dropping")
	_expect(_player.global_position.distance_to(freeze_pos) < 0.01 and absf(angle_difference(_player.rotation.y, freeze_yaw)) < 0.01, "FT15A the replay ends on the freeze pose")
	await process_frame
	_expect(target.is_down() and _hud.banner_visible() and not _hud.replay_visible() and _player.clip_shots() == shots and _player.can_replay() and not _player.is_hit_stopping() and not _player.is_replaying(), "FT15A the banner returns with the same shots and no second freeze")


func _test_skip_and_rewatch() -> void:
	await _kill_from_boom()
	_key(KEY_SPACE)
	await process_frame
	_expect(not _player.is_hit_stopping() and not _player.is_replaying() and _hud.banner_visible() and _player.can_replay(), "FT15A Space during the freeze stays on the banner")
	_key(KEY_K)
	_expect(_player.is_replaying() and not _player.is_hit_stopping(), "FT15A K starts a rewatch with no second freeze")
	var shots := _player.clip_shots()
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(500, 240)
	_player._unhandled_input(motion)
	Input.action_press("fire")
	for _i in 5:
		await physics_frame
	Input.action_release("fire")
	_expect(_player.is_replaying() and _player.clip_shots() == shots, "FT15A mouse look and held fire do nothing during a rewatch")
	_key(KEY_SPACE)
	_expect(not _player.is_replaying() and _hud.banner_visible() and not _hud.settings_visible(), "FT15A Space skips the replay")
	_key(KEY_K)
	_expect(_player.is_replaying() and not _player.is_hit_stopping(), "FT15A K rewatches again")
	_key(KEY_ESCAPE)
	await process_frame
	_expect(not _player.is_replaying() and not _hud.settings_visible() and _hud.banner_visible(), "FT15A Esc skips the replay and does not open settings")
	_key(KEY_K)
	_key(KEY_K)
	_expect(not _player.is_replaying() and _player.can_replay(), "FT15A K skips a replay that is already playing")


func _test_keys() -> void:
	await _kill_from_boom()
	_key(KEY_K)
	_expect(_player.is_replaying() and not _player.is_hit_stopping(), "FT15A K during the freeze starts the replay immediately")
	_joy(JOY_BUTTON_B)
	_expect(not _player.is_replaying() and _hud.banner_visible(), "FT15A pad B skips the replay")
	_joy(JOY_BUTTON_Y)
	_expect(_player.is_replaying() and not _player.is_hit_stopping(), "FT15A pad Y starts a rewatch")
	_joy(JOY_BUTTON_B)
	await _kill_from_boom()
	_action("reset_drop")
	var spawn := (_yard.get_node("DropPoints/Spawn_4") as Node3D).global_position
	var target := _yard.get_node("Targets/Target_6") as TargetDummy
	_expect(_player.get_clip().state == ClipState.State.READY and not _player.get_clip().round_over and not _player.is_replaying() and not _player.is_hit_stopping() and not _player.can_replay() and _player.global_position.distance_to(spawn) < 0.5 and not target.is_down(), "FT15A R during the freeze retries Spawn_4")
	await _kill_from_boom()
	_key(KEY_K)
	_action("reset_drop")
	_expect(_player.get_clip().state == ClipState.State.READY and not _player.get_clip().round_over and not _player.is_replaying() and not _player.is_hit_stopping() and not _player.can_replay() and _player.global_position.distance_to(spawn) < 0.5 and not target.is_down(), "FT15A R during the replay retries Spawn_4")


func _test_pause_menu() -> void:
	await _kill_from_boom()
	_key(KEY_ESCAPE)
	_expect(not _player.is_hit_stopping() and _player.can_replay() and not _hud.settings_visible(), "FT15A Esc during the freeze cancels auto-play")
	_key(KEY_ESCAPE)
	await process_frame
	var watch := _hud.watch_replay_button()
	_expect(_hud.settings_visible() and watch != null and not watch.disabled, "FT15A WATCH REPLAY is enabled after a kill")
	watch.pressed.emit()
	_expect(not paused and not _hud.settings_visible() and _player.is_replaying() and not _player.is_hit_stopping(), "FT15A WATCH REPLAY closes the menu and starts the replay")
	_key(KEY_SPACE)


func _test_ring() -> void:
	await _ready_drop(4)
	for _i in 700:
		await physics_frame
	_expect(_player.killcam_frame_count() == 600 and _player.killcam_recording(), "FT15A standing 700 ticks keeps the newest 600 frames")
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 400:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	var target := _yard.get_node("Targets/Target_6") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_player.fire_sniper()
	await physics_frame
	guard = 0
	while _player.is_hit_stopping() and guard < 40:
		await physics_frame
		guard += 1
	var spawn := (_yard.get_node("DropPoints/Spawn_4") as Node3D).global_position
	_expect(_player.is_replaying() and _player.replay_index() > 0 and _player.global_position.distance_to(spawn) < 4.0, "FT15A a long clip plays from just before the drop")
	_key(KEY_SPACE)


func _test_pad_kill() -> void:
	await _ready_drop(2)
	for _i in 400:
		await physics_frame
	var target := _yard.get_node("Targets/Target_6") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_player.fire_sniper()
	await physics_frame
	var guard := 0
	while _player.is_hit_stopping() and guard < 40:
		await physics_frame
		guard += 1
	var length := _player.killcam_frame_count() - _player.replay_index()
	_expect(_player.is_replaying() and abs(length - 150) <= 5, "FT15A a pad kill replays about 150 frames (got %d)" % length)


func _kill_from_boom() -> void:
	await _ready_drop(4)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 400:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	for _i in 8:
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


func _pitched() -> bool:
	var pivot := _player.get_node("CameraPivot") as Node3D
	return absf(rad_to_deg(pivot.rotation.x)) >= 95.0


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	_hud._unhandled_input(event)


func _joy(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	_hud._unhandled_input(event)


func _action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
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
