extends SceneTree

## FT24C1: the killcam replays the prop trick or flip, and switches between the eyes and a
## third-person camera in front of the player, using the trick's preferred_killcam_pov.

const PROFILE_PATH := "user://ft24c1_profile.cfg"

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
	_test_weights()
	_test_catalog_povs()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	_eye = _player.get_node("CameraPivot/Camera3D") as Camera3D
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	await _test_first_person_trick("coffee_sip")
	await _test_first_person_trick("autograph")
	await _test_first_person_trick("handheld")
	await _test_third_person_trick("selfie")
	await _test_third_person_trick("fushigi")
	await _test_third_person_trick("defib_charge")
	await _test_flip("frontflip")
	await _test_flip("backflip")
	await _test_right_after()
	await _test_too_late()
	await _test_plain_kill()
	await _test_skip_mid_third()
	await _test_knife_follow_untouched()
	_expect(_view() == _eye and _body_shadows_only() and not _player.third_person_body_shown(), "FT24C1 at the end the eyes are current and the body is shadows-only again")
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT24C1 the live profile file is left alone")
	print("FT24C1_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _frames(ids: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in ids:
		out.append({"kit_id": str(id), "flip_id": ""})
	return out


func _test_picker() -> void:
	var f := _frames(["", "", "coffee_sip", "coffee_sip", "coffee_sip", "", "", ""])
	_expect(KillcamPov.pick_trick(f, 5) == "coffee_sip", "FT24C1 a trick that ended 2 frames before the kill owns the killcam")
	_expect(KillcamPov.trick_start(f, 5, "coffee_sip") == 2, "FT24C1 trick_start finds the first frame of that run")
	_expect(KillcamPov.pick_trick(f, 4) == "coffee_sip", "FT24C1 a trick running at the kill owns the killcam")
	var late: Array = []
	for _i in 3:
		late.append("selfie")
	for _i in 40:
		late.append("")
	_expect(KillcamPov.pick_trick(_frames(late), 42) == "", "FT24C1 a trick that ended 40 frames before the kill does not count")
	var edge: Array = []
	for _i in 3:
		edge.append("selfie")
	for _i in 36:
		edge.append("")
	_expect(KillcamPov.pick_trick(_frames(edge), 38) == "selfie" and KillcamPov.RIGHT_AFTER_FRAMES == 36, "FT24C1 a trick that ended exactly 36 frames (0.60 s) before the kill still counts")
	var two := _frames(["yoyo", "yoyo", "", "selfie", "selfie", ""])
	_expect(KillcamPov.pick_trick(two, 5) == "selfie", "FT24C1 the latest trick wins when two tricks are in the replay")
	var flip: Array[Dictionary] = [{"kit_id": "", "flip_id": ""}, {"kit_id": "", "flip_id": "backflip"}, {"kit_id": "", "flip_id": "backflip"}, {"kit_id": "", "flip_id": ""}]
	_expect(KillcamPov.pick_trick(flip, 3) == "backflip" and KillcamPov.trick_start(flip, 3, "backflip") == 1, "FT24C1 flips count as tricks")
	_expect(KillcamPov.pick_trick(_frames(["", "", ""]), 2) == "", "FT24C1 no trick means no POV trick")
	_expect(KillcamPov.BLEND_FRAMES == 8, "FT24C1 the camera switch takes 8 frames")


func _test_weights() -> void:
	# Trick starts at frame 10, kill at frame 40.
	_expect(KillcamPov.third_weight(5.0, 10, 40, "third_person") == 0.0, "FT24C1 before the trick the view is the eyes")
	_expect(KillcamPov.third_weight(30.0, 10, 40, "third_person") == 1.0, "FT24C1 a third-person trick is third person during the trick")
	_expect(KillcamPov.third_weight(30.0, 10, 40, "first_person") == 0.0, "FT24C1 a first-person trick stays in the eyes during the trick")
	_expect(KillcamPov.third_weight(60.0, 10, 40, "third_person") == 0.0, "FT24C1 after the kill a third-person trick bounces to the eyes")
	_expect(KillcamPov.third_weight(60.0, 10, 40, "first_person") == 1.0, "FT24C1 after the kill a first-person trick bounces to third person")
	var mid := KillcamPov.third_weight(14.0, 10, 40, "third_person")
	_expect(mid > 0.0 and mid < 1.0, "FT24C1 the switch into the signature view is a smooth blend")
	var back := KillcamPov.third_weight(44.0, 10, 40, "third_person")
	_expect(back > 0.0 and back < 1.0, "FT24C1 the switch after the kill is a smooth blend")
	_expect(KillcamPov.third_weight(30.0, -1, 40, "third_person") == 0.0, "FT24C1 with no trick the weight stays at the eyes")
	_expect(KillcamPov.third_offset().is_equal_approx(Vector3(0.0, 1.8, -3.4)), "FT24C1 the third-person camera sits 3.4 m in front and 1.8 m up")


func _test_catalog_povs() -> void:
	var want := {"frontflip": "third_person", "backflip": "third_person", "coffee_sip": "first_person", "defib_charge": "third_person", "fushigi": "third_person", "yoyo": "third_person", "selfie": "third_person", "autograph": "first_person", "cereal_eat": "first_person", "handheld": "first_person", "blunt_roll": "third_person"}
	var ok := true
	for id in want.keys():
		if KillcamPov.preferred(str(id)) != str(want[id]):
			ok = false
	_expect(ok and want.size() == 11, "FT24C1 every trick keeps its catalog preferred_killcam_pov")


## Runs one kill and records what the replay did.
func _watch_replay() -> Dictionary:
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	var out := {"replayed": _player.is_replaying(), "pov": _player.pov_trick(), "sig": _player.pov_signature(),
		"kit_frames": 0, "kit_eyes_frames": 0, "sig_frames": 0, "sig_ok": true, "after_frames": 0, "after_ok": true,
		"before_frames": 0, "before_ok": true, "body_ok": true, "gun_hidden_ok": true, "cams": {}, "flip_turned": false,
		"prop_third_frames": 0}
	guard = 0
	while _player.is_replaying() and guard < 3000:
		var index := _player.replay_index()
		var kill := _player.replay_kill_frame()
		var view := _view()
		var cams: Dictionary = out["cams"]
		cams[view.name] = int(cams.get(view.name, 0)) + 1
		var w := _player.pov_weight()
		var kit := _player.replay_kit_id()
		if kit != "":
			out["kit_frames"] = int(out["kit_frames"]) + 1
			if view == _eye:
				out["kit_eyes_frames"] = int(out["kit_eyes_frames"]) + 1
		var fr: Dictionary = _player._replay_frame
		if absf(float(fr.get("flip_offset", 0.0))) > 1.0 and _player._body != null and _player.third_person_body_shown():
			if absf(_player._body.rotation.x) > 0.8:
				out["flip_turned"] = true
		if _player.pov_trick() != "":
			var start: int = _player._pov_trick_start
			if index < start - 1:
				out["before_frames"] = int(out["before_frames"]) + 1
				if view != _eye:
					out["before_ok"] = false
			var sig_third := _player.pov_signature() == "third_person"
			if index >= start + KillcamPov.BLEND_FRAMES and index < kill:
				out["sig_frames"] = int(out["sig_frames"]) + 1
				var want_third := sig_third
				if (view == _player.pov_cam_node()) != want_third:
					out["sig_ok"] = false
					if not out.has("bad"):
						out["bad"] = "idx %d start %d kill %d view %s w %.2f kit %s cursor %.2f on %s frac_speed %.2f" % [index, start, kill, view.name, w, kit, _player._replay_cursor, _player.pov_cam_active(), _player.replay_speed()]
				if want_third and kit != "":
					var prop := _player.prop_node(kit)
					if prop != null and prop.is_visible_in_tree():
						out["prop_third_frames"] = int(out["prop_third_frames"]) + 1
			if index >= kill + KillcamPov.BLEND_FRAMES + 1:
				out["after_frames"] = int(out["after_frames"]) + 1
				if (view == _player.pov_cam_node()) == sig_third:
					out["after_ok"] = false
		if _player.pov_cam_active():
			if not _player.third_person_body_shown() or _body_shadows_only():
				out["body_ok"] = false
			if _player._rifle.visible or _player._pistol.visible or _player._gadget.visible:
				out["gun_hidden_ok"] = false
		await physics_frame
		guard += 1
	out["end_eye"] = _view() == _eye
	out["end_body_hidden"] = _body_shadows_only() and not _player.third_person_body_shown()
	out["end_pov_off"] = not _player.pov_cam_active() and _player.pov_trick() == ""
	return out


func _shoot() -> bool:
	var t := _target()
	if t == null:
		return false
	_player.aim_at_world(t.aim_point())
	return _player.fire_sniper()


func _test_first_person_trick(id: String) -> void:
	await _airborne(4)
	_player.kit_trick_pressed(id)
	var two := TrickCatalog.is_two_hand(id)
	var n := int(TrickCatalog.duration(id) * 60.0 * (0.55 if not two else 1.0)) + (6 if two else 0)
	for _i in n:
		await physics_frame
	var fired := _shoot()
	var r := await _watch_replay()
	var tag := "FT24C1 %s" % id.to_upper()
	_expect(fired and bool(r["replayed"]) and str(r["pov"]) == id and str(r["sig"]) == "first_person", "%s kill picks %s with a first-person signature (pov=%s sig=%s)" % [tag, id, r["pov"], r["sig"]])
	_expect(int(r["kit_frames"]) > 5 and int(r["kit_eyes_frames"]) > 5, "%s the replay shows the prop and hands in the eyes (kit frames=%d)" % [tag, r["kit_frames"]])
	_expect(int(r["sig_frames"]) > 3 and bool(r["sig_ok"]), "%s during the trick the killcam stays in the eyes (sig frames=%d bad=%s)" % [tag, r["sig_frames"], r.get("bad", "")])
	_expect(int(r["after_frames"]) > 3 and bool(r["after_ok"]), "%s after the kill the killcam bounces to third person (frames=%d)" % [tag, r["after_frames"]])
	_expect(bool(r["body_ok"]) and bool(r["gun_hidden_ok"]), "%s third person shows the body and hides the gun" % tag)
	_expect(bool(r["end_eye"]) and bool(r["end_body_hidden"]) and bool(r["end_pov_off"]), "%s the replay ends in the eyes with the body hidden" % tag)


func _test_third_person_trick(id: String) -> void:
	await _airborne(4)
	_player.kit_trick_pressed(id)
	var two := TrickCatalog.is_two_hand(id)
	var n := int(TrickCatalog.duration(id) * 60.0 * (0.55 if not two else 1.0)) + (6 if two else 0)
	for _i in n:
		await physics_frame
	var fired := _shoot()
	var r := await _watch_replay()
	var tag := "FT24C1 %s" % id.to_upper()
	_expect(fired and bool(r["replayed"]) and str(r["pov"]) == id and str(r["sig"]) == "third_person", "%s kill picks %s with a third-person signature (pov=%s sig=%s)" % [tag, id, r["pov"], r["sig"]])
	_expect(int(r["before_frames"]) > 0 and bool(r["before_ok"]), "%s before the trick the killcam is in the eyes" % tag)
	_expect(int(r["sig_frames"]) > 3 and bool(r["sig_ok"]), "%s during the trick the killcam is third person (frames=%d)" % [tag, r["sig_frames"]])
	_expect(int(r["prop_third_frames"]) > 0, "%s the prop stays visible in third person" % tag)
	_expect(int(r["after_frames"]) > 3 and bool(r["after_ok"]), "%s after the kill the killcam bounces back to the eyes (frames=%d)" % [tag, r["after_frames"]])
	_expect(bool(r["body_ok"]) and bool(r["gun_hidden_ok"]), "%s third person shows the body and hides the gun" % tag)
	_expect(bool(r["end_eye"]) and bool(r["end_body_hidden"]) and bool(r["end_pov_off"]), "%s the replay ends in the eyes with the body hidden" % tag)


func _test_flip(id: String) -> void:
	await _airborne(4)
	_player.flip_pressed(id == "frontflip")
	for _i in 60:
		await physics_frame
	var fired := _shoot()
	var r := await _watch_replay()
	var tag := "FT24C1 %s" % id.to_upper()
	_expect(fired and bool(r["replayed"]) and str(r["pov"]) == id and str(r["sig"]) == "third_person", "%s kill picks %s in third person (pov=%s)" % [tag, id, r["pov"]])
	_expect(int(r["sig_frames"]) > 3 and bool(r["sig_ok"]) and bool(r["flip_turned"]), "%s the body turns through the flip in third person" % tag)
	_expect(int(r["after_frames"]) > 3 and bool(r["after_ok"]), "%s after the kill the killcam bounces back to the eyes" % tag)
	_expect(bool(r["end_eye"]) and bool(r["end_body_hidden"]) and _player._body.transform.is_equal_approx(Transform3D.IDENTITY), "%s the replay ends in the eyes with the body upright and hidden" % tag)


func _test_right_after() -> void:
	await _airborne(4)
	_player.kit_trick_pressed("selfie")
	var guard := 0
	while _player.kit_trick_active() and guard < 200:
		await physics_frame
		guard += 1
	for _i in 18:
		await physics_frame
	var fired := _shoot()
	var r := await _watch_replay()
	_expect(fired and str(r["pov"]) == "selfie", "FT24C1 a kill 0.30 s after SELFIE ends still uses the SELFIE camera (pov=%s)" % r["pov"])


func _test_too_late() -> void:
	await _airborne(4)
	_player.kit_trick_pressed("selfie")
	var guard := 0
	while _player.kit_trick_active() and guard < 200:
		await physics_frame
		guard += 1
	for _i in 50:
		await physics_frame
	var fired := _shoot()
	var r := await _watch_replay()
	var cams: Dictionary = r["cams"]
	_expect(fired and bool(r["replayed"]) and str(r["pov"]) == "" and not cams.has("PovCam"), "FT24C1 a kill 0.83 s after SELFIE ends is a normal first-person killcam (pov=%s)" % r["pov"])


func _test_plain_kill() -> void:
	await _airborne(4)
	for _i in 10:
		await physics_frame
	var fired := _shoot()
	var r := await _watch_replay()
	var cams: Dictionary = r["cams"]
	_expect(fired and bool(r["replayed"]) and str(r["pov"]) == "" and cams.size() == 1 and cams.has("Camera3D"), "FT24C1 a plain kill with no trick stays in the eyes the whole replay")
	_expect(int(r["kit_frames"]) == 0 and bool(r["end_body_hidden"]), "FT24C1 a plain kill shows no prop and leaves the body hidden")


func _test_skip_mid_third() -> void:
	await _airborne(4)
	_player.kit_trick_pressed("selfie")
	for _i in 24:
		await physics_frame
	_shoot()
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	guard = 0
	while _player.is_replaying() and not _player.pov_cam_active() and guard < 600:
		await physics_frame
		guard += 1
	var was_third := _player.pov_cam_active() and _view() == _player.pov_cam_node()
	_player.stop_replay()
	await process_frame
	_expect(was_third and not _player.is_replaying() and _view() == _eye and _body_shadows_only() and _player._rifle.visible, "FT24C1 skipping in the middle of third person returns to the eyes, hides the body and shows the rifle")
	_player.teleport_to_drop(4)
	for _i in 8:
		await physics_frame
	_expect(_view() == _eye and _body_shadows_only(), "FT24C1 R after the skip is the normal view")


func _test_knife_follow_untouched() -> void:
	await _airborne(4)
	_player.kit_trick_pressed("selfie")
	for _i in 20:
		await physics_frame
	# Let the selfie finish so the throw is allowed, then throw a knife for the kill.
	var guard := 0
	while _player.kit_trick_active() and guard < 200:
		await physics_frame
		guard += 1
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_aim_arc(_target())
	_player.throw_knife()
	guard = 0
	var live := _player.thrown_knife_node()
	while live != null and live.is_flying() and guard < 180:
		await physics_frame
		guard += 1
	var r := await _watch_replay()
	var cams: Dictionary = r["cams"]
	_expect(bool(r["replayed"]) and _player.tape_chain_text().contains("KNIFE KILL"), "FT24C1 a knife kill after SELFIE is a KNIFE KILL (tape=%s)" % _player.tape_chain_text())
	_expect(str(r["pov"]) == "" and not cams.has("PovCam") and cams.has("KnifeCam"), "FT24C1 a knife-follow killcam keeps FT19B and never uses PovCam (cams=%s)" % str(cams.keys()))


func _aim_arc(target: TargetDummy) -> void:
	var eye := _player.global_position + Vector3(0.0, 1.6, 0.0)
	var gap := target.global_position - eye
	var t := Vector2(gap.x, gap.z).length() / 22.0
	for _i in 5:
		var lift := 0.5 * 9.8 * t * t
		t = eye.distance_to(target.global_position + Vector3(0.0, lift, 0.0)) / ThrownKnife.SPEED_MPS
	_player.aim_at_world(target.global_position + Vector3(0.0, 0.5 * 9.8 * t * t, 0.0))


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


func _view() -> Camera3D:
	return _player.get_viewport().get_camera_3d()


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
	print(("PASS " if ok else "FAIL ") + label)
