extends SceneTree

## A thrown knife kills one dummy, and the killcam shows that knife flying.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_constants()
	_test_tracker()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	for _i in 8:
		await physics_frame
	await _test_tunnel()
	await _test_harmless()
	await _test_real_throw()
	await _test_rifle_after()
	await _test_quota()
	await _test_killcam()
	await _test_retry()
	PlayerController.force_quota_run_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	print("FT19A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.KNIFE_KILL_BASE == 500 and TrickTracker.LABEL_KNIFE_KILL == "KNIFE KILL", "FT19A the knife kill is KNIFE KILL for 500")
	_expect(is_equal_approx(ThrownKnife.HIT_RADIUS_M, 0.15) and is_equal_approx(ThrownKnife.SPEED_MPS, 28.0) and TrickTracker.GADGET_THROW_BASE == 450, "FT19A the knife still flies at 28 m/s with 0.15 m of extra reach")
	_expect(_key_is("drop_1", KEY_1) and _key_is("drop_2", KEY_2) and _key_is("drop_3", KEY_3) and _key_is("drop_4", KEY_4) and not InputMap.has_action("knife_kill"), "FT19A keys 1 to 4 stay the drop keys and there is no knife-kill action")


func _test_tracker() -> void:
	var thrown := _knife_score(true, false)
	_expect(thrown.likes() == 1900 and thrown.chain_text() == "KNIFE THROW + KNIFE KILL" and thrown.math_text() == "950 x 2" and not _clears(thrown.likes()), "FT19A KNIFE THROW + KNIFE KILL is 1900 and short of clip 1")
	var spun := _knife_score(true, true)
	_expect(spun.likes() == 3750 and spun.math_text() == "1250 x 3" and _clears(spun.likes()), "FT19A 360 + KNIFE THROW + KNIFE KILL is 3750 and clears clip 1")
	var swapped := TrickTracker.new()
	swapped.set_airborne(true)
	swapped.register_yy()
	swapped.register_gadget_throw()
	swapped.settle_knife_kill()
	_expect(swapped.likes() == 3600 and _clears(swapped.likes()), "FT19A Y-Y + KNIFE THROW + KNIFE KILL is 3600")
	var pad := TrickTracker.new()
	pad.set_airborne(false)
	pad.settle_knife_kill()
	_expect(pad.likes() == 500 and pad.chain_text() == "KNIFE KILL", "FT19A a pad knife kill is 500")
	var aimed := TrickTracker.new()
	aimed.set_airborne(true)
	aimed.register_gadget_throw()
	aimed.commit_aim_settle(3.0)
	aimed.settle_knife_kill()
	_expect(aimed.likes() == 1900 and is_equal_approx(aimed.aim_settle_bonus(), 1.0), "FT19A a knife kill ignores a 3.0 aim bonus")
	var likes := aimed.likes()
	_expect(not aimed.register_yy() and aimed.likes() == likes, "FT19A nothing adds after the knife kill")


func _test_tunnel() -> void:
	await _airborne(4)
	var target := _target(1)
	var knife := _flying_at(target.global_position, 6.0, 0.0)
	var guard := 0
	while knife.is_flying() and guard < 8:
		knife.step(0.1)
		guard += 1
	await physics_frame
	_expect(target.is_down() and knife.is_stuck() and knife.get_parent() == target.get_node("Mesh") and knife.killed_name == "Target_1", "FT19A a 2.8 m step still kills Target_1 and sticks in its mesh")
	_expect(_player.get_clip().round_over and _player.clip_kills() == 1 and _player.tape_chain_text() == "KNIFE KILL" and not _player.killcam_recording(), "FT19A the knife kill ends the clip and the killcam stops recording")
	knife.free()
	await _airborne(4)
	target = _target(1)
	var wide := _flying_at(target.global_position, 6.0, 0.45)
	guard = 0
	while wide.is_flying() and guard < 8:
		wide.step(0.1)
		guard += 1
	_expect(target.is_down() and wide.killed_name == "Target_1", "FT19A 0.45 m off the middle line still kills")
	wide.free()
	await _airborne(4)
	target = _target(1)
	var miss := _flying_at(target.global_position, 6.0, 0.60)
	guard = 0
	while miss.is_flying() and guard < 8:
		miss.step(0.1)
		guard += 1
	_expect(not target.is_down() and miss.killed_name == "" and not _player.get_clip().round_over, "FT19A 0.60 m off the middle line misses")
	miss.free()


func _test_harmless() -> void:
	await _airborne(4)
	var target := _target(1)
	var stray := ThrownKnife.new()
	_arena.add_child(stray)
	var origin := target.global_position + Vector3(0.0, 0.0, 6.0)
	stray.launch(origin, (target.global_position - origin).normalized(), 0.0, _player.get_rid())
	var guard := 0
	while stray.is_flying() and guard < 8:
		stray.step(0.1)
		guard += 1
	_expect(stray.is_stuck() and not target.is_down() and stray.killed_name == "", "FT19A a knife with no thrower only sticks")
	stray.free()
	await _ready_drop(1)
	var shots := _player.clip_shots()
	var hit := _player.knife_hit_target(_target(1))
	_expect(hit and _player.likes() == 500 and _player.clip_shots() == shots and _player.quota_run().result == LikeQuotaRun.Result.PENDING, "FT19A a pad knife hit is a 500 kill and not a shot")
	_expect(not _player.knife_hit_target(_target(2)) and _player.clip_kills() == 1, "FT19A a second hit after the kill does nothing")
	await _airborne(1)
	var guard2 := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard2 < 400:
		await physics_frame
		guard2 += 1
	var standing := _target(3)
	_expect(_player.get_clip().state == ClipState.State.LANDED and not _player.knife_hit_target(standing) and not standing.is_down(), "FT19A a knife hit after landing does nothing")


func _test_real_throw() -> void:
	await _airborne(4)
	var shots := _player.clip_shots()
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	var target := _target(1)
	_aim_arc(target)
	_player.throw_knife()
	var knife := _player.thrown_knife_node()
	var guard := 0
	while knife != null and knife.is_flying() and guard < 180:
		await physics_frame
		guard += 1
	var down := 0
	var down_name := ""
	for node in get_nodes_in_group("targets"):
		if node is TargetDummy and (node as TargetDummy).is_down():
			down += 1
			down_name = node.name
	_expect(down == 1 and knife != null and knife.is_stuck() and knife.killed_name == down_name, "FT19A the thrown knife kills one dummy and sticks")
	_expect(_player.get_clip().round_over and _player.get_clip().killed_airborne and _player.clip_kills() == 1 and _player.clip_shots() == shots, "FT19A the knife kill is an airborne round with no extra shot")
	_expect(_player.tape_chain_text() == "KNIFE THROW + KNIFE KILL" and _player.tape_math_text().contains("x 2") and _player.last_shot_kill_names == PackedStringArray([down_name]), "FT19A the tape reads KNIFE THROW + KNIFE KILL")


func _test_rifle_after() -> void:
	await _airborne(4)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.aim_pitch_degrees(50.0)
	_player.throw_knife()
	var guard := 0
	while _player.gadget_fire_locked() and guard < 40:
		await physics_frame
		guard += 1
	var target := _target(1)
	_player.aim_at_world(target.aim_point())
	var fired := _player.fire_sniper()
	_expect(fired and _player.tape_chain_text() == "KNIFE THROW + NO-SCOPE", "FT19A a rifle kill after the throw is still KNIFE THROW + NO-SCOPE")
	var other := _target(2)
	_expect(not _player.knife_hit_target(other) and not other.is_down() and _player.tape_chain_text() == "KNIFE THROW + NO-SCOPE", "FT19A a knife hit after the rifle kill adds nothing")


func _test_quota() -> void:
	PlayerController.force_quota_run_for_tests = true
	await _ready_drop(1)
	var target := _target(1)
	var hit := _player.knife_hit_target(target)
	var run := _player.quota_run()
	_expect(hit and run.clip_likes == _player.likes() and run.clip_likes == 500 and run.result == LikeQuotaRun.Result.MISSED and run.miss_reason == LikeQuotaRun.MISS_UNDER, "FT19A a 500 knife kill resolves the run once and is under the quota")
	_expect(not _player.knife_hit_target(_target(2)) and run.clip_likes == 500, "FT19A the quota result does not resolve again")
	PlayerController.force_quota_run_for_tests = false


func _test_killcam() -> void:
	PlayerController.force_killcam_auto_for_tests = true
	await _airborne(4)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	var target := _target(1)
	_aim_arc(target)
	_player.throw_knife()
	var live := _player.thrown_knife_node()
	var guard := 0
	while live != null and live.is_flying() and guard < 180:
		await physics_frame
		guard += 1
	guard = 0
	while not _player.is_replaying() and guard < 50:
		await physics_frame
		guard += 1
	var seen := 0
	var moved := 0.0
	var origin := Vector3.ZERO
	var hidden := true
	guard = 0
	while _player.is_replaying() and guard < 800:
		var replay := _player.replay_knife_node()
		if live != null and live.visible:
			hidden = false
		if replay != null and replay.visible:
			if seen == 0:
				origin = replay.global_position
			moved = maxf(moved, replay.global_position.distance_to(origin))
			seen += 1
		await physics_frame
		guard += 1
	_expect(seen >= 5 and moved > 1.0 and hidden, "FT19A the killcam shows the knife flying and hides the stuck one")
	_expect(not _player.is_replaying() and _player.replay_knife_node() != null and not _player.replay_knife_node().visible and live != null and live.visible, "FT19A the stuck knife is back when the killcam ends")
	_player.start_replay()
	_player.stop_replay()
	_expect(not _player.replay_knife_node().visible and live.visible and live.is_stuck(), "FT19A a rewatch leaves the stuck knife showing and the replay knife hidden")
	await _airborne(4)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.aim_pitch_degrees(55.0)
	_player.throw_knife()
	var flying := _player.thrown_knife_node()
	guard = 0
	while _player.gadget_fire_locked() and guard < 40:
		await physics_frame
		guard += 1
	target = _target(1)
	_player.aim_at_world(target.aim_point())
	_player.fire_sniper()
	guard = 0
	while not _player.is_replaying() and guard < 50:
		await physics_frame
		guard += 1
	var showed := false
	guard = 0
	while _player.is_replaying() and guard < 800:
		await physics_frame
		guard += 1
		var replay := _player.replay_knife_node()
		if replay != null and replay.visible:
			showed = true
	_expect(showed and not _player.is_replaying() and not _player.replay_knife_node().visible, "FT19A a rifle kill after a throw shows the knife, then hides it")
	if flying != null and is_instance_valid(flying):
		flying.free()


func _test_retry() -> void:
	await _airborne(4)
	var target := _target(1)
	var knife := _flying_at(target.global_position, 6.0, 0.0)
	var guard := 0
	while knife.is_flying() and guard < 8:
		knife.step(0.1)
		guard += 1
	_player.teleport_to_drop(4)
	_expect(is_instance_valid(knife) and knife.get_parent() != null, "FT19A R leaves a knife that the player did not throw")
	knife.free()
	await _airborne(4)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_aim_arc(_target(1))
	_player.throw_knife()
	var live := _player.thrown_knife_node()
	guard = 0
	while live != null and live.is_flying() and guard < 180:
		await physics_frame
		guard += 1
	_player.teleport_to_drop(4)
	for _i in 4:
		await physics_frame
	_expect(_player.thrown_knife_node() == null and not _target(1).is_down() and (_player.replay_knife_node() == null or not _player.replay_knife_node().visible), "FT19A R frees the stuck knife, stands the dummy, and hides the replay knife")
	if is_instance_valid(knife):
		knife.free()


func _knife_score(throw_first: bool, spin: bool) -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	if spin:
		for _step in 37:
			tracker.add_yaw_degrees(10.0)
	if throw_first:
		tracker.register_gadget_throw()
	tracker.settle_knife_kill()
	return tracker


func _clears(likes: int) -> bool:
	var run := LikeQuotaRun.new()
	run.resolve_kill(likes)
	return run.result == LikeQuotaRun.Result.CLEARED


func _aim_arc(target: TargetDummy) -> void:
	var eye := _player.global_position + Vector3(0.0, 1.6, 0.0)
	var gap := target.global_position - eye
	var t := Vector2(gap.x, gap.z).length() / 22.0
	for _i in 5:
		var lift := 0.5 * 9.8 * t * t
		t = eye.distance_to(target.global_position + Vector3(0.0, lift, 0.0)) / ThrownKnife.SPEED_MPS
	_player.aim_at_world(target.global_position + Vector3(0.0, 0.5 * 9.8 * t * t, 0.0))


func _flying_at(center: Vector3, distance: float, side: float) -> ThrownKnife:
	var knife := ThrownKnife.new()
	knife.thrower = _player
	_arena.add_child(knife)
	var origin := center + Vector3(side, 0.0, distance)
	var aim := center + Vector3(side, 0.0, 0.0)
	knife.launch(origin, (aim - origin).normalized(), 0.0, _player.get_rid())
	return knife


func _target(index: int) -> TargetDummy:
	return _arena.get_node("Targets/Target_%d" % index) as TargetDummy


func _airborne(index: int) -> void:
	await _ready_drop(index)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 240:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _ready_drop(index: int) -> void:
	Input.action_release("move_forward")
	_player.teleport_to_drop(index)
	for _i in 30:
		await physics_frame
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return


func _key_is(action: String, keycode: Key) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == keycode:
			return true
	return false


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
