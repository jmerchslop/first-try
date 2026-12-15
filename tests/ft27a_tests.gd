extends SceneTree

## FT27A: a flip earlier in the same fall still gets its third-person killcam moment, even when the kill
## comes long after the flip. Before this, the flip only counted for 0.60 s after it ended.

const PROFILE_PATH := "user://ft27a_profile.cfg"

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
	_test_picker()
	_test_late_helpers()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	_eye = _player.get_node("CameraPivot/Camera3D") as Camera3D
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	await _test_late_flip("frontflip", 130)
	await _test_late_flip("backflip", 130)
	await _test_late_flip("frontflip", 80)
	await _test_flip_then_late_prop()
	await _test_no_flip_still_plain()
	await _test_close_flip_unchanged()
	_expect(_view() == _eye, "FT27A at the end the eyes are current")
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT27A the live profile file is left alone")
	print("FT27A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _fr(kit: String, flip: String, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for _i in count:
		out.append({"kit_id": kit, "flip_id": flip})
	return out


func _cat(parts: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part in parts:
		out.append_array(part)
	return out


func _test_picker() -> void:
	var late := _cat([_fr("", "", 5), _fr("", "frontflip", 36), _fr("", "", 40)])
	_expect(KillcamPov.pick_trick(late, late.size() - 1) == "frontflip", "FT27A a flip that ended 40 frames before the kill still owns the killcam")
	var very_late := _cat([_fr("", "", 5), _fr("", "backflip", 36), _fr("", "", 100)])
	_expect(KillcamPov.pick_trick(very_late, very_late.size() - 1) == "backflip", "FT27A a flip that ended 100 frames before the kill still owns the killcam")
	var edge := _cat([_fr("", "frontflip", 10), _fr("", "", 36)])
	_expect(KillcamPov.pick_trick(edge, edge.size() - 1) == "frontflip", "FT27A the 36-frame rule still picks a flip that just ended")
	var none := _cat([_fr("", "", 120)])
	_expect(KillcamPov.pick_trick(none, 119) == "", "FT27A no trick still means no POV trick")
	var prop_late := _cat([_fr("selfie", "", 20), _fr("", "", 90)])
	_expect(KillcamPov.pick_trick(prop_late, prop_late.size() - 1) == "", "FT27A a prop trick long before the kill still does not count")
	var flip_then_prop := _cat([_fr("", "frontflip", 20), _fr("", "", 10), _fr("selfie", "", 20), _fr("", "", 10)])
	_expect(KillcamPov.pick_trick(flip_then_prop, flip_then_prop.size() - 1) == "selfie", "FT27A a recent prop trick still beats an older flip")
	var flip_then_old_prop := _cat([_fr("", "backflip", 20), _fr("", "", 10), _fr("selfie", "", 20), _fr("", "", 80)])
	_expect(KillcamPov.pick_trick(flip_then_old_prop, flip_then_old_prop.size() - 1) == "backflip", "FT27A a flip counts when the only other trick is a prop that was also long ago")
	var two := _cat([_fr("", "frontflip", 10), _fr("", "", 5), _fr("", "backflip", 10), _fr("", "", 80)])
	_expect(KillcamPov.pick_trick(two, two.size() - 1) == "backflip", "FT27A the latest flip wins when there are two")


func _test_late_helpers() -> void:
	var late := _cat([_fr("", "", 5), _fr("", "frontflip", 36), _fr("", "", 40)])
	var kill := late.size() - 1
	_expect(KillcamPov.late_third_end(late, kill, "frontflip") == 40 + KillcamPov.LATE_FLIP_HOLD_FRAMES and KillcamPov.LATE_FLIP_HOLD_FRAMES == 12, "FT27A a late flip's third-person moment ends 12 frames after the flip") # API
	var near := _cat([_fr("", "", 5), _fr("", "frontflip", 36), _fr("", "", 10)])
	_expect(KillcamPov.late_third_end(near, near.size() - 1, "frontflip") == -1, "FT27A a flip that just ended keeps the normal third person until the kill") # API
	var w_in := KillcamPov.third_weight(20.0, 5, 80, "third_person", 52) # API
	_expect(w_in == 1.0, "FT27A a late flip is third person while it plays") # API
	_expect(KillcamPov.third_weight(52.0 + 8.0, 5, 80, "third_person", 52) == 0.0 and KillcamPov.third_weight(70.0, 5, 80, "third_person", 52) == 0.0, "FT27A a late flip hands back to the eyes before the kill") # API
	var blend := KillcamPov.third_weight(56.0, 5, 80, "third_person", 52) # API
	_expect(blend > 0.0 and blend < 1.0, "FT27A the hand-back is a smooth 8-frame blend") # API
	_expect(KillcamPov.third_weight(90.0, 5, 80, "third_person", 52) == 0.0, "FT27A after the kill a late flip stays in the eyes, no jump back to third person") # API
	_expect(KillcamPov.third_weight(30.0, 5, 40, "third_person") == 1.0 and KillcamPov.third_weight(60.0, 5, 40, "third_person") == 0.0, "FT27A the normal third_weight rules are unchanged without a late end")


## Runs one kill and records what the replay did.
func _watch(id: String) -> Dictionary:
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	var out := {"replayed": _player.is_replaying(), "pov": _player.pov_trick(), "sig": _player.pov_signature(),
		"flip_third": 0, "flip_total": 0, "flip_turned": false, "aim_eyes": 0, "aim_total": 0,
		"after_third": 0, "after_third_far": 0, "cams": {}}
	var frames: Array = _player._replay_frames
	var kill := _player.replay_kill_frame()
	var first := -1
	var last := -1
	for i in frames.size():
		if i <= kill and str(frames[i].get("flip_id", "")) == id:
			if first < 0:
				first = i
			last = i
	out["first"] = first
	out["last"] = last
	out["kill"] = kill
	guard = 0
	while _player.is_replaying() and guard < 3000:
		var index := _player.replay_index()
		var view := _view()
		var cams: Dictionary = out["cams"]
		cams[view.name] = int(cams.get(view.name, 0)) + 1
		var third := view == _player.pov_cam_node()
		if first >= 0 and index >= first + KillcamPov.BLEND_FRAMES and index <= last:
			out["flip_total"] = int(out["flip_total"]) + 1
			if third:
				out["flip_third"] = int(out["flip_third"]) + 1
				if _player._body != null and absf(_player._body.rotation.x) > 0.8 and _player.third_person_body_shown():
					out["flip_turned"] = true
		if last >= 0 and index >= last + 12 + KillcamPov.BLEND_FRAMES + 2 and index < kill - 1:
			out["aim_total"] = int(out["aim_total"]) + 1
			if not third:
				out["aim_eyes"] = int(out["aim_eyes"]) + 1
		if index > kill + 1 and third:
			out["after_third"] = int(out["after_third"]) + 1
		if index > kill + KillcamPov.BLEND_FRAMES + 2 and third:
			out["after_third_far"] = int(out["after_third_far"]) + 1
		await physics_frame
		guard += 1
	out["end_eye"] = _view() == _eye
	out["end_body_hidden"] = _body_shadows_only() and not _player.third_person_body_shown()
	return out


func _test_late_flip(id: String, wait_frames: int) -> void:
	await _airborne(4)
	_player.flip_pressed(id == "frontflip")
	for _i in wait_frames:
		await physics_frame
	var airborne := _player.get_clip().state == ClipState.State.AIRBORNE
	var fired := _shoot()
	var r := await _watch(id)
	var tag := "FT27A %s kill %d frames after the flip started" % [id.to_upper(), wait_frames]
	_expect(airborne and fired and bool(r["replayed"]), "%s: the kill happened in the air and replayed" % tag)
	_expect(str(r["pov"]) == id and str(r["sig"]) == "third_person", "%s: the killcam picks the flip in third person (pov=%s)" % [tag, r["pov"]])
	_expect(int(r["flip_total"]) > 10 and int(r["flip_third"]) == int(r["flip_total"]), "%s: the whole flip plays in third person (%d of %d frames)" % [tag, r["flip_third"], r["flip_total"]])
	_expect(bool(r["flip_turned"]), "%s: the body turns through the flip" % tag)
	_expect(int(r["aim_total"]) == 0 or int(r["aim_eyes"]) == int(r["aim_total"]), "%s: the aim and the kill are back in the eyes (%d of %d)" % [tag, r["aim_eyes"], r["aim_total"]])
	_expect(int(r["after_third"]) == 0, "%s: after the kill the camera stays in the eyes" % tag)
	_expect(bool(r["end_eye"]) and bool(r["end_body_hidden"]), "%s: the replay ends in the eyes with the body hidden" % tag)


func _test_flip_then_late_prop() -> void:
	await _airborne(4)
	_player.flip_pressed(true)
	for _i in 40:
		await physics_frame
	_player.kit_trick_pressed("selfie")
	var guard := 0
	while _player.kit_trick_active() and guard < 200:
		await physics_frame
		guard += 1
	var airborne := _player.get_clip().state == ClipState.State.AIRBORNE
	var fired := _shoot()
	var r := await _watch("frontflip")
	_expect(airborne and fired and bool(r["replayed"]) and str(r["pov"]) == "selfie", "FT27A a flip then a SELFIE right before the kill still uses the SELFIE camera (pov=%s, airborne=%s)" % [r["pov"], airborne])


func _test_no_flip_still_plain() -> void:
	await _airborne(4)
	for _i in 100:
		await physics_frame
	var fired := _shoot()
	var r := await _watch("frontflip")
	var cams: Dictionary = r["cams"]
	_expect(fired and bool(r["replayed"]) and str(r["pov"]) == "" and cams.size() == 1 and cams.has("Camera3D"), "FT27A a kill with no flip stays a plain eyes killcam")


func _test_close_flip_unchanged() -> void:
	await _airborne(4)
	_player.flip_pressed(false)
	for _i in 60:
		await physics_frame
	var fired := _shoot()
	var r := await _watch("backflip")
	_expect(fired and bool(r["replayed"]) and str(r["pov"]) == "backflip" and int(r["flip_third"]) == int(r["flip_total"]) and int(r["flip_total"]) > 10, "FT27A a kill soon after the flip keeps the old third-person killcam (pov=%s)" % r["pov"])
	_expect(int(r["after_third_far"]) == 0 and bool(r["end_eye"]), "FT27A the close-flip killcam still ends in the eyes")


func _view() -> Camera3D:
	return _player.get_viewport().get_camera_3d()


func _target() -> TargetDummy:
	for n in get_nodes_in_group("targets"):
		if n is TargetDummy and not (n as TargetDummy).is_down():
			return n
	return null


func _shoot() -> bool:
	var t := _target()
	if t == null:
		return false
	_player.aim_at_world(t.aim_point())
	return _player.fire_sniper()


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


func _body_shadows_only() -> bool:
	var body := _player._body as Node
	if body == null:
		return true
	return _shadows_only(body)


func _shadows_only(node: Node) -> bool:
	if node is GeometryInstance3D and (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	for child in node.get_children():
		if not _shadows_only(child):
			return false
	return true


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print(("PASS " if ok else "FAIL ") + label)
