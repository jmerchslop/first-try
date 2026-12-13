extends SceneTree

## Skill tree and trick kit, step 1. Likes from a cleared quota can be spent, and the kit holds the flips.

const PROFILE_PATH := "user://ft20a_profile.cfg"
const ROUND_PATH := "user://ft20a_roundtrip.cfg"
const BAD_PATH := "user://ft20a_bad.cfg"
# FT24A moved the shipped default to four tricks. These checks keep the FT20A two-flip kit.
const FT20A_KIT: Array[String] = ["frontflip", "backflip", "", ""]

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _picker: SpawnPicker
var _profile_existed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_profile_existed = FileAccess.file_exists("user://profile.cfg")
	_test_constants()
	_test_points()
	_test_kit_rules()
	_test_save_load()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	_picker = _hud.spawn_picker()
	await _test_off()
	await _test_on()
	_remove(PROFILE_PATH)
	_remove(ROUND_PATH)
	_remove(BAD_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_quota_run_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists("user://profile.cfg") == _profile_existed, "FT20A the real profile file is left alone")
	print("FT20A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	var costs := 0
	for index in range(1, CreatorProfile.POINT_COSTS.size()):
		costs += CreatorProfile.POINT_COSTS[index]
	_expect(CreatorProfile.POINT_CAP == 6 and costs == 40500 and CreatorProfile.RESET_FEE_PER_POINT == 500, "FT20A the cap is 6, points 2 through 6 cost 40500, and a reset is 500 each")
	_expect(CreatorProfile.POINT_COSTS[0] <= LikeQuotaRun.quota_for(1) and is_equal_approx(CreatorProfile.FEATHER_FALL_GRAVITY, 0.85), "FT20A the first point costs no more than clip 1 and Feather Fall is 0.85")
	var kit := CreatorProfile.DEFAULT_KIT
	_expect(CreatorProfile.SLOT_COUNT == 4 and kit.size() == 4 and kit[0] == "frontflip" and kit[1] == "backflip" and kit[2] == "coffee_sip" and kit[3] == "defib_charge", "FT20A the kit starts with frontflip, backflip, coffee sip, and defib charge")
	_expect(not PlayerController.DEV_DROP_KEYS, "FT20A the drop keys stay off")
	var leaked := ""
	for action in InputMap.get_actions():
		var action_name := String(action)
		if action_name.begins_with("drop_") or action_name.begins_with("ui_"):
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				var code := (event as InputEventKey).physical_keycode
				if code == KEY_1 or code == KEY_2 or code == KEY_3 or code == KEY_4 or code == KEY_B:
					leaked = action_name
	_expect(leaked == "", "FT20A no input action outside drop and ui uses keys 1-4 or B")


func _test_points() -> void:
	var profile := CreatorProfile.new()
	profile.bank_cleared_clip_likes(2100)
	_expect(profile.buy_skill_point() and profile.banked_likes == 600 and profile.skill_points_bought == 1 and profile.available_skill_points() == 1, "FT20A 2100 buys point 1 and leaves 600")
	_expect(not profile.can_buy_skill_point() and not profile.buy_skill_point() and profile.banked_likes == 600, "FT20A point 2 stays blocked at 600")
	_expect(profile.unlock_node(CreatorProfile.NODE_WALLBANG_1) and profile.is_wallbang_unlocked() and profile.available_skill_points() == 0, "FT20A the free point unlocks wallbang")
	_expect(not profile.can_unlock_node(CreatorProfile.NODE_RICOCHET_1) and not profile.unlock_node(CreatorProfile.NODE_RICOCHET_1), "FT20A ricochet is blocked with no free point")
	_expect(not profile.unlock_node(CreatorProfile.NODE_WALLBANG_1) and profile.spent_points() == 1, "FT20A a node cannot be unlocked twice")
	_expect(not profile.can_unlock_node("wallbang_2") and not profile.unlock_node("wallbang_2"), "FT20A wallbang_2 is refused")
	var rich := CreatorProfile.new()
	rich.bank_cleared_clip_likes(43500)
	var bought := 0
	while rich.buy_skill_point():
		bought += 1
	_expect(bought == 6 and rich.skill_points_bought == 6 and rich.next_point_cost() == -1 and rich.banked_likes == 1500, "FT20A buying stops at 6 points")
	_expect(rich.unlock_node(CreatorProfile.NODE_WALLBANG_1) and rich.unlock_node(CreatorProfile.NODE_RICOCHET_1) and rich.unlock_node(CreatorProfile.NODE_HANGTIME_1) and rich.available_skill_points() == 3, "FT20A points spread across all 3 branches")
	_expect(rich.reset_tree_cost() == 1500 and rich.reset_tree() and rich.unlocked_nodes.is_empty() and rich.available_skill_points() == 6 and rich.skill_points_bought == 6 and rich.banked_likes == 0, "FT20A resetting 3 points costs 1500 and frees all 6")
	var empty := CreatorProfile.new()
	_expect(not empty.can_reset_tree() and not empty.reset_tree(), "FT20A an empty tree cannot reset")
	var broke := CreatorProfile.new()
	broke.skill_points_bought = 1
	broke.unlock_node(CreatorProfile.NODE_WALLBANG_1)
	_expect(broke.reset_tree_cost() == 500 and not broke.can_reset_tree() and not broke.reset_tree() and broke.is_wallbang_unlocked(), "FT20A a reset without the fee is blocked")


func _test_kit_rules() -> void:
	var profile := CreatorProfile.new()
	profile.equipped_kit.assign(FT20A_KIT)
	_expect(profile.set_kit_slot(2, CreatorProfile.TRICK_FRONTFLIP) and profile.kit_slot(0) == "" and profile.kit_slot(2) == CreatorProfile.TRICK_FRONTFLIP, "FT20A moving frontflip to slot 3 empties slot 1")
	var swap := CreatorProfile.new()
	_expect(swap.set_kit_slot(0, CreatorProfile.TRICK_BACKFLIP) and swap.kit_slot(0) == CreatorProfile.TRICK_BACKFLIP and swap.kit_slot(1) == CreatorProfile.TRICK_FRONTFLIP, "FT20A a duplicate pick swaps the two slots")
	_expect(not profile.set_kit_slot(4, CreatorProfile.TRICK_FRONTFLIP) and not profile.set_kit_slot(0, "spin"), "FT20A slot 5 and an unknown trick are refused")
	var cycle := CreatorProfile.new()
	cycle.equipped_kit.assign(FT20A_KIT)
	_expect(cycle.cycle_kit_slot(0) and cycle.kit_slot(0) == CreatorProfile.TRICK_BACKFLIP and cycle.kit_slot(1) == CreatorProfile.TRICK_FRONTFLIP, "FT20A the cycle turns frontflip into backflip")
	_expect(cycle.cycle_kit_slot(0) and cycle.kit_slot(0) == "coffee_sip" and cycle.cycle_kit_slot(0) and cycle.kit_slot(0) == "defib_charge" and _cycles_to_empty(cycle), "FT20A the cycle turns backflip into coffee sip, defib charge, then empty")
	_expect(cycle.cycle_kit_slot(0) and cycle.kit_slot(0) == CreatorProfile.TRICK_FRONTFLIP and cycle.kit_slot(1) == "", "FT20A the cycle turns empty back into frontflip")
	_expect(CreatorProfile.trick_title("frontflip") == "FRONTFLIP" and CreatorProfile.trick_title("backflip") == "BACKFLIP" and CreatorProfile.trick_title("") == "EMPTY", "FT20A trick titles are FRONTFLIP, BACKFLIP, and EMPTY")


func _test_save_load() -> void:
	_remove(ROUND_PATH)
	var missing := CreatorProfile.new()
	missing.bank_cleared_clip_likes(40)
	_expect(not missing.load_from_path(ROUND_PATH) and missing.banked_likes == 40 and missing.kit_slot(0) == "frontflip", "FT20A a missing file keeps the profile as it is")
	var saved := CreatorProfile.new()
	saved.bank_cleared_clip_likes(9000)
	saved.buy_skill_point()
	saved.buy_skill_point()
	saved.unlock_node(CreatorProfile.NODE_WALLBANG_1)
	saved.unlock_node(CreatorProfile.NODE_HANGTIME_1)
	saved.equipped_kit.assign(FT20A_KIT)
	saved.set_kit_slot(3, CreatorProfile.TRICK_BACKFLIP)
	_expect(saved.save_to_path(ROUND_PATH), "FT20A the profile writes")
	var loaded := CreatorProfile.new()
	_expect(loaded.load_from_path(ROUND_PATH) and loaded.banked_likes == saved.banked_likes and loaded.skill_points_bought == 2 and loaded.is_wallbang_unlocked() and loaded.is_unlocked(CreatorProfile.NODE_HANGTIME_1) and not loaded.is_ricochet_unlocked() and loaded.kit_slot(1) == "" and loaded.kit_slot(3) == "backflip" and is_equal_approx(loaded.gravity_multiplier(), 0.85), "FT20A a save round-trips the bank, the points, the nodes, and the kit")
	var file := ConfigFile.new()
	file.set_value("creator", "banked_likes", -50)
	file.set_value("creator", "skill_points_bought", 1)
	file.set_value("creator", "unlocked_nodes", PackedStringArray(["wallbang_1", "wallbang_2", "ricochet_1", "hangtime_1"]))
	file.set_value("creator", "equipped_kit", PackedStringArray(["frontflip", "frontflip", "spin", "backflip", "frontflip"]))
	file.save(BAD_PATH)
	var cleaned := CreatorProfile.new()
	_expect(cleaned.load_from_path(BAD_PATH) and cleaned.banked_likes == 0 and cleaned.skill_points_bought == 1 and cleaned.unlocked_nodes.size() == 1 and cleaned.unlocked_nodes[0] == "wallbang_1" and cleaned.kit_slot(0) == "frontflip" and cleaned.kit_slot(1) == "" and cleaned.kit_slot(2) == "" and cleaned.kit_slot(3) == "backflip", "FT20A a bad file drops the fake node, the extra nodes, and the bad kit entries")
	var high := ConfigFile.new()
	high.set_value("creator", "banked_likes", 10)
	high.set_value("creator", "skill_points_bought", 99)
	high.set_value("creator", "unlocked_nodes", PackedStringArray())
	high.set_value("creator", "equipped_kit", PackedStringArray(["backflip"]))
	high.save(BAD_PATH)
	var clamped := CreatorProfile.new()
	_expect(clamped.load_from_path(BAD_PATH) and clamped.skill_points_bought == 6 and clamped.banked_likes == 10 and clamped.kit_slot(0) == "backflip" and clamped.kit_slot(1) == "", "FT20A points clamp at 6 and a short kit is padded")
	_remove(ROUND_PATH)
	_remove(BAD_PATH)


func _test_off() -> void:
	_expect(not _player.progression_enabled() and _player.wallbang_unlocked() and _player.ricochet_unlocked() and is_equal_approx(_player.fall_gravity_multiplier(), 1.0), "FT20A progression starts off, so wallbang, ricochet, and gravity stay open")
	_player.creator_profile().unlocked_nodes.append(CreatorProfile.NODE_HANGTIME_1)
	_expect(is_equal_approx(_player.fall_gravity_multiplier(), 1.0), "FT20A Feather Fall does nothing while progression is off")
	_player.creator_profile().unlocked_nodes.clear()
	_expect(not _player.load_profile() and not _player.save_profile(), "FT20A save and load do nothing while progression is off")
	_expect(not _hud.open_kit_tree("game") and not _hud.kit_tree_visible(), "FT20A KIT & TREE will not open while progression is off")
	await _airborne(4)
	_press_key(KEY_E)
	await _expect_flip(true, "FT20A E still frontflips while progression is off")
	await _airborne(4)
	_press_key(KEY_1)
	await _expect_flip(true, "FT20A key 1 frontflips through the default kit")
	var request := InputEventKey.new()
	request.physical_keycode = KEY_B
	request.pressed = true
	_expect(_picker != null and not _picker._is_kit_request(request), "FT20A the spawn map ignores B while progression is off")


func _test_on() -> void:
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = true
	PlayerController.force_quota_run_for_tests = true
	_player.profile_path = PROFILE_PATH
	_expect(not _player.load_profile() and _player.creator_profile().banked_likes == 0, "FT20A a missing player profile keeps the defaults")
	_expect(not _player.wallbang_unlocked() and not _player.ricochet_unlocked(), "FT20A wallbang and ricochet start locked")
	await _ready_drop(1)
	var target := _target(3)
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper() and not target.is_down() and _player.last_collider_name == "WallbangPanel_3" and not _player.get_clip().round_over and _player.creator_profile().banked_likes == 0 and _player.last_banked_likes() == 0, "FT20A the amber panel stops a locked shot and banks nothing")
	var profile := _player.creator_profile()
	profile.bank_cleared_clip_likes(1500)
	_expect(profile.buy_skill_point() and profile.unlock_node(CreatorProfile.NODE_WALLBANG_1), "FT20A the test unlocks wallbang_1")
	await _ready_drop(1)
	target = _target(3)
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper() and target.is_down() and _player.tape_chain_text() == "WALLBANG + NO-SCOPE" and _player.likes() == 3000, "FT20A the unlocked wallbang is WALLBANG + NO-SCOPE for 3000")
	_expect(_player.quota_run().result == LikeQuotaRun.Result.CLEARED and _player.quota_run().clip_number == 1 and profile.banked_likes == 3000 and _player.last_banked_likes() == 3000, "FT20A clip 1 clears and banks 3000")
	_expect(_saved_bank() == 3000 and _hud.banner_text().contains("+3,000 BANKED") and _hud.banner_text().contains("BANK 3,000"), "FT20A the file and the banner both show 3,000 banked")
	await _ready_drop(1)
	_expect(_player.quota_run().clip_number == 2 and _player.last_banked_likes() == 0, "FT20A the next drop is clip 2 and the bank line clears")
	var plate := _arena.get_node("RicochetCover/RicochetPlate_1") as StaticBody3D
	var hidden := _target(5)
	_player.aim_at_world(_image_point(plate, hidden))
	_expect(_player.fire_sniper() and _player.last_collider_name == "RicochetPlate_1" and not hidden.is_down() and not _player.shot_bounced and profile.banked_likes == 3000, "FT20A a locked plate stops the image-point shot")
	_expect(profile.buy_skill_point() and profile.unlock_node(CreatorProfile.NODE_RICOCHET_1) and profile.banked_likes == 0, "FT20A point 2 unlocks ricochet and spends the 3000")
	_player.save_profile()
	await _ready_drop(1)
	hidden = _target(5)
	_player.aim_at_world(_image_point(plate, hidden))
	_expect(_player.fire_sniper() and hidden.is_down() and _player.shot_bounced and _player.tape_chain_text() == "BOUNCE + NO-SCOPE" and _player.likes() == 3200, "FT20A the unlocked plate bounces into BOUNCE + NO-SCOPE")
	_expect(_player.quota_run().result == LikeQuotaRun.Result.MISSED and _player.quota_run().clip_number == 2 and profile.banked_likes == 0 and _player.last_banked_likes() == 0 and _saved_bank() == 0, "FT20A 3200 misses clip 2 and banks nothing")
	var before_bail := profile.banked_likes
	await _airborne(4)
	_player.teleport_to_drop(4)
	for _i in 4:
		await physics_frame
	_expect(profile.banked_likes == before_bail and _player.last_banked_likes() == 0, "FT20A a mid-air bail banks nothing")
	await _test_feather()
	await _test_kit_keys()
	await _test_panel()


