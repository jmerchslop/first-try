extends SceneTree

## Warm Up is two 30-second aim drills. It never touches the clip, the quota, or Likes.

const SAVE_PATH := "user://ft23a_warmup.cfg"
const CHARACTER_PATH := "user://ft23a_character.cfg"

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _live_existed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_live_existed = FileAccess.file_exists(WarmUpMode.LIVE_PATH)
	_remove(SAVE_PATH)
	_remove(CHARACTER_PATH)
	_test_drill()
	MainMenuPanel.force_main_menu_for_tests = true
	MainMenuPanel.force_settings_path = CHARACTER_PATH
	SpawnPicker.force_active_for_tests = true
	PlayerController.force_quota_run_for_tests = true
	WarmUpMode.force_save_path = SAVE_PATH
	WarmUpMode.force_seed = 7
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await process_frame
	await _test_enter()
	await _test_gridshot()
	await _test_round_end()
	await _test_flick()
	await _test_exit()
	_remove(SAVE_PATH)
	_remove(CHARACTER_PATH)
	MainMenuPanel.force_main_menu_for_tests = false
	MainMenuPanel.force_settings_path = ""
	SpawnPicker.force_active_for_tests = false
	PlayerController.force_quota_run_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	PlayerController.force_progression_for_tests = false
	WarmUpMode.force_save_path = ""
	WarmUpMode.force_seed = -1
	CharacterRoster.path_overrides_for_tests.clear()
	paused = false
	_expect(FileAccess.file_exists(WarmUpMode.LIVE_PATH) == _live_existed, "FT23A the live warmup file is left alone")
	print("FT23A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_drill() -> void:
	var drill := WarmUpDrill.new()
	drill.reset(WarmUpDrill.ID_GRIDSHOT, 0, 7)
	_expect(is_equal_approx(drill.time_left, 30.0) and drill.state == WarmUpDrill.State.WAITING and drill.accuracy_text() == "--", "FT23A a round waits at 30.0 until the first shot")
	drill.tick(5.0)
	_expect(is_equal_approx(drill.time_left, 30.0), "FT23A the clock stays put while it is waiting")
	drill.register_shot(true, 0.0, false, 0.0)
	_expect(drill.state == WarmUpDrill.State.RUNNING and drill.score == 100 and drill.hits == 1, "FT23A the first shot starts the clock and a grid hit is 100")
	drill.register_shot(false, 0.0, false, 0.0)
	_expect(drill.score == 75 and drill.accuracy_text() == "50", "FT23A a miss costs 25 and accuracy is hits over shots")
	var floor := WarmUpDrill.new()
	floor.reset(WarmUpDrill.ID_GRIDSHOT, 0, 1)
	floor.register_shot(false, 0.0, false, 0.0)
	floor.register_shot(false, 0.0, false, 0.0)
	_expect(floor.score == 0, "FT23A the score never drops below 0")
	drill.tick(29.9)
	drill.tick(5.0)
	_expect(drill.state == WarmUpDrill.State.DONE and is_equal_approx(drill.time_left, 0.0), "FT23A the round ends at exactly 0.0")
	var frozen := drill.score
	drill.register_shot(true, 0.0, true, 0.0)
	_expect(drill.score == frozen and drill.shots == 2, "FT23A shots after the round count for nothing")
	_expect(drill.new_best and drill.best == 75, "FT23A a higher score is a new best")
	var again := WarmUpDrill.new()
	again.reset(WarmUpDrill.ID_GRIDSHOT, 100, 3)
	again.register_shot(true, 0.0, false, 0.0)
	again.tick(30.0)
	_expect(not again.new_best and again.best == 100, "FT23A tying the best is not a new best")
	var grid := WarmUpDrill.new()
	grid.feet = Vector3.ZERO
	grid.reset(WarmUpDrill.ID_GRIDSHOT, 0, 7)
	var taken: Array[int] = []
	for _i in 3:
		taken.append(grid.take_grid_cell())
	var hit_cell: int = taken[0]
	grid.release_grid_cell(hit_cell)
	var fresh := grid.take_grid_cell()
	_expect(fresh != hit_cell and not taken.has(fresh), "FT23A a new grid cell skips taken cells and the one just hit")
	var flick := WarmUpDrill.new()
	flick.feet = Vector3.ZERO
	flick.reset(WarmUpDrill.ID_FLICK, 0, 7)
	flick.register_shot(true, 0.0, true, 0.1)
	_expect(flick.score == 250, "FT23A an instant quickscope is 250")
	var slow := WarmUpDrill.new()
	slow.reset(WarmUpDrill.ID_FLICK, 0, 7)
	slow.register_shot(true, 1.5, false, 0.0)
	_expect(slow.score == 100, "FT23A a flick at 1.5 seconds is 100")
	var held := WarmUpDrill.new()
	held.reset(WarmUpDrill.ID_FLICK, 0, 7)
	held.register_shot(true, 0.0, true, 0.8)
	_expect(held.score == 200, "FT23A a slow scope does not add the quickscope bonus")
	var timed := WarmUpDrill.new()
	timed.reset(WarmUpDrill.ID_GRIDSHOT, 0, 1)
	timed.register_shot(true, 0.2, false, 0.0)
	timed.register_shot(true, 0.6, false, 0.0)
	_expect(is_equal_approx(timed.avg_time(), 0.4), "FT23A average time-to-hit is the mean of the hit ages")
	var spots := WarmUpDrill.new()
	spots.feet = Vector3.ZERO
	spots.reset(WarmUpDrill.ID_FLICK, 0, 7)
	var spots_ok := true
	var previous := 999.0
	for _i in 8:
		var point := spots.take_flick_point()
		var flat := Vector2(point.x, point.z)
		var yaw := rad_to_deg(atan2(point.x, -point.z))
		if flat.length() < 30.0 or flat.length() > 45.0 or absf(yaw) > 35.0 or point.y < 0.8 or point.y > 5.0:
			spots_ok = false
		if previous < 360.0 and absf(yaw - previous) < 8.0:
			spots_ok = false
		previous = yaw
	_expect(spots_ok, "FT23A flick spots stay 30 to 45 m ahead and inside the lane")


func _test_enter() -> void:
	var menu := _hud.main_menu()
	var who := _player.character_id
	_expect(not menu.warm_up_button().disabled and menu.warm_up_button().text == "WARM UP", "FT23A WARM UP is enabled")
	menu.warm_up_button().pressed.emit()
	for _i in 2:
		await physics_frame
	var mode := _hud.warm_up_mode()
	var spot := WarmUpMode.RANGE_ORIGIN + Vector3(0.0, 0.02, 0.0)
	_player.set_scope_for_test(true, 0.0)
	var ads_fov := _player.camera_fov()
	_player.set_scope_for_test(false, 0.0)
	_expect(not menu.is_open() and not paused and _hud.warm_up_active() and mode.drill().id == WarmUpDrill.ID_GRIDSHOT and mode.live_targets().size() == 3, "FT23A WARM UP closes the menu and starts Gridshot")
	_expect(_player.global_position.distance_to(spot) < 0.05 and is_equal_approx(_player.camera_fov(), FirstTrySettings.live.fov) and is_equal_approx(ads_fov, PlayerController.ads_fov_for(FirstTrySettings.live.fov)), "FT23A the bay uses the real FOV and the real scope zoom")
	_expect(_player.character_id == who and _player.player_arms_node() != null, "FT23A Warm Up keeps the same character and arms")
	_press_player(KEY_1)
	_press_player(KEY_G)
	_press_player(KEY_Q)
	_press_player(KEY_F)
	var pistol := _player.get_node("CameraPivot/Camera3D/Pistol") as Node3D
	_expect(not _player.is_flipping() and _player.gadget_state() == "NONE" and not pistol.visible and _player.clip_shots() == 0, "FT23A kit, G, Q and F do nothing in Warm Up")


func _test_gridshot() -> void:
	var mode := _hud.warm_up_mode()
	var run := _player.quota_run()
	var run_line := run.hud_line()
	var result := run.result
	var clip_likes := run.clip_likes
	var shots := _player.clip_shots()
	var kills := _player.clip_kills()
	var state := _player.get_clip().state
	var bank := _player.creator_profile().banked_likes
	var frames := _player.killcam_frame_count()
	var target := mode.live_targets()[0]
	var hit_cell := target.cell
	var before: Array[int] = []
	for live in mode.live_targets():
		before.append(live.cell)
	_player.aim_at_world(target.global_position)
	_player.warm_up_allow_fire()
	_expect(_player.fire_sniper(), "FT23A the grid shot fires")
	var cells: Array[int] = []
	for live in mode.live_targets():
		cells.append(live.cell)
	_expect(mode.drill().score == 100 and mode.drill().state == WarmUpDrill.State.RUNNING and is_equal_approx(mode.drill().time_left, 30.0) and target.retired and cells.size() == 3 and not cells.has(hit_cell), "FT23A a hit scores 100, starts the clock, and respawns on a free cell")
	_player.aim_pitch_degrees(70.0)
	_player.warm_up_allow_fire()
	_player.fire_sniper()
	_expect(mode.drill().shots == 2 and mode.drill().hits == 1 and mode.drill().accuracy_text() == "50" and mode.hud_text().contains("TIME") and mode.hud_text().contains("HITS") and mode.hud_text().contains("ACC") and mode.hud_text().contains("SCORE"), "FT23A a miss lowers accuracy and the HUD shows the round")
	_expect(run.hud_line() == run_line and run.result == result and run.clip_likes == clip_likes and _player.clip_shots() == shots and _player.clip_kills() == kills and _player.get_clip().state == state and _player.creator_profile().banked_likes == bank and _player.killcam_frame_count() == frames and not _player.is_hit_stopping() and not _player.can_replay(), "FT23A Warm Up leaves the quota, the clip and the killcam alone")


func _test_round_end() -> void:
	var mode := _hud.warm_up_mode()
	mode.drill().tick(40.0)
	await process_frame
	await process_frame
	var card := mode.card_text()
	var best := mode.drill().best
	_expect(mode.drill().state == WarmUpDrill.State.DONE and is_equal_approx(mode.drill().time_left, 0.0) and card.contains("ROUND OVER") and card.contains("NEW BEST!") and card.contains("SCORE") and card.contains("HITS") and card.contains("ACCURACY") and card.contains("AVG TIME-TO-HIT"), "FT23A the card shows the round summary and a new best")
	_expect(mode.live_targets().is_empty() and not _player.fire_sniper(), "FT23A the round locks firing and clears the targets")
	var file := ConfigFile.new()
	_expect(file.load(SAVE_PATH) == OK and int(file.get_value("best", "gridshot", -1)) == best, "FT23A the gridshot best is saved")
	_press_mode(KEY_R)
	_expect(mode.drill().state == WarmUpDrill.State.WAITING and mode.drill().best == best and mode.live_targets().size() == 3, "FT23A R restarts the round and keeps the best")


func _test_flick() -> void:
	var mode := _hud.warm_up_mode()
	var grid_best := mode.drill().best
	_press_mode(KEY_TAB)
	for _i in 2:
		await physics_frame
	var target := mode.live_targets()[0]
	var feet := WarmUpMode.RANGE_ORIGIN + Vector3(0.0, 0.02, 0.0)
	var away := Vector2(target.global_position.x - feet.x, target.global_position.z - feet.z).length()
	_expect(mode.drill().id == WarmUpDrill.ID_FLICK and mode.live_targets().size() == 1 and away >= 30.0 and away <= 45.0, "FT23A Tab switches to one far Quickscope Flick target")
	var spot := target.global_position
	_player.set_scope_for_test(true, 0.05)
	_player.aim_at_world(spot)
	_player.warm_up_allow_fire()
	_player.fire_sniper()
	var moved := mode.live_targets().size() == 1 and mode.live_targets()[0].global_position.distance_to(spot) > 0.5
	_expect(mode.drill().score == 250 and moved, "FT23A a scoped instant flick is 250 and respawns the target")
	_press_mode(KEY_TAB)
	_expect(mode.drill().id == WarmUpDrill.ID_FLICK and mode.drill().state == WarmUpDrill.State.RUNNING, "FT23A Tab does nothing in the middle of a round")
	var saved := ConfigFile.new()
	saved.load(SAVE_PATH)
	_expect(str(saved.get_value("warm_up", "last_drill", "")) == WarmUpDrill.ID_FLICK, "FT23A the last drill is saved")
	mode.drill().tick(40.0)
	await process_frame
	await process_frame
	var flick_best := mode.drill().best
	_press_card("GRIDSHOT")
	_expect(mode.drill().id == WarmUpDrill.ID_GRIDSHOT and mode.drill().state == WarmUpDrill.State.WAITING and mode.drill().best == grid_best and mode.live_targets().size() == 3, "FT23A the Gridshot card starts Gridshot with its own best")
	saved.load(SAVE_PATH)
	_expect(int(saved.get_value("best", "gridshot", -1)) == grid_best and int(saved.get_value("best", "quickscope_flick", -1)) == flick_best, "FT23A each drill keeps its own best")
	_press_card("QUICKSCOPE FLICK")


func _test_exit() -> void:
	_press_mode(KEY_ESCAPE)
	var back := _hud.main_menu()
	var bay := _hud.warm_up_mode().range_node()
	_expect(not _hud.warm_up_active() and back.is_open() and paused and bay != null and not bay.visible, "FT23A Esc leaves Warm Up for the main menu and hides the bay")
	# The saved pose is the pad, captured on enter, not the bay position sampled above.
	_expect(_player.global_position.y < 100.0, "FT23A the player is back on the map")
	var run_likes := _player.quota_run().clip_likes
	back.play_button().pressed.emit()
	_hud.spawn_picker().choose(1)
	for _i in 6:
		await physics_frame
	_expect(not paused and _player.get_clip().active_drop == 1 and _player.likes() == 0 and _player.quota_run().clip_likes == run_likes, "FT23A PLAY RUN starts a clean drop with no Likes")
	_hud.go_to_main_menu()
	back.warm_up_button().pressed.emit()
	for _i in 2:
		await physics_frame
	_expect(_hud.warm_up_active() and _hud.warm_up_mode().drill().id == WarmUpDrill.ID_FLICK, "FT23A Warm Up reopens on the last drill")
	_hud.go_to_main_menu()
	_expect(not _hud.warm_up_active() and _hud.main_menu().is_open() and paused, "FT23A go_to_main_menu ends Warm Up")


func _press_player(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	_player._unhandled_input(event)


func _press_mode(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	_hud.warm_up_mode()._input(event)


func _press_card(text: String) -> void:
	var card := _hud.warm_up_mode().find_child("WarmUpMode", true, false)
	var root_node := _hud.warm_up_mode()
	var button := _find_button(root_node, text)
	if button != null:
		button.pressed.emit()


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
