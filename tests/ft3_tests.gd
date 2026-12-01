extends SceneTree

## Headless checks for the round ending on the first kill, and for collaterals.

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
	_test_clip_unit()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	await _test_targets()
	await _test_single_kill()
	await _test_collateral_x3()
	await _test_collateral_x2()
	await _test_miss_then_kill()
	await _test_fire_blocked_after_kill()
	await _test_airborne_kill()
	await _test_landing_without_kill()
	await _test_walls_stop_the_bullet()
	await _test_reset()
	print("FT3_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(PlayerController.PIERCE_MAX_TARGETS == 4, "pierce cap is 4")
	_expect(PlayerController.COLLATERAL_MIN == 2, "collateral starts at 2")
	_expect(is_equal_approx(PlayerController.FIRE_INTERVAL_S, 0.70), "bolt stays 0.70s")
	_expect(is_zero_approx(PlayerController.SPREAD), "spread stays 0.0")


func _test_clip_unit() -> void:
	var clip := ClipState.new()
	_expect(clip.can_fire(), "a fresh clip can fire")
	_expect(not clip.register_kill_shot(0), "zero kills do not end the round")
	_expect(clip.register_kill_shot(3), "three kills end the round")
	_expect(clip.round_over and clip.kills == 3, "round over with 3 kills")
	_expect(clip.is_collateral(PlayerController.COLLATERAL_MIN), "three kills are a collateral")
	_expect(clip.status_text() == "ROUND OVER", "status text is ROUND OVER")
	_expect(not clip.can_fire(), "a finished round cannot fire")
	_expect(not clip.register_kill_shot(1), "a second kill shot is rejected")
	_expect(clip.kills == 3, "kills stay on the first bullet")
	clip.reset_clip(1)
	_expect(clip.kills == 0 and not clip.round_over and not clip.killed_airborne and clip.can_fire(), "reset clears the round")
	clip.note_floor(true)
	clip.note_floor(false)
	clip.note_floor(true)
	_expect(clip.state == ClipState.State.LANDED, "unit clip can land")
	_expect(not clip.register_kill_shot(1), "a landed clip rejects a kill")


func _test_targets() -> void:
	await _ready_drop()
	var targets := get_nodes_in_group("targets")
	_expect(targets.size() == 8, "eight targets are in the arena")
	var expected: Array[Vector3] = [
		Vector3(0.0, 0.9, -13.0),
		Vector3(0.0, 0.9, -14.6),
		Vector3(0.0, 0.9, -16.2),
	]
	for index in 3:
		var target := _arena.get_node("Targets/Target_%d" % (index + 6)) as TargetDummy
		_expect(target != null and target.position.is_equal_approx(expected[index]), "Target_%d is on the lineup" % (index + 6))


func _test_single_kill() -> void:
	await _ready_drop()
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper(), "grounded shot at Target_1 fires")
	_expect(_player.last_shot_kill_names == PackedStringArray(["Target_1"]), "the bullet kills only Target_1")
	_expect(_player.clip_kills() == 1, "one kill is recorded")
	var clip := _player.get_clip()
	_expect(clip.round_over and not clip.is_collateral(PlayerController.COLLATERAL_MIN), "a single kill ends the round")
	_expect(not clip.killed_airborne, "a grounded kill is not mid-air")
	_expect(_hud.banner_visible(), "the banner shows on the kill")
	var text := _hud.banner_text()
	_expect(text.contains("ROUND OVER") and text.contains("1 KILL") and text.contains("ON THE GROUND"), "banner says 1 KILL ON THE GROUND (%s)" % text)


func _test_collateral_x3() -> void:
	await _ready_drop()
	_player.aim_at_world(Vector3(0.0, 1.3, -13.0))
	_expect(_player.fire_sniper(), "lineup shot fires")
	_expect(_player.last_shot_kill_names == PackedStringArray(["Target_6", "Target_7", "Target_8"]), "the bullet kills Target_6, 7, and 8 (%s)" % _player.last_shot_kill_names)
	_expect(_player.clip_kills() == 3, "three kills are recorded")
	_expect(_hud.banner_text().contains("COLLATERAL x3"), "banner says COLLATERAL x3")
	_expect(_player.last_shot_end.z < -16.2, "the ray stops past the lineup (z=%.2f)" % _player.last_shot_end.z)


func _test_collateral_x2() -> void:
	await _ready_drop()
	_player.aim_at_world(Vector3(0.0, 0.5, -13.0))
	_expect(_player.fire_sniper(), "low lineup shot fires")
	var names := _player.last_shot_kill_names
	if names.size() != 2:
		_player.teleport_to_drop(1)
		await _until_grounded()
		_player.global_position = Vector3(3.0, 6.02, 14.2)
		_player.velocity = Vector3.ZERO
		_player.aim_at_world(Vector3(0.0, 1.3, -13.0))
		_player.force_update_transform()
		_expect(_player.fire_sniper(), "backup lineup shot fires")
		names = _player.last_shot_kill_names
	_expect(names == PackedStringArray(["Target_6", "Target_7"]), "the low shot kills Target_6 and Target_7 (%s)" % names)
	var target8 := _arena.get_node("Targets/Target_8") as TargetDummy
	_expect(not target8.is_down(), "Target_8 stays up on the x2 shot")
	_expect(_hud.banner_text().contains("COLLATERAL x2"), "banner says COLLATERAL x2")


