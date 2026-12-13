extends SceneTree

## Main menu and Character Select. Headless suites leave the menu off unless the test flag is on.

const SAVE_PATH := "user://ft22a_character.cfg"
# Locked-slot checks point her at a folder that does not exist.
const SLOT_2 := "ace_partner"
const MISSING_BODY := "res://assets/models/characters/missing/ace_partner_body.glb"
const MISSING_ARMS := "res://assets/models/characters/missing/ace_partner_arms_viewmodel.glb"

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
	_test_save()
	await _load_arena()
	_test_flag_off()
	MainMenuPanel.force_main_menu_for_tests = true
	MainMenuPanel.force_settings_path = SAVE_PATH
	SpawnPicker.force_active_for_tests = true
	await _load_arena()
	await _test_flag_on()
	await _test_characters()
	await _test_settings_and_quit()
	await _test_play_and_pause()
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
	_expect(FileAccess.file_exists(CharacterRoster.LIVE_PATH) == _live_existed, "FT22A the live character file is left alone")
	print("FT22A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_roster() -> void:
	var names := CharacterRoster.ids()
	_expect(names.size() == 2 and names[0] == "arcade_ace" and names[1] == SLOT_2, "FT22A the roster is Arcade Ace then Ace Partner")
	var ace := CharacterRoster.get_character("arcade_ace")
	_expect(ace["body_glb_path"] == PlayerController.PLAYER_BODY_PATH and ace["arms_glb_path"] == PlayerController.PLAYER_ARMS_PATH and CharacterRoster.is_ready("arcade_ace"), "FT22A Arcade Ace uses the shipped body and arms")
	var challenger := CharacterRoster.get_character(SLOT_2)
	_expect(challenger["display_name"] == "ACE PARTNER" and challenger["tagline"] == "Arcade Ace's trickshot partner." and CharacterRoster.body_path(SLOT_2).ends_with("ace_partner_body.glb") and CharacterRoster.arms_path(SLOT_2).ends_with("ace_partner_arms_viewmodel.glb"), "FT22A slot 2 is named ACE PARTNER and points at her two files")
	_hide_slot_2()
	_expect(not CharacterRoster.is_ready(SLOT_2) and CharacterRoster.resolve_id(SLOT_2) == "arcade_ace" and CharacterRoster.body_path_for(SLOT_2) == PlayerController.PLAYER_BODY_PATH and CharacterRoster.arms_path_for(SLOT_2) == PlayerController.PLAYER_ARMS_PATH, "FT22A slot 2 is locked and resolves to Arcade Ace")
	_expect(not CharacterRoster.has("nope") and CharacterRoster.get_character("nope")["id"] == "arcade_ace" and CharacterRoster.resolve_id("nope") == "arcade_ace", "FT22A an unknown id falls back to Arcade Ace")


func _test_save() -> void:
	_expect(CharacterRoster.load_selected(SAVE_PATH) == "arcade_ace", "FT22A a missing file selects Arcade Ace")
	_expect(not CharacterRoster.save_selected(SLOT_2, SAVE_PATH), "FT22A a locked character cannot be saved")
	_expect(CharacterRoster.save_selected("arcade_ace", SAVE_PATH) and CharacterRoster.load_selected(SAVE_PATH) == "arcade_ace", "FT22A Arcade Ace round-trips")
	_use_ace_files()
	_expect(CharacterRoster.is_ready(SLOT_2) and CharacterRoster.save_selected(SLOT_2, SAVE_PATH) and CharacterRoster.load_selected(SAVE_PATH) == SLOT_2, "FT22A an unlocked slot 2 round-trips")
	_hide_slot_2()
	_expect(CharacterRoster.load_selected(SAVE_PATH) == "arcade_ace", "FT22A a saved slot 2 without files loads Arcade Ace")
	var file := ConfigFile.new()
	file.set_value("character", "selected_id", "nope")
	file.save(SAVE_PATH)
	_expect(CharacterRoster.load_selected(SAVE_PATH) == "arcade_ace", "FT22A an unknown saved id loads Arcade Ace")
	_remove(SAVE_PATH)


func _test_flag_off() -> void:
	var menu := _hud.main_menu()
	_expect(menu != null and not menu.is_open() and not paused, "FT22A the menu exists and stays closed while the flag is off")
	var button := _hud.main_menu_button()
	_expect(button != null and not button.visible, "FT22A the pause MAIN MENU button is hidden while the flag is off")


func _test_flag_on() -> void:
	var menu := _hud.main_menu()
	_expect(menu.is_open() and menu.visible and paused and not _hud.spawn_picker().is_open() and menu.current_view() == "title", "FT22A the flag opens the title and leaves the spawn map closed")
	_expect(menu.subtitle_text() == "CHARACTER: ARCADE ACE", "FT22A the subtitle names Arcade Ace")
	_expect(_view_camera() == menu.menu_camera() and menu.menu_camera().name == "MenuCam", "FT22A MenuCam is the viewport camera")
	_expect(_hud.play_hud_hidden(), "FT22A no other HUD child is visible")
	_expect(menu.warm_up_button().disabled and menu.warm_up_button().text == "WARM UP - COMING SOON", "FT22A WARM UP is disabled and says COMING SOON")
	_expect(not menu.kit_button().visible, "FT22A KIT & TREE is hidden while the skill tree is off")
	_expect(menu.play_button().text == "PLAY RUN" and menu.characters_button().text == "CHARACTERS" and menu.settings_button().text == "SETTINGS" and menu.quit_button().text == "QUIT", "FT22A the title buttons are PLAY RUN, CHARACTERS, SETTINGS and QUIT")
	var origin := _player.global_position
	Input.action_press("move_forward")
	for _i in 20:
		await physics_frame
	Input.action_release("move_forward")
	_expect(_player.global_position.distance_to(origin) < 0.01, "FT22A holding forward on the title does not move the player")
	var cam_start := menu.menu_camera().global_position
	var moved := false
	for _i in 90:
		await process_frame
		if menu.menu_camera().global_position.distance_to(cam_start) > 0.01:
			moved = true
			break
	_expect(moved, "FT22A MenuCam orbits")
	_press_esc(menu)
	_expect(menu.is_open() and menu.current_view() == "title", "FT22A Esc on the title keeps the menu open")


func _test_characters() -> void:
	var menu := _hud.main_menu()
	menu.show_characters()
	_expect(menu.current_view() == "characters" and menu.card_status_text("arcade_ace") == "SELECTED" and menu.card_select_button("arcade_ace").disabled, "FT22A Arcade Ace is selected")
	_expect(menu.card_status_text(SLOT_2) == CharacterRoster.COMING_SOON_TEXT and menu.card_select_button(SLOT_2).text == "LOCKED" and menu.card_select_button(SLOT_2).disabled and _card_has(SLOT_2, "ace_partner_body.glb") and _card_has(SLOT_2, "ace_partner_arms_viewmodel.glb"), "FT22A slot 2 says it is coming soon and lists both files")
	var before := _player.character_id
	menu.select_character(SLOT_2)
	var applied := _player.apply_character(SLOT_2)
	_expect(before == "arcade_ace" and applied == "arcade_ace" and _player.character_id == "arcade_ace", "FT22A selecting the locked slot keeps Arcade Ace")
	_press_esc(menu)
	_expect(menu.current_view() == "title" and menu.is_open(), "FT22A Esc returns to the title")
	menu.show_characters()
	menu.back_button().pressed.emit()
	_expect(menu.current_view() == "title", "FT22A BACK returns to the title")
	_use_ace_files()
	menu.show_characters()
	_expect(menu.card_status_text(SLOT_2) == "READY" and menu.card_select_button(SLOT_2).text == "SELECT" and not menu.card_select_button(SLOT_2).disabled, "FT22A slot 2 is READY once her files exist")
	var old_arms := _player.player_arms_node()
	var old_body := _player.player_body_node()
	menu.card_select_button(SLOT_2).pressed.emit()
	var arms := _player.player_arms_node()
	var body := _player.player_body_node()
	_expect(_player.character_id == SLOT_2 and menu.card_status_text(SLOT_2) == "SELECTED" and menu.card_status_text("arcade_ace") == "READY" and menu.subtitle_text() == "CHARACTER: ACE PARTNER", "FT22A SELECT moves the badge and the subtitle")
	_expect(arms != null and arms != old_arms and arms.get_parent().name == "Rifle" and body != null and body != old_body and body.get_parent() == _player, "FT22A SELECT puts new arms on the rifle and a new body on the player")
	var file := ConfigFile.new()
	_expect(file.load(SAVE_PATH) == OK and str(file.get_value("character", "selected_id", "")) == SLOT_2, "FT22A the pick is saved")
	menu.select_character("arcade_ace")
	_expect(_player.character_id == "arcade_ace" and menu.subtitle_text() == "CHARACTER: ARCADE ACE" and menu.card_status_text("arcade_ace") == "SELECTED" and menu.card_select_button(SLOT_2).text == "SELECT", "FT22A Arcade Ace can be picked back")
	_hide_slot_2()
	menu.refresh_cards()
	_expect(menu.card_status_text(SLOT_2) == CharacterRoster.COMING_SOON_TEXT and menu.card_select_button(SLOT_2).text == "LOCKED" and menu.card_select_button(SLOT_2).disabled, "FT22A removing the files locks slot 2 again")


func _test_settings_and_quit() -> void:
	var menu := _hud.main_menu()
	_hud.settings_from_menu()
	_expect(_hud.settings_visible() and paused and not menu.visible, "FT22A SETTINGS shows the panel and stays paused")
	_hud.set_paused(false)
	_expect(menu.is_open() and menu.visible and menu.current_view() == "title" and paused and not _hud.settings_visible(), "FT22A RESUME returns to the title and stays paused")
	menu.quit_button().pressed.emit()
	_expect(menu.quit_called, "FT22A QUIT is recorded while the test flag is on")


func _test_play_and_pause() -> void:
	var menu := _hud.main_menu()
	menu.play_button().pressed.emit()
	_expect(not menu.is_open() and _hud.spawn_picker().is_open() and _view_camera() == _eye() and _play_hud_back(), "FT22A PLAY RUN closes the menu, opens the spawn map, and brings the HUD back")
	_hud.spawn_picker().choose(2)
	for _i in 8:
		await physics_frame
	_expect(not paused and _player.get_clip().active_drop == 2, "FT22A choosing drop 2 unpauses at that drop")
	_hud.set_paused(true)
	var button := _hud.main_menu_button()
	_expect(button.visible and not button.disabled, "FT22A MAIN MENU is visible and enabled on the pad")
	button.pressed.emit()
	_expect(menu.is_open() and _view_camera() == menu.menu_camera(), "FT22A MAIN MENU opens the title on MenuCam")
	menu.play_button().pressed.emit()
	_expect(_hud.spawn_picker().is_open(), "FT22A PLAY RUN from the second visit opens the map")
	_hud.spawn_picker().choose(4)
	for _i in 8:
		await physics_frame
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 240:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	var opened := _hud.go_to_main_menu()
	_expect(not opened and not menu.is_open() and _player.get_clip().state == ClipState.State.AIRBORNE, "FT22A the main menu is refused while the clip is airborne")


func _test_boot() -> void:
	_use_ace_files()
	CharacterRoster.save_selected(SLOT_2, SAVE_PATH)
	await _load_arena()
	_expect(_player.character_id == SLOT_2 and _player.player_arms_node() != null and _player.player_arms_node().get_parent().name == "Rifle" and _player.player_body_node() != null and _player.player_body_node().get_parent() == _player, "FT22A a saved unlocked slot 2 is the character at startup")
	_hide_slot_2()
	await _load_arena()
	_expect(_player.character_id == "arcade_ace" and _player.player_arms_node() != null, "FT22A a saved slot 2 with no files boots as Arcade Ace with arms")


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


func _hide_slot_2() -> void:
	CharacterRoster.path_overrides_for_tests[SLOT_2] = {"body": MISSING_BODY, "arms": MISSING_ARMS}


func _use_ace_files() -> void:
	CharacterRoster.path_overrides_for_tests[SLOT_2] = {
		"body": PlayerController.PLAYER_BODY_PATH,
		"arms": PlayerController.PLAYER_ARMS_PATH,
	}


func _press_esc(menu: MainMenuPanel) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	menu._input(event)


func _card_has(id: String, text: String) -> bool:
	var button := _hud.main_menu().card_select_button(id)
	if button == null:
		return false
	for child in button.get_parent().get_children():
		if child is Label and (child as Label).text.contains(text):
			return true
	return false


func _eye() -> Camera3D:
	return _player.get_node("CameraPivot/Camera3D") as Camera3D


func _view_camera() -> Camera3D:
	return _player.get_viewport().get_camera_3d()


func _play_hud_back() -> bool:
	if _hud.play_hud_hidden():
		return false
	for child in _hud.get_children():
		if child.name == "MainMenu" or child.name == "Pause" or child.name == "SpawnPicker" or child.name == "KitTree":
			continue
		if child is CanvasItem and (child as CanvasItem).visible:
			return true
	return false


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
