extends SceneTree

## FT27C: in the third-person killcam the body holds a rifle: right hand on the grip, left hand on the forend,
## on both bodies, with no stretched arms. A one-hand trick keeps the rifle in the right hand. A two-hand
## trick stows it. The first-person gun and gloves stay hidden from the third-person camera.

const PROFILE_PATH := "user://ft27c_profile.cfg"
const CHARACTERS := ["arcade_ace", "ace_partner"]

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
	_test_placement()
	_test_wanted()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	_eye = _player.get_node("CameraPivot/Camera3D") as Camera3D
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	for ch in CHARACTERS:
		_player.apply_character(ch)
		await process_frame
		await _test_grips_match_the_arms(ch)
		await _test_flip_holds_rifle(ch, "frontflip")
		await _test_flip_holds_rifle(ch, "backflip")
		await _test_one_hand_trick(ch, "selfie")
		await _test_one_hand_trick(ch, "fushigi")
		await _test_two_hand_trick(ch, "defib_charge")
		await _test_two_hand_trick(ch, "blunt_roll")
		await _test_first_person_trick_kill(ch)
	_expect(_view() == _eye, "FT27C at the end the eyes are current")
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT27C the live profile file is left alone")
	print("FT27C_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_placement() -> void:
	for k in [1.0, 0.7144]:
		var p := BodyRifle.placement(k) # API
		var fists: Dictionary = p["fists"] # API
		var rifle: Transform3D = (fists["Right"] as Transform3D) * (p["rifle_in_right_fist"] as Transform3D) # API
		var s := float(p["scale"]) # API
		var right_point := rifle * (BodyRifle.RIGHT_GRIP_ORIGIN * s) # API
		var left_point := rifle * (BodyRifle.RIGHT_GRIP_ORIGIN.lerp(BodyRifle.LEFT_GRIP_ORIGIN, BodyRifle.LEFT_HAND_ALONG) * s) # API
		_expect(is_equal_approx(s, BodyRifle.RIFLE_SCALE * k) and BodyRifle.RIFLE_SCALE == 0.85, "FT27C the third-person rifle is 0.85 of the gun times the body's arm scale (k=%.2f)" % k) # API
		_expect(right_point.distance_to((fists["Right"] as Transform3D).origin) < 0.001 and left_point.distance_to((fists["Left"] as Transform3D).origin) < 0.001, "FT27C the right fist sits on the grip and the left fist on the forend (k=%.2f)" % k) # API
		_expect(is_equal_approx((fists["Right"] as Transform3D).basis.determinant(), 1.0) and is_equal_approx((fists["Left"] as Transform3D).basis.determinant(), 1.0), "FT27C the fist targets carry no scale (k=%.2f)" % k) # API
		_expect(((fists["Right"] as Transform3D).origin - BodyRifle.RIGHT_FIST * k).length() < 0.0001, "FT27C the right fist target scales with the arm length (k=%.2f)" % k) # API


func _test_wanted() -> void:
	var f := {"rifle_on": true}
	_expect(BodyRifle.wanted(f, "") and BodyRifle.wanted(f, "selfie") and BodyRifle.wanted(f, "coffee_sip"), "FT27C the rifle is carried with no trick and with one-hand tricks") # API
	_expect(not BodyRifle.wanted(f, "defib_charge") and not BodyRifle.wanted(f, "blunt_roll") and not BodyRifle.wanted(f, "handheld"), "FT27C a two-hand trick stows the rifle") # API
	_expect(not BodyRifle.wanted({"pistol_on": true}, "") and not BodyRifle.wanted({"gadget_on": true}, "") and not BodyRifle.wanted({}, ""), "FT27C the pistol, the knife and an empty frame do not carry the rifle") # API


func _test_grips_match_the_arms(ch: String) -> void:
	var rifle: Node3D = _player._rifle
	var sk := _find_skel(_player._arms)
	var ok := sk != null and BodyHold.has_hands(sk)
	var worst := 0.0
	if ok:
		var to_rifle := rifle.global_transform.affine_inverse() * sk.global_transform
		for side in ["Left", "Right"]:
			var f: Transform3D = to_rifle * sk.get_bone_global_pose(sk.find_bone(side + "Hand")) * BodyHold.grip_frame(sk, side)
			var want := BodyRifle.LEFT_GRIP_ORIGIN if side == "Left" else BodyRifle.RIGHT_GRIP_ORIGIN # API
			worst = maxf(worst, f.origin.distance_to(want))
	_expect(ok and worst < 0.01, "FT27C %s the stored grip points match where the first-person gloves hold the gun (worst %.4f m)" % [ch, worst]) # API


## Plays one kill and samples every frame where the third-person camera is fully on and the hold is fully blended in.
func _watch(arm_check: bool) -> Dictionary:
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	var out := {"replayed": _player.is_replaying(), "pov": _player.pov_trick(), "samples": 0, "rifle_seen": 0, "rifle_hidden_seen": 0,
		"fp_ok": true, "right_err": 0.0, "left_err": 0.0, "bone_err": 0.0, "scale_ok": true, "kit_samples": 0, "kit_rifle": 0, "left_free": 0, "kit_left_free": 0}
	var an := _player.body_animator()
	guard = 0
	while _player.is_replaying() and guard < 3000:
		var third := _player.pov_cam_active() and _view() == _player.pov_cam_node() and _player.pov_weight() > 0.95
		if third and an.hold_weight > 0.999 and not an.blending():
			out["samples"] = int(out["samples"]) + 1
			var rifle := _player.get("_third_rifle") as Node3D
			var kit := _player.replay_kit_id() != ""
			if kit:
				out["kit_samples"] = int(out["kit_samples"]) + 1
				if rifle != null and rifle.visible:
					out["kit_rifle"] = int(out["kit_rifle"]) + 1
			if rifle != null and rifle.visible:
				out["rifle_seen"] = int(out["rifle_seen"]) + 1
				_measure(out, rifle, an, arm_check, kit)
			else:
				out["rifle_hidden_seen"] = int(out["rifle_hidden_seen"]) + 1
			if _player._rifle.visible or (_player._arms != null and (_player._arms as Node3D).is_visible_in_tree()):
				out["fp_ok"] = false
		await physics_frame
		guard += 1
	out["end_ok"] = _view() == _eye and _player._rifle.visible and (_player.get("_third_rifle") == null or not (_player.get("_third_rifle") as Node3D).visible)
	return out


func _measure(out: Dictionary, rifle: Node3D, an: BodyAnimator, arm_check: bool, kit: bool) -> void:
	var sk := an.skeleton
	var sk_global := sk.global_transform
	var s := BodyRifle.RIFLE_SCALE * an.arm_scale # API
	var right_world := rifle.global_transform * BodyRifle.RIGHT_GRIP_ORIGIN # API
	var left_world := rifle.global_transform * BodyRifle.RIGHT_GRIP_ORIGIN.lerp(BodyRifle.LEFT_GRIP_ORIGIN, BodyRifle.LEFT_HAND_ALONG) # API
	var right_fist: Transform3D = sk_global * (an.hold_fists["Right"] as Transform3D)
	out["right_err"] = maxf(float(out["right_err"]), right_world.distance_to(right_fist.origin))
	if an.hold_fists.has("Left"):
		var left_fist: Transform3D = sk_global * (an.hold_fists["Left"] as Transform3D)
		var err := left_world.distance_to(left_fist.origin)
		if arm_check:
			out["left_err"] = maxf(float(out["left_err"]), err)
		elif kit and err > 0.08:
			out["kit_left_free"] = int(out["kit_left_free"]) + 1
	out["scale_ok"] = bool(out["scale_ok"]) and absf(rifle.global_transform.basis.get_scale().x - s) < 0.01
	for side in ["Left", "Right"]:
		var up := sk.get_bone_global_pose(sk.find_bone(side + "UpperArm")).origin
		var lo := sk.get_bone_global_pose(sk.find_bone(side + "LowerArm")).origin
		var ha := sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin
		var rup := sk.get_bone_global_rest(sk.find_bone(side + "UpperArm")).origin
		var rlo := sk.get_bone_global_rest(sk.find_bone(side + "LowerArm")).origin
		var rha := sk.get_bone_global_rest(sk.find_bone(side + "Hand")).origin
		out["bone_err"] = maxf(float(out["bone_err"]), maxf(absf(up.distance_to(lo) - rup.distance_to(rlo)), absf(lo.distance_to(ha) - rlo.distance_to(rha))))


func _check_flip_or_prop(r: Dictionary, tag: String, arm_check: bool, want_rifle: bool) -> void:
	_expect(bool(r["replayed"]) and int(r["samples"]) > 5, "%s the third-person killcam played with the hold settled (%d samples)" % [tag, r["samples"]])
	if want_rifle:
		_expect(int(r["rifle_seen"]) == int(r["samples"]) and int(r["samples"]) > 5, "%s the body carries a visible rifle the whole time (%d of %d)" % [tag, r["rifle_seen"], r["samples"]])
		_expect(float(r["right_err"]) < 0.02, "%s the right hand is on the grip (worst %.3f m)" % [tag, r["right_err"]]) # API
		if arm_check:
			_expect(float(r["left_err"]) < 0.03, "%s the left hand is on the forend (worst %.3f m)" % [tag, r["left_err"]]) # API
		_expect(bool(r["scale_ok"]), "%s the rifle is scaled to the body" % tag) # API
		_expect(float(r["bone_err"]) < 0.002, "%s no arm bone stretches (worst %.4f m)" % [tag, r["bone_err"]]) # API
	else:
		_expect(int(r["kit_samples"]) > 3 and int(r["kit_rifle"]) == 0, "%s while the trick runs the rifle is stowed, not in the hands (%d of %d samples had it)" % [tag, r["kit_rifle"], r["kit_samples"]])
	_expect(bool(r["fp_ok"]), "%s the first-person gun and gloves stay hidden from the third-person camera" % tag)
	_expect(bool(r["end_ok"]), "%s the replay ends in the eyes with the first-person gun back and the third-person rifle hidden" % tag)


func _test_flip_holds_rifle(ch: String, id: String) -> void:
	await _airborne(4)
	_player.flip_pressed(id == "frontflip")
	for _i in 60:
		await physics_frame
	var fired := _shoot()
	var r := await _watch(true)
	_expect(fired, "FT27C %s %s the kill fired" % [ch, id])
	_check_flip_or_prop(r, "FT27C %s %s" % [ch, id], true, true)


func _test_one_hand_trick(ch: String, id: String) -> void:
	await _airborne(4)
	_player.kit_trick_pressed(id)
	for _i in int(TrickCatalog.duration(id) * 60.0 * 0.55):
		await physics_frame
	var fired := _shoot()
	var r := await _watch(false)
	var tag := "FT27C %s %s" % [ch, id]
	_expect(fired and str(r["pov"]) == id, "%s the kill picks the one-hand trick (pov=%s)" % [tag, r["pov"]])
	_check_flip_or_prop(r, tag, false, true)
	_expect(int(r["kit_samples"]) > 3 and int(r["kit_rifle"]) == int(r["kit_samples"]) and int(r["kit_left_free"]) == int(r["kit_samples"]), "%s while the trick runs the rifle stays in the right hand and the left hand is off the forend (%d, %d of %d)" % [tag, r["kit_rifle"], r["kit_left_free"], r["kit_samples"]]) # API


func _test_two_hand_trick(ch: String, id: String) -> void:
	await _airborne(4)
	_player.kit_trick_pressed(id)
	for _i in int(TrickCatalog.duration(id) * 60.0) + 6:
		await physics_frame
	var fired := _shoot()
	var r := await _watch(false)
	var tag := "FT27C %s %s" % [ch, id]
	_expect(fired and str(r["pov"]) == id, "%s the kill picks the two-hand trick (pov=%s)" % [tag, r["pov"]])
	_check_flip_or_prop(r, tag, false, false)


func _test_first_person_trick_kill(ch: String) -> void:
	await _airborne(4)
	for _i in 20:
		await physics_frame
	var fired := _shoot()
	var r := await _watch(false)
	_expect(fired and str(r["pov"]) == "" and int(r["samples"]) == 0 and int(r["rifle_seen"]) == 0, "FT27C %s a plain kill never shows the third-person rifle" % ch)
	var rifle := _player.get("_third_rifle") as Node3D
	_expect(rifle == null or not rifle.visible, "FT27C %s the third-person rifle is hidden outside the killcam" % ch)


func _find_skel(n: Node) -> Skeleton3D:
	if n == null:
		return null
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skel(c)
		if s != null:
			return s
	return null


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


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print(("PASS " if ok else "FAIL ") + label)
