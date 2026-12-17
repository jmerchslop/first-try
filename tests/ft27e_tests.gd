extends SceneTree

## FT27E: in first person the trigger hand works the bolt after each shot and is back on the grip before the next
## shot; in third person the body's hands make shaped grips (pistol grip, cupped forend, pinch) instead of one fist.

const PROFILE_PATH := "user://ft27e_profile.cfg"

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
	_test_timing()
	_test_knob_math()
	_test_grip_table()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	await _test_posed_moments()
	await _test_real_shot_cycle()
	for ch in ["arcade_ace", "ace_partner"]:
		_player.apply_character(ch)
		await process_frame
		_test_body_shapes(ch)
	_player.apply_character("arcade_ace")
	await process_frame
	await _test_killcam_shapes()
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT27E the live profile file is left alone")
	print("FT27E_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


# ---------- plain numbers, no scene ----------

func _test_timing() -> void:
	_expect(is_equal_approx(SniperRecoil.TOTAL_S, 0.70), "FT27E the bolt cycle (and the fire interval) is still 0.70 s")
	_expect(BoltHand.weight(-1.0) == 0.0 and BoltHand.weight(0.0) == 0.0, "FT27E the hand is on the grip before and at the shot")
	_expect(BoltHand.weight(BoltHand.REACH.y) >= 0.999 and BoltHand.REACH.y <= SniperRecoil.BOLT_LIFT.x + 0.02, "FT27E the hand is on the knob by %.2f s, as the handle starts to lift" % BoltHand.REACH.y)
	_expect(SniperRecoil.bolt_lift(BoltHand.REACH.y) < 0.1, "FT27E the handle has barely moved when the hand gets there (%.2f)" % SniperRecoil.bolt_lift(BoltHand.REACH.y))
	var on := true
	var t := BoltHand.REACH.y
	while t <= BoltHand.LET_GO.x:
		if BoltHand.weight(t) < 0.999:
			on = false
		t += 0.01
	_expect(on, "FT27E the hand stays on the knob from %.2f to %.2f s (lift, back, forward, and into the slap down)" % [BoltHand.REACH.y, BoltHand.LET_GO.x])
	_expect(SniperRecoil.bolt_lift(BoltHand.LET_GO.x) > 0.3, "FT27E it lets go while the handle is still coming down (lift %.2f)" % SniperRecoil.bolt_lift(BoltHand.LET_GO.x))
	_expect(is_equal_approx(BoltHand.LET_GO.y, SniperRecoil.TOTAL_S) and BoltHand.weight(SniperRecoil.TOTAL_S) == 0.0 and BoltHand.weight(0.9) == 0.0, "FT27E the hand is back on the grip at exactly 0.70 s, when the next shot is allowed")
	var smooth := true
	var last := 0.0
	t = 0.0
	while t < 0.72:
		var w := BoltHand.weight(t)
		if absf(w - last) > 0.4:
			smooth = false
		last = w
		t += 1.0 / 60.0
	_expect(smooth, "FT27E the reach is quick but never a pop: under 40 percent of the way in any one 60 fps frame")


func _test_knob_math() -> void:
	var grip := Transform3D(Basis(Vector3(0.3, 1.0, 0.2).normalized(), 0.7), Vector3(0.02, -0.01, 0.0))
	var bolt_rest := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.092, -0.065))
	var worst := 0.0
	for t in [0.08, 0.13, 0.26, 0.36, 0.46, 0.56, 0.62]:
		var fist := BoltHand.fist_at(grip, bolt_rest, t)
		var knob := BoltHand.knob_point(BoltHand.bolt_at(bolt_rest, t))
		worst = maxf(worst, (fist * BoltHand.KNOB_IN_FIST).distance_to(knob))
	_expect(worst < 0.0005, "FT27E while it holds the knob, the knob sits in the curled fingers at every moment (off by %.4f m)" % worst)
	_expect(BoltHand.fist_at(grip, bolt_rest, 0.0).is_equal_approx(grip) and BoltHand.fist_at(grip, bolt_rest, 0.70).is_equal_approx(grip), "FT27E at the shot and at 0.70 s the fist is exactly on the grip")
	var top := BoltHand.knob_point(BoltHand.bolt_at(bolt_rest, 0.13))
	var back := BoltHand.knob_point(BoltHand.bolt_at(bolt_rest, 0.36))
	var shut := BoltHand.knob_point(BoltHand.bolt_at(bolt_rest, -1.0))
	_expect(top.y > shut.y + 0.03 and back.z > top.z + 0.07, "FT27E the knob rises on the lift and comes back 7.5 cm on the pull")


