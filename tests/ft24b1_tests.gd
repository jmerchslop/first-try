extends SceneTree

## FT24B1: FUSHIGI, YOYO, SELFIE and AUTOGRAPH, held in the LEFT hand (1H, the sniper stays live).

const PROFILE_PATH := "user://ft24b1_profile.cfg"
const NEW := ["fushigi", "yoyo", "selfie", "autograph"]
const WANT := {
	"fushigi": ["FUSHIGI", 1.00, 800, "third_person", "res://assets/models/props/fushigi_ball_prop.glb", "FushigiBallProp"],
	"yoyo": ["YOYO", 0.90, 700, "third_person", "res://assets/models/props/yoyo_prop.glb", "YoyoProp"],
	"selfie": ["SELFIE", 0.80, 650, "third_person", "res://assets/models/props/selfie_phone_prop.glb", "SelfiePhoneProp"],
	"autograph": ["AUTOGRAPH", 0.90, 700, "first_person", "res://assets/models/props/autograph_marker_prop.glb", "AutographMarkerProp"],
}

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
	_test_catalog()
	_test_profile()
	_test_greybox()
	_test_tracker()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	PlayerController.force_progression_for_tests = true
	for _i in 8:
		await process_frame
	_test_loaded()
	for who in ["arcade_ace", "ace_partner"]:
		_player.apply_character(who)
		for _i in 3:
			await process_frame
		for id in NEW:
			await _test_trick(id, who)
	_player.apply_character("arcade_ace")
	await _test_reset()
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT24B1 the live profile file is left alone")
	print("FT24B1_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_catalog() -> void:
	_expect(TrickCatalog.ids().slice(0, 8) == ["frontflip", "backflip", "coffee_sip", "defib_charge", "fushigi", "yoyo", "selfie", "autograph"], "FT24B1 the catalog adds fushigi, yoyo, selfie, autograph after the FT24A four")
	for id in NEW:
		var w: Array = WANT[id]
		_expect(TrickCatalog.title(id) == w[0] and TrickCatalog.label(id) == w[0] and TrickCatalog.is_prop(id) and TrickCatalog.is_one_hand(id), "FT24B1 %s is a 1H prop trick" % w[0])
		_expect(is_equal_approx(TrickCatalog.duration(id), w[1]) and TrickCatalog.likes(id) == w[2] and TrickCatalog.likes(id) == TrickCatalog.likes_for(w[1], TrickCatalog.ONE_HAND), "FT24B1 %s lasts %.2f s and pays %d Likes" % [w[0], w[1], w[2]])
		_expect(TrickCatalog.killcam_pov(id) == w[3] and TrickCatalog.prop_glb_path(id) == w[4] and TrickCatalog.prop_id_for_label(w[0]) == id, "FT24B1 %s has its POV field and glb path" % w[0])
		_expect(HeldTricks.is_left_hand(id) and HeldTricks.root_name(id) == w[5], "FT24B1 %s is held in the left hand" % w[0])


func _test_profile() -> void:
	var profile := CreatorProfile.new()
	_expect(profile.kit_slot(0) == "frontflip" and profile.kit_slot(3) == "defib_charge", "FT24B1 the default kit does not change")
	var ok := true
	for id in NEW:
		ok = ok and profile.set_kit_slot(2, id) and profile.kit_slot(2) == id
	_expect(ok and not profile.set_kit_slot(2, "yy"), "FT24B1 each new trick can go in a slot, Y-Y still cannot")
	profile.set_kit_slot(0, "defib_charge")
	_expect(profile.cycle_kit_slot(0) and profile.kit_slot(0) == "fushigi", "FT24B1 the KIT & TREE cycle goes defib charge -> fushigi")


func _test_tracker() -> void:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	var ok := true
	var sum := 0
	for id in NEW:
		ok = ok and tracker.register_kit_trick(TrickCatalog.label(id))
		sum += TrickCatalog.likes(id)
	_expect(ok and tracker.base_sum() == sum and tracker.unique_mult() == 4, "FT24B1 the four tricks pay 2,850 together, each in its own category")


func _test_greybox() -> void:
	var ok := true
	for id in NEW:
		var g := HeldTricks.greybox(id)
		ok = ok and g.name == WANT[id][5]
		if id == "yoyo":
			ok = ok and g.get_node_or_null("YoyoBody") != null and g.get_node_or_null("StringAttach") != null and g.get_node_or_null("YoyoString") != null
		if id == "selfie":
			ok = ok and g.get_node_or_null("Screen") != null
		if id == "autograph":
			ok = ok and g.get_node_or_null("Cap") != null and g.get_node_or_null("MarkerTip") != null
		g.free()
	_expect(ok, "FT24B1 the greybox stand-ins have the same node names as the glbs")


func _test_loaded() -> void:
	var ok := true
	for id in NEW:
		var prop := _player.prop_node(id)
		ok = ok and prop != null and prop.has_meta("from_glb") and prop.name == WANT[id][5] and not prop.visible and prop.get_parent() == _player.kit_props_node()
	_expect(ok, "FT24B1 the four props load from Polycount's glbs, hidden under KitProps")
	var yoyo := _player.prop_node("yoyo")
	_expect(yoyo.get_node_or_null("YoyoString") is MeshInstance3D and yoyo.get_node_or_null("StringAttach") != null, "FT24B1 the yoyo gets a code-drawn string")
	_expect(_player.selfie_screen_material() != null and (_player.prop_node("selfie").get_node("Screen") as MeshInstance3D).material_override == _player.selfie_screen_material(), "FT24B1 the phone Screen has its own code-driven material")
	var lights := _player.kit_props_node().find_children("*", "Light3D", true, false)
	_expect(lights.is_empty(), "FT24B1 no Light3D under KitProps")


func _test_trick(id: String, who: String) -> void:
	var title: String = WANT[id][0]
	var tag := "%s %s" % [who.to_upper(), title]
	await _airborne(4)
	_expect(_player.kit_trick_pressed(id), "FT24B1 %s starts in the air" % tag)
	_expect(_player.tape_chain_text() == title and _player.tape_math_text().begins_with(str(WANT[id][2])) and not _player.kit_trick_fire_locked() and _rifle().visible, "FT24B1 %s pays at once and the sniper stays live" % tag)
	var sk := _player.rifle_arms_skeleton()
	var duration := TrickCatalog.duration(id)
	var cam := _player.get_node("CameraPivot/Camera3D") as Node3D
	_player._kit_trick_clock = duration * 0.55
	_player._apply_swap_pose()
	var prop := _player.prop_node(id)
	var hand := sk.global_transform * ArmHold.hand_pose(sk, "Left")
	var grip := hand * ArmHold.grip_frame(sk, "Left")
	var pose := HeldTricks.left_pose(id, 0.55, duration * 0.55)
	var want_grip := cam.global_transform * (pose["fist"] as Transform3D)
	_expect(_player.left_arm_posed() and grip.origin.distance_to(want_grip.origin) < 0.002 and grip.basis.z.dot(want_grip.basis.z) > 0.999, "FT24B1 %s mid-trick the LEFT hand bone lands on the fist target" % tag)
	var prop_cam := cam.global_transform.affine_inverse() * prop.global_transform
	_expect(prop.visible and prop_cam.origin.distance_to(cam.global_transform.affine_inverse() * grip.origin) < 0.3 and prop_cam.origin.z < -0.2, "FT24B1 %s the prop is visible, in front of me, right at the left hand" % tag)
	_expect(ArmHold.arm_at_rest(sk, "Right") and _rifle().position.y < PlayerController.VIEWMODEL_POSITION.y and is_equal_approx(_player.left_hold_weight(), 1.0), "FT24B1 %s the right hand stays on the rifle and the rifle sags" % tag)
	if id == "yoyo":
		_player._kit_trick_clock = duration * 0.55
		_player._apply_swap_pose()
		var string := prop.get_node("YoyoString") as Node3D
		_expect(string.scale.y > 0.2 and HeldTricks.yoyo_drop(0.55) > 0.19, "FT24B1 %s at the bottom of the throw the string is long" % tag)
	if id == "selfie":
		_expect(_player.selfie_screen_material().albedo_color.is_equal_approx(Color.WHITE), "FT24B1 %s the screen flashes white on the snap" % tag)
		var screen_normal := (cam.global_transform.affine_inverse().basis * (prop.get_node("Screen") as Node3D).global_transform.basis.z).normalized()
		_expect(screen_normal.z > 0.5, "FT24B1 %s the phone screen faces me" % tag)
	if id == "autograph":
		var cap := prop.get_node("Cap") as Node3D
		_expect(not cap.visible and HeldTricks.marker_signing(0.55), "FT24B1 %s mid-signature the cap is off" % tag)
	if id == "fushigi":
		_player._kit_trick_clock = duration * 0.45
		_player._apply_swap_pose()
		var a := cam.global_transform.affine_inverse() * prop.global_transform.origin
		_player._kit_trick_clock = duration * 0.62
		_player._apply_swap_pose()
		var b := cam.global_transform.affine_inverse() * prop.global_transform.origin
		var h2 := cam.global_transform.affine_inverse() * (sk.global_transform * ArmHold.hand_pose(sk, "Left")).origin
		_expect(a.distance_to(b) < 0.001 and a.distance_to(HeldTricks.FUSHIGI_BALL) < 0.001, "FT24B1 %s the ball floats still while the hand rolls around it" % tag)
		_expect(h2.distance_to(b) < 0.2, "FT24B1 %s the hand stays at the ball" % tag)
	_player._kit_trick_clock = duration * 0.05
	_player._apply_swap_pose()
	_expect(_player.left_hold_weight() > 0.0 and _player.left_hold_weight() < 1.0, "FT24B1 %s the hand is still on its way at the start" % tag)
	_player._kit_trick_clock = 0.0
	var frames := 0
	while _player.kit_trick_active() and frames < 120:
		await physics_frame
		frames += 1
	var expect_frames := int(round(duration * 60.0))
	_expect(absi(frames - expect_frames) <= 4 and not prop.visible and not _player.kit_props_node().visible, "FT24B1 %s lasts about %d frames and the prop hides after" % [tag, expect_frames])
	_expect(not _player.left_arm_posed() and ArmHold.arm_at_rest(sk, "Left") and ArmHold.arm_at_rest(sk, "Right") and _rifle().position.is_equal_approx(PlayerController.VIEWMODEL_POSITION), "FT24B1 %s after the trick both hands are back on the rifle" % tag)


func _test_reset() -> void:
	await _airborne(4)
	_expect(_player.kit_trick_pressed("yoyo"), "FT24B1 a yoyo starts")
	_player._kit_trick_clock = 0.5
	_player._apply_swap_pose()
	_player.teleport_to_drop(4)
	for _i in 2:
		await physics_frame
	_expect(not _player.kit_trick_active() and ArmHold.arm_at_rest(_player.rifle_arms_skeleton(), "Left") and not _player.prop_visible("yoyo"), "FT24B1 a reset mid-trick puts the arm back and hides the yoyo")


func _rifle() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D


func _airborne(index: int) -> void:
	Input.action_release("move_forward")
	if paused:
		paused = false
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
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
