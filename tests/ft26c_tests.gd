extends SceneTree

## FT26C: in the third-person killcam the held prop sits in the body's real hands.
## The body's arms reach the same hold the first-person hands make, the fingers close, and the prop
## follows the real hand. The first-person trick arms are hidden from the third-person camera.

const PROFILE_PATH := "user://ft26c_profile.cfg"
const BODIES := ["player_body", "ace_partner_body"]
const THIRD_TRICKS := ["defib_charge", "blunt_roll", "fushigi", "yoyo", "selfie"]
const SWEEP_TRICKS := ["fushigi", "yoyo", "selfie", "autograph", "cereal_eat", "handheld", "blunt_roll"]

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
	for key in BODIES:
		await _test_animator(key)
		await _test_sweep(key)
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	await _test_live_defib()
	for id in THIRD_TRICKS:
		await _test_replay(id)
	_player.apply_character("ace_partner")
	await process_frame
	for id in ["defib_charge", "blunt_roll"]:
		await _test_replay(id)
	_player.apply_character("arcade_ace")
	await process_frame
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT26C the live profile file is left alone")
	print("FT26C_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_numbers() -> void:
	for id in TrickCatalog.ids():
		if TrickCatalog.is_prop(id):
			_expect(BodyHold.has_map(id), "FT26C %s has a body hold" % id)
	_expect(BodyHold.BLEND_SEC > 0.0 and BodyHold.BLEND_SEC <= 0.25, "FT26C the arms blend into the hold in a quarter second or less")
	_expect(BodyHold.REFERENCE_REACH > 0.4 and BodyHold.REFERENCE_REACH < 0.7, "FT26C the reference arm length is a real arm length")
	_expect(BodyHold.MOUTH.y > 0.0 and BodyHold.MOUTH.z < 0.0, "FT26C the mouth is above the shoulders and in front of them")
	_expect(is_equal_approx(HeldTricks.blunt_hit(0.0), 0.0) and is_equal_approx(HeldTricks.blunt_hit(0.5), 0.0), "FT26C the blunt is not at the mouth while it is rolled")
	_expect(is_equal_approx(HeldTricks.blunt_hit(0.72), 1.0) and is_equal_approx(HeldTricks.blunt_hit(0.8), 1.0), "FT26C the blunt is fully at the mouth for the hit")
	_expect(HeldTricks.blunt_hit(0.9) < 1.0 and is_equal_approx(HeldTricks.blunt_hit(1.0), 0.0), "FT26C the blunt leaves the mouth again")
	_expect(is_equal_approx(BodyHold.coffee_mouth(0.0), 0.0) and is_equal_approx(BodyHold.coffee_mouth(0.5), 1.0) and is_equal_approx(BodyHold.coffee_mouth(1.0), 0.0), "FT26C the cup reaches the mouth in the middle of the sip only")
	# Hold space: the same axes as camera space.
	var cam_fist := Transform3D(Basis.IDENTITY, Vector3(0.1, -0.15, -0.48))
	var mapped := BodyHold.map_fist("blunt_roll", "Left", cam_fist, 0.2, 1.0)
	_expect(mapped.origin.z > -0.6 and mapped.origin.z < 0.0 and mapped.origin.y < 0.2, "FT26C a chest-level first-person fist lands in front of the chest")
	_expect(mapped.basis.is_equal_approx(cam_fist.basis), "FT26C mapping to hold space keeps the fist's turn")
	var short := BodyHold.map_fist("blunt_roll", "Left", cam_fist, 0.2, 0.7)
	_expect(absf(short.origin.z) < absf(mapped.origin.z), "FT26C a shorter arm gets a hold that is closer in")
	var at_mouth := BodyHold.map_fist("blunt_roll", "Right", Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0.05, -0.15, -0.34)), 0.75, 1.0)
	_expect(at_mouth.origin.distance_to(BodyHold.MOUTH) < 0.12, "FT26C at the hit the right fist is at the mouth (%.3f m away)" % at_mouth.origin.distance_to(BodyHold.MOUTH))


