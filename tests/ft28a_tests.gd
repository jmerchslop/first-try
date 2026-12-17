extends SceneTree

## FT28A: the killcam replays the kill shot's fire sound (same take), and Settings gets a "Sniper volume" slider.

const PROFILE_PATH := "user://ft28a_profile.cfg"
const SETTINGS_PATH := "user://ft28a_settings.cfg"

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: Node
var _profile_existed := false
var _real_settings_path := ""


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
	_test_settings_file()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD")
	_player.profile_path = PROFILE_PATH
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	await _test_volume_levels()
	await _test_killcam_replay_sound()
	await _test_watch_replay_again()
	await _test_muted_killcam()
	await _test_knife_kill_silent()
	await _test_settings_ui()
	FirstTrySettings.live.restore_defaults()
	FirstTrySettings.live.save_path = _real_settings_path
	_remove(SETTINGS_PATH)
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	PlayerController.force_captured_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT28A the live profile file is left alone")
	print("FT28A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


# ---------- settings file ----------

func _test_settings_file() -> void:
	var fresh := FirstTrySettings.new()
	_expect(is_equal_approx(_sv(fresh), 1.0) and is_equal_approx(_default_sv(), 1.0), "FT28A a fresh settings object starts with sniper volume 100%")
	fresh.save_path = SETTINGS_PATH
	_set_sv_on(fresh, 0.35)
	var loaded := FirstTrySettings.new()
	loaded.save_path = SETTINGS_PATH
	loaded.load_settings()
	_expect(is_equal_approx(_sv(loaded), 0.35), "FT28A the sniper volume saves and loads back")
	_set_sv_on(fresh, 3.0)
	_expect(is_equal_approx(_sv(fresh), 1.0), "FT28A sniper volume is clamped to 1")
	_set_sv_on(fresh, -1.0)
	_expect(is_equal_approx(_sv(fresh), 0.0), "FT28A sniper volume cannot go below 0")
	var bare := ConfigFile.new()
	bare.set_value("settings", "fov", 100.0)
	bare.set_value("settings", "combo_volume", 0.5)
	bare.save(SETTINGS_PATH)
	var old := FirstTrySettings.new()
	old.save_path = SETTINGS_PATH
	old.load_settings()
	_expect(is_equal_approx(_sv(old), 1.0) and is_equal_approx(old.combo_volume, 0.5), "FT28A an old settings file with no sniper_volume key loads 100% and keeps its combo volume")
	_set_sv_on(old, 0.2)
	old.restore_defaults()
	_expect(is_equal_approx(_sv(old), 1.0), "FT28A restore_defaults brings the sniper volume back to 100%")
	FirstTrySettings.live.restore_defaults()


# ---------- volumes on the live sounds ----------

func _test_volume_levels() -> void:
	var snd := _sounds()
	_enter_warm_up()
	_player.aim_pitch_degrees(0.0)
	_player.set("_cooldown", 0.0)
	_player.fire_sniper()
	_expect(is_equal_approx(snd.last_fire_volume_db, -6.0), "FT28A at 100%% the shot is still at -6 dB (%.2f)" % snd.last_fire_volume_db)
	_set_sv(0.5)
	await process_frame
	var live_voice := _playing_fire_voice(snd)
	_expect(live_voice != null and absf(live_voice.volume_db - (-6.0 + linear_to_db(0.5))) < 0.05, "FT28A moving the slider to 50%% turns a shot that is still ringing down to about -12 dB (" + ("%.2f" % live_voice.volume_db if live_voice != null else "none") + ")")
	_player.set("_cooldown", 0.0)
	_player.fire_sniper()
	_expect(absf(snd.last_fire_volume_db - (-6.0 + linear_to_db(0.5))) < 0.05, "FT28A at 50%% the next shot plays at about -12 dB (%.2f)" % snd.last_fire_volume_db)
	var guard := 0
	while snd.bolt_plays == 0 and guard < 60:
		await process_frame
		guard += 1
	var bolt := snd.get_node_or_null("BoltVoice") as AudioStreamPlayer
	_expect(bolt != null and absf(bolt.volume_db - (-3.0 + linear_to_db(0.5))) < 0.05, "FT28A at 50%% the bolt plays at about -9 dB (" + ("%.2f" % bolt.volume_db if bolt != null else "none") + ")")
	snd.play_dry()
	var dry := snd.get_node_or_null("DryVoice") as AudioStreamPlayer
	_expect(dry != null and absf(dry.volume_db - (-2.0 + linear_to_db(0.5))) < 0.05, "FT28A at 50%% the dry click plays at about -8 dB (" + ("%.2f" % dry.volume_db if dry != null else "none") + ")")
	_set_sv(0.0)
	await process_frame
	_expect(snd.playing_count() == 0, "FT28A sliding to 0 stops sniper sounds that are playing (%d left)" % snd.playing_count())
	var before := snd.fire_plays
	var take_before := snd.last_fire_take
	_player.set("_cooldown", 0.0)
	_player.fire_sniper()
	_expect(snd.fire_plays == before and snd.playing_count() == 0, "FT28A at 0% a shot plays no fire sound")
	_expect(snd.last_fire_take != take_before and snd.last_fire_take >= 1, "FT28A at 0% the take order still moves on")
	guard = 0
	while snd.bolt_pending() and guard < 60:
		await process_frame
		guard += 1
	_expect(snd.playing_count() == 0, "FT28A at 0% the bolt is silent too")
	var dry_before := snd.dry_plays
	snd.play_dry()
	_expect(snd.dry_plays == dry_before and snd.playing_count() == 0, "FT28A at 0% the dry click is silent")
	FirstTrySettings.live.restore_defaults()
	await process_frame
	_player.set("_cooldown", 0.0)
	_player.fire_sniper()
	_expect(snd.fire_plays == before + 1 and is_equal_approx(snd.last_fire_volume_db, -6.0), "FT28A back at 100% the shot plays at -6 dB again")
	var voices := snd.get_node("FireVoice1") as AudioStreamPlayer
	_expect(is_equal_approx(voices.pitch_scale, 1.0), "FT28A no pitch change: the pitch stays at 1.0")
	_leave_warm_up()


# ---------- the killcam ----------

func _test_killcam_replay_sound() -> void:
	var snd := _sounds()
	FirstTrySettings.live.restore_defaults()
	await _airborne(2)
	var best := _nearest_target()
	_player.aim_at_world(best.aim_point())
	var k0 := _player.get_clip().kills
	var fired := _player.fire_sniper()
	_expect(fired and _player.get_clip().kills > k0, "FT28A a quick air kill from drop 2")
	var live_take := snd.last_fire_take
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	_expect(_player.is_replaying(), "FT28A the killcam starts")
	_expect(_stored_take() == live_take, "FT28A the kill remembers the fire take that played live (take %d)" % live_take)
	var kc := _kc(snd)
	var bolts := snd.bolt_plays
	var played_before_kill := false
	var live_ringing_at_kill := false
	var at_kill_index := -1
	var early := false
	var fade_started := false
	var faded_voice_gone := false
	var fade_seen_at := -1
	guard = 0
	while _player.is_replaying() and guard < 3000:
		var kill := _player.replay_kill_frame()
		if _kc(snd) > kc and _player.replay_index() < kill:
			early = true
		if at_kill_index < 0 and _player.replay_index() >= kill:
			at_kill_index = _player.replay_index()
			live_ringing_at_kill = _fire_voices_playing(snd) >= 1
		if at_kill_index >= 0 and _fading(snd) > 0 and not fade_started:
			fade_started = true
			fade_seen_at = Time.get_ticks_msec()
		if fade_started and _fading(snd) == 0:
			faded_voice_gone = true
		await physics_frame
		guard += 1
	played_before_kill = early
	_expect(_kc(snd) == kc + 1, "FT28A the killcam plays the shot exactly once (%d)" % (_kc(snd) - kc))
	_expect(not played_before_kill, "FT28A it does not play before the replay reaches the kill")
	_expect(_kc_take(snd) == live_take and _kc_path(snd) == SniperSounds.fire_path(live_take), "FT28A the killcam plays the same take as the live shot (%s)" % _kc_path(snd).get_file())
	_expect(is_equal_approx(_kc_db(snd), -6.0), "FT28A at 100%% the killcam shot is at -6 dB (%.2f)" % _kc_db(snd))
	_expect(live_ringing_at_kill, "FT28A on this quick kill the live shot was still ringing when the killcam reached the kill (so the fade matters)")
	# The fade is checked frame by frame inside the replay loop above.
	_expect(fade_started and faded_voice_gone, "FT28A the live shot still ringing at the kill fades out over about 0.04 s instead of playing on top (started %s, gone %s)" % [str(fade_started), str(faded_voice_gone)])
	var kc_voice := _playing_fire_voice(snd)
	_expect(kc_voice == null or is_equal_approx(kc_voice.pitch_scale, 1.0), "FT28A the killcam shot plays at pitch 1.0, not slowed with the slow motion")


func _test_watch_replay_again() -> void:
	var snd := _sounds()
	var guard := 0
	while _player.is_replaying() and guard < 3000:
		await physics_frame
		guard += 1
	for _i in 10:
		await physics_frame
	_expect(_player.can_replay(), "FT28A after the killcam, WATCH REPLAY is available")
	var kc := _kc(snd)
	var take := _stored_take()
	_expect(_player.start_replay(), "FT28A WATCH REPLAY starts the killcam again")
	var bolts_at_start := snd.bolt_plays
	guard = 0
	while _player.is_replaying() and guard < 3000:
		await physics_frame
		guard += 1
	_expect(_kc(snd) == kc + 1 and _kc_take(snd) == take, "FT28A watching the replay again plays the same shot once more (%d)" % (_kc(snd) - kc))
	_expect(snd.bolt_plays == bolts_at_start, "FT28A the killcam never plays the bolt sound")


func _test_muted_killcam() -> void:
	var snd := _sounds()
	_set_sv(0.5)
	await _airborne(3)
	var best := _nearest_target()
	_player.aim_at_world(best.aim_point())
	var k0 := _player.get_clip().kills
	_player.fire_sniper()
	_expect(_player.get_clip().kills > k0, "FT28A a quick air kill from drop 3")
	var kc := _kc(snd)
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	guard = 0
	while _player.is_replaying() and guard < 3000:
		await physics_frame
		guard += 1
	_expect(_kc(snd) == kc + 1 and absf(_kc_db(snd) - (-6.0 + linear_to_db(0.5))) < 0.05, "FT28A at 50%% the killcam shot plays at about -12 dB (%.2f)" % _kc_db(snd))
	_set_sv(0.0)
	guard = 0
	while _player.is_replaying() and guard < 3000:
		await physics_frame
		guard += 1
	kc = _kc(snd)
	_expect(_player.start_replay(), "FT28A the muted replay starts")
	guard = 0
	while _player.is_replaying() and guard < 3000:
		await physics_frame
		guard += 1
	_expect(_kc(snd) == kc, "FT28A at 0% the killcam plays no shot")
	FirstTrySettings.live.restore_defaults()


func _test_knife_kill_silent() -> void:
	var snd := _sounds()
	await _airborne(4)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	var target := _arena.get_node("Targets/Target_1") as TargetDummy
	_aim_arc(target)
	_player.throw_knife()
	var guard := 0
	var live := _player.thrown_knife_node()
	while live != null and live.is_flying() and guard < 180:
		await physics_frame
		guard += 1
	_expect(_player.get_clip().round_over and target.is_down(), "FT28A a thrown knife kills Target_1")
	guard = 0
	while not _player.is_replaying() and guard < 80:
		await physics_frame
		guard += 1
	_expect(_player.is_replaying(), "FT28A the knife killcam starts")
	var kc := _kc(snd)
	guard = 0
	while _player.is_replaying() and guard < 3000:
		await physics_frame
		guard += 1
	_expect(_stored_take() == 0 and _kc(snd) == kc, "FT28A a knife kill's killcam plays no sniper shot (%d)" % (_kc(snd) - kc))


# ---------- settings screen ----------

func _test_settings_ui() -> void:
	var slider := _hud.find_child("SniperVolume", true, false) as HSlider
	_expect(slider != null, "FT28A Settings has a Sniper volume slider")
	if slider == null:
		return
	var caption_ok := false
	var row := slider.get_parent()
	for c in row.get_children():
		if c is Label and (c as Label).text == "Sniper volume":
			caption_ok = true
	_expect(caption_ok, "FT28A the slider is labelled Sniper volume")
	_expect(is_equal_approx(slider.value, 1.0) and is_equal_approx(slider.step, 0.05), "FT28A it starts at 100% and moves in 5% steps")
	var steady := _hud.find_child("SteadyFlips", true, false) as CheckButton
	_expect(steady != null and steady.get_parent() == row, "FT28A it shares the Steady flips row, so the panel is no taller")
	var option := _hud.find_child("ComboSet", true, false) as OptionButton
	var column := option.get_parent().get_parent() as Control
	var height := column.get_combined_minimum_size().y + 52.0
	_expect(height <= 720.0, "FT28A the Settings panel still fits a 720 px window (%.0f)" % height)
	slider.value = 0.4
	await process_frame
	_expect(is_equal_approx(_sv(FirstTrySettings.live), 0.4), "FT28A the slider sets the sniper volume")
	var label_ok := false
	for c in row.get_children():
		if c is Label and (c as Label).text == "40%":
			label_ok = true
	_expect(label_ok, "FT28A the label next to it reads 40%")
	var snd := _sounds()
	var pv := _pv(snd)
	slider.drag_ended.emit(true)
	await process_frame
	_expect(_pv(snd) == pv + 1, "FT28A letting go of the slider plays a preview shot")
	var fv := _playing_fire_voice(snd)
	_expect(fv != null and fv.stream != null and fv.stream.resource_path.ends_with("sniper_fire_01.ogg") and absf(fv.volume_db - (-6.0 + linear_to_db(0.4))) < 0.05, "FT28A the preview is fire take 01 at the slider's volume")
	_set_sv(0.7)
	_hud.set_paused(true)
	_expect(is_equal_approx(slider.value, 0.7), "FT28A opening Settings shows the saved sniper volume")
	_hud.set_paused(false)
	FirstTrySettings.live.restore_defaults()
	_hud.set_paused(true)
	_expect(is_equal_approx(slider.value, 1.0), "FT28A restore_defaults shows 100% the next time Settings opens")
	_hud.set_paused(false)


# ---------- helpers ----------

func _sounds() -> SniperSounds:
	return _player.call("sniper_sounds") as SniperSounds


func _enter_warm_up() -> void:
	_player.enter_warm_up(_player.global_transform)
	_player.warm_up_allow_fire()


func _leave_warm_up() -> void:
	_player.exit_warm_up(_player.global_transform, 0.0)


func _playing_fire_voice(snd: SniperSounds) -> AudioStreamPlayer:
	for c in snd.get_children():
		var v := c as AudioStreamPlayer
		if v != null and str(c.name).begins_with("FireVoice") and v.playing:
			return v
	return null


func _fire_voices_playing(snd: SniperSounds) -> int:
	var n := 0
	for c in snd.get_children():
		var v := c as AudioStreamPlayer
		if v != null and str(c.name).begins_with("FireVoice") and v.playing:
			n += 1
	return n


func _nearest_target() -> TargetDummy:
	var best: TargetDummy = null
	for n in get_nodes_in_group("targets"):
		if n is TargetDummy and not (n as TargetDummy).is_down():
			var d := n as TargetDummy
			if best == null or _player.global_position.distance_to(d.global_position) < _player.global_position.distance_to(best.global_position):
				best = d
	return best


func _aim_arc(target: TargetDummy) -> void:
	var eye := _player.global_position + Vector3(0.0, 1.6, 0.0)
	var gap := target.global_position - eye
	var t := Vector2(gap.x, gap.z).length() / 22.0
	for _i in 5:
		var lift := 0.5 * 9.8 * t * t
		t = eye.distance_to(target.global_position + Vector3(0.0, lift, 0.0)) / ThrownKnife.SPEED_MPS
	_player.aim_at_world(target.global_position + Vector3(0.0, 0.5 * 9.8 * t * t, 0.0))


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
	else:
		_failed += 1
	print(("PASS " if ok else "FAIL ") + label)


# Accessors that also work on the code before FT28A, so this suite fails there by checks, not by parse errors.
func _sv(obj: Object) -> float:
	var v: Variant = obj.get("sniper_volume")
	return float(v) if v != null else -1.0


func _set_sv(v: float) -> void:
	if FirstTrySettings.live.has_method("set_sniper_volume"):
		FirstTrySettings.live.call("set_sniper_volume", v)


func _set_sv_on(obj: Object, v: float) -> void:
	if obj.has_method("set_sniper_volume"):
		obj.call("set_sniper_volume", v)


func _default_sv() -> float:
	var v: Variant = FirstTrySettings.new().get("sniper_volume")
	return float(v) if v != null else -1.0


func _kc(snd: Object) -> int:
	var v: Variant = snd.get("killcam_plays")
	return int(v) if v != null else 0


func _pv(snd: Object) -> int:
	var v: Variant = snd.get("preview_plays")
	return int(v) if v != null else 0


func _fading(snd: Object) -> int:
	if snd.has_method("fading_count"):
		return int(snd.call("fading_count"))
	return 0


func _kc_take(snd: Object) -> int:
	var v: Variant = snd.get("last_killcam_take")
	return int(v) if v != null else -1


func _kc_path(snd: Object) -> String:
	var v: Variant = snd.get("last_killcam_path")
	return str(v) if v != null else ""


func _kc_db(snd: Object) -> float:
	var v: Variant = snd.get("last_killcam_volume_db")
	return float(v) if v != null else 99.0


func _stored_take() -> int:
	if _player.has_method("killcam_shot_take"):
		return int(_player.call("killcam_shot_take"))
	return -1
