extends SceneTree

## Ace Partner is a real Character Select slot. Her files, not a test override, make her ready.

const SAVE_PATH := "user://ft22b_character.cfg"
const EYE_Y := 1.5463

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _live_existed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_live_existed = FileAccess.file_exists(CharacterRoster.LIVE_PATH)
	_remove(SAVE_PATH)
	_test_roster()
	await _test_files()
	await _load_arena()
	_test_flag_off()
	MainMenuPanel.force_main_menu_for_tests = true
	MainMenuPanel.force_settings_path = SAVE_PATH
	SpawnPicker.force_active_for_tests = true
	await _load_arena()
	await _test_select()
	await _test_boot()
	_remove(SAVE_PATH)
	MainMenuPanel.force_main_menu_for_tests = false
	MainMenuPanel.force_settings_path = ""
	CharacterRoster.path_overrides_for_tests.clear()
	SpawnPicker.force_active_for_tests = false
	PlayerController.force_progression_for_tests = false
	PlayerController.force_quota_run_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CharacterRoster.LIVE_PATH) == _live_existed, "FT22B the live character file is left alone")
	print("FT22B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_roster() -> void:
	var names := CharacterRoster.ids()
	var partner := CharacterRoster.get_character("ace_partner")
	var ace := CharacterRoster.get_character("arcade_ace")
	_expect(names.size() == 2 and names[0] == "arcade_ace" and names[1] == "ace_partner", "FT22B the roster is Arcade Ace then Ace Partner")
	_expect(partner["display_name"] == "ACE PARTNER" and partner["tagline"] == "Arcade Ace's trickshot partner." and partner["accent_color"] == Color(0.42, 0.62, 1.0) and partner["body_glb_path"] == "res://assets/models/characters/ace_partner_body.glb" and partner["arms_glb_path"] == "res://assets/models/characters/ace_partner_arms_viewmodel.glb", "FT22B Ace Partner has her name, tagline, colour and files")
	_expect(CharacterRoster.is_ready("ace_partner") and CharacterRoster.resolve_id("ace_partner") == "ace_partner", "FT22B Ace Partner is ready and resolves to herself")
	_expect(ace["display_name"] == "ARCADE ACE" and ace["body_glb_path"] == PlayerController.PLAYER_BODY_PATH and ace["arms_glb_path"] == PlayerController.PLAYER_ARMS_PATH and CharacterRoster.is_ready("arcade_ace"), "FT22B Arcade Ace is unchanged")


func _test_files() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var hers := PlayerController.player_arms_from(CharacterRoster.arms_path("ace_partner"))
	var his := PlayerController.player_arms_from(PlayerController.PLAYER_ARMS_PATH)
	holder.add_child(hers)
	holder.add_child(his)
	await process_frame
	var same_hands := _hand_local(hers, "LeftHand").distance_to(_hand_local(his, "LeftHand")) <= 0.01 and _hand_local(hers, "RightHand").distance_to(_hand_local(his, "RightHand")) <= 0.01
	_expect(hers != null and hers.name == "PlayerArms" and hers.find_child("GunAnchor_Sniper", true, false) == null and hers.transform.is_equal_approx(his.transform), "FT22B her arms are PlayerArms, the anchor is consumed, and the grip matches Arcade Ace")
	_expect(same_hands, "FT22B her hands land on Arcade Ace's grip points")
	_expect(_has_material(hers, "M_AcePartner_Arms"), "FT22B her arms material is M_AcePartner_Arms")
	var body := PlayerController.player_body_from(CharacterRoster.body_path("ace_partner"))
	var eye := body.find_child("EyeAnchor", true, false) as Node3D
	_expect(body.name == "PlayerBody" and body.find_children("*", "Skeleton3D", true, false).size() == 1 and body.find_child("Body_Capsule", true, false) == null and eye != null and absf(eye.position.y - EYE_Y) <= 0.001, "FT22B her body is PlayerBody with a skeleton and eyes at 1.5463")
	hers.free()
	his.free()
	body.free()
	holder.free()


func _test_flag_off() -> void:
	var menu := _hud.main_menu()
	_expect(_player.character_id == "arcade_ace" and menu != null and not menu.is_open(), "FT22B the player starts as Arcade Ace with the menu closed")


func _test_select() -> void:
	var menu := _hud.main_menu()
	_expect(_player.character_id == "arcade_ace" and menu.card_status_text("ace_partner") == "READY" and menu.card_select_button("ace_partner").text == "SELECT" and not menu.card_select_button("ace_partner").disabled, "FT22B the title starts on Arcade Ace and her card is READY")
	menu.show_characters()
	menu.card_select_button("ace_partner").pressed.emit()
	var arms := _player.player_arms_node()
	var body := _player.player_body_node()
	var saved := ConfigFile.new()
	_expect(_player.character_id == "ace_partner" and menu.card_status_text("ace_partner") == "SELECTED" and menu.card_status_text("arcade_ace") == "READY" and menu.subtitle_text() == "CHARACTER: ACE PARTNER", "FT22B SELECT moves the badge and the subtitle to Ace Partner")
	_expect(arms != null and arms.get_parent().name == "Rifle" and _has_material(arms, "M_AcePartner_Arms") and body != null and body.get_parent() == _player and _all_shadow_only(body) and _has_material(body, "M_AcePartner") and _player.find_children("PlayerArms", "", true, false).size() == 1 and _player.find_children("PlayerBodyShadow", "", true, false).size() == 1, "FT22B her arms and shadow body replace Arcade Ace with nothing left over")
	_expect(saved.load(SAVE_PATH) == OK and str(saved.get_value("character", "selected_id", "")) == "ace_partner", "FT22B the pick is saved")
	menu.back_button().pressed.emit()
	menu.play_button().pressed.emit()
	_expect(not menu.is_open() and _hud.spawn_picker().is_open() and _player.character_id == "ace_partner", "FT22B BACK then PLAY RUN opens the spawn map with her still selected")
	_hud.spawn_picker().choose(2)
	for _i in 8:
		await physics_frame
	_expect(not paused and _player.get_clip().active_drop == 2 and _player.player_arms_node() != null and _player.player_arms_node().get_parent().name == "Rifle" and _has_material(_player.player_arms_node(), "M_AcePartner_Arms"), "FT22B drop 2 unpauses with her arms on the rifle")


func _test_boot() -> void:
	await _load_arena()
	var menu := _hud.main_menu()
	_expect(_player.character_id == "ace_partner" and _has_material(_player.player_arms_node(), "M_AcePartner_Arms") and menu.subtitle_text() == "CHARACTER: ACE PARTNER", "FT22B a reload keeps Ace Partner and her arms")
	menu.show_characters()
	menu.select_character("arcade_ace")
	_expect(_player.character_id == "arcade_ace" and _has_material(_player.player_arms_node(), "M_ArcadeAce"), "FT22B picking Arcade Ace brings his arms back")
	await _load_arena()
	_expect(_player.character_id == "arcade_ace" and _hud.main_menu().subtitle_text() == "CHARACTER: ARCADE ACE", "FT22B a reload keeps Arcade Ace")


func _hand_local(arms: Node3D, bone_name: String) -> Vector3:
	var skeleton := arms.find_child("Skeleton3D", true, false) as Skeleton3D
	var index := skeleton.find_bone(bone_name)
	var pose := skeleton.get_bone_global_pose(index)
	return arms.to_local(skeleton.to_global(pose.origin))


func _has_material(node: Node, material_name: String) -> bool:
	if node == null:
		return false
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.material_override != null and mesh_node.material_override.resource_name == material_name:
			return true
		var mesh := mesh_node.mesh
		if mesh != null:
			for surface in mesh.get_surface_count():
				var mat := mesh.surface_get_material(surface)
				if mat != null and mat.resource_name == material_name:
					return true
	for child in node.get_children():
		if _has_material(child, material_name):
			return true
	return false


func _all_shadow_only(node: Node) -> bool:
	if node is GeometryInstance3D and (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	for child in node.get_children():
		if not _all_shadow_only(child):
			return false
	return true


func _load_arena() -> void:
	if _arena != null and is_instance_valid(_arena):
		root.remove_child(_arena)
		_arena.free()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await process_frame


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
