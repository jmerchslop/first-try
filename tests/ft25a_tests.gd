extends SceneTree

## FT25A: Foley's combo stingers. One sound each time a trick joins the chain (1st, 2nd, 3rd or later = take 01, 02, 03).

const PROFILE_PATH := "user://ft25a_profile.cfg"
const SETTINGS_PATH := "user://ft25a_settings.cfg"

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _sounds: ComboSounds
var _real_settings_path := ""
var _profile_existed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_profile_existed = FileAccess.file_exists(CreatorProfile.LIVE_PATH)
	_remove(PROFILE_PATH)
	_remove(SETTINGS_PATH)
	_real_settings_path = FirstTrySettings.live.save_path
	FirstTrySettings.live.save_path = SETTINGS_PATH
	FirstTrySettings.live.restore_defaults()
	_test_static()
	_test_files()
	_test_settings_file()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	_player.profile_path = PROFILE_PATH
	PlayerController.force_progression_for_tests = true
	for _i in 8:
		await process_frame
	_sounds = _player.combo_sounds()
	_test_node()
	await _test_chain()
	await _test_second_flight()
	await _test_real_inputs()
	await _test_hit_stop()
	_test_missing_file()
	await _test_settings_ui()
	FirstTrySettings.live.restore_defaults()
	FirstTrySettings.live.save_path = _real_settings_path
	_remove(SETTINGS_PATH)
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT25A the live profile file is left alone")
	print("FT25A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_static() -> void:
	_expect(ComboSounds.STEPS == 3 and ComboSounds.MAX_VOICES == 2, "FT25A three steps and at most two voices")
	var steps := [ComboSounds.step_for_count(0), ComboSounds.step_for_count(1), ComboSounds.step_for_count(2), ComboSounds.step_for_count(3), ComboSounds.step_for_count(4), ComboSounds.step_for_count(9)]
	_expect(steps == [1, 1, 2, 3, 3, 3], "FT25A chain size 1, 2, 3, 4+ maps to step 1, 2, 3, 3 (0 counts as 1)")
	var ok := true
	for set_id in ["a", "h"]:
		for step in [1, 2, 3]:
			ok = ok and ComboSounds.path_for(set_id, step) == "res://assets/audio/combo/combo_%s_0%d.ogg" % [set_id, step]
	_expect(ok, "FT25A the six paths are res://assets/audio/combo/combo_<a|h>_0<1|2|3>.ogg")
	_expect(ComboSounds.SET_SCRATCH == "a" and ComboSounds.SET_METAL == "h", "FT25A set a is the scratch and set h is the metal riff")
	_expect(FirstTrySettings.DEFAULT_COMBO_SET == "a" and is_equal_approx(FirstTrySettings.DEFAULT_COMBO_VOLUME, 0.80), "FT25A the default is the scratch set at 80% volume")


func _test_files() -> void:
	var ok := true
	var long_ok := true
	for set_id in ["a", "h"]:
		for step in [1, 2, 3]:
			var path := ComboSounds.path_for(set_id, step)
			var stream := load(path) as AudioStreamOggVorbis
			ok = ok and stream != null
			if stream != null:
				var length := stream.get_length()
				long_ok = long_ok and length > 0.5 and length < 2.0
	_expect(ok, "FT25A all six .ogg files are in the project and import as Ogg Vorbis")
	_expect(long_ok, "FT25A each stinger is between 0.5 s and 2.0 s long")


func _test_settings_file() -> void:
	var fresh := FirstTrySettings.new()
	_expect(fresh.combo_set == "a" and is_equal_approx(fresh.combo_volume, 0.80), "FT25A a fresh settings object starts on the scratch set at 80%")
	fresh.save_path = SETTINGS_PATH
	fresh.set_combo_set("h")
	fresh.set_combo_volume(0.35)
	var loaded := FirstTrySettings.new()
	loaded.save_path = SETTINGS_PATH
	loaded.load_settings()
	_expect(loaded.combo_set == "h" and is_equal_approx(loaded.combo_volume, 0.35), "FT25A the set and volume save and load back")
	fresh.set_combo_set("zz")
	_expect(fresh.combo_set == "a", "FT25A an unknown set name falls back to the scratch set")
	fresh.set_combo_volume(5.0)
	_expect(is_equal_approx(fresh.combo_volume, 1.0), "FT25A volume is clamped to 0..1")
	fresh.set_combo_volume(-2.0)
	_expect(is_equal_approx(fresh.combo_volume, 0.0), "FT25A volume cannot go below 0")
	var bare := ConfigFile.new()
	bare.set_value("settings", "fov", 100.0)
	bare.set_value("settings", "combo_set", "bogus")
	bare.save(SETTINGS_PATH)
	var old := FirstTrySettings.new()
	old.save_path = SETTINGS_PATH
	old.load_settings()
	_expect(old.combo_set == "a" and is_equal_approx(old.combo_volume, 0.80), "FT25A an old file with no combo keys, or a bad set name, loads the defaults")
	old.set_combo_set("h")
	old.restore_defaults()
	_expect(old.combo_set == "a" and is_equal_approx(old.combo_volume, 0.80), "FT25A restore_defaults brings back the scratch set and 80%")


func _test_node() -> void:
	_expect(_sounds != null and _sounds.name == "ComboSounds" and _sounds.get_parent() == _player, "FT25A the player owns one ComboSounds node")
	_expect(_sounds.voice_count() == 2 and _sounds.playing_count() == 0 and _sounds.plays == 0, "FT25A it has two voices and is quiet at the start")
	_expect(_sounds.process_mode == Node.PROCESS_MODE_ALWAYS, "FT25A it also works while the Settings menu has the game paused")
	_expect(_player.find_children("ComboSounds", "", true, false).size() == 1, "FT25A there is exactly one ComboSounds node")


func _test_chain() -> void:
	await _airborne(4)
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "FT25A the test starts in the air")
	var base := _sounds.plays
	_expect(_player.kit_trick_pressed("coffee_sip"), "FT25A COFFEE SIP starts (a 1H trick that pays at the start)")
	await physics_frame
	await physics_frame
	_expect(_sounds.plays == base + 1 and _sounds.last_step == 1 and _sounds.last_path.ends_with("combo_a_01.ogg"), "FT25A the 1st trick plays combo_a_01")
	_expect(_sounds.playing_count() == 1 and _voice_paths().has("combo_a_01.ogg"), "FT25A one voice is playing combo_a_01")
	_expect(_player._tricks.register_yy(), "FT25A a Y-Y joins the chain as the 2nd trick")
	await physics_frame
	await physics_frame
	_expect(_sounds.plays == base + 2 and _sounds.last_step == 2 and _sounds.last_path.ends_with("combo_a_02.ogg"), "FT25A the 2nd trick plays combo_a_02")
	_expect(_sounds.playing_count() == 2, "FT25A the 1st sound is still ringing, so two voices play")
	_expect(_player._tricks.register_inspect(), "FT25A an Inspect joins the chain as the 3rd trick")
	await physics_frame
	await physics_frame
	_expect(_sounds.plays == base + 3 and _sounds.last_step == 3 and _sounds.last_path.ends_with("combo_a_03.ogg"), "FT25A the 3rd trick plays combo_a_03")
	_expect(_sounds.playing_count() == 2, "FT25A a third stinger steals the oldest voice, so never more than two play")
	_expect(_voice_paths().has("combo_a_03.ogg") and not _voice_paths().has("combo_a_01.ogg"), "FT25A the oldest voice (take 01) was the one replaced")
	_expect(_player._tricks.register_wallbang(), "FT25A a Wallbang joins the chain as the 4th trick")
	await physics_frame
	await physics_frame
	_expect(_sounds.plays == base + 4 and _sounds.last_step == 3 and _sounds.last_path.ends_with("combo_a_03.ogg") and _sounds.playing_count() <= 2, "FT25A the 4th trick also plays combo_a_03 (3 and up share it)")
	for _i in 10:
		await physics_frame
	_expect(_sounds.plays == base + 4, "FT25A nothing plays while the chain does not grow")
	FirstTrySettings.live.set_combo_set("h")
	_expect(_player._tricks.register_bounce(), "FT25A a Bounce joins the chain as the 5th trick")
	await physics_frame
	await physics_frame
	_expect(_sounds.last_path.ends_with("combo_h_03.ogg") and _sounds.plays == base + 5, "FT25A switching to the metal set plays combo_h_03 for the 5th trick")
	var before := _sounds.plays
	_expect(_player._tricks.register_bounce() and _player._tricks.chain_ids().size() == 6, "FT25A a second Bounce right after the first joins the chain (6 entries)")
	await physics_frame
	await physics_frame
	_expect(_sounds.plays == before, "FT25A the same trick twice in a row is silent")
	FirstTrySettings.live.set_combo_volume(0.0)
	_player._tricks.register_flip(true)
	await physics_frame
	await physics_frame
	_expect(_sounds.plays == before, "FT25A volume 0 plays nothing")
	FirstTrySettings.live.set_combo_volume(0.5)
	_player._tricks.register_flip(false)
	await physics_frame
	await physics_frame
	_expect(_sounds.plays == before + 1 and absf(_sounds.last_volume_db - linear_to_db(0.5)) < 0.01 and _has_voice_db(linear_to_db(0.5)), "FT25A volume 50% sets the voice to about -6 dB")
	FirstTrySettings.live.restore_defaults()


