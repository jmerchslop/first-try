extends SceneTree

## FT26A: the body in the third-person killcam gets poses (relaxed in the air, tucked in flips)
## instead of the stiff A-pose, blends between them, and goes back to the imported pose after.

const PROFILE_PATH := "user://ft26a_profile.cfg"

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _eye: Camera3D
var _profile_existed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_profile_existed = FileAccess.file_exists(CreatorProfile.LIVE_PATH)
	_remove(PROFILE_PATH)
	_test_pose_choice()
	for key in ["player_body", "ace_partner_body"]:
		await _test_pose_build(key)
	await _test_clip_path()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	_eye = _player.get_node("CameraPivot/Camera3D") as Camera3D
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	_expect(_player.body_animator() != null and _player.body_animator().ready_ok, "FT26A the player has a BodyAnimator on the body skeleton")
	_expect(_player.body_animator() != null and not _player.body_animator().using_clips(), "FT26A with no clip files the procedural poses are used")
	_expect(_is_base_pose(), "FT26A in live play the body keeps its imported pose")
	await _test_after_kill_idle("coffee_sip")
	await _test_third_person_prop_idle("selfie")
	await _test_flip_tuck("frontflip")
	await _test_flip_tuck("backflip")
	await _test_skip_resets()
	await _test_character_swap()
	_expect(_view() == _eye and _body_shadows_only(), "FT26A at the end the eyes are current and the body is shadows-only again")
	_expect(_is_base_pose(), "FT26A at the end the body is back in its imported pose")
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT26A the live profile file is left alone")
	print("FT26A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_pose_choice() -> void:
	_expect(BodyPose.pose_for_frame({"flip_id": "frontflip", "kit_id": ""}) == BodyPose.FLIP_TUCK, "FT26A a flip frame picks the tuck")
	_expect(BodyPose.pose_for_frame({"flip_id": "backflip"}) == BodyPose.FLIP_TUCK, "FT26A a backflip frame picks the tuck")
	_expect(BodyPose.pose_for_frame({"flip_id": "", "kit_id": "selfie"}) == BodyPose.AIR_IDLE, "FT26A a prop trick frame picks the relaxed air pose")
	_expect(BodyPose.pose_for_frame({}) == BodyPose.AIR_IDLE, "FT26A a frame with no trick picks the relaxed air pose")
	_expect(is_equal_approx(BodyPose.BLEND_SEC, 0.15), "FT26A pose blends take 0.15 s")
	var a: Array[Quaternion] = [Quaternion.IDENTITY]
	var b: Array[Quaternion] = [Quaternion(Vector3.RIGHT, 1.0)]
	var m := BodyPose.blend(a, b, 0.5)
	_expect(m[0].is_equal_approx(Quaternion(Vector3.RIGHT, 0.5)), "FT26A blending two poses halfway gives the middle rotation")


func _skeleton_of(body: Node) -> Skeleton3D:
	return body.find_child("Skeleton3D", true, false) as Skeleton3D


func _dir(sk: Skeleton3D, bone: String, child: String) -> Vector3:
	return (sk.get_bone_global_pose(sk.find_bone(child)).origin - sk.get_bone_global_pose(sk.find_bone(bone)).origin).normalized()


func _test_pose_build(key: String) -> void:
	var path := "res://assets/models/characters/%s.glb" % key
	var body: Node3D = PlayerController.player_body_from(path)
	root.add_child(body)
	await process_frame
	var an := BodyAnimator.new()
	root.add_child(an)
	an.setup(body, key)
	var sk := _skeleton_of(body)
	_expect(an.ready_ok and sk != null and sk.get_bone_count() == 51, "FT26A %s has a 51-bone skeleton the animator can drive" % key)
	var base_arm := _dir(sk, "LeftUpperArm", "LeftLowerArm")
	for p in BodyPose.POSES:
		var pose: Array[Quaternion] = an.target_pose(p)
		BodyPose.write_pose(sk, pose)
		var changed := false
		for i in sk.get_bone_count():
			if not pose[i].is_equal_approx(an.base[i]):
				changed = true
		_expect(changed, "FT26A %s pose %s moves bones away from the A-pose" % [key, p])
	BodyPose.write_pose(sk, an.target_pose(BodyPose.AIR_IDLE))
	var arm := _dir(sk, "LeftUpperArm", "LeftLowerArm")
	_expect(arm.y < -0.85 and arm.x > base_arm.x, "FT26A %s air pose lowers the left arm (dir=%s)" % [key, arm])
	var thigh := _dir(sk, "LeftUpperLeg", "LeftLowerLeg")
	_expect(thigh.z < -0.4, "FT26A %s air pose bends the left knee forward (thigh=%s)" % [key, thigh])
	BodyPose.write_pose(sk, an.target_pose(BodyPose.FLIP_TUCK))
	var tuck := _dir(sk, "LeftUpperLeg", "LeftLowerLeg")
	_expect(tuck.z < -0.85, "FT26A %s tuck brings the knees up (thigh=%s)" % [key, tuck])
	an.reset_now()
	var ok := true
	for i in sk.get_bone_count():
		if not sk.get_bone_pose_rotation(i).is_equal_approx(an.base[i]):
			ok = false
	_expect(ok, "FT26A %s reset puts every bone back to the imported pose" % key)
	an.queue_free()
	body.queue_free()
	await process_frame


func _make_clip(sk: Skeleton3D, bone: String, angle: float, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = 0.5
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var t := a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(t, NodePath("Some/Other/Path/Skeleton3D:" + bone))
	var i := sk.find_bone(bone)
	var q0 := sk.get_bone_pose_rotation(i)
	a.rotation_track_insert_key(t, 0.0, q0)
	a.rotation_track_insert_key(t, 0.5, q0 * Quaternion(Vector3.RIGHT, angle))
	return a


func _test_clip_path() -> void:
	var body: Node3D = PlayerController.player_body_from("res://assets/models/characters/player_body.glb")
	root.add_child(body)
	await process_frame
	var sk := _skeleton_of(body)
	var an := BodyAnimator.new()
	root.add_child(an)
	an.setup(body, "player_body")
	_expect(not an.using_clips(), "FT26A no clip files means no clips")
	var la := sk.find_bone("LeftUpperArm")
	# Pretend Polycount delivered clips: give the animator clips built here.
	an.clips = {BodyPose.AIR_IDLE: _make_clip(sk, "LeftUpperArm", -0.6, true)}
	an._clip_tracks = {BodyPose.AIR_IDLE: an._rotation_tracks(an.clips[BodyPose.AIR_IDLE])}
	_expect(an.using_clips() and an._clip_tracks[BodyPose.AIR_IDLE].has("LeftUpperArm"), "FT26A a clip's bone track is found by the bone name at the end of its path")
	an.set_pose(BodyPose.AIR_IDLE)
	_expect(an.clip_pose == BodyPose.AIR_IDLE, "FT26A a pose that has a clip plays the clip")
	var start := sk.get_bone_pose_rotation(la)
	an.advance(0.15)
	an.advance(0.25)
	var moved := sk.get_bone_pose_rotation(la)
	_expect(not moved.is_equal_approx(start), "FT26A the clip moves the bone over time")
	an.advance(0.3)
	var looped := sk.get_bone_pose_rotation(la)
	# 0.15 + 0.25 + 0.30 = 0.70 s, which is 0.20 s into the 0.5 s loop: 0.20 / 0.5 of the way.
	var want_loop := an.base[la] * Quaternion(Vector3.RIGHT, -0.6 * 0.4)
	_expect(an.clip_time > 0.5 and looped.angle_to(want_loop) < 0.05, "FT26A a looping clip wraps around (clip time %.2f)" % an.clip_time)
	an.set_pose(BodyPose.FLIP_TUCK)
	_expect(an.clip_pose == "" and an.current == BodyPose.FLIP_TUCK, "FT26A a pose with no clip falls back to the procedural pose")
	for _i in 20:
		an.advance(1.0 / 60.0)
	var tuck: Array[Quaternion] = an.target_pose(BodyPose.FLIP_TUCK)
	_expect(sk.get_bone_pose_rotation(la).is_equal_approx(tuck[la]), "FT26A the fallback reaches the procedural tuck")
	an.reset_now()
	_expect(sk.get_bone_pose_rotation(la).is_equal_approx(an.base[la]) and an.clip_pose == "", "FT26A reset after a clip restores the imported pose")
	an.queue_free()
	body.queue_free()
	await process_frame


func _player_skeleton() -> Skeleton3D:
	return _skeleton_of(_player._body)


func _is_base_pose() -> bool:
	var an := _player.body_animator()
	if an == null or not an.ready_ok:
		return false
	var sk := _player_skeleton()
	for i in sk.get_bone_count():
		if not sk.get_bone_pose_rotation(i).is_equal_approx(an.base[i]):
			return false
	return true


func _pose_distance(pose_name: String) -> float:
	var an := _player.body_animator()
	var sk := _player_skeleton()
	var target := an.target_pose(pose_name)
	var worst := 0.0
	for i in sk.get_bone_count():
		worst = maxf(worst, sk.get_bone_pose_rotation(i).angle_to(target[i]))
	return worst


func _watch(kind: String) -> Dictionary:
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	var out := {"replayed": _player.is_replaying(), "third_frames": 0, "pose_ok": true, "reached": false,
			"blend_seen": false, "tuck_frames": 0, "live_pose_leak": false, "poses": {}}
	guard = 0
	while _player.is_replaying() and guard < 3000:
		var an := _player.body_animator()
		if _player.third_person_body_shown():
			out["third_frames"] = int(out["third_frames"]) + 1
			var pose := _player.body_pose()
			var poses: Dictionary = out["poses"]
			poses[pose] = int(poses.get(pose, 0)) + 1
			var want := BodyPose.FLIP_TUCK if kind == "flip" else BodyPose.AIR_IDLE
			if pose == BodyPose.FLIP_TUCK:
				out["tuck_frames"] = int(out["tuck_frames"]) + 1
			if not an.blending() and _pose_distance(want) < 0.02 and pose == want:
				out["reached"] = true
			if an.blending():
				out["blend_seen"] = true
			if pose == BodyPose.REST:
				out["pose_ok"] = false
		elif not _player.pov_cam_active():
			if _player.body_pose() != BodyPose.REST:
				out["live_pose_leak"] = true
		await physics_frame
		guard += 1
	out["end_base"] = _is_base_pose()
	out["end_rest"] = _player.body_pose() == BodyPose.REST
	return out


func _shoot() -> bool:
	var t := _target()
	if t == null:
		return false
	_player.aim_at_world(t.aim_point())
	return _player.fire_sniper()


func _test_after_kill_idle(id: String) -> void:
	await _airborne(4)
	_player.kit_trick_pressed(id)
	for _i in int(TrickCatalog.duration(id) * 60.0 * 0.55):
		await physics_frame
	var fired := _shoot()
	var r := await _watch("prop")
	_expect(fired and bool(r["replayed"]) and int(r["third_frames"]) > 5, "FT26A %s kill shows third person after the kill (frames=%d)" % [id, int(r["third_frames"])])
	_expect(bool(r["reached"]) and bool(r["pose_ok"]), "FT26A %s the body reaches the relaxed air pose in third person (poses=%s)" % [id, r["poses"]])
	_expect(bool(r["blend_seen"]), "FT26A %s the pose blends in instead of snapping" % id)
	_expect(bool(r["end_base"]) and bool(r["end_rest"]), "FT26A %s after the replay the body is back in its imported pose" % id)


func _test_third_person_prop_idle(id: String) -> void:
	await _airborne(4)
	_player.kit_trick_pressed(id)
	for _i in int(TrickCatalog.duration(id) * 60.0 * 0.55):
		await physics_frame
	var fired := _shoot()
	var r := await _watch("prop")
	_expect(fired and bool(r["replayed"]) and int(r["third_frames"]) > 5, "FT26A %s kill shows third person during the trick (frames=%d)" % [id, int(r["third_frames"])])
	_expect(bool(r["reached"]) and int(r["tuck_frames"]) == 0, "FT26A %s the body uses the relaxed air pose during the prop trick (poses=%s)" % [id, r["poses"]])
	_expect(bool(r["end_base"]), "FT26A %s after the replay the body is back in its imported pose" % id)


func _test_flip_tuck(id: String) -> void:
	await _airborne(4)
	_player.flip_pressed(id == "frontflip")
	for _i in 60:
		await physics_frame
	var fired := _shoot()
	var r := await _watch("flip")
	_expect(fired and bool(r["replayed"]) and int(r["third_frames"]) > 5, "FT26A %s kill shows third person (frames=%d)" % [id, int(r["third_frames"])])
	_expect(int(r["tuck_frames"]) > 3, "FT26A %s the body tucks during the flip (tuck frames=%d poses=%s)" % [id, int(r["tuck_frames"]), r["poses"]])
	var poses: Dictionary = r["poses"]
	_expect(bool(r["end_base"]) and bool(r["end_rest"]), "FT26A %s after the replay the body is back in its imported pose" % id)


func _test_skip_resets() -> void:
	await _airborne(4)
	_player.flip_pressed(true)
	for _i in 60:
		await physics_frame
	_shoot()
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	guard = 0
	while _player.is_replaying() and not _player.third_person_body_shown() and guard < 1000:
		await physics_frame
		guard += 1
	for _i in 12:
		await physics_frame
	var posed := not _is_base_pose()
	_player.stop_replay()
	await physics_frame
	_expect(posed, "FT26A skipping: the body was posed in third person before the skip")
	_expect(_is_base_pose() and _player.body_pose() == BodyPose.REST, "FT26A skipping mid third person puts the body back in its imported pose")
	_expect(_body_shadows_only(), "FT26A skipping mid third person hides the body again")


func _test_character_swap() -> void:
	_player.apply_character("ace_partner")
	await process_frame
	var an := _player.body_animator()
	var sk := _player_skeleton()
	_expect(an != null and an.ready_ok and an.skeleton == sk, "FT26A changing to Ace Partner rebuilds the animator on her skeleton")
	await _airborne(4)
	_player.kit_trick_pressed("coffee_sip")
	for _i in int(TrickCatalog.duration("coffee_sip") * 60.0 * 0.55):
		await physics_frame
	var fired := _shoot()
	var r := await _watch("prop")
	_expect(fired and bool(r["reached"]), "FT26A Ace Partner reaches the relaxed air pose in third person (poses=%s)" % [r["poses"]])
	_expect(bool(r["end_base"]), "FT26A Ace Partner is back in her imported pose after the replay")
	_player.apply_character("arcade_ace")
	await process_frame


func _view() -> Camera3D:
	return root.get_camera_3d()


func _body_shadows_only() -> bool:
	var body := _player._body as Node
	if body == null:
		return false
	for n in body.find_children("*", "GeometryInstance3D", true, false):
		if (n as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			return false
	return true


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
