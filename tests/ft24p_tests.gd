extends SceneTree

## FT24P: Polycount's coffee cup and defib paddles replace the greybox props.

const PROFILE_PATH := "user://ft24p_profile.cfg"
const COFFEE_GLB := "res://assets/models/props/coffee_sip_prop.glb"
const DEFIB_GLB := "res://assets/models/props/defib_paddles_prop.glb"
const BATCH_2_FILES := [
	"fushigi_ball_prop", "yoyo_prop", "cereal_bowl_prop", "selfie_phone_prop",
	"autograph_marker_prop", "handheld_console_prop", "blunt_prop",
]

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
	_test_files()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	PlayerController.force_progression_for_tests = true
	for _i in 8:
		await process_frame
	_test_rest()
	_test_fallback()
	await _test_coffee()
	await _test_defib()
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT24P the live profile file is left alone")
	print("FT24P_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_files() -> void:
	_expect(ResourceLoader.exists(COFFEE_GLB) and ResourceLoader.exists(DEFIB_GLB), "FT24P both Batch 1 glbs are in assets/models/props")
	_expect(TrickCatalog.prop_glb_path(TrickCatalog.COFFEE_SIP) == COFFEE_GLB and TrickCatalog.prop_glb_path(TrickCatalog.DEFIB_CHARGE) == DEFIB_GLB, "FT24P the catalog points at those two files")
	var all_there := true
	for file_name in BATCH_2_FILES:
		var path := "res://assets/models/props/%s.glb" % file_name
		all_there = all_there and ResourceLoader.exists(path) and load(path) is PackedScene
	_expect(all_there, "FT24P the 7 Batch 2 glbs are in the project and load")
	_expect(TrickCatalog.ids().slice(0, 4) == ["frontflip", "backflip", "coffee_sip", "defib_charge"], "FT24P the first four tricks are unchanged")
	for file_name in BATCH_2_FILES:
		for id in TrickCatalog.ids():
			if TrickCatalog.prop_glb_path(id).contains(file_name) and not ResourceLoader.exists(TrickCatalog.prop_glb_path(id)):
				all_there = false
	_expect(all_there, "FT24P every Batch 2 file a trick uses is in the project")


func _test_rest() -> void:
	var coffee := _player.prop_node(TrickCatalog.COFFEE_SIP)
	var defib := _player.prop_node(TrickCatalog.DEFIB_CHARGE)
	_expect(coffee != null and defib != null and coffee.has_meta("from_glb") and defib.has_meta("from_glb"), "FT24P both props load from the glb, not the greybox")
	_expect(coffee.name == "CoffeeSipProp" and coffee.get_node_or_null("Cup") is MeshInstance3D and coffee.get_node_or_null("Lid") is MeshInstance3D and coffee.get_node_or_null("Sleeve") == null, "FT24P the cup has Polycount's Cup and Lid and none of the greybox pieces")
	_expect(coffee.get_node_or_null("Steam") != null and coffee.get_node_or_null("Steam").get_child_count() == 3, "FT24P the glb cup gets the game's steam puffs")
	_expect(defib.name == "DefibPaddlesProp" and defib.get_node_or_null("PaddleL") is MeshInstance3D and defib.get_node_or_null("PaddleR") is MeshInstance3D and defib.get_node_or_null("SparkPoint") != null and defib.get_node_or_null("Paddle_Left") == null, "FT24P the paddles have PaddleL, PaddleR and SparkPoint and none of the greybox pieces")
	var spark := defib.get_node_or_null("Spark") as Node3D
	var meet := defib.get_node_or_null("SparkPoint") as Node3D
	_expect(spark != null and not spark.visible and meet != null and spark.position.is_equal_approx(meet.position), "FT24P the hidden Spark sits on SparkPoint")
	_expect(_tris(coffee, ["Cup", "Lid"]) == 1032 and _tris(defib, ["PaddleL", "PaddleR"]) == 1448, "FT24P the tri counts match Polycount's note (1,032 and 1,448)")
	var cup_box := _box(coffee, ["Cup", "Lid"])
	var paddle_box := _box(defib, ["PaddleL", "PaddleR"])
	_expect(absf(cup_box.size.z - 0.140) < 0.003 and absf(cup_box.size.x - 0.092) < 0.003, "FT24P the cup is 0.14 m tall and 0.092 m wide at scale 1")
	_expect(absf(paddle_box.size.x - 0.420) < 0.005 and absf(paddle_box.size.y - 0.080) < 0.003, "FT24P the paddles are 0.42 m across and 0.08 m tall at scale 1")
	_expect(coffee.scale == Vector3.ONE and defib.scale == Vector3.ONE and coffee.position == Vector3.ZERO, "FT24P the props are not rescaled")
	var props := _player.kit_props_node()
	_expect(props != null and not props.visible and not coffee.visible and not defib.visible and not _player.prop_visible(TrickCatalog.COFFEE_SIP) and not _player.prop_visible(TrickCatalog.DEFIB_CHARGE), "FT24P both props are hidden at rest")
	_expect(props.find_children("*", "Light3D", true, false).is_empty(), "FT24P still no light in KitProps")
	var treated := true
	var seen := 0
	for mesh in props.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		for surface in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(surface) as BaseMaterial3D
			seen += 1
			treated = treated and mat != null and mat.use_fov_override and is_equal_approx(mat.fov_override, PlayerController.VIEWMODEL_FOV) and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_expect(seen > 10 and treated, "FT24P every prop surface gets the viewmodel treatment (FOV override, no shadow)")


func _test_fallback() -> void:
	var cup := PlayerController._greybox_coffee()
	var paddles := PlayerController._greybox_defib()
	_expect(cup.get_node_or_null("Cup") != null and cup.get_node_or_null("Sleeve") != null and not cup.has_meta("from_glb") and paddles.get_node_or_null("Paddle_Left") != null and paddles.get_node_or_null("Spark") != null and not paddles.has_meta("from_glb"), "FT24P the greybox fallback still builds both props")
	cup.free()
	paddles.free()
	_expect(not ArmHold.has_arm(null, "Left") and ArmHold.has_arm(_player.rifle_arms_skeleton(), "Left") and ArmHold.has_arm(_player.rifle_arms_skeleton(), "Right"), "FT24P the hand code checks for an arms rig before using it")


func _test_coffee() -> void:
	await _airborne(4)
	var coffee := _player.prop_node(TrickCatalog.COFFEE_SIP)
	_expect(_player.kit_trick_pressed(TrickCatalog.COFFEE_SIP), "FT24P COFFEE SIP starts in the air")
	_expect(_player.kit_props_node().visible and _player.prop_visible(TrickCatalog.COFFEE_SIP) and not _player.prop_visible(TrickCatalog.DEFIB_CHARGE), "FT24P the real cup shows during the sip and the paddles do not")
	await _check_sip_in_hand(coffee, "ARCADE ACE")
	var steam := coffee.get_node("Steam") as Node3D
	_expect(steam.position.z < -0.09 and is_zero_approx(steam.position.y), "FT24P the steam rises off the lid")
	var frames := 0
	while _player.kit_trick_active() and frames < 80:
		await physics_frame
		frames += 1
	_expect(frames >= 40 and frames <= 50 and not _player.kit_props_node().visible and not _player.prop_visible(TrickCatalog.COFFEE_SIP), "FT24P the cup is hidden again when the sip ends")
	var sk := _player.rifle_arms_skeleton()
	_expect(not _player.left_arm_posed() and ArmHold.arm_at_rest(sk, "Left") and ArmHold.arm_at_rest(sk, "Right") and is_zero_approx(_player.coffee_hold_weight()), "FT24P after the sip the left hand is back on the foregrip (rest pose)")
	_expect(_rifle().position.is_equal_approx(PlayerController.VIEWMODEL_POSITION) and is_zero_approx(_rifle().rotation_degrees.z), "FT24P the rifle is back in place after the sip")
	# Ace Partner uses the same bone names, so her left hand takes the cup too.
	_player.apply_character("ace_partner")
	await _airborne(4)
	_expect(_player.kit_trick_pressed(TrickCatalog.COFFEE_SIP), "FT24P Ace Partner starts a sip")
	await _check_sip_in_hand(coffee, "ACE PARTNER")
	_player.teleport_to_drop(4)
	for _i in 2:
		await physics_frame
	_expect(not _player.kit_trick_active() and ArmHold.arm_at_rest(_player.rifle_arms_skeleton(), "Left"), "FT24P a reset mid-sip puts Ace Partner's arm back at rest")
	_player.apply_character("arcade_ace")


func _check_sip_in_hand(coffee: Node3D, who: String) -> void:
	var sk := _player.rifle_arms_skeleton()
	var duration := TrickCatalog.duration(TrickCatalog.COFFEE_SIP)
	_player._kit_trick_clock = duration * 0.5
	_player._apply_swap_pose()
	var hand := sk.global_transform * ArmHold.hand_pose(sk, "Left")
	var want := hand * _player.coffee_grip(sk)
	_expect(_player.left_arm_posed() and coffee.global_transform.origin.distance_to(want.origin) < 0.002 and coffee.global_transform.basis.z.dot(want.basis.z) > 0.999, "FT24P %s mid-sip the cup sits in the LEFT hand bone's grip" % who)
	var cam := _player.get_node("CameraPivot/Camera3D") as Node3D
	var cup_cam := cam.global_transform.affine_inverse() * coffee.global_transform
	var lid := cup_cam.basis * Vector3(0.0, 0.0, -1.0)
	_expect(cup_cam.origin.distance_to(PlayerController.COFFEE_HAND_SIP) < 0.01 and lid.y > 0.7 and lid.z > 0.4 and cup_cam.origin.x < 0.0, "FT24P %s the cup is up by the mouth, on the left, lid up and tipped toward me" % who)
	var hand_cam := cam.global_transform.affine_inverse() * hand
	_expect(hand_cam.origin.distance_to(cup_cam.origin) < 0.15 and hand_cam.origin.z < -0.2, "FT24P %s the left hand is right at the cup and in front of the camera" % who)
	_expect(ArmHold.arm_at_rest(sk, "Right") and _rifle().visible and _player.coffee_hold_weight() == 1.0 and _rifle().position.y < PlayerController.VIEWMODEL_POSITION.y, "FT24P %s the right hand stays on the rifle and the rifle sags a little" % who)
	_player._kit_trick_clock = duration * 0.05
	_player._apply_swap_pose()
	_expect(_player.coffee_hold_weight() > 0.0 and _player.coffee_hold_weight() < 1.0, "FT24P %s the left hand is still on its way at the start" % who)


func _test_defib() -> void:
	await _airborne(4)
	var defib := _player.prop_node(TrickCatalog.DEFIB_CHARGE)
	_expect(_player.kit_trick_pressed(TrickCatalog.DEFIB_CHARGE) and _player.prop_visible(TrickCatalog.DEFIB_CHARGE) and not _player.prop_visible(TrickCatalog.COFFEE_SIP), "FT24P the real paddles show during the charge")
	var duration := TrickCatalog.duration(TrickCatalog.DEFIB_CHARGE)
	_player._kit_trick_clock = duration * 0.20
	_player._apply_kit_prop_pose()
	var left := defib.get_node("PaddleL") as Node3D
	var right := defib.get_node("PaddleR") as Node3D
	_expect(absf(left.position.x + PlayerController.DEFIB_GLB_APART_X) < 0.001 and absf(right.position.x - PlayerController.DEFIB_GLB_APART_X) < 0.001 and not _player.defib_sparking(), "FT24P early in the charge the paddles are apart and there is no spark")
	_player._kit_trick_clock = duration * 0.75
	_player._apply_kit_prop_pose()
	var gap := right.position.x - left.position.x
	_expect(gap < 0.20 and gap > 0.15 and absf(left.rotation_degrees.y + 90.0) < 10.0 and absf(right.rotation_degrees.y - 90.0) < 10.0, "FT24P near the end the pads swing in to face each other")
	_player._kit_trick_clock = duration * 0.82
	_player._apply_kit_prop_pose()
	var spark := defib.get_node("Spark") as Node3D
	_expect(is_equal_approx(left.position.z, defib.get_node("SparkPoint").position.z) and absf(right.position.x - left.position.x - 2.0 * PlayerController.DEFIB_GLB_TOUCH_X) < 0.001 and spark.visible and _player.defib_sparking(), "FT24P the pads meet at SparkPoint and the spark lights there")
	_player._kit_trick_clock = duration * 0.82 + 1.0 / 30.0
	_player._apply_kit_prop_pose()
	_expect(not spark.visible, "FT24P the spark flickers off one frame in three")
	var arms := _player.trick_arms_node()
	var tsk := _player.trick_arms_skeleton()
	_expect(arms != null and arms.name == "TrickArms" and arms.visible and arms.get_parent() == _player.kit_props_node() and not _rifle().visible and _player.find_children("PlayerArms", "", true, false).size() == 1, "FT24P a second set of arms (TrickArms) shows while the rifle is put away")
	var both := tsk != null
	if tsk != null:
		for side in ["Left", "Right"]:
			var paddle := left if side == "Left" else right
			var want := tsk.global_transform * ArmHold.hand_pose(tsk, side) * _player.defib_grip(tsk, side)
			both = both and paddle.global_transform.origin.distance_to(want.origin) < 0.002 and paddle.global_transform.basis.z.dot(want.basis.z) > 0.999
	_expect(both, "FT24P PaddleL sits in the left hand and PaddleR in the right hand")
	var frames := 0
	var sparked := false
	while _player.kit_trick_active() and frames < 100:
		await physics_frame
		frames += 1
		sparked = sparked or _player.defib_sparking()
	_expect(frames >= 66 and frames <= 72 and sparked, "FT24P a real charge sparks and runs 66 to 72 frames")
	_expect(not _player.kit_props_node().visible and not _player.prop_visible(TrickCatalog.DEFIB_CHARGE) and not _player.defib_sparking(), "FT24P the paddles and the spark are hidden again afterwards")
	_expect(not arms.visible and ArmHold.arm_at_rest(tsk, "Left") and ArmHold.arm_at_rest(tsk, "Right") and _rifle().visible and ArmHold.arm_at_rest(_player.rifle_arms_skeleton(), "Left"), "FT24P the trick arms hide and go back to rest, and the rifle arms are untouched")
	_player.apply_character("ace_partner")
	await _airborne(4)
	_expect(_player.kit_trick_pressed(TrickCatalog.DEFIB_CHARGE), "FT24P Ace Partner starts a charge")
	_player._kit_trick_clock = duration * 0.6
	_player._apply_swap_pose()
	var her := _player.trick_arms_node()
	_expect(her != null and her.visible and her != arms and not is_instance_valid(arms) and _player._trick_arms_path.contains("ace_partner"), "FT24P her charge uses her own arms")
	_player.teleport_to_drop(4)
	for _i in 2:
		await physics_frame
	_expect(not her.visible and _rifle().visible, "FT24P a reset mid-charge hides her trick arms and brings the rifle back")
	_player.apply_character("arcade_ace")


func _rifle() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D


func _tris(root_node: Node, names: Array) -> int:
	var total := 0
	for node_name in names:
		var mi := root_node.get_node(node_name) as MeshInstance3D
		for surface in mi.mesh.get_surface_count():
			total += int(mi.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX].size() / 3)
	return total


func _box(root_node: Node, names: Array) -> AABB:
	var box := AABB()
	var first := true
	for node_name in names:
		var mi := root_node.get_node(node_name) as MeshInstance3D
		var part := mi.transform * mi.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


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
