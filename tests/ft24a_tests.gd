extends SceneTree

## Pre-run trick kit, plus Coffee Sip (1H) and Defib Charge (2H).

const PROFILE_PATH := "user://ft24a_profile.cfg"
const CHARACTER_PATH := "user://ft24a_character.cfg"

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _profile_existed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_profile_existed = FileAccess.file_exists(CreatorProfile.LIVE_PATH)
	_remove(PROFILE_PATH)
	_remove(CHARACTER_PATH)
	_test_catalog()
	_test_profile()
	_test_tracker()
	_remove(PROFILE_PATH)
	MainMenuPanel.force_main_menu_for_tests = true
	MainMenuPanel.force_settings_path = CHARACTER_PATH
	SpawnPicker.force_active_for_tests = true
	PlayerController.force_progression_for_tests = false
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	_player.profile_path = PROFILE_PATH
	PlayerController.force_progression_for_tests = true
	for _i in 8:
		await process_frame
	await _test_flow()
	await _test_coffee()
	await _test_defib()
	await _test_constants()
	_remove(PROFILE_PATH)
	_remove(CHARACTER_PATH)
	MainMenuPanel.force_main_menu_for_tests = false
	MainMenuPanel.force_settings_path = ""
	SpawnPicker.force_active_for_tests = false
	PlayerController.force_progression_for_tests = false
	PlayerController.force_quota_run_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT24A the live profile file is left alone")
	print("FT24A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_catalog() -> void:
	var ids := TrickCatalog.ids()
	_expect(ids.slice(0, 4) == ["frontflip", "backflip", "coffee_sip", "defib_charge"], "FT24A the catalog order is frontflip, backflip, coffee sip, defib charge")
	_expect(is_equal_approx(TrickCatalog.LIKES_PER_SECOND, 800.0) and is_equal_approx(TrickCatalog.ONE_HAND_MULT, 1.0) and is_equal_approx(TrickCatalog.TWO_HAND_MULT, 1.7) and TrickCatalog.LIKES_ROUND_TO == 50, "FT24A likes use 800 per second, 1.0 and 1.7, rounded to 50")
	_expect(TrickCatalog.is_one_hand(TrickCatalog.COFFEE_SIP) and is_equal_approx(TrickCatalog.duration(TrickCatalog.COFFEE_SIP), 0.75) and TrickCatalog.likes(TrickCatalog.COFFEE_SIP) == 600, "FT24A COFFEE SIP is 1H, 0.75 s, and 600 Likes")
	_expect(TrickCatalog.is_two_hand(TrickCatalog.DEFIB_CHARGE) and is_equal_approx(TrickCatalog.duration(TrickCatalog.DEFIB_CHARGE), 1.15) and TrickCatalog.likes(TrickCatalog.DEFIB_CHARGE) == 1550, "FT24A DEFIB CHARGE is 2H, 1.15 s, and 1,550 Likes")
	_expect(TrickCatalog.is_two_hand(TrickCatalog.FRONTFLIP) and TrickCatalog.is_two_hand(TrickCatalog.BACKFLIP) and is_equal_approx(TrickCatalog.duration(TrickCatalog.FRONTFLIP), 0.60) and TrickCatalog.likes(TrickCatalog.FRONTFLIP) == TrickTracker.FLIP_BASE and TrickCatalog.likes(TrickCatalog.BACKFLIP) == TrickTracker.FLIP_BASE, "FT24A the flips stay 2H, 0.60 s, and FLIP_BASE")
	_expect(TrickCatalog.likes_for(1.0, TrickCatalog.TWO_HAND) > TrickCatalog.likes_for(1.0, TrickCatalog.ONE_HAND), "FT24A a 2H trick pays more than a 1H trick of the same length")
	_expect(TrickCatalog.hand_badge(TrickCatalog.COFFEE_SIP) == TrickCatalog.BADGE_ONE_HAND and TrickCatalog.hand_badge(TrickCatalog.DEFIB_CHARGE) == TrickCatalog.BADGE_TWO_HAND and TrickCatalog.duration_text(TrickCatalog.COFFEE_SIP) == "0.75 s", "FT24A the badges are 1H CAN SHOOT and 2H STOWS GUN")
	_expect(TrickCatalog.killcam_pov(TrickCatalog.COFFEE_SIP) == TrickCatalog.POV_FIRST and TrickCatalog.killcam_pov(TrickCatalog.DEFIB_CHARGE) == TrickCatalog.POV_THIRD and TrickCatalog.killcam_pov(TrickCatalog.FRONTFLIP) == TrickCatalog.POV_THIRD, "FT24A coffee prefers first person and defib and the flips prefer third")
	_expect(TrickCatalog.prop_glb_path(TrickCatalog.COFFEE_SIP) == "res://assets/models/props/coffee_sip_prop.glb" and TrickCatalog.prop_glb_path(TrickCatalog.DEFIB_CHARGE) == "res://assets/models/props/defib_paddles_prop.glb" and TrickCatalog.prop_glb_path(TrickCatalog.FRONTFLIP) == "", "FT24A the prop paths point at the coffee and defib glbs")
	_expect(TrickCatalog.prop_id_for_label("COFFEE SIP") == TrickCatalog.COFFEE_SIP and TrickCatalog.prop_id_for_label("DEFIB CHARGE") == TrickCatalog.DEFIB_CHARGE and TrickCatalog.prop_id_for_label("FRONTFLIP") == "" and TrickCatalog.prop_id_for_label("Y-Y") == "", "FT24A a prop label maps back to its id and a flip does not")


func _test_profile() -> void:
	var fresh := CreatorProfile.new()
	_expect(fresh.kit_slot(0) == "frontflip" and fresh.kit_slot(1) == "backflip" and fresh.kit_slot(2) == "coffee_sip" and fresh.kit_slot(3) == "defib_charge", "FT24A a new profile ships the four-trick kit")
	_expect(not fresh.set_kit_slot(0, "Y-Y") and not fresh.set_kit_slot(0, "360") and not fresh.set_kit_slot(0, "spin") and fresh.kit_slot(0) == "frontflip", "FT24A Y-Y and spins are not slottable")
	_expect(fresh.set_kit_slot(2, CreatorProfile.TRICK_FRONTFLIP) and fresh.kit_slot(0) == "coffee_sip" and fresh.kit_slot(2) == "frontflip", "FT24A a duplicate pick swaps the two slots")
	var cycle := CreatorProfile.new()
	cycle.equipped_kit.clear()
	_expect(cycle.cycle_kit_slot(0) and cycle.kit_slot(0) == "frontflip" and cycle.cycle_kit_slot(0) and cycle.kit_slot(0) == "backflip" and cycle.cycle_kit_slot(0) and cycle.kit_slot(0) == "coffee_sip" and cycle.cycle_kit_slot(0) and cycle.kit_slot(0) == "defib_charge" and _cycles_to_empty(cycle), "FT24A the cycle reaches coffee sip and defib charge, then empty")
	var old := ConfigFile.new()
	old.set_value("creator", "equipped_kit", PackedStringArray(CreatorProfile.FT20A_DEFAULT_KIT))
	old.save(PROFILE_PATH)
	var upgraded := CreatorProfile.new()
	_expect(upgraded.load_from_path(PROFILE_PATH) and upgraded.kit_slot(2) == "coffee_sip" and upgraded.kit_slot(3) == "defib_charge", "FT24A the old two-flip default upgrades to the four-trick kit")
	var custom := ConfigFile.new()
	custom.set_value("creator", "equipped_kit", PackedStringArray(["frontflip", "", "backflip", ""]))
	custom.save(PROFILE_PATH)
	var kept := CreatorProfile.new()
	_expect(kept.load_from_path(PROFILE_PATH) and kept.kit_slot(0) == "frontflip" and kept.kit_slot(1) == "" and kept.kit_slot(2) == "backflip" and kept.kit_slot(3) == "", "FT24A a custom old kit is left as it was saved")
	var chosen := ConfigFile.new()
	chosen.set_value("creator", "kit_version", 2)
	chosen.set_value("creator", "equipped_kit", PackedStringArray(["", "", "", ""]))
	chosen.save(PROFILE_PATH)
	var emptied := CreatorProfile.new()
	_expect(emptied.load_from_path(PROFILE_PATH) and emptied.kit_slot(0) == "" and emptied.kit_slot(1) == "" and emptied.kit_slot(2) == "" and emptied.kit_slot(3) == "", "FT24A a version-2 kit that was emptied stays empty")
	var saved := CreatorProfile.new()
	_expect(saved.save_to_path(PROFILE_PATH), "FT24A the profile writes")
	var loaded := CreatorProfile.new()
	var file := ConfigFile.new()
	_expect(loaded.load_from_path(PROFILE_PATH) and loaded.kit_slot(0) == "frontflip" and loaded.kit_slot(2) == "coffee_sip" and file.load(PROFILE_PATH) == OK and int(file.get_value("creator", "kit_version", 0)) == 2, "FT24A a save round-trips the kit and writes kit version 2")
	_remove(PROFILE_PATH)


func _test_tracker() -> void:
	var grounded := TrickTracker.new()
	_expect(not grounded.register_kit_trick("COFFEE SIP"), "FT24A a sip on the ground is refused")
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	_expect(not tracker.register_kit_trick("FRONTFLIP") and not tracker.register_kit_trick("360"), "FT24A flips and spins are not kit-trick labels")
	_expect(tracker.register_kit_trick("COFFEE SIP") and tracker.base_sum() == 600 and tracker.unique_mult() == 1, "FT24A COFFEE SIP adds 600 in its own category")
	_expect(tracker.register_kit_trick("DEFIB CHARGE") and tracker.base_sum() == 2150 and tracker.unique_mult() == 2, "FT24A DEFIB CHARGE adds 1,550 in its own category")
	tracker.register_flip(true)
	tracker.add_yaw_degrees(360.0)
	_expect(tracker.has_spin() and tracker.chain_text().contains("FRONTFLIP") and tracker.chain_text().contains("360"), "FT24A flips and spins still join the chain")
	_expect(tracker.unique_mult() >= 4 and tracker.base_sum() == 2150 + TrickTracker.FLIP_BASE + TrickTracker.SPIN_360_BASE, "FT24A a flip and a spin still stack on top of the props")
	tracker.settle_kill(1, false, 0.0)
	_expect(tracker.chain_text() == "COFFEE SIP + DEFIB CHARGE + FRONTFLIP + 360 + NO-SCOPE" and tracker.likes() == tracker.base_sum() * tracker.unique_mult(), "FT24A the settled likes include the props, the flip, the spin, and the scope")
	var repeat := TrickTracker.new()
	repeat.set_airborne(true)
	repeat.register_kit_trick("COFFEE SIP")
	repeat.register_kit_trick("COFFEE SIP")
	_expect(repeat.base_sum() == 900, "FT24A a second sip in a row is worth 300")


func _test_flow() -> void:
	var menu := _hud.main_menu()
	var picker := _hud.spawn_picker()
	menu.play_button().pressed.emit()
	var panel := _hud.pre_run_panel()
	_expect(panel != null and panel.is_open() and menu.is_open() and not menu.visible and paused and picker != null and not picker.is_open(), "FT24A PLAY RUN opens the kit screen and leaves the spawn map closed")
	_expect(panel.character_text() == "CHARACTER: ARCADE ACE", "FT24A the kit screen names the character")
	var front := "> " + PreRunPanel.slot_text(0, "frontflip")
	var coffee := "   " + PreRunPanel.slot_text(2, "coffee_sip")
	var defib := "   " + PreRunPanel.slot_text(3, "defib_charge")
	_expect(panel.slot_button(0).text == front and front.contains("2H · STOWS GUN") and front.contains("0.60 s") and front.contains("800 LIKES"), "FT24A slot 1 reads FRONTFLIP, 2H, 0.60 s, 800 LIKES")
	_expect(panel.slot_button(2).text == coffee and coffee.contains("1H · CAN SHOOT") and coffee.contains("0.75 s") and coffee.contains("600 LIKES"), "FT24A slot 3 reads COFFEE SIP, 1H, 0.75 s, 600 LIKES")
	_expect(panel.slot_button(3).text == defib and defib.contains("1,550 LIKES") and defib.contains("1.15 s"), "FT24A slot 4 reads DEFIB CHARGE, 1.15 s, 1,550 LIKES")
	_expect(panel.trick_button("coffee_sip").text == PreRunPanel.trick_text("coffee_sip") + "   IN SLOT 3" and panel.trick_button("defib_charge").text.begins_with("DEFIB CHARGE"), "FT24A the trick cards show the badge, the time, the Likes, and the slot")
	_expect(panel.trick_button("Y-Y") == null and panel.trick_button("yy") == null, "FT24A Y-Y has no card")
	_expect(_has_text(panel, "ALWAYS ON (no slot needed): Spins, Switchback, Y-Y, Gadget Swap, Knife Throw, Inspect, Ladder Stall / Lurch, Pause"), "FT24A the always-on line lists the tricks that need no slot")
	_expect(_has_text(panel, "1H · CAN SHOOT: sniper stays up, fire mid-trick.   2H · STOWS GUN: no shot or scope until it ends, bigger Likes."), "FT24A the rules line explains 1H and 2H")
	_press_panel(panel, KEY_3)
	_expect(panel.selected_slot() == 2 and panel.status_text() == "SLOT 3 SELECTED - PICK A TRICK", "FT24A key 3 selects slot 3")
	panel.trick_button("frontflip").pressed.emit()
	var profile := _player.creator_profile()
	_expect(profile.kit_slot(0) == "coffee_sip" and profile.kit_slot(2) == "frontflip" and panel.status_text() == "SLOT 3   FRONTFLIP" and _saved_slot(0) == "coffee_sip" and _saved_slot(2) == "frontflip", "FT24A clicking FRONTFLIP swaps it into slot 3 and saves")
	panel.back_button().pressed.emit()
	_expect(not panel.is_open() and menu.visible and menu.current_view() == "title", "FT24A BACK returns to the main menu")
	_expect(_hud.open_kit_tree("menu"), "FT24A KIT & TREE opens from the menu")
	var tree := _hud.kit_tree()
	_expect(tree.slot_button(0).text == "SLOT 1   COFFEE SIP" and tree.slot_button(2).text == "SLOT 3   FRONTFLIP" and tree.slot_button(3).text == "SLOT 4   DEFIB CHARGE", "FT24A KIT & TREE shows the slots the kit screen just saved")
	for _i in TrickCatalog.ids().size():
		tree.slot_button(3).pressed.emit()
		if profile.kit_slot(3) == "":
			break
	_expect(profile.kit_slot(3) == "" and tree.slot_button(3).text == "SLOT 4   EMPTY", "FT24A cycling the defib slot in the tree empties it")
	_press_panel_kit(tree, KEY_B)
	menu.play_button().pressed.emit()
	_expect(panel.is_open() and panel.slot_button(0).text.contains("COFFEE SIP") and panel.slot_button(3).text.contains("EMPTY"), "FT24A the kit screen shows the edit made in KIT & TREE")
	panel.clear_button().pressed.emit()
	_expect(profile.kit_slot(0) == "" and panel.status_text() == "SLOT 1   EMPTY" and _saved_slot(0) == "", "FT24A CLEAR SLOT empties the selected slot and saves")
	panel.change_character_button().pressed.emit()
	_expect(not panel.is_open() and menu.visible and menu.current_view() == "characters", "FT24A CHANGE CHARACTER opens Character Select")
	menu.back_button().pressed.emit()
	menu.play_button().pressed.emit()
	_press_panel(panel, KEY_ESCAPE)
	_expect(not panel.is_open() and menu.visible and menu.current_view() == "title" and menu.is_open(), "FT24A Esc leaves the kit screen and returns to the title")
	menu.play_button().pressed.emit()
	_press_panel(panel, KEY_ENTER)
	_expect(not panel.is_open() and not menu.is_open() and picker.is_open(), "FT24A Enter drops into the spawn map")
	picker.choose(1)
	for _i in 8:
		await physics_frame
	_expect(not paused and _player.get_clip().active_drop == 1 and _player.get_clip().state == ClipState.State.READY and _player.likes() == 0, "FT24A choose 1 starts the run at drop 1")
	_hud.go_to_main_menu()
	menu.play_button().pressed.emit()
	_expect(panel.is_open() and menu.is_open() and not menu.visible, "FT24A the next PLAY RUN asks for the kit again")
	panel.drop_in_button().pressed.emit()
	_expect(picker.is_open() and not panel.is_open(), "FT24A the DROP IN button opens the spawn map")
	picker.choose(1)
	for _i in 8:
		await physics_frame


func _test_coffee() -> void:
	_restore_kit()
	await _ready_drop(4)
	_expect(not _player.kit_trick_pressed(TrickCatalog.COFFEE_SIP) and not _player.kit_trick_active(), "FT24A COFFEE SIP does nothing on the ground")
	await _airborne(4)
	var rifle := _rifle()
	_expect(_player.kit_trick_pressed(TrickCatalog.COFFEE_SIP) and not _player.kit_trick_fire_locked() and _player.tape_chain_text() == "COFFEE SIP" and _player.tape_math_text().begins_with("600"), "FT24A COFFEE SIP starts in the air, leaves the shot open, and pays 600 at once")
	_expect(_player.prop_visible(TrickCatalog.COFFEE_SIP) and rifle.visible and _player.prop_node(TrickCatalog.COFFEE_SIP).get_node_or_null("Cup") != null, "FT24A the cup is visible and the rifle stays up")
	_expect(not _player.flip_pressed(true) and not _player.is_flipping(), "FT24A a flip waits during the sip")
	_player.gadget_pressed()
	_expect(_player.gadget_state() == "NONE", "FT24A the knife waits during the sip")
	_player.set_ads_held(true)
	_expect(_player.is_ads() and not _player.prop_visible(TrickCatalog.COFFEE_SIP) and not rifle.visible, "FT24A ADS still works during the sip and hides the cup")
	_player.set_ads_held(false)
	_expect(not _player.is_ads() and _player.prop_visible(TrickCatalog.COFFEE_SIP), "FT24A letting go of ADS brings the cup back")
	var frames := 0
	var fired := false
	while _player.kit_trick_active() and frames < 80:
		await physics_frame
		frames += 1
		if not fired and frames >= 2 and _player.kit_trick_active():
			_player.aim_pitch_degrees(70.0)
			fired = _player.fire_sniper()
	_expect(fired and frames >= 40 and frames <= 50, "FT24A the sip lasts 40 to 50 frames and a shot still fires")
	_expect(_player.tape_chain_text() == "COFFEE SIP" and _player.tape_math_text().begins_with("600"), "FT24A the sip is paid once")
	await _airborne(4)
	_expect(_player.kit_trick_pressed(TrickCatalog.COFFEE_SIP), "FT24A a second sip starts")
	for _i in 2:
		await physics_frame
	var target := _visible_target()
	_expect(target != null, "FT24A a target is visible for the mid-sip kill")
	if target != null:
		_player.aim_at_world(target.aim_point())
		_player.warm_up_allow_fire()
		var killed := _player.fire_sniper()
		await physics_frame
		await physics_frame
		_expect(killed and target.is_down() and _player.tape_chain_text() == "COFFEE SIP + NO-SCOPE" and not _player.prop_visible(TrickCatalog.COFFEE_SIP) and not _player.kit_trick_active(), "FT24A a mid-sip kill reads COFFEE SIP + NO-SCOPE and puts the cup away")
	else:
		_expect(false, "FT24A a mid-sip kill reads COFFEE SIP + NO-SCOPE and puts the cup away")


func _test_defib() -> void:
	await _airborne(4)
	_player.set_ads_held(true)
	_expect(_player.kit_trick_pressed(TrickCatalog.DEFIB_CHARGE) and not _player.is_ads() and _player.tape_chain_text() == "", "FT24A DEFIB CHARGE drops ADS and pays nothing at the start")
	var rifle := _rifle()
	_expect(not rifle.visible and _player.prop_visible(TrickCatalog.DEFIB_CHARGE), "FT24A the rifle hides and the paddles come up")
	_expect(not _player.fire_sniper() and not _player.kit_slot_pressed(0) and not _player.flip_pressed(true), "FT24A the shot and the other kit keys are refused")
	_player.set_ads_held(true)
	_player.swap_pressed()
	_player.inspect_pressed()
	_expect(not _player.is_ads() and not _player.inspect_running() and not _rifle_sibling("Pistol").visible, "FT24A ADS, the swap, and inspect are refused during the charge")
	_player.teleport_to_drop(4)
	for _i in 4:
		await physics_frame
	_expect(_rifle().visible and not _player.kit_trick_active() and _player.tape_chain_text() == "" and _player.likes() == 0, "FT24A resetting mid-charge brings the rifle back and pays nothing")
	await _airborne(4)
	_player.set_ads_held(true)
	_expect(_player.kit_trick_pressed(TrickCatalog.DEFIB_CHARGE) and not _player.is_ads(), "FT24A the charge starts again from a scope")
	var frames := 0
	var sparked := false
	while _player.kit_trick_active() and frames < 100:
		await physics_frame
		frames += 1
		if _player.defib_sparking():
			sparked = true
	_expect(frames >= 66 and frames <= 72 and sparked, "FT24A the charge stays locked for 66 to 72 frames and the spark lights")
	_expect(_rifle().visible and _player.tape_chain_text() == "DEFIB CHARGE" and _player.tape_math_text().begins_with("1550"), "FT24A the rifle comes back and the charge pays 1,550")
	_player.aim_pitch_degrees(70.0)
	_expect(_player.fire_sniper(), "FT24A the sniper fires right after the charge")


func _test_constants() -> void:
	_restore_kit()
	var props := _player.kit_props_node()
	_expect(props != null and props.name == "KitProps" and not props.visible and _player.prop_node(TrickCatalog.COFFEE_SIP) != null and _player.prop_node(TrickCatalog.DEFIB_CHARGE) != null and props.find_children("*", "Light3D", true, false).is_empty(), "FT24A KitProps holds the cup and the paddles and no light")
	await _airborne(4)
	_press_key(KEY_1)
	_expect(_player.is_flipping(), "FT24A key 1 still flips")
	_expect(not _player.kit_trick_pressed(TrickCatalog.COFFEE_SIP), "FT24A a prop waits for the flip")
	_expect(_player.flip_fire_locked() and not _player.fire_sniper(), "FT24A the flip still blocks the shot")
	await _until_flip_done()
	await _airborne(4)
	_player.gadget_pressed()
	_expect(_player.gadget_out() and not _player.kit_trick_pressed(TrickCatalog.COFFEE_SIP), "FT24A the gadget swap still works and blocks a prop")


func _restore_kit() -> void:
	var profile := _player.creator_profile()
	profile.equipped_kit.clear()
	profile.equipped_kit.assign(CreatorProfile.DEFAULT_KIT)


func _visible_target() -> TargetDummy:
	var space := _player.get_world_3d().direct_space_state
	var origin := _player.global_position + Vector3(0.0, 1.6, 0.0)
	for node in _arena.get_node("Targets").get_children():
		if not node is TargetDummy or (node as TargetDummy).is_down():
			continue
		var dummy := node as TargetDummy
		var query := PhysicsRayQueryParameters3D.create(origin, dummy.aim_point())
		query.collision_mask = 1
		query.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and hit.get("collider") == dummy:
			return dummy
	return null


func _rifle() -> Node3D:
	return _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D


func _rifle_sibling(node_name: String) -> Node3D:
	return _rifle().get_parent().get_node(node_name) as Node3D


func _saved_slot(index: int) -> String:
	var file := ConfigFile.new()
	if file.load(PROFILE_PATH) != OK:
		return ""
	var kit: PackedStringArray = file.get_value("creator", "equipped_kit", PackedStringArray())
	if index < 0 or index >= kit.size():
		return ""
	return kit[index]


func _has_text(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text == text:
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


func _press_panel(panel: PreRunPanel, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	panel._input(event)


func _press_panel_kit(panel: KitTreePanel, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	panel._input(event)


func _press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	_player._unhandled_input(event)


func _until_flip_done() -> void:
	var guard := 0
	while _player.flip_fire_locked() and guard < 80:
		await physics_frame
		guard += 1


func _airborne(index: int) -> void:
	await _ready_drop(index)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 240:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _ready_drop(index: int) -> void:
	Input.action_release("move_forward")
	Input.action_release("ads")
	if paused:
		paused = false
	_player.teleport_to_drop(index)
	for _i in 30:
		await physics_frame
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return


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


# FT24B: the catalog grew, so walk the cycle until it reaches empty.
func _cycles_to_empty(profile: CreatorProfile) -> bool:
	for _i in TrickCatalog.ids().size() + 1:
		if not profile.cycle_kit_slot(0):
			return false
		if profile.kit_slot(0) == "":
			return true
	return false
