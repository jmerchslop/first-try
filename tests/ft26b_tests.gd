extends SceneTree

## FT26B: the body in the third-person killcam gets a little idle life on top of its FT26A pose:
## breathing in the chest and spine, a slow weight shift in the hips, and a small head drift.
## It is full strength in the relaxed air pose and fades out in the flip tuck.

const PROFILE_PATH := "user://ft26b_profile.cfg"
const BODIES := ["player_body", "ace_partner_body"]

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _profile_existed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_profile_existed = FileAccess.file_exists(CreatorProfile.LIVE_PATH)
	_remove(PROFILE_PATH)
	_test_numbers()
	_test_offsets()
	for key in BODIES:
		await _test_animator(key)
	await _test_two_bodies_not_in_sync()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	_expect(_player.body_animator() != null and not _player.body_animator().idle_active(), "FT26B in live play the body has no idle motion")
	await _test_replay("coffee_sip", false)
	await _test_replay("frontflip", true)
	await _test_character_swap()
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT26B the live profile file is left alone")
	print("FT26B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_numbers() -> void:
	_expect(is_equal_approx(BodyIdle.BREATH_HZ, 0.25), "FT26B breathing is one breath every 4 seconds (0.25 Hz)")
	_expect(BodyIdle.CHEST_BREATH_DEG > 0.0 and BodyIdle.CHEST_BREATH_DEG <= 4.0 and BodyIdle.SPINE_BREATH_DEG <= BodyIdle.CHEST_BREATH_DEG, "FT26B the breath turns the chest a few degrees at most, the spine less")
	_expect(BodyIdle.HIPS_ROLL_DEG <= 4.0 and BodyIdle.HIPS_YAW_DEG <= 4.0, "FT26B the weight shift is a few degrees at most")
	_expect(BodyIdle.HEAD_YAW_DEG <= 4.0 and BodyIdle.HEAD_PITCH_DEG <= 4.0, "FT26B the head drift is a few degrees at most")
	_expect(BodyIdle.SWAY_HZ < 0.5 and BodyIdle.HEAD_YAW_HZ < 0.5 and BodyIdle.HEAD_PITCH_HZ < 0.5, "FT26B every idle wave is slower than one cycle per two seconds")
	_expect(not is_equal_approx(BodyIdle.HEAD_YAW_HZ, BodyIdle.HEAD_PITCH_HZ), "FT26B the head's two waves have different speeds")
	_expect(BodyIdle.FADE_IN_SEC > BodyIdle.FADE_OUT_SEC and BodyIdle.FADE_OUT_SEC <= BodyPose.BLEND_SEC, "FT26B idle motion fades in gently and fades out as fast as a pose blend")
	_expect(is_equal_approx(BodyIdle.weight_for_pose(BodyPose.AIR_IDLE), 1.0), "FT26B the relaxed air pose gets full idle motion")
	_expect(is_equal_approx(BodyIdle.weight_for_pose(BodyPose.FLIP_TUCK), 0.0), "FT26B the flip tuck gets no idle motion")
	_expect(is_equal_approx(BodyIdle.weight_for_pose(BodyPose.REST), 0.0), "FT26B the imported rest pose gets no idle motion")
	_expect(not is_equal_approx(BodyIdle.phase_for("player_body"), BodyIdle.phase_for("ace_partner_body")), "FT26B the player and Ace Partner start at different points in the cycle")


func _test_offsets() -> void:
	var biggest := 0.0
	var chest_biggest := 0.0
	var all_five := true
	for phase in [0.0, 0.37]:
		var t := 0.0
		while t < 60.0:
			var o := BodyIdle.offsets(t, phase)
			for bone in BodyIdle.BONES:
				if not o.has(bone):
					all_five = false
					continue
				var ang := rad_to_deg((o[bone] as Quaternion).get_angle())
				biggest = maxf(biggest, ang)
				if bone == "Chest":
					chest_biggest = maxf(chest_biggest, ang)
			t += 0.05
	_expect(all_five, "FT26B there is a turn for the hips, spine, chest, neck and head")
	_expect(biggest <= 5.0, "FT26B no idle turn is bigger than 5 degrees (biggest %.2f)" % biggest)
	_expect(chest_biggest > 1.5, "FT26B the chest turns enough to see (biggest %.2f degrees)" % chest_biggest)
	var a := BodyIdle.offsets(2.0, 0.0)
	var b := BodyIdle.offsets(2.0, 0.37)
	_expect((a["Hips"] as Quaternion).angle_to(b["Hips"]) > deg_to_rad(0.3), "FT26B two phases give different hips turns at the same moment")
	var z := BodyIdle.offsets(0.0, 0.0)
	_expect(z.size() == 5, "FT26B the offsets are always the same five bones")


func _body_with_animator(key: String) -> Array:
	var body: Node3D = PlayerController.player_body_from("res://assets/models/characters/%s.glb" % key)
	root.add_child(body)
	await process_frame
	var an := BodyAnimator.new()
	root.add_child(an)
	an.setup(body, key)
	return [body, an]


func _worst_diff(sk: Skeleton3D, pose: Array[Quaternion], only_idle_bones: bool) -> float:
	var worst := 0.0
	for i in sk.get_bone_count():
		var is_idle := BodyIdle.BONES.has(sk.get_bone_name(i))
		if is_idle != only_idle_bones:
			continue
		worst = maxf(worst, sk.get_bone_pose_rotation(i).angle_to(pose[i]))
	return worst


func _test_animator(key: String) -> void:
	var made := await _body_with_animator(key)
	var body: Node3D = made[0]
	var an: BodyAnimator = made[1]
	var sk := an.skeleton
	_expect(an.ready_ok and sk.get_bone_count() == 51, "FT26B %s the animator is ready on the 51-bone skeleton" % key)
	_expect(is_equal_approx(an.idle_phase, BodyIdle.phase_for(key)), "FT26B %s takes its own start phase" % key)
	# Relaxed pose: blend in, then run 20 seconds of idle.
	an.set_pose(BodyPose.AIR_IDLE)
	var air: Array[Quaternion] = an.target_pose(BodyPose.AIR_IDLE)
	an.advance(1.0 / 60.0)
	_expect(an.idle_weight == 0.0 and an.blending(), "FT26B %s idle motion waits while the pose is still blending (weight %.2f)" % [key, an.idle_weight])
	for _i in 12:
		an.advance(1.0 / 60.0)
	_expect(not an.blending() and an.idle_weight > 0.0 and an.idle_weight < 1.0, "FT26B %s idle motion then fades in instead of starting at full (weight %.2f)" % [key, an.idle_weight])
	var worst_idle := 0.0
	var worst_other := 0.0
	var moved_chest := 0.0
	var chest := sk.find_bone("Chest")
	for _i in 60:
		an.advance(1.0 / 60.0)
	for _i in 1200:
		an.advance(1.0 / 60.0)
		worst_idle = maxf(worst_idle, _worst_diff(sk, air, true))
		worst_other = maxf(worst_other, _worst_diff(sk, air, false))
		moved_chest = maxf(moved_chest, sk.get_bone_pose_rotation(chest).angle_to(air[chest]))
	_expect(an.idle_active() and is_equal_approx(an.idle_weight, 1.0), "FT26B %s idle motion is at full strength in the relaxed pose" % key)
	_expect(worst_idle > deg_to_rad(0.5), "FT26B %s the idle bones move away from the pose (%.2f degrees)" % [key, rad_to_deg(worst_idle)])
	_expect(worst_idle < deg_to_rad(8.0), "FT26B %s the idle bones never drift more than 8 degrees (the most was %.2f)" % [key, rad_to_deg(worst_idle)])
	_expect(worst_other < 0.003, "FT26B %s every bone that is not hips, spine, chest, neck or head keeps its pose exactly" % key)
	_expect(rad_to_deg(moved_chest) > 1.5, "FT26B %s the chest visibly breathes (%.2f degrees)" % [key, rad_to_deg(moved_chest)])
	# Taking the idle off gives back the pose exactly: nothing piled up over 20 seconds.
	an._remove_idle()
	_expect(_worst_diff(sk, air, true) < 0.003 and not an.idle_active(), "FT26B %s removing the idle motion gives back the exact pose (nothing piled up)" % key)
	# Idle time follows real seconds even when the replay is in slow motion.
	var before := an.idle_time
	an.advance(0.25 / 60.0, 1.0 / 60.0)
	_expect(is_equal_approx(an.idle_time - before, 1.0 / 60.0), "FT26B %s idle time follows real seconds, not slow motion" % key)
	# Flip tuck: the idle motion fades out fast and the tuck is clean.
	an.set_pose(BodyPose.FLIP_TUCK)
	var tuck: Array[Quaternion] = an.target_pose(BodyPose.FLIP_TUCK)
	an.advance(1.0 / 60.0)
	_expect(an.idle_weight < 1.0, "FT26B %s idle motion starts fading when the tuck starts" % key)
	for _i in 30:
		an.advance(1.0 / 60.0)
	_expect(an.idle_weight == 0.0 and not an.idle_active(), "FT26B %s idle motion is gone in the flip tuck" % key)
	_expect(_worst_diff(sk, tuck, true) < 0.003 and _worst_diff(sk, tuck, false) < 0.003, "FT26B %s the tuck is the exact FT26A tuck, with no idle turn left" % key)
	# Back to relaxed: it fades back in, slowly.
	an.set_pose(BodyPose.AIR_IDLE)
	for _i in 5:
		an.advance(1.0 / 60.0)
	_expect(an.idle_weight == 0.0 and an.blending(), "FT26B %s idle motion waits for the pose to blend back (weight %.2f)" % [key, an.idle_weight])
	for _i in 60:
		an.advance(1.0 / 60.0)
	_expect(an.idle_active() and an.idle_weight == 1.0, "FT26B %s idle motion comes back after the tuck" % key)
	# The switch can be turned off.
	an.idle_enabled = false
	for _i in 30:
		an.advance(1.0 / 60.0)
	_expect(not an.idle_active() and _worst_diff(sk, air, true) < 0.003, "FT26B %s idle_enabled = false turns the motion off" % key)
	an.idle_enabled = true
	for _i in 30:
		an.advance(1.0 / 60.0)
	# Reset puts everything back.
	an.reset_now()
	var ok := true
	for i in sk.get_bone_count():
		if not sk.get_bone_pose_rotation(i).is_equal_approx(an.base[i]):
			ok = false
	_expect(ok and not an.idle_active() and an.idle_weight == 0.0 and an.idle_time == 0.0, "FT26B %s reset puts every bone back in the imported pose and clears the idle motion" % key)
	# A new pose after a reset starts the idle from the beginning again.
	an.set_pose(BodyPose.AIR_IDLE)
	an.advance(1.0 / 60.0)
	_expect(an.idle_time > 0.0 and an.idle_time < 0.05, "FT26B %s a new replay starts its idle motion from the beginning" % key)
	an.queue_free()
	body.queue_free()
	await process_frame


func _test_two_bodies_not_in_sync() -> void:
	var m1 := await _body_with_animator("player_body")
	var m2 := await _body_with_animator("ace_partner_body")
	var a: BodyAnimator = m1[1]
	var b: BodyAnimator = m2[1]
	a.set_pose(BodyPose.AIR_IDLE)
	b.set_pose(BodyPose.AIR_IDLE)
	var diffs := 0
	var air_a: Array[Quaternion] = a.target_pose(BodyPose.AIR_IDLE)
	var air_b: Array[Quaternion] = b.target_pose(BodyPose.AIR_IDLE)
	var hips_a := a.skeleton.find_bone("Hips")
	var hips_b := b.skeleton.find_bone("Hips")
	var spine_a := a.skeleton.find_bone("Spine")
	var spine_b := b.skeleton.find_bone("Spine")
	var worst_gap := 0.0
	for _i in 600:
		a.advance(1.0 / 60.0)
		b.advance(1.0 / 60.0)
		var da := a.skeleton.get_bone_pose_rotation(spine_a).angle_to(air_a[spine_a])
		var db := b.skeleton.get_bone_pose_rotation(spine_b).angle_to(air_b[spine_b])
		worst_gap = maxf(worst_gap, absf(da - db))
		if absf(da - db) > deg_to_rad(0.2):
			diffs += 1
	_expect(is_equal_approx(a.idle_time, b.idle_time), "FT26B both bodies ran the same amount of time")
	_expect(diffs > 100, "FT26B the player and Ace Partner do not breathe in sync (%d of 600 frames apart by 0.2 degrees or more)" % diffs)
	for pair in [m1, m2]:
		(pair[1] as Node).queue_free()
		(pair[0] as Node).queue_free()
	await process_frame


func _arm_skeleton() -> Skeleton3D:
	if _player._arms == null:
		return null
	return _player._arms.find_child("Skeleton3D", true, false) as Skeleton3D


func _same_pose(sk: Skeleton3D, snap: Array[Quaternion]) -> bool:
	if sk == null:
		return true
	for i in mini(sk.get_bone_count(), snap.size()):
		if not sk.get_bone_pose_rotation(i).is_equal_approx(snap[i]):
			return false
	return true


func _test_replay(id: String, is_flip: bool) -> void:
	await _airborne(4)
	var arms_before: Array[Quaternion] = []
	var asr := _arm_skeleton()
	if asr != null:
		arms_before = BodyPose.read_pose(asr)
	var pos_before := _player.global_position
	if is_flip:
		_player.flip_pressed(id == "frontflip")
		for _i in 60:
			await physics_frame
	else:
		_player.kit_trick_pressed(id)
		for _i in int(TrickCatalog.duration(id) * 60.0 * 0.55):
			await physics_frame
	var fired := _shoot()
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	var third := 0
	var idle_frames := 0
	var full_idle := false
	var gone_in_tuck := false
	var tuck_in_a_row := 0
	var leak := false
	var arms_ok := true
	guard = 0
	while _player.is_replaying() and guard < 3000:
		var an := _player.body_animator()
		if _player.third_person_body_shown():
			third += 1
			if an.idle_active():
				idle_frames += 1
			if _player.body_pose() == BodyPose.AIR_IDLE and an.idle_weight >= 0.999 and an.idle_active():
				full_idle = true
			if _player.body_pose() == BodyPose.FLIP_TUCK:
				tuck_in_a_row += 1
				if tuck_in_a_row > 12 and an.idle_weight == 0.0 and not an.idle_active():
					gone_in_tuck = true
			else:
				tuck_in_a_row = 0
			if not _same_pose(asr, arms_before):
				arms_ok = false
		elif not _player.pov_cam_active() and an != null and an.idle_active():
			leak = true
		await physics_frame
		guard += 1
	_expect(fired and third > 5, "FT26B %s the killcam shows the body in third person (frames=%d)" % [id, third])
	_expect(not leak, "FT26B %s no idle motion while the first-person view is showing" % id)
	_expect(arms_ok, "FT26B %s the first-person arms are not touched" % id)
	if is_flip:
		_expect(gone_in_tuck, "FT26B %s idle motion is gone after the first moments of the flip tuck" % id)
	else:
		_expect(full_idle and idle_frames > 5, "FT26B %s the relaxed pose reaches full idle motion (frames with idle=%d)" % [id, idle_frames])
	var an2 := _player.body_animator()
	_expect(not an2.idle_active() and _is_base_pose(), "FT26B %s after the replay the body is back in its imported pose with no idle motion" % id)
	_expect(_player.global_position.distance_to(pos_before) < 20.0 and _player._body.transform.is_equal_approx(Transform3D.IDENTITY), "FT26B %s the body node and player are left where they were" % id)


func _is_base_pose() -> bool:
	var an := _player.body_animator()
	if an == null or not an.ready_ok:
		return false
	var sk := an.skeleton
	for i in sk.get_bone_count():
		if not sk.get_bone_pose_rotation(i).is_equal_approx(an.base[i]):
			return false
	return true


func _test_character_swap() -> void:
	_player.apply_character("ace_partner")
	await process_frame
	var an := _player.body_animator()
	_expect(an != null and is_equal_approx(an.idle_phase, BodyIdle.phase_for("ace_partner_body")), "FT26B Ace Partner gets her own start phase")
	await _test_replay("coffee_sip", false)
	_player.apply_character("arcade_ace")
	await process_frame


func _shoot() -> bool:
	var t := _target()
	if t == null:
		return false
	_player.aim_at_world(t.aim_point())
	return _player.fire_sniper()


func _target() -> TargetDummy:
	for n in get_nodes_in_group("targets"):
		if n is TargetDummy and not (n as TargetDummy).is_down():
			return n
	return null


func _airborne(index: int) -> void:
	Input.action_release("move_forward")
	_player.teleport_to_drop(index)
	for _i in 30:
		await physics_frame
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			break
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 240:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL: ", label)
	print(("PASS: " if ok else "FAIL: "), label)