func _test_grip_table() -> void:
	_expect(GripShapes.grip_for("rifle", "Right") == GripShapes.PISTOL and GripShapes.grip_for("rifle", "Left") == GripShapes.CUP, "FT27E the rifle: pistol grip on the right hand, cupped forend on the left")
	_expect(GripShapes.grip_for("defib_charge", "Left") == GripShapes.FIST and GripShapes.grip_for("not_a_prop", "Right") == GripShapes.FIST, "FT27E anything not in the table keeps the FT26C fist")
	var names_ok := true
	for id in GripShapes.GRIPS.keys():
		for side in (GripShapes.GRIPS[id] as Dictionary).keys():
			if not GripShapes.NAMES.has(GripShapes.GRIPS[id][side]) or not ["Left", "Right"].has(side):
				names_ok = false
	_expect(names_ok, "FT27E every table entry names a real shape and a real hand")
	var shapes_ok := true
	for shape in GripShapes.NAMES:
		for f in GripShapes.FINGERS:
			var degs: Array = GripShapes.SHAPES[shape][f]
			if degs.size() != 3:
				shapes_ok = false
			for d in degs:
				if float(d) < 0.0 or float(d) > 90.0:
					shapes_ok = false
	_expect(shapes_ok, "FT27E every shape has three curls per finger, each 0 to 90 degrees")
	var fist: Dictionary = GripShapes.SHAPES[GripShapes.FIST]
	_expect(fist["Index"] == [55.0, 70.0, 40.0] and fist["Thumb"] == [0.0, 0.0, 0.0], "FT27E the fist is FT26C's fist (55/70/40, thumb untouched)")


# ---------- first person ----------

func _rifle() -> Node3D:
	return _player.get("_rifle") as Node3D


func _fist_and_knob() -> Array:
	var sk := _player.rifle_arms_skeleton()
	var sk_in_rifle: Transform3D = _player.call("_in_rifle_space", sk)
	var fist := sk_in_rifle * sk.get_bone_global_pose(sk.find_bone("RightHand")) * ArmHold.grip_frame(sk, "Right")
	var bolt := _rifle().find_child("Rifle_Bolt", true, false) as Node3D
	var knob: Vector3 = (_player.call("_in_rifle_space", bolt) as Transform3D) * BoltHand.KNOB_IN_BOLT
	return [fist, knob]


func _forearm_len(sk: Skeleton3D) -> float:
	return sk.get_bone_global_pose(sk.find_bone("RightLowerArm")).origin.distance_to(sk.get_bone_global_pose(sk.find_bone("RightHand")).origin)


func _test_posed_moments() -> void:
	_player.enter_warm_up(_player.global_transform)
	_player.warm_up_allow_fire()
	await physics_frame
	_player.set_physics_process(false)
	var sk := _player.rifle_arms_skeleton()
	_expect(sk != null and ArmHold.has_arm(sk, "Right") and ArmHold.arm_at_rest(sk, "Right"), "FT27E the first-person right arm starts in its imported pose, on the grip")
	var rest_len := _forearm_len(sk)
	var worst := 0.0
	var stretch := 0.0
	var on_all := true
	for t in [0.08, 0.13, 0.26, 0.36, 0.46, 0.56, 0.62]:
		_player.set("_recoil_s", t)
		_player.call("_tick_recoil", 0.0)
		var fk := _fist_and_knob()
		worst = maxf(worst, ((fk[0] as Transform3D) * BoltHand.KNOB_IN_FIST).distance_to(fk[1]))
		stretch = maxf(stretch, absf(_forearm_len(sk) - rest_len))
		if not _player.right_arm_on_bolt():
			on_all = false
	_expect(on_all and worst < 0.003, "FT27E through the bolt cycle the glove holds the moving knob (off by %.4f m at worst)" % worst)
	_expect(stretch < 0.001, "FT27E the forearm never stretches (%.4f m)" % stretch)
	_expect(ArmHold.arm_at_rest(sk, "Left"), "FT27E the left hand stays on the forend while the right works the bolt")
	_player.call("_clear_recoil")
	_expect(ArmHold.arm_at_rest(sk, "Right") and not _player.right_arm_on_bolt(), "FT27E when the recoil clears the right arm is back in its imported pose")
	_player.set_physics_process(true)


func _test_real_shot_cycle() -> void:
	var sk := _player.rifle_arms_skeleton()
	_player.set("_cooldown", 0.0)
	var fired := _player.fire_sniper()
	_expect(fired, "FT27E a Warm Up shot fires")
	var saw_on := false
	var back_by := -1.0
	var far := 0.0
	var guard := 0
	while guard < 90:
		await physics_frame
		guard += 1
		var t := float(_player.call("recoil_seconds"))
		if _player.right_arm_on_bolt():
			saw_on = true
			var fk := _fist_and_knob()
			if BoltHand.weight(t) >= 0.999:
				far = maxf(far, ((fk[0] as Transform3D) * BoltHand.KNOB_IN_FIST).distance_to(fk[1]))
		if saw_on and back_by < 0.0 and not _player.call("recoil_active"):
			back_by = guard / 60.0
	_expect(saw_on and far < 0.003, "FT27E a real shot sends the hand to the knob, and it holds it (off by %.4f m)" % far)
	_expect(back_by > 0.0 and back_by < 0.80 and ArmHold.arm_at_rest(sk, "Right"), "FT27E the hand is back on the grip when the cycle ends (%.2f s)" % back_by)
	_player.set("_cooldown", 0.0)
	_expect(_player.fire_sniper(), "FT27E the next shot fires as usual afterwards")
	for _i in 60:
		await physics_frame
	_player.exit_warm_up(_player.global_transform, 0.0)
	for _i in 5:
		await physics_frame