func _test_feather() -> void:
	_player.creator_profile().unlocked_nodes.erase(CreatorProfile.NODE_HANGTIME_1)
	var plain := await _fall_gain()
	var profile := _player.creator_profile()
	profile.bank_cleared_clip_likes(5000)
	_expect(profile.buy_skill_point() and profile.unlock_node(CreatorProfile.NODE_HANGTIME_1), "FT20A the test unlocks Feather Fall")
	var feather := await _fall_gain()
	var ratio := feather / plain if absf(plain) > 0.001 else 0.0
	_expect(ratio > 0.82 and ratio < 0.88, "FT20A Feather Fall slows the fall to between 0.82 and 0.88 (plain %.3f feather %.3f)" % [plain, feather])


func _test_kit_keys() -> void:
	_player.creator_profile().equipped_kit.assign(FT20A_KIT)
	await _airborne(4)
	_press_key(KEY_E)
	_press_key(KEY_C)
	_expect(not _player.is_flipping(), "FT20A E and C do nothing while progression is on")
	_press_key(KEY_1)
	await _expect_flip(true, "FT20A key 1 frontflips")
	await _until_can_flip()
	_press_key(KEY_2)
	await _expect_flip(false, "FT20A key 2 backflips")
	await _until_can_flip()
	_press_key(KEY_3)
	_press_key(KEY_4)
	_expect(not _player.is_flipping(), "FT20A empty slots 3 and 4 do nothing")
	var profile := _player.creator_profile()
	profile.set_kit_slot(0, CreatorProfile.TRICK_BACKFLIP)
	_press_key(KEY_1)
	await _expect_flip(false, "FT20A key 1 backflips after the slots swap")
	await _until_can_flip()
	_press_key(KEY_2)
	await _expect_flip(true, "FT20A key 2 frontflips after the slots swap")
	await _until_can_flip()
	profile.equipped_kit.clear()
	profile.equipped_kit.assign(FT20A_KIT)
	await _airborne(4)
	_press_pad(JOY_BUTTON_DPAD_UP)
	await _expect_flip(true, "FT20A D-pad Up runs slot 1")
	await _until_can_flip()
	_press_pad(JOY_BUTTON_DPAD_LEFT)
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(not _player.is_flipping(), "FT20A an empty D-pad slot does nothing")
	profile.set_kit_slot(2, CreatorProfile.TRICK_BACKFLIP)
	_press_pad(JOY_BUTTON_DPAD_LEFT)
	await _expect_flip(false, "FT20A D-pad Left runs slot 3")
	await _ready_drop(1)
	_press_key(KEY_1)
	_expect(not _player.is_flipping(), "FT20A kit keys do nothing on the pad")