func _test_second_flight() -> void:
	await _airborne(4)
	var base := _sounds.plays
	_expect(_player._tricks.chain_ids().size() == 0, "FT25A a new flight starts with an empty chain")
	FirstTrySettings.live.set_combo_set("h")
	_expect(_player.kit_trick_pressed("coffee_sip"), "FT25A the second flight can start a trick")
	await physics_frame
	await physics_frame
	_expect(_sounds.plays == base + 1 and _sounds.last_step == 1 and _sounds.last_path.ends_with("combo_h_01.ogg"), "FT25A the count restarts, so the first trick of a new flight plays combo_h_01 on the metal set")
	FirstTrySettings.live.restore_defaults()


func _test_real_inputs() -> void:
	await _airborne(4)
	var base := _sounds.plays
	_player.inspect_pressed()
	await physics_frame
	await physics_frame
	_expect(_sounds.plays == base + 1 and _sounds.last_step == 1 and _sounds.last_path.ends_with("combo_a_01.ogg"), "FT25A pressing F in the air (INSPECT) plays combo_a_01")
	for _i in 45:
		await physics_frame
	_expect(_player.kit_trick_pressed("coffee_sip"), "FT25A COFFEE SIP can start after the inspect ends")
	await physics_frame
	await physics_frame
	_expect(_sounds.plays == base + 2 and _sounds.last_step == 2 and _sounds.last_path.ends_with("combo_a_02.ogg"), "FT25A the coffee sip plays combo_a_02")
	for _i in 55:
		await physics_frame
	_player.swap_pressed()
	for _i in 6:
		await physics_frame
	_player.swap_pressed()
	await physics_frame
	await physics_frame
	_expect(_player.tape_chain_text() == "INSPECT + COFFEE SIP + Y-Y", "FT25A the tape reads INSPECT + COFFEE SIP + Y-Y (%s)" % _player.tape_chain_text())
	_expect(_sounds.plays == base + 3 and _sounds.last_step == 3 and _sounds.last_path.ends_with("combo_a_03.ogg"), "FT25A the Y-Y double tap plays combo_a_03")