# ---------- third person ----------

func _tip_to_wrist(sk: Skeleton3D, side: String, finger: String) -> float:
	var tip := sk.find_bone(side + finger + ("Distal"))
	return sk.get_bone_global_pose(tip).origin.distance_to(sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin)


func _apply(sk: Skeleton3D, base: Array[Quaternion], rots: Dictionary) -> void:
	BodyPose.write_pose(sk, base)
	for i in rots.keys():
		sk.set_bone_pose_rotation(int(i), rots[i])


func _test_body_shapes(ch: String) -> void:
	var an := _player.body_animator()
	var sk := an.skeleton
	_expect(GripShapes.has_thumbs(sk), "FT27E %s the body has thumb and finger bones on both hands" % ch)
	var base: Array[Quaternion] = an.base
	var shapes := {}
	for shape in [GripShapes.PISTOL, GripShapes.CUP, GripShapes.PINCH]:
		shapes[shape] = GripShapes.shape_rotations(sk, base, shape)
	var fist := BodyHold.fist_rotations(sk, base)
	BodyPose.write_pose(sk, base)
	var open := {}
	for side in ["Left", "Right"]:
		for f in ["Index", "Middle", "Thumb"]:
			open[side + f] = _tip_to_wrist(sk, side, f)
	var curled := true
	for shape in shapes.keys():
		_apply(sk, base, shapes[shape])
		for side in ["Left", "Right"]:
			if _tip_to_wrist(sk, side, "Middle") > open[side + "Middle"] - 0.01:
				curled = false
	_expect(curled, "FT27E %s every shape closes the fingers toward the palm on both hands" % ch)
	_apply(sk, base, shapes[GripShapes.PISTOL])
	var trigger_gap := _tip_to_wrist(sk, "Right", "Index") - _tip_to_wrist(sk, "Right", "Middle")
	_apply(sk, base, fist)
	var fist_gap := _tip_to_wrist(sk, "Right", "Index") - _tip_to_wrist(sk, "Right", "Middle")
	var fist_middle := _tip_to_wrist(sk, "Left", "Middle")
	_expect(trigger_gap > fist_gap + 0.01, "FT27E %s pistol grip: the trigger finger is more open than the wrapped fingers (%.3f m vs %.3f in the fist)" % [ch, trigger_gap, fist_gap])
	_apply(sk, base, shapes[GripShapes.CUP])
	_expect(_tip_to_wrist(sk, "Left", "Middle") > fist_middle + 0.01, "FT27E %s cup: the support hand is more open than a fist" % ch)
	_apply(sk, base, shapes[GripShapes.PINCH])
	var pinch_gap := sk.get_bone_global_pose(sk.find_bone("RightThumbDistal")).origin.distance_to(sk.get_bone_global_pose(sk.find_bone("RightIndexDistal")).origin)
	_apply(sk, base, fist)
	var fist_pinch := sk.get_bone_global_pose(sk.find_bone("RightThumbDistal")).origin.distance_to(sk.get_bone_global_pose(sk.find_bone("RightIndexDistal")).origin)
	_expect(pinch_gap < fist_pinch, "FT27E %s pinch: the thumb tip is closer to the index tip than in the fist (%.3f m vs %.3f)" % [ch, pinch_gap, fist_pinch])
	BodyPose.write_pose(sk, base)


func _test_killcam_shapes() -> void:
	await _airborne(4)
	_player.flip_pressed(true)
	for _i in 60:
		await physics_frame
	var t := _target()
	if t == null:
		_expect(false, "FT27E a target is up for the killcam check")
		return
	_player.aim_at_world(t.aim_point())
	_player.set("_cooldown", 0.0)
	_expect(_player.fire_sniper(), "FT27E a kill shot after a front flip fires")
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	var an := _player.body_animator()
	var seen := {}
	var right_err := 0.0
	guard = 0
	while _player.is_replaying() and guard < 3000:
		if an.hold_weight >= 1.0 and _player.third_rifle_node() != null and _player.third_rifle_node().visible:
			for side in an.applied_shapes.keys():
				seen[side] = an.applied_shapes[side]
			var place := BodyRifle.placement(an.arm_scale, float(_player.call("_third_kick")))
			var want: Transform3D = (place["fists"] as Dictionary)["Right"]
			var got: Transform3D = an.hold_fists.get("Right", Transform3D.IDENTITY)
			right_err = maxf(right_err, (got.origin - an.shoulder_center()).distance_to(want.origin))
		await physics_frame
		guard += 1
	_expect(seen.get("Right", "") == GripShapes.PISTOL and seen.get("Left", "") == GripShapes.CUP, "FT27E in the killcam the body grips the rifle with a pistol grip and a cupped forend (%s)" % str(seen))
	_expect(right_err < 0.02, "FT27E the shaped hand still lands on the rifle grip where FT27C put it (%.3f m)" % right_err)
	_expect(not _player.right_arm_on_bolt(), "FT27E the first-person hand is not left on the bolt after the killcam")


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
