extends SceneTree

## FT24B2: CEREAL EAT, HANDHELD and BLUNT ROLL (2H: the sniper is put away, both hands on the prop).

const PROFILE_PATH := "user://ft24b2_profile.cfg"
const NEW := ["cereal_eat", "handheld", "blunt_roll"]
const WANT := {
	"cereal_eat": ["CEREAL EAT", 1.20, 1650, "first_person", "res://assets/models/props/cereal_bowl_prop.glb", "CerealBowlProp"],
	"handheld": ["HANDHELD", 1.30, 1750, "first_person", "res://assets/models/props/handheld_console_prop.glb", "HandheldConsoleProp"],
	"blunt_roll": ["BLUNT ROLL", 1.10, 1500, "third_person", "res://assets/models/props/blunt_prop.glb", "BluntProp"],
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
	_test_greybox()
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
	await _test_cut_short()
	_expect(_player.get_node("CameraPivot").find_children("PlayerArms", "", true, false).size() <= 1 and _player.find_children("*", "Light3D", true, false).size() == _lights_before, "FT24B2 still one PlayerArms and no new lights")
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT24B2 the live profile file is left alone")
	print("FT24B2_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


var _lights_before := 0


func _test_catalog() -> void:
	_expect(TrickCatalog.ids().size() == 11 and TrickCatalog.ids().slice(8) == ["cereal_eat", "handheld", "blunt_roll"], "FT24B2 the catalog ends with cereal eat, handheld, blunt roll (11 tricks)")
	for id in NEW:
		var w: Array = WANT[id]
		_expect(TrickCatalog.title(id) == w[0] and TrickCatalog.is_prop(id) and TrickCatalog.is_two_hand(id) and HeldTricks.is_two_hand_held(id), "FT24B2 %s is a 2H prop trick" % w[0])
		_expect(is_equal_approx(TrickCatalog.duration(id), w[1]) and TrickCatalog.likes(id) == w[2] and TrickCatalog.likes(id) == TrickCatalog.likes_for(w[1], TrickCatalog.TWO_HAND), "FT24B2 %s lasts %.2f s and pays %d Likes" % [w[0], w[1], w[2]])
		_expect(TrickCatalog.killcam_pov(id) == w[3] and TrickCatalog.prop_glb_path(id) == w[4] and HeldTricks.root_name(id) == w[5], "FT24B2 %s has its POV field, glb path and root name" % w[0])
	var profile := CreatorProfile.new()
	var ok := true
	for id in NEW:
		ok = ok and profile.set_kit_slot(1, id)
	_expect(ok, "FT24B2 each new trick can go in a slot")


func _test_greybox() -> void:
	var ok := true
	for id in NEW:
		var g := HeldTricks.greybox(id)
		ok = ok and g.name == WANT[id][5]
		if id == "cereal_eat":
			ok = ok and g.get_node_or_null("Spoon") != null
		if id == "handheld":
			ok = ok and g.get_node_or_null("Screen") != null
		if id == "blunt_roll":
			ok = ok and g.get_node_or_null("Ember") != null
		g.free()
	_expect(ok, "FT24B2 the greybox stand-ins have the same node names")


func _test_loaded() -> void:
	_lights_before = _player.find_children("*", "Light3D", true, false).size()
	var ok := true
	for id in NEW:
		var prop := _player.prop_node(id)
		ok = ok and prop != null and prop.has_meta("from_glb") and prop.name == WANT[id][5] and not prop.visible
	_expect(ok, "FT24B2 the three props load from Polycount's glbs, hidden")
	_expect(_player.handheld_view() != null and _player.handheld_view().size == Vector2i(128, 92), "FT24B2 the handheld has a small SubViewport for its screen")
	_expect(_player.ember_material() != null and _player.ember_material().emission_enabled, "FT24B2 the ember has a glow material")


func _test_trick(id: String, who: String) -> void:
	var title: String = WANT[id][0]
	var tag := "%s %s" % [who.to_upper(), title]
	await _airborne(4)
	_expect(_player.kit_trick_pressed(id), "FT24B2 %s starts in the air" % tag)
	_expect(_player.kit_trick_fire_locked() and not _player.fire_sniper() and _player.tape_chain_text() == "", "FT24B2 %s locks the shot and pays nothing yet" % tag)
	var duration := TrickCatalog.duration(id)
	var cam := _player.get_node("CameraPivot/Camera3D") as Node3D
	var mid := 0.36 if id == "cereal_eat" else 0.5
	_player._kit_trick_clock = duration * mid
	_player._apply_swap_pose()
	var sk := _player.trick_arms_skeleton()
	_expect(not _rifle().visible and _player.trick_arms_node() != null and _player.trick_arms_node().visible and _player.prop_visible(id), "FT24B2 %s the rifle is away, TrickArms and the prop show" % tag)
	var pose := HeldTricks.two_hand_pose(id, mid, duration * mid)
	var ok := true
	for side in ["Left", "Right"]:
		var grip := sk.global_transform * ArmHold.hand_pose(sk, side) * ArmHold.grip_frame(sk, side)
		var want := cam.global_transform * (pose[side.to_lower()] as Transform3D)
		ok = ok and grip.origin.distance_to(want.origin) < 0.002 and grip.basis.z.dot(want.basis.z) > 0.999
	_expect(ok, "FT24B2 %s both hand bones land on their fist targets" % tag)
	var prop := _player.prop_node(id)
	var prop_cam := cam.global_transform.affine_inverse() * prop.global_transform
	_expect(prop_cam.origin.z < -0.2 and prop_cam.origin.z > -0.8, "FT24B2 %s the prop is in front of me" % tag)
	if id == "cereal_eat":
		var spoon := prop.get_node("Spoon") as Node3D
		var right := sk.global_transform * ArmHold.hand_pose(sk, "Right") * ArmHold.grip_frame(sk, "Right")
		_expect(spoon.global_transform.origin.distance_to(right.origin) < 0.05 and HeldTricks.spoon_up(mid) > 0.9, "FT24B2 %s the spoon is in the right fist, up at my mouth" % tag)
	if id == "handheld":
		var screen_n := (cam.global_transform.affine_inverse().basis * (prop.get_node("Screen") as Node3D).global_transform.basis.z).normalized()
		_expect(screen_n.z > 0.7 and not _player.handheld_shows_hit(), "FT24B2 %s the screen faces me, shot still flying" % tag)
		_player._kit_trick_clock = duration * 0.80
		_player._apply_swap_pose()
		_expect(_player.handheld_shows_hit(), "FT24B2 %s the mini clip shows HIT! near the end" % tag)
	if id == "blunt_roll":
		var low := _player.ember_material().emission_energy_multiplier
		_player._kit_trick_clock = duration * 0.75
		_player._apply_swap_pose()
		_expect(_player.ember_material().emission_energy_multiplier > low * 2.0, "FT24B2 %s the ember glows brighter on the hit" % tag)
	_player._kit_trick_clock = 0.0
	var frames := 0
	while _player.kit_trick_active() and frames < 120:
		await physics_frame
		frames += 1
	var expect_frames := int(round(duration * 60.0))
	_expect(absi(frames - expect_frames) <= 4 and _player.tape_chain_text().contains(title) and _player.tape_math_text().begins_with(str(WANT[id][2])), "FT24B2 %s finishes in about %d frames and pays %d" % [tag, expect_frames, WANT[id][2]])
	_expect(_rifle().visible and not _player.trick_arms_node().visible and ArmHold.arm_at_rest(sk, "Left") and ArmHold.arm_at_rest(sk, "Right") and not prop.visible, "FT24B2 %s afterwards the rifle is back and TrickArms is hidden at rest" % tag)


func _test_cut_short() -> void:
	await _airborne(4)
	_expect(_player.kit_trick_pressed("handheld"), "FT24B2 a handheld starts")
	_player.teleport_to_drop(4)
	for _i in 2:
		await physics_frame
	_expect(not _player.kit_trick_active() and _player.tape_chain_text() == "" and _rifle().visible and not _player.trick_arms_node().visible, "FT24B2 cut short, it pays nothing and the rifle comes back")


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