func _body_with_animator(key: String) -> Array:
	var body: Node3D = PlayerController.player_body_from("res://assets/models/characters/%s.glb" % key)
	root.add_child(body)
	await process_frame
	var an := BodyAnimator.new()
	root.add_child(an)
	an.setup(body, key)
	return [body, an]


func _bone_len(sk: Skeleton3D, a: String, b: String) -> float:
	return sk.get_bone_global_pose(sk.find_bone(a)).origin.distance_to(sk.get_bone_global_pose(sk.find_bone(b)).origin)


func _rest_len(sk: Skeleton3D, a: String, b: String) -> float:
	return sk.get_bone_global_rest(sk.find_bone(a)).origin.distance_to(sk.get_bone_global_rest(sk.find_bone(b)).origin)


func _arm_lengths_ok(sk: Skeleton3D) -> bool:
	for side in BodyHold.SIDES:
		if absf(_bone_len(sk, side + "UpperArm", side + "LowerArm") - _rest_len(sk, side + "UpperArm", side + "LowerArm")) > 0.0005:
			return false
		if absf(_bone_len(sk, side + "LowerArm", side + "Hand") - _rest_len(sk, side + "LowerArm", side + "Hand")) > 0.0005:
			return false
	return true


func _is_hold_bone(name: String, sides: Array) -> bool:
	for side in sides:
		if BodyHold.hold_bone_names(side).has(name):
			return true
	return false


## Largest turn on a bone that is not an idle bone and not one of the hold's own bones.
func _worst_untouched(sk: Skeleton3D, pose: Array[Quaternion], sides: Array) -> float:
	var worst := 0.0
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if BodyIdle.BONES.has(n) or _is_hold_bone(n, sides):
			continue
		worst = maxf(worst, sk.get_bone_pose_rotation(i).angle_to(pose[i]))
	return worst


func _worst_hold_bones(sk: Skeleton3D, pose: Array[Quaternion], sides: Array) -> float:
	var worst := 0.0
	for side in sides:
		for n in BodyHold.hold_bone_names(side):
			var i := sk.find_bone(n)
			worst = maxf(worst, sk.get_bone_pose_rotation(i).angle_to(pose[i]))
	return worst


