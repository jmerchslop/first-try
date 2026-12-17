extends SceneTree

## FT24C3: the Selfie phone shows a real selfie picture after the snap, and during the killcam
## the Handheld console screen shows a snapshot taken from the eyes at the kill.

const PROFILE_PATH := "user://ft24c3_profile.cfg"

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
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	_test_viewports()
	await _test_selfie()
	await _test_character_swap()
	await _test_handheld_replay()
	await _test_other_replay()
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT24C3 the live profile file is left alone")
	print("FT24C3_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_viewports() -> void:
	var ps := _player.prop_screens()
	_expect(ps != null and _player.find_children("PropScreens", "", true, false).size() == 1, "FT24C3 there is one PropScreens node")
	if ps == null:
		return
	_expect(ps.selfie_view != null and ps.selfie_view.size == Vector2i(144, 256) and ps.selfie_view.own_world_3d, "FT24C3 the selfie view is 144x256 with its own world")
	_expect(ps.snap_view != null and ps.snap_view.size == Vector2i(256, 184), "FT24C3 the kill snapshot view is 256x184")
	_expect(ps.selfie_view.render_target_update_mode == SubViewport.UPDATE_DISABLED and ps.snap_view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "FT24C3 both views are idle (not updating) before they are needed")
	_expect(ps.selfie_body != null and ps.selfie_cam != null and ps.selfie_cam.current, "FT24C3 the selfie view holds a copy of the body and its own camera")
	_expect(_body_shadows_only(), "FT24C3 the real player body is still shadows-only")
	_expect(_player.find_children("*", "Light3D", true, false).filter(func(n): return not ps.selfie_view.is_ancestor_of(n)).size() == _main_lights(), "FT24C3 no new lights in the game world")


func _main_lights() -> int:
	var ps := _player.prop_screens()
	var count := 0
	for n in _player.find_children("*", "Light3D", true, false):
		if ps == null or ps.selfie_view == null or not ps.selfie_view.is_ancestor_of(n):
			count += 1
	return count


func _test_selfie() -> void:
	await _airborne(4)
	var mat := _player.selfie_screen_material()
	_player.kit_trick_pressed("selfie")
	var dur := TrickCatalog.duration("selfie")
	var photo_before_snap := false
	var guard := 0
	while _player._kit_trick_clock < dur * 0.45 and guard < 200:
		await physics_frame
		guard += 1
		if _player.selfie_shows_photo():
			photo_before_snap = true
	_expect(not photo_before_snap and mat.albedo_texture == null, "FT24C3 before the snap the phone shows its live colour, no photo")
	guard = 0
	while _player._kit_trick_clock < dur * 0.75 and _player.kit_trick_active() and guard < 200:
		await physics_frame
		guard += 1
	var ps := _player.prop_screens()
	_expect(_player.selfie_shows_photo() and mat.albedo_texture == ps.selfie_texture() and ps.selfie_taken, "FT24C3 after the snap the phone screen shows the selfie picture")
	_expect(ps.selfie_view.render_target_update_mode != SubViewport.UPDATE_ALWAYS, "FT24C3 the selfie view does not keep updating after the picture")
	guard = 0
	while _player.kit_trick_active() and guard < 200:
		await physics_frame
		guard += 1
	for _i in 4:
		await physics_frame
	_expect(not _player.selfie_shows_photo() and mat.albedo_texture == null, "FT24C3 when the selfie ends the phone goes back to its plain screen")
	_expect(_body_shadows_only(), "FT24C3 the selfie picture never makes the real body visible")


func _test_character_swap() -> void:
	var ps := _player.prop_screens()
	var before := ps.selfie_body
	_player.apply_character("ace_partner")
	for _i in 3:
		await process_frame
	var swapped := ps.selfie_body != null and ps.selfie_body != before and ps.selfie_view.find_children("SelfieBody", "", true, false).size() == 1
	_player.apply_character("arcade_ace")
	for _i in 3:
		await process_frame
	_expect(swapped and ps.selfie_view.find_children("SelfieBody", "", true, false).size() == 1, "FT24C3 changing character swaps the selfie copy (one copy only)")


func _test_handheld_replay() -> void:
	await _airborne(4)
	var ps := _player.prop_screens()
	ps.snap_taken = false
	_player.kit_trick_pressed("handheld")
	var guard := 0
	while _player.kit_trick_active() and guard < 300:
		await physics_frame
		guard += 1
	for _i in 6:
		await physics_frame
	var live_tex_before: Texture2D = _handheld_mat().albedo_texture
	var fired := _shoot()
	guard = 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	_expect(fired and ps.snap_taken, "FT24C3 the kill takes one snapshot from the eyes")
	var snap_frames := 0
	var wrong := false
	var live_clip_kept := true
	guard = 0
	while _player.is_replaying() and guard < 3000:
		var mat := _handheld_mat()
		if _player.handheld_shows_snapshot():
			snap_frames += 1
			if mat.albedo_texture != ps.snap_texture() or _player.replay_kit_id() != "handheld":
				wrong = true
		elif _player.replay_kit_id() == "handheld" and mat.albedo_texture != live_tex_before:
			live_clip_kept = false
		await physics_frame
		guard += 1
	_expect(snap_frames > 5 and not wrong, "FT24C3 during the killcam the Handheld screen shows the snapshot while the console is up (frames=%d)" % snap_frames)
	_expect(live_clip_kept, "FT24C3 the snapshot is the snapshot texture only while shown")
	_expect(not _player.handheld_shows_snapshot() and _handheld_mat().albedo_texture == live_tex_before and live_tex_before == _player.handheld_view().get_texture(), "FT24C3 after the replay the console screen is back to its mini trickshot clip")
	_expect(ps.snap_view.render_target_update_mode != SubViewport.UPDATE_ALWAYS, "FT24C3 the snapshot view does not keep updating")


func _test_other_replay() -> void:
	await _airborne(4)
	_player.kit_trick_pressed("coffee_sip")
	for _i in 20:
		await physics_frame
	_shoot()
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	var snap_seen := false
	guard = 0
	while _player.is_replaying() and guard < 3000:
		if _player.handheld_shows_snapshot():
			snap_seen = true
		await physics_frame
		guard += 1
	_expect(not snap_seen and _handheld_mat().albedo_texture == _player.handheld_view().get_texture(), "FT24C3 a coffee sip killcam never puts the snapshot on the Handheld screen")


func _handheld_mat() -> StandardMaterial3D:
	var console := _player.prop_node("handheld")
	var screen := console.get_node_or_null("Screen") as MeshInstance3D
	return screen.material_override as StandardMaterial3D


func _shoot() -> bool:
	var t := _target()
	if t == null:
		return false
	_player.aim_at_world(t.aim_point())
	return _player.fire_sniper()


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