func _test_panel() -> void:
	await _airborne(4)
	_expect(not _hud.open_kit_tree("game") and not paused, "FT20A KIT & TREE will not open mid-air")
	await _ready_drop(1)
	var profile := _player.creator_profile()
	profile.banked_likes = 2100
	profile.skill_points_bought = 0
	profile.unlocked_nodes.clear()
	profile.equipped_kit.clear()
	profile.equipped_kit.assign(FT20A_KIT)
	_player.save_profile()
	_press_hud(KEY_B)
	var panel := _hud.kit_tree()
	_expect(panel != null and panel.is_open() and paused and panel.bank_text() == "BANKED LIKES 2,100" and panel.points_text() == "SKILL POINTS: 0 FREE / 0 BOUGHT (MAX 6)", "FT20A B on the pad opens the tree and shows the bank")
	_expect(panel.buy_button() != null and not panel.buy_button().disabled and panel.buy_button().text == "BUY POINT (1,500)" and panel.reset_button().disabled, "FT20A BUY POINT (1,500) is lit and reset is off")
	_expect(panel.node_button(CreatorProfile.NODE_WALLBANG_1) != null and panel.node_button(CreatorProfile.NODE_RICOCHET_1) != null and panel.node_button(CreatorProfile.NODE_HANGTIME_1) != null, "FT20A all three tier 1 buttons exist")
	_expect(_label_has(panel, "T2 Extra Trick Slot (Slot 5)") and _label_has(panel, "LOCKED"), "FT20A Hangtime shows the locked Slot 5 preview")
	panel.buy_button().pressed.emit()
	_expect(profile.banked_likes == 600 and profile.skill_points_bought == 1 and panel.points_text().begins_with("SKILL POINTS: 1 FREE") and panel.status_text() == "BOUGHT A SKILL POINT FOR 1,500 LIKES" and _saved_bank() == 600, "FT20A buying a point updates the profile, the text, and the file")
	panel.node_button(CreatorProfile.NODE_HANGTIME_1).pressed.emit()
	_expect(profile.is_unlocked(CreatorProfile.NODE_HANGTIME_1) and is_equal_approx(profile.gravity_multiplier(), 0.85) and panel.status_text() == "FEATHER FALL UNLOCKED" and panel.node_button(CreatorProfile.NODE_HANGTIME_1).text.contains("UNLOCKED") and _saved_has_node(CreatorProfile.NODE_HANGTIME_1), "FT20A unlocking Feather Fall updates the profile, the text, and the file")
	panel.slot_button(2).pressed.emit()
	_expect(profile.kit_slot(0) == "" and profile.kit_slot(2) == "frontflip" and panel.slot_button(2).text == "SLOT 3   FRONTFLIP" and _saved_kit_slot(2) == "frontflip", "FT20A clicking slot 3 updates the profile, the text, and the file")
	panel.reset_button().pressed.emit()
	_expect(profile.unlocked_nodes.is_empty() and profile.skill_points_bought == 1 and profile.available_skill_points() == 1 and profile.banked_likes == 100 and profile.kit_slot(2) == "frontflip" and panel.status_text() == "TREE RESET FOR 500 LIKES - POINTS REFUNDED" and _saved_bank() == 100 and not _saved_has_node(CreatorProfile.NODE_HANGTIME_1), "FT20A reset refunds the point, keeps the kit, and saves")
	_press_panel(panel, KEY_B)
	_expect(not panel.is_open() and not paused, "FT20A B closes the tree and unpauses")
	_hud.set_paused(true)
	var button := _hud.kit_tree_button()
	_expect(button != null and button.visible and _hud.settings_visible(), "FT20A the settings KIT & TREE button shows while progression is on")
	button.pressed.emit()
	_expect(panel.is_open() and not _hud.settings_visible() and paused, "FT20A the settings button opens the tree and hides settings")
	_press_panel(panel, KEY_ESCAPE)
	_expect(not panel.is_open() and _hud.settings_visible() and paused, "FT20A Esc returns to settings")
	_hud.set_paused(false)
	var key_b := InputEventKey.new()
	key_b.physical_keycode = KEY_B
	key_b.pressed = true
	var pad_y := InputEventJoypadButton.new()
	pad_y.button_index = JOY_BUTTON_Y
	pad_y.pressed = true
	_expect(_picker._is_kit_request(key_b) and _picker._is_kit_request(pad_y), "FT20A the spawn map treats B and pad Y as a kit request")
	_picker._active = true
	_picker._open = true
	_picker._input(key_b)
	_expect(panel.is_open() and paused, "FT20A B on the spawn map opens KIT & TREE")
	_press_panel(panel, KEY_B)
	_expect(not panel.is_open() and paused, "FT20A closing the tree returns to the spawn map")
	_picker._open = false
	_picker._active = false
	paused = false