func _test_animator(key: String) -> void:
	var made := await _body_with_animator(key)
	var body: Node3D = made[0]
	var an: BodyAnimator = made[1]
	var sk := an.skeleton
	_expect(an.ready_ok and BodyHold.has_hands(sk), "FT26C %s the body has the arm and finger bones the hold needs" % key)
	_expect(not an.hold_active() and an.hold_fists.is_empty(), "FT26C %s no hold until one is asked for" % key)
	if key == "player_body":
		_expect(absf(an.arm_scale - 1.0) < 0.02, "FT26C the Arcade Ace body is the reference arm length (%.3f)" % an.arm_scale)
	else:
		_expect(an.arm_scale > 0.6 and an.arm_scale < 0.85, "FT26C Ace Partner's shorter arms are scaled (%.3f)" % an.arm_scale)
	an.set_pose(BodyPose.AIR_IDLE)
	var air: Array[Quaternion] = an.target_pose(BodyPose.AIR_IDLE)
	for _i in 90:
		an.advance(1.0 / 60.0)
	_expect(an.idle_active(), "FT26C %s the idle breathing is running before the hold starts" % key)
	var k := an.arm_scale
	var left_hold := Transform3D(Basis.IDENTITY, Vector3(-0.12, -0.14, -0.30) * k)
	var right_hold := Transform3D(Basis.IDENTITY, Vector3(0.12, -0.14, -0.30) * k)
	an.set_hold({"Left": left_hold, "Right": right_hold})
	an.advance(1.0 / 60.0)
	_expect(an.hold_weight > 0.0 and an.hold_weight < 1.0, "FT26C %s the hold blends in instead of snapping (weight %.2f)" % [key, an.hold_weight])
	_expect(an.hold_fists.has("Left") and an.hold_fists.has("Right"), "FT26C %s the fists are known from the first blended frame" % key)
	for _i in 20:
		an.advance(1.0 / 60.0)
	_expect(is_equal_approx(an.hold_weight, 1.0) and an.hold_active(), "FT26C %s the hold reaches full strength in a quarter second" % key)
	_expect(_arm_lengths_ok(sk), "FT26C %s no arm bone stretches or shrinks while holding" % key)
	var c := an.shoulder_center()
	var err_l := ((an.hold_fists["Left"] as Transform3D).origin - (c + left_hold.origin)).length()
	var err_r := ((an.hold_fists["Right"] as Transform3D).origin - (c + right_hold.origin)).length()
	_expect(err_l < 0.03 and err_r < 0.03, "FT26C %s both fists land on their targets (%.3f m, %.3f m off)" % [key, err_l, err_r])
	var fingers_closed := true
	for side in BodyHold.SIDES:
		for n in BodyHold.finger_bone_names(side):
			var i := sk.find_bone(n)
			if sk.get_bone_pose_rotation(i).angle_to(an._fist_rot[i]) > 0.001:
				fingers_closed = false
	_expect(fingers_closed, "FT26C %s every finger of both hands is closed into the fist" % key)
	_expect(_worst_hold_bones(sk, air, BodyHold.SIDES) > deg_to_rad(20.0), "FT26C %s the arms and fingers really moved (%.0f degrees)" % [key, rad_to_deg(_worst_hold_bones(sk, air, BodyHold.SIDES))])
	_expect(_worst_untouched(sk, air, BodyHold.SIDES) < 0.003, "FT26C %s the legs, shoulders and everything else keep their pose" % key)
	_expect(an.idle_active(), "FT26C %s the breathing keeps going while the hands hold" % key)
	var head_o := sk.get_bone_global_pose(sk.find_bone("Head")).origin
	_expect(((an.hold_fists["Left"] as Transform3D).origin).distance_to(head_o) > 0.15, "FT26C %s the fists are not inside the head" % key)
	# The fists follow the shoulders: the same target is the same place relative to the shoulders on every frame.
	var worst_wobble := 0.0
	for _i in 120:
		an.advance(1.0 / 60.0)
		var cc := an.shoulder_center()
		var rel := ((an.hold_fists["Left"] as Transform3D).origin - cc) - left_hold.origin
		worst_wobble = maxf(worst_wobble, rel.length())
	_expect(worst_wobble < 0.03 and _arm_lengths_ok(sk), "FT26C %s the fists stay on target while the body breathes (worst %.3f m)" % [key, worst_wobble])
	# A target far out of reach: the arm reaches as far as it can and never stretches.
	an.set_hold({"Left": Transform3D(Basis.IDENTITY, Vector3(-0.1, 0.5, -2.0)), "Right": Transform3D(Basis.IDENTITY, Vector3(0.1, -2.0, -0.1))})
	for _i in 30:
		an.advance(1.0 / 60.0)
	_expect(_arm_lengths_ok(sk), "FT26C %s a target out of reach does not stretch any arm bone" % key)
	var reach := _rest_len(sk, "LeftUpperArm", "LeftLowerArm") + _rest_len(sk, "LeftLowerArm", "LeftHand")
	var wrist_dist := _bone_len(sk, "LeftUpperArm", "LeftHand")
	_expect(wrist_dist <= reach and wrist_dist > reach - 0.03, "FT26C %s the arm reaches out as far as it can (%.3f of %.3f m)" % [key, wrist_dist, reach])
	# One hand only: the other arm keeps its pose.
	an.set_hold({"Left": left_hold})
	for _i in 30:
		an.advance(1.0 / 60.0)
	_expect(_worst_hold_bones(sk, air, ["Right"]) < 0.003 and _worst_hold_bones(sk, air, ["Left"]) > deg_to_rad(20.0), "FT26C %s a one-hand hold moves only that arm" % key)
	_expect(not an.hold_fists.has("Right") and an.hold_fists.has("Left"), "FT26C %s only the held hand has a fist" % key)
	# Let go: back to the exact pose.
	an.clear_hold()
	an.advance(1.0 / 60.0)
	_expect(an.hold_weight > 0.0 and an.hold_weight < 1.0 and an.hold_active(), "FT26C %s letting go eases the arms back instead of snapping (weight %.2f)" % [key, an.hold_weight])
	for _i in 30:
		an.advance(1.0 / 60.0)
	_expect(not an.hold_active() and an.hold_fists.is_empty() and is_equal_approx(an.hold_weight, 0.0), "FT26C %s letting go clears the hold" % key)
	_expect(_worst_hold_bones(sk, air, BodyHold.SIDES) < 0.003 and _worst_untouched(sk, air, BodyHold.SIDES) < 0.003, "FT26C %s after letting go every arm and finger is back on its pose (nothing piled up)" % key)
	# The arms wait for the pose to finish blending, and the fists are carried by the relaxed hands meanwhile.
	an.reset_now()
	an.set_pose(BodyPose.AIR_IDLE)
	an.set_hold({"Left": left_hold, "Right": right_hold})
	an.advance(1.0 / 60.0)
	_expect(an.blending() and an.hold_weight == 0.0 and an._hold_undo.is_empty(), "FT26C %s the arms do not move while the pose is still blending" % key)
	_expect(an.hold_fists.has("Left") and an.hold_fists.has("Right"), "FT26C %s the fists are still known (on the relaxed hands) while the pose blends" % key)
	var steps := 0
	while an.blending() and steps < 60:
		an.advance(1.0 / 60.0)
		steps += 1
	_expect(not an.blending() and an.hold_weight == 0.0 and _worst_hold_bones(sk, air, BodyHold.SIDES) < 0.003, "FT26C %s on the step the pose settles the arms are still on the pose" % key)
	an.advance(1.0 / 60.0)
	_expect(an.hold_weight == 0.0 and _worst_hold_bones(sk, air, BodyHold.SIDES) < 0.003, "FT26C %s the arms wait a few steps after the pose settles" % key)
	an.advance(1.0 / 60.0)
	_expect(an.hold_weight > 0.0, "FT26C %s then the hold starts to blend in" % key)
	for _i in 30:
		an.advance(1.0 / 60.0)
	# hold_enabled = false.
	an.hold_enabled = false
	an.set_hold({"Left": left_hold, "Right": right_hold})
	for _i in 20:
		an.advance(1.0 / 60.0)
	_expect(not an.hold_active() and _worst_hold_bones(sk, air, BodyHold.SIDES) < 0.003, "FT26C %s hold_enabled = false turns the hold off" % key)
	an.hold_enabled = true
	for _i in 20:
		an.advance(1.0 / 60.0)
	_expect(an.hold_active(), "FT26C %s hold_enabled = true brings it back" % key)
	# A pose change takes the hold off first, so the blend starts from the plain pose.
	an.set_pose(BodyPose.FLIP_TUCK)
	an.clear_hold()
	for _i in 40:
		an.advance(1.0 / 60.0)
	var tuck: Array[Quaternion] = an.target_pose(BodyPose.FLIP_TUCK)
	_expect(_worst_hold_bones(sk, tuck, BodyHold.SIDES) < 0.003 and _worst_untouched(sk, tuck, BodyHold.SIDES) < 0.003, "FT26C %s after a pose change and a let-go the body is on the exact new pose" % key)
	# Reset puts everything back.
	an.set_hold({"Left": left_hold, "Right": right_hold})
	an.advance(1.0 / 60.0)
	an.reset_now()
	var ok := true
	for i in sk.get_bone_count():
		if not sk.get_bone_pose_rotation(i).is_equal_approx(an.base[i]):
			ok = false
	_expect(ok and not an.hold_active() and an.hold_fists.is_empty(), "FT26C %s reset puts every bone back in the imported pose and clears the hold" % key)
	an.queue_free()
	body.queue_free()
	await process_frame