func _test_miss_then_kill() -> void:
	await _ready_drop()
	_player.aim_at_world(Vector3(-3.0, 1.0, -13.0))
	_expect(_player.fire_sniper(), "the miss fires")
	_expect(_player.clip_shots() == 1 and _player.clip_kills() == 0, "a miss counts a shot and no kill")
	_expect(_player.get_clip().can_fire(), "a miss leaves the round open")
	for _i in 45:
		await physics_frame
	_expect(_player.get_clip().can_fire(), "the bolt is done and the round is still open")
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper(), "the second shot kills")
	_expect(_player.clip_shots() == 2 and _player.get_clip().round_over, "the kill is shot 2 and ends the round")


func _test_fire_blocked_after_kill() -> void:
	await _ready_drop()
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper(), "setup kill fires")
	var shots := _player.clip_shots()
	_expect(not _player.fire_sniper(), "a second call on the same frame does nothing")
	for _i in 50:
		await physics_frame
	_expect(not _player.fire_sniper(), "firing stays locked after the bolt")
	_expect(_player.clip_shots() == shots, "locked shots are not counted")
	var lineup := _arena.get_node("Targets/Target_6") as TargetDummy
	_player.aim_at_world(lineup.aim_point())
	_expect(not _player.fire_sniper(), "the lineup cannot be shot after the round")
	_expect(not lineup.is_down(), "Target_6 stays up")


func _test_airborne_kill() -> void:
	await _ready_drop()
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	_player.aim_at_world(Vector3(0.0, 1.3, -13.0))
	_expect(_player.fire_sniper(), "the airborne lineup shot fires")
	_expect(_player.get_clip().round_over and _player.get_clip().killed_airborne, "the airborne kill is mid-air")
	_expect(_hud.banner_text().contains("MID-AIR"), "banner says MID-AIR")
	guard = 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await physics_frame
		guard += 1
	_expect(_player.clip_status_text() == "ROUND OVER", "landing keeps ROUND OVER")
	_expect(not _player.fire_sniper(), "landing does not unlock the gun")


func _test_landing_without_kill() -> void:
	await _ready_drop()
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	guard = 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 400:
		await physics_frame
		guard += 1
	_expect(_player.clip_status_text() == "CLIP OVER", "a dry landing says CLIP OVER")
	_expect(not _hud.banner_visible(), "a dry landing has no banner")
	_expect(not _player.fire_sniper(), "a dry landing cannot fire")


func _test_walls_stop_the_bullet() -> void:
	await _ready_drop()
	var hidden := _arena.get_node("Targets/Target_5") as TargetDummy
	_player.aim_at_world(hidden.aim_point())
	_expect(_player.fire_sniper(), "the covered shot fires")
	_expect(_player.last_collider_name == "ArenaGeometry", "cover is the first thing hit")
	_expect(_player.clip_kills() == 0 and not _player.get_clip().round_over, "a wall stops the round from ending")
	_expect(not hidden.is_down(), "Target_5 stays up behind cover")


func _test_reset() -> void:
	await _ready_drop()
	_player.aim_at_world(Vector3(0.0, 1.3, -13.0))
	_expect(_player.fire_sniper(), "reset setup shot fires")
	_player.teleport_to_drop(1)
	await _until_grounded()
	_expect_round_cleared("R")
	_player.aim_at_world(_arena.get_node("Targets/Target_1").aim_point())
	_expect(_player.fire_sniper(), "a kill before the drop-2 reset")
	_player.teleport_to_drop(2)
	await _until_grounded()
	_expect_round_cleared("drop 2")


func _expect_round_cleared(label: String) -> void:
	var all_up := true
	for node in get_nodes_in_group("targets"):
		if (node as TargetDummy).is_down():
			all_up = false
	_expect(all_up, "%s restores all 8 targets" % label)
	var clip := _player.get_clip()
	_expect(clip.kills == 0 and clip.shots == 0 and not clip.round_over, "%s clears kills, shots, and the round" % label)
	_expect(not _hud.banner_visible(), "%s hides the banner" % label)
	_expect(clip.state == ClipState.State.READY, "%s returns to READY" % label)


func _ready_drop() -> void:
	Input.action_release("move_forward")
	_player.teleport_to_drop(1)
	await _until_grounded()


func _until_grounded() -> void:
	for _i in 40:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return
		await physics_frame


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