func _fall_gain() -> float:
	await _airborne(4)
	_player.velocity = Vector3.ZERO
	var before := _player.velocity.y
	for _i in 15:
		await physics_frame
	return before - _player.velocity.y


func _expect_flip(front: bool, label: String) -> void:
	var started := _player.is_flipping()
	await physics_frame
	var sign := _player.flip_offset_degrees()
	_expect(started and (sign < 0.0 if front else sign > 0.0), label)


func _until_can_flip() -> void:
	var guard := 0
	while _player.is_flipping() and guard < 80:
		await physics_frame
		guard += 1


func _press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	_player._unhandled_input(event)


func _press_pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	_player._unhandled_input(event)


func _press_hud(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	_hud._unhandled_input(event)


func _press_panel(panel: KitTreePanel, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	panel._input(event)


func _image_point(plate: StaticBody3D, target: TargetDummy) -> Vector3:
	var normal := plate.global_transform.basis.z.normalized()
	var point := target.aim_point()
	return point - 2.0 * (point - plate.global_position).dot(normal) * normal


func _saved_bank() -> int:
	var file := ConfigFile.new()
	if file.load(PROFILE_PATH) != OK:
		return -1
	return int(file.get_value("creator", "banked_likes", -1))


func _saved_has_node(id: String) -> bool:
	var file := ConfigFile.new()
	if file.load(PROFILE_PATH) != OK:
		return false
	var nodes: PackedStringArray = file.get_value("creator", "unlocked_nodes", PackedStringArray())
	return nodes.has(id)


func _saved_kit_slot(index: int) -> String:
	var file := ConfigFile.new()
	if file.load(PROFILE_PATH) != OK:
		return ""
	var kit: PackedStringArray = file.get_value("creator", "equipped_kit", PackedStringArray())
	if index < 0 or index >= kit.size():
		return ""
	return kit[index]


func _label_has(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text.contains(text):
		return true
	for child in node.get_children():
		if _label_has(child, text):
			return true
	return false


func _target(index: int) -> TargetDummy:
	return _arena.get_node("Targets/Target_%d" % index) as TargetDummy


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