func _test_hit_stop() -> void:
	await _airborne(4)
	var base := _sounds.plays
	_player._hit_stop_left = 0.5
	_player._tricks.set_airborne(true)
	_expect(_player._tricks.register_yy(), "FT25A a Y-Y registers in the air")
	_expect(_player.is_hit_stopping(), "FT25A the game is in the hit stop")
	await physics_frame
	await physics_frame
	_player._hit_stop_left = 0.0
	_expect(_sounds.plays == base + 1 and _sounds.last_step == 1, "FT25A a trick that joins the chain on the kill frame (during the hit stop) is still heard")


func _test_missing_file() -> void:
	var lone := ComboSounds.new()
	root.add_child(lone)
	var before := lone.plays
	FirstTrySettings.live.combo_set = "zz"
	_expect(not lone.play_step(1) and lone.plays == before, "FT25A a missing sound file plays nothing and does not crash")
	FirstTrySettings.live.combo_set = "a"
	_expect(lone.play_step(2) and lone.last_path.ends_with("combo_a_02.ogg"), "FT25A the same node plays normally once the set is valid")
	lone.queue_free()


func _test_settings_ui() -> void:
	var slider := _hud.find_child("ComboVolume", true, false) as HSlider
	var option := _hud.find_child("ComboSet", true, false) as OptionButton
	_expect(slider != null and option != null, "FT25A Settings has a combo volume slider and a set picker")
	if slider == null or option == null:
		return
	_expect(is_equal_approx(slider.value, 0.80) and option.selected == 0 and option.get_item_text(0) == "Vinyl scratch" and option.get_item_text(1) == "Metal riff", "FT25A they start at 80% on Vinyl scratch, with Metal riff as the other choice")
	var panel: Control = option
	while panel != null and not (panel is PanelContainer):
		panel = panel.get_parent() as Control
	var column := option.get_parent().get_parent() as Control
	_expect(column.get_combined_minimum_size().y + 52.0 <= 720.0, "FT25A the Settings panel still fits a 720 px window (%.0f)" % (column.get_combined_minimum_size().y + 52.0))
	var base := _sounds.plays
	option.select(1)
	option.item_selected.emit(1)
	await process_frame
	_expect(FirstTrySettings.live.combo_set == "h" and _sounds.plays == base + 1 and _sounds.last_path.ends_with("combo_h_01.ogg"), "FT25A picking Metal riff switches the set and previews it")
	slider.value = 0.4
	await process_frame
	_expect(is_equal_approx(FirstTrySettings.live.combo_volume, 0.4), "FT25A the slider sets the combo volume")
	option.select(0)
	option.item_selected.emit(0)
	await process_frame
	_expect(FirstTrySettings.live.combo_set == "a" and _sounds.last_path.ends_with("combo_a_01.ogg"), "FT25A picking Vinyl scratch goes back and previews it")
	FirstTrySettings.live.set_combo_set("h")
	FirstTrySettings.live.set_combo_volume(0.6)
	_hud.set_paused(true)
	_expect(option.selected == 1 and is_equal_approx(slider.value, 0.6), "FT25A opening Settings shows the saved set and volume")
	var paused_base := _sounds.plays
	_player.play_combo_preview()
	await process_frame
	_expect(paused and _sounds.plays == paused_base + 1 and _sounds.playing_count() >= 1, "FT25A the preview plays even while the game is paused")
	FirstTrySettings.live.restore_defaults()
	_hud.set_paused(false)
	_hud.set_paused(true)
	_expect(option.selected == 0 and is_equal_approx(slider.value, 0.8), "FT25A restore_defaults shows Vinyl scratch and 80% the next time Settings opens")
	_hud.set_paused(false)


func _voice_paths() -> PackedStringArray:
	var names := PackedStringArray()
	for voice in _sounds.get_children():
		var player := voice as AudioStreamPlayer
		if player != null and player.playing and player.stream != null:
			names.append(player.stream.resource_path.get_file())
	return names


func _has_voice_db(want_db: float) -> bool:
	for voice in _sounds.get_children():
		var player := voice as AudioStreamPlayer
		if player != null and player.playing and absf(player.volume_db - want_db) < 0.01:
			return true
	return false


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
