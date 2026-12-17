extends SceneTree

## FT27B: the Warm Up rifle fires after any run, not just on a fresh drop. A landed or finished clip used to
## block the shot before the Warm Up branch was reached.

const SAVE_PATH := "user://ft27b_warmup.cfg"
const CHARACTER_PATH := "user://ft27b_character.cfg"

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _live_existed := false
var _shots_seen := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_live_existed = FileAccess.file_exists(WarmUpMode.LIVE_PATH)
	_remove(SAVE_PATH)
	_remove(CHARACTER_PATH)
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
	_player.warm_up_shot.connect(func(_c: Object) -> void: _shots_seen += 1)
	await _test_fresh_drop()
	await _test_after_landing()
	await _test_after_round_over()
	await _test_normal_play_still_blocked()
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
	_expect(FileAccess.file_exists(WarmUpMode.LIVE_PATH) == _live_existed, "FT27B the live warmup file is left alone")
	print("FT27B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


## Opens the menu, starts Warm Up, shoots the first live target, and checks the shot counted.
func _warm_up_shot_check(tag: String) -> void:
	_expect(_hud.go_to_main_menu() or _hud.main_menu().is_open(), "FT27B %s the main menu opens" % tag)
	_expect(_hud.start_warm_up() and _player.warm_up_active, "FT27B %s WARM UP starts" % tag)
	await physics_frame
	var mode := _hud.warm_up_mode()
	var clip := _player.get_clip()
	var state := clip.state
	var over := clip.round_over
	var clip_shots := _player.clip_shots()
	var clip_kills := _player.clip_kills()
	var seen := _shots_seen
	var target := mode.live_targets()[0]
	_player.aim_at_world(target.global_position)
	var fired := _player.fire_sniper()
	_expect(fired, "FT27B %s the Warm Up rifle fires" % tag)
	_expect(_shots_seen == seen + 1 and mode.drill().shots == 1 and mode.drill().hits == 1 and mode.drill().score == 100, "FT27B %s the shot reaches the drill and the hit scores 100 (shots=%d hits=%d)" % [tag, mode.drill().shots, mode.drill().hits])
	_expect(not _player.fire_sniper(), "FT27B %s the 0.70 s rifle cooldown still applies in Warm Up" % tag)
	_expect(clip.state == state and clip.round_over == over and _player.clip_shots() == clip_shots and _player.clip_kills() == clip_kills, "FT27B %s Warm Up leaves the clip alone" % tag)
	mode.leave()
	await process_frame


func _test_fresh_drop() -> void:
	await _warm_up_shot_check("fresh drop")


func _test_after_landing() -> void:
	_player.teleport_to_drop(4)
	for _i in 30:
		await physics_frame
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			break
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 240:
		await physics_frame
		guard += 1
	guard = 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 900:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	_expect(_player.get_clip().state == ClipState.State.LANDED and not _player.fire_sniper(), "FT27B after a real landing the normal rifle is locked")
	await _warm_up_shot_check("after landing")


func _test_after_round_over() -> void:
	_player.teleport_to_drop(1)
	for _i in 10:
		await physics_frame
	var clip := _player.get_clip()
	clip.state = ClipState.State.LANDED
	clip.round_over = true
	_expect(not _player.fire_sniper(), "FT27B a finished round locks the normal rifle")
	await _warm_up_shot_check("after round over")


func _test_normal_play_still_blocked() -> void:
	var clip := _player.get_clip()
	_expect(not _player.warm_up_active and clip.round_over and not _player.fire_sniper(), "FT27B outside Warm Up a finished round still cannot fire")
	_player.teleport_to_drop(1)
	for _i in 10:
		await physics_frame
	clip = _player.get_clip()
	clip.state = ClipState.State.LANDED
	clip.round_over = false
	_expect(not _player.fire_sniper(), "FT27B outside Warm Up a landed clip still cannot fire")
	_player.teleport_to_drop(1)
	for _i in 10:
		await physics_frame
	_expect(_player.get_clip().state == ClipState.State.READY, "FT27B a new drop is ready again")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print(("PASS " if ok else "FAIL ") + label)
