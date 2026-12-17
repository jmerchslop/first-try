extends SceneTree

## A run is a ladder of Like Quotas. Three tries, then it starts over.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _yard: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_ladder()
	_test_jordan()
	_test_rules()
	await _test_off()
	await _test_shipyard()
	PlayerController.force_quota_run_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	print("FT18A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_ladder() -> void:
	var quotas: Array[int] = [2100, 3500, 5000, 7500, 10000, 12500, 15000]
	var matched := true
	for index in quotas.size():
		if LikeQuotaRun.quota_for(index + 1) != quotas[index]:
			matched = false
	_expect(matched, "FT18A the quota ladder is 2100 through 15000")
	_expect(LikeQuotaRun.TRIES_PER_CLIP == 3, "FT18A each clip has 3 tries")
	_expect(LikeQuotaRun.format_likes(600) == "600" and LikeQuotaRun.format_likes(1000) == "1,000" and LikeQuotaRun.format_likes(12500) == "12,500" and LikeQuotaRun.format_likes(1234567) == "1,234,567", "FT18A likes are written with thousands commas")
	_expect(not PlayerController.DEV_DROP_KEYS, "FT18A the drop keys stay off")


func _test_jordan() -> void:
	var hard := _scored(true, true, 1.0)
	var quick := _scored(true, true, 0.1)
	var noscope := _scored(true, false, 0.0)
	var no_yy := _scored(false, false, 0.0)
	var no_spin := TrickTracker.new()
	no_spin.set_airborne(true)
	no_spin.register_yy()
	no_spin.settle_kill(1, false, 0.0)
	_expect(hard == 2100 and _clears(hard), "FT18A 360 + Y-Y + hard scope is 2100 and clears clip 1")
	_expect(quick == 2850 and _clears(quick), "FT18A 360 + Y-Y + quickscope is 2850")
	_expect(noscope == 3450 and _clears(noscope), "FT18A 360 + Y-Y + no-scope is 3450")
	_expect(no_yy == 1800 and not _clears(no_yy), "FT18A a 360 no-scope without Y-Y is short")
	_expect(no_spin.likes() == 1700 and not _clears(no_spin.likes()), "FT18A a Y-Y no-scope without a spin is short")


func _test_rules() -> void:
	var run := LikeQuotaRun.new()
	run.on_teleport(false, false)
	_expect(run.clip_number == 1 and run.try_number == 1 and run.result == LikeQuotaRun.Result.PENDING, "FT18A a pad teleport is free")
	_expect(run.resolve_kill(2100) and run.result == LikeQuotaRun.Result.CLEARED and run.clip_likes == 2100, "FT18A exactly the quota clears the clip")
	_expect(not run.resolve_kill(99999) and run.clip_likes == 2100, "FT18A a clip resolves once")
	_expect(run.banner_title() == "CLIP 1 CLEARED!" and run.banner_likes_line() == "LIKES 2,100 / QUOTA 2,100" and run.banner_run_line() == "RUN 2,100   NEXT: CLIP 2  QUOTA 3,500" and run.retry_hint() == "R NEXT CLIP", "FT18A a clear names the next quota")
	run.on_teleport(true, false)
	_expect(run.clip_number == 2 and run.try_number == 1 and run.result == LikeQuotaRun.Result.PENDING, "FT18A the next teleport starts clip 2")
	_expect(run.resolve_kill(3499) and run.result == LikeQuotaRun.Result.MISSED and run.banner_run_line() == "UNDER QUOTA   2 TRIES LEFT" and run.retry_hint() == "R TRY AGAIN", "FT18A 3499 at clip 2 misses with 2 tries left")
	run.on_teleport(true, false)
	_expect(run.try_number == 2 and run.clip_number == 2, "FT18A the next teleport is try 2")
	run.on_teleport(true, true)
	_expect(run.try_number == 3 and run.last_note == "BAILED - TRY USED" and run.result == LikeQuotaRun.Result.PENDING, "FT18A bailing in the air uses a try")
	_expect(run.resolve_no_kill() and run.run_over and run.banner_title() == "RUN OVER" and run.retry_hint() == "R NEW RUN" and run.banner_run_line() == "NO KILL   CLEARED 1 CLIP   RUN 2,100   BEST 1", "FT18A a no-kill on try 3 ends the run")
	run.on_teleport(true, false)
	_expect(run.clip_number == 1 and run.try_number == 1 and run.run_likes == 0 and run.best_clips == 1 and run.runs_started == 2 and run.result == LikeQuotaRun.Result.PENDING, "FT18A the next teleport starts a new run and keeps the best")


func _test_off() -> void:
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	await process_frame
	_expect(not _player.quota_run_enabled() and _hud.quota_text() == "" and _hud.run_text() == "", "FT18A the run is off when the map is not the current scene")
	_player.teleport_to_drop(1)
	for _i in 8:
		await physics_frame
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_player.fire_sniper()
	await process_frame
	_expect(_hud.banner_text().begins_with("ROUND OVER") and not _hud.banner_text().contains("QUOTA"), "FT18A an ordinary kill banner still starts with ROUND OVER")
	var run := _player.quota_run()
	_expect(run.clip_number == 1 and run.try_number == 1 and run.result == LikeQuotaRun.Result.PENDING and run.clip_likes == 0, "FT18A a disabled run does not record the kill")
	_arena.free()
	await process_frame


func _test_shipyard() -> void:
	PlayerController.force_quota_run_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	_yard = (load("res://scenes/maps/shipyard.tscn") as PackedScene).instantiate()
	root.add_child(_yard)
	_player = _yard.get_node("Player") as PlayerController
	_hud = _yard.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	await process_frame
	_expect(_hud.quota_text() == "CLIP 1   QUOTA 2,100   TRY 1/3" and _hud.run_text() == "RUN 0   BEST 0 CLIPS", "FT18A the run opens on clip 1")
	_player.teleport_to_drop(4)
	_player.teleport_to_drop(2)
	await process_frame
	_expect(_player.quota_run().clip_number == 1 and _player.quota_run().try_number == 1, "FT18A pad resets on drops 4 and 2 are free")
	await _walk_off(4)
	_player.flip_pressed(true)
	var guard := 0
	while (_player.is_flipping() or _player.flip_fire_locked()) and guard < 80:
		await physics_frame
		guard += 1
	var target := _yard.get_node("Targets/Target_6") as TargetDummy
	_player.aim_at_world(target.aim_point())
	var fired := _player.fire_sniper()
	await physics_frame
	await process_frame
	var run := _player.quota_run()
	_expect(fired and run.clip_likes == _player.likes() and run.clip_likes == 3500 and run.result == LikeQuotaRun.Result.CLEARED, "FT18A a boom frontflip no-scope clears clip 1 for 3500")
	_expect(_player.is_hit_stopping() and _hud.banner_visible() and _hud.banner_text().contains("CLIP 1 CLEARED!") and _hud.banner_text().contains("LIKES 3,500 / QUOTA 2,100") and _hud.banner_text().contains("R NEXT CLIP") and _hud.banner_text().contains("K REPLAY"), "FT18A the clear banner is up during the hit-stop")
	guard = 0
	while _player.is_hit_stopping() and guard < 40:
		await physics_frame
		guard += 1
	await process_frame
	_expect(_player.is_replaying() and not _hud.banner_visible(), "FT18A the killcam hides the banner")
	_key(KEY_R)
	await process_frame
	_expect(_hud.quota_text() == "CLIP 2   QUOTA 3,500   TRY 1/3", "FT18A R during the killcam starts clip 2")
	_player.teleport_to_drop(2)
	target = _yard.get_node("Targets/Target_6") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_player.fire_sniper()
	await physics_frame
	await process_frame
	_expect(_player.quota_run().result == LikeQuotaRun.Result.MISSED and _hud.banner_text().contains("QUOTA MISSED") and _hud.banner_text().contains("UNDER QUOTA") and _hud.banner_text().contains("2 TRIES LEFT"), "FT18A a pad shot misses clip 2")
	_key(KEY_SPACE)
	await process_frame
	_expect(not _player.is_hit_stopping() and not _player.is_replaying(), "FT18A Space skips the killcam")
	_player.teleport_to_drop(2)
	await process_frame
	_expect(_player.quota_run().try_number == 2 and _player.quota_run().clip_number == 2, "FT18A the next teleport is try 2")
	await _walk_off(1)
	guard = 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 500:
		await physics_frame
		guard += 1
	await process_frame
	_expect(_hud.banner_text().contains("QUOTA MISSED") and _hud.banner_text().contains("NO KILL") and _hud.banner_text().contains("1 TRY LEFT"), "FT18A landing with no kill spends try 2")
	_player.teleport_to_drop(1)
	await process_frame
	_expect(_player.quota_run().try_number == 3 and not _hud.banner_visible(), "FT18A the next teleport is try 3 and the banner is gone")
	await _walk_off(4)
	var reset := InputEventAction.new()
	reset.action = "reset_drop"
	reset.pressed = true
	_player._unhandled_input(reset)
	await process_frame
	await process_frame
	_expect(_hud.quota_text() == "CLIP 1   QUOTA 2,100   TRY 1/3" and _hud.run_text() == "BAILED - RUN OVER   RUN 0   BEST 1 CLIP", "FT18A bailing on the last try starts a new run")


func _scored(with_yy: bool, held: bool, hold_s: float) -> int:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	for _step in 37:
		tracker.add_yaw_degrees(10.0)
	if with_yy:
		tracker.register_yy()
	tracker.settle_kill(1, held, hold_s)
	return tracker.likes()


func _clears(likes: int) -> bool:
	var run := LikeQuotaRun.new()
	run.resolve_kill(likes)
	return run.result == LikeQuotaRun.Result.CLEARED


func _walk_off(index: int) -> void:
	_release_move()
	_player.teleport_to_drop(index)
	for _i in 25:
		await physics_frame
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			break
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 400:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	_hud._unhandled_input(event)


func _release_move() -> void:
	Input.action_release("move_forward")
	Input.action_release("move_back")
	Input.action_release("move_left")
	Input.action_release("move_right")


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