## Every prop trick's first-person hold, mapped to the body, over its whole length.
func _test_sweep(key: String) -> void:
	var made := await _body_with_animator(key)
	var body: Node3D = made[0]
	var an: BodyAnimator = made[1]
	var sk := an.skeleton
	an.set_pose(BodyPose.AIR_IDLE)
	for _i in 30:
		an.advance(1.0 / 60.0)
	for id in SWEEP_TRICKS:
		var worst_err := 0.0
		var stretched := false
		var in_head := false
		var steps := 0
		var clock := 0.0
		var dur := TrickCatalog.duration(id)
		for step in 41:
			var t := float(step) / 40.0
			clock = t * dur
			var fists := {}
			if HeldTricks.is_left_hand(id):
				fists["Left"] = HeldTricks.left_pose(id, t, clock)["fist"]
			else:
				var pose := HeldTricks.two_hand_pose(id, t, clock)
				fists["Left"] = pose["left"]
				fists["Right"] = pose["right"]
			var want := {}
			for side in fists.keys():
				want[side] = BodyHold.map_fist(id, side, fists[side], t, an.arm_scale)
			an.set_hold(want)
			for _i in 14:
				an.advance(1.0 / 60.0)
			if not _arm_lengths_ok(sk):
				stretched = true
			var c := an.shoulder_center()
			var head_o := sk.get_bone_global_pose(sk.find_bone("Head")).origin
			for side in want.keys():
				var fist: Transform3D = an.hold_fists[side]
				var goal: Vector3 = c + (want[side] as Transform3D).origin
				var shoulder := sk.get_bone_global_pose(sk.find_bone(str(side) + "UpperArm")).origin
				var arm := _rest_len(sk, str(side) + "UpperArm", str(side) + "LowerArm") + _rest_len(sk, str(side) + "LowerArm", str(side) + "Hand")
				# Hands hanging low at the very start and end of a trick may be asked for more than an arm can reach.
				if shoulder.distance_to(goal) <= arm * 0.9:
					worst_err = maxf(worst_err, (fist.origin - goal).length())
					steps += 1
				if fist.origin.distance_to(head_o) < 0.07:
					in_head = true
		an.clear_hold()
		for _i in 20:
			an.advance(1.0 / 60.0)
		_expect(not stretched, "FT26C %s %s no arm bone stretches anywhere in the trick" % [key, id])
		_expect(steps > 15 and worst_err < 0.03, "FT26C %s %s the hands reach where the hold asks whenever an arm can get there (%d checks, worst %.3f m off)" % [key, id, steps, worst_err])
		_expect(not in_head, "FT26C %s %s the hands never go inside the head" % [key, id])
	an.queue_free()
	body.queue_free()
	await process_frame


