extends SceneTree

## FT24C2: an Autograph killcam draws a signature on the lens while the marker signs.
## It stays until the replay ends, and no other killcam draws one.

const PROFILE_PATH := "user://ft24c2_profile.cfg"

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
	_test_signature_shape()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	_eye = _player.get_node("CameraPivot/Camera3D") as Camera3D
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	await _test_live_autograph_has_no_signature()
	await _test_autograph_killcam()
	await _test_other_killcam("coffee_sip")
	await _test_other_killcam("selfie")
	await _test_skip_clears()
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT24C2 the live profile file is left alone")
	print("FT24C2_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_signature_shape() -> void:
	var strokes := LensSignature.signature_strokes()
	_expect(strokes.size() == 3, "FT24C2 the signature has 3 pen strokes")
	var wide := true
	for stroke in strokes:
		for p in stroke:
			if absf(p.x) > 0.5 or absf(p.y) > 0.5:
				wide = false
	_expect(wide, "FT24C2 the signature strokes stay inside their box")
	_expect(is_equal_approx(LensSignature.SIGN_WIDTH_FRAC, 0.46) and is_equal_approx(LensSignature.INK_WIDTH_PX, 9.0), "FT24C2 the signature is 46% of the screen width, 9 px ink")
	_expect(HeldTricks.MARKER_SIGN[0] == 0.32 and HeldTricks.MARKER_SIGN[1] == 0.78, "FT24C2 the signature follows the marker's signing window (0.32 to 0.78)")


func _test_live_autograph_has_no_signature() -> void:
	await _airborne(4)
	_player.kit_trick_pressed("autograph")
	var seen := false
	for _i in 50:
		await physics_frame
		if _player.lens_signed():
			seen = true
	_expect(not seen, "FT24C2 a live AUTOGRAPH (no killcam) never draws on the lens")
	_shoot()
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	guard = 0
	while _player.is_replaying() and guard < 3000:
		await physics_frame
		guard += 1


func _test_autograph_killcam() -> void:
	await _airborne(4)
	_player.kit_trick_pressed("autograph")
	for _i in 30:
		await physics_frame
	var fired := _shoot()
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	var lens := _player.lens_signature()
	_expect(fired and _player.is_replaying() and _player.pov_trick() == "autograph" and lens != null, "FT24C2 an AUTOGRAPH kill starts an Autograph killcam with the lens layer")
	var layers := _player.find_children("LensSignature", "CanvasLayer", true, false)
	_expect(layers.size() == 1, "FT24C2 there is exactly one LensSignature layer")
	var before_sign_clean := true
	var grew := false
	var last_progress := 0.0
	var backwards := false
	var shown_after_kill := false
	var third_with_signature := false
	var max_points := 0
	guard = 0
	while _player.is_replaying() and guard < 3000:
		var fr: Dictionary = _player._replay_frame
		var progress := lens.progress()
		if progress + 0.0001 < last_progress:
			backwards = true
		if progress > last_progress + 0.0001 and last_progress > 0.0:
			grew = true
		last_progress = progress
		if str(fr.get("kit_id", "")) == "autograph":
			var along := float(fr.get("kit_clock", 0.0)) / TrickCatalog.duration("autograph")
			if along < HeldTricks.MARKER_SIGN[0] - 0.02 and lens.is_showing():
				before_sign_clean = false
		if _player.replay_index() > _player.replay_kill_frame() + 10 and lens.is_showing():
			shown_after_kill = true
			if _player.pov_cam_active():
				third_with_signature = true
		max_points = maxi(max_points, lens.point_count())
		await physics_frame
		guard += 1
	_expect(before_sign_clean, "FT24C2 the lens is clean before the marker starts signing")
	_expect(grew and not backwards, "FT24C2 the signature draws itself stroke by stroke and never undraws")
	_expect(max_points >= 30, "FT24C2 the finished signature has its full set of points (points=%d)" % max_points)
	_expect(shown_after_kill and third_with_signature, "FT24C2 the signature stays on the lens after the kill, through the third-person bounce")
	_expect(not _player.lens_signed() and lens.progress() == 0.0, "FT24C2 the lens is clean again when the replay ends")


func _test_other_killcam(id: String) -> void:
	await _airborne(4)
	_player.kit_trick_pressed(id)
	var two := TrickCatalog.is_two_hand(id)
	var n := int(TrickCatalog.duration(id) * 60.0 * (0.55 if not two else 1.0)) + (6 if two else 0)
	for _i in n:
		await physics_frame
	_shoot()
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	var seen := false
	guard = 0
	while _player.is_replaying() and guard < 3000:
		if _player.lens_signed():
			seen = true
		await physics_frame
		guard += 1
	_expect(not seen, "FT24C2 a %s killcam never draws a signature" % id.to_upper())


func _test_skip_clears() -> void:
	await _airborne(4)
	_player.kit_trick_pressed("autograph")
	for _i in 30:
		await physics_frame
	_shoot()
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	guard = 0
	while _player.is_replaying() and not _player.lens_signed() and guard < 1500:
		await physics_frame
		guard += 1
	var was := _player.lens_signed()
	_player.stop_replay()
	await process_frame
	_expect(was and not _player.lens_signed() and _view() == _eye, "FT24C2 skipping the replay clears the signature and returns to the eyes")
	_player.start_replay()
	guard = 0
	var again := false
	while _player.is_replaying() and guard < 3000:
		if _player.lens_signed():
			again = true
		await physics_frame
		guard += 1
	_expect(again and not _player.lens_signed(), "FT24C2 a rewatch draws the signature again and clears it at the end")


func _shoot() -> bool:
	var t := _target()
	if t == null:
		return false
	_player.aim_at_world(t.aim_point())
	return _player.fire_sniper()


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