func _prop_world_ok(max_dist: float) -> Array:
	# Returns [parts checked, worst distance from a part's origin to where its hand really is].
	var an := _player.body_animator()
	var checked := 0
	var worst := 0.0
	for part in _player.third_hold_parts():
		var node := part[0] as Node3D
		if node == null or not an.hold_fists.has(part[1]):
			continue
		var want: Transform3D = an.skeleton.global_transform * (an.hold_fists[part[1]] as Transform3D) * (part[2] as Transform3D)
		worst = maxf(worst, node.global_position.distance_to(want.origin))
		checked += 1
	return [checked, worst]


func _test_live_defib() -> void:
	await _airborne(4)
	_player.kit_trick_pressed("defib_charge")
	for _i in 30:
		await physics_frame
	var arms := _player.trick_arms_node()
	_expect(arms != null and arms.visible, "FT26C live: the first-person trick arms show while the player does a defib")
	_expect(_player.third_hold_parts().is_empty() and not _player.body_animator().hold_active(), "FT26C live: no hold on the body in live play")
	for _i in 200:
		await physics_frame


func _shoot() -> bool:
	var t := _target()
	if t == null:
		return false
	_player.aim_at_world(t.aim_point())
	return _player.fire_sniper()


func _test_replay(id: String) -> void:
	await _airborne(4)
	_player.kit_trick_pressed(id)
	var two := TrickCatalog.is_two_hand(id)
	var frames := int(TrickCatalog.duration(id) * 60.0 * (1.0 if two else 0.55)) + (6 if two else 0)
	for _i in frames:
		await physics_frame
	var fired := _shoot()
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	var held_frames := 0
	var arms_hidden := true
	var parts_ok := true
	var worst_part := 0.0
	var fp_arms_shown := 0
	var fp_leak := false
	var near_hand := true
	var stretch := false
	var closed_seen := false
	guard = 0
	while _player.is_replaying() and guard < 3000:
		var an := _player.body_animator()
		var trick_on := str(_player._replay_frame.get("kit_id", "")) == id
		if _player.third_person_body_shown() and trick_on and _player.pov_weight() >= PlayerController.THIRD_HOLD_FROM:
			var arms := _player.trick_arms_node()
			if arms != null and arms.visible:
				arms_hidden = false
			if an.hold_active() and not an.hold_fists.is_empty():
				held_frames += 1
				var res := _prop_world_ok(0.0)
				if res[0] == 0:
					parts_ok = false
				worst_part = maxf(worst_part, res[1])
				if not _arm_lengths_ok(an.skeleton):
					stretch = true
				if an.hold_weight >= 0.999:
					closed_seen = true
					# The prop part carried by each hand is within a fist's reach of that hand bone.
					for part in _player.third_hold_parts():
						var node := part[0] as Node3D
						var hand_o: Vector3 = an.skeleton.global_transform * an.skeleton.get_bone_global_pose(an.skeleton.find_bone(str(part[1]) + "Hand")).origin
						if node.global_position.distance_to(hand_o) > 0.30:
							near_hand = false
		elif not _player.pov_cam_active():
			if not an.hold_fists.is_empty() or not _player.third_hold_parts().is_empty():
				fp_leak = true
			if trick_on and TrickCatalog.is_two_hand(id) and _player.trick_arms_node() != null and _player.trick_arms_node().visible:
				fp_arms_shown += 1
		await physics_frame
		guard += 1
	var tag := "%s (%s)" % [id, _player.character_id]
	_expect(fired and held_frames > 10, "FT26C %s the third-person body holds the prop (frames=%d)" % [tag, held_frames])
	_expect(arms_hidden, "FT26C %s the first-person trick arms are never shown from the third-person camera" % tag)
	_expect(parts_ok and worst_part < 0.001, "FT26C %s every prop part sits exactly where its hand is (worst %.4f m)" % [tag, worst_part])
	_expect(closed_seen and near_hand, "FT26C %s at full hold each prop part is within a fist's reach of its hand" % tag)
	_expect(not stretch, "FT26C %s no arm bone stretches in the killcam" % tag)
	_expect(not fp_leak, "FT26C %s nothing of the body hold leaks into the first-person view" % tag)
	var an2 := _player.body_animator()
	_expect(not an2.hold_active() and an2.hold_fists.is_empty() and _player.third_hold_parts().is_empty() and _is_base_pose(), "FT26C %s after the replay the body is back in its imported pose with no hold" % tag)
	_expect(_player._body.transform.is_equal_approx(Transform3D.IDENTITY), "FT26C %s the body node is left where it was" % tag)


func _is_base_pose() -> bool:
	var an := _player.body_animator()
	if an == null or not an.ready_ok:
		return false
	var sk := an.skeleton
	for i in sk.get_bone_count():
		if not sk.get_bone_pose_rotation(i).is_equal_approx(an.base[i]):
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
