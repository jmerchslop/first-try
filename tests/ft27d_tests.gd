extends SceneTree

## FT27D: the sniper sounds (fire, bolt, dry click) and the recoil (camera kick, gun kick, bolt cycle, third-person kick).
## The kick must settle before the next shot can fire, and it must never move the aim of a shot.

const PROFILE_PATH := "user://ft27d_profile.cfg"
const FIRE_FILES := ["sniper_fire_01.ogg", "sniper_fire_02.ogg", "sniper_fire_03.ogg"]

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _eye: Camera3D
var _pivot: Node3D
var _profile_existed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_profile_existed = FileAccess.file_exists(CreatorProfile.LIVE_PATH)
	_remove(PROFILE_PATH)
	_test_files()
	_test_curves()
	_test_take_order()
	_test_body_kick_placement()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_player.profile_path = PROFILE_PATH
	_eye = _player.get_node("CameraPivot/Camera3D") as Camera3D
	_pivot = _player.get_node("CameraPivot") as Node3D
	PlayerController.force_progression_for_tests = true
	PlayerController.force_killcam_auto_for_tests = true
	for _i in 8:
		await process_frame
	await _test_warm_up_shot_sounds()
	await _test_recoil_cycle()
	await _test_aim_not_moved_by_recoil()
	await _test_ads_kick()
	await _test_dry_clicks()
	await _test_real_shot_and_killcam_kick("frontflip")
	await _test_real_shot_and_killcam_kick("backflip")
	_expect(_view() == _eye, "FT27D at the end the eyes are current")
	_remove(PROFILE_PATH)
	PlayerController.force_progression_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	paused = false
	_expect(FileAccess.file_exists(CreatorProfile.LIVE_PATH) == _profile_existed, "FT27D the live profile file is left alone")
	print("FT27D_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


# ---------- plain numbers, no scene ----------

func _test_files() -> void:
	var all_there := true
	for file in FIRE_FILES + ["sniper_bolt_01.ogg", "sniper_dryfire_01.ogg"]:
		var path: String = "res://assets/audio/sniper/" + str(file)
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
		if stream == null or stream.get_length() < 0.15:
			all_there = false
	_expect(all_there, "FT27D the three fire takes, the bolt and the dry click are in res://assets/audio/sniper/ and load")
	_expect(FileAccess.file_exists("res://assets/audio/sniper/licenses_sniper.md"), "FT27D Foley's licenses_sniper.md sits next to the sounds")
	for take in 3:
		var stream := load("res://assets/audio/sniper/" + FIRE_FILES[take]) as AudioStream
		_expect(stream != null and stream.get_length() > 1.5 and stream.get_length() < 2.5, "FT27D fire take %d is a 1.5 to 2.5 second shot with its tail (%.2f s)" % [take + 1, stream.get_length() if stream != null else -1.0])
	var bolt := load("res://assets/audio/sniper/sniper_bolt_01.ogg") as AudioStream
	_expect(bolt != null and absf(bolt.get_length() - 0.757) < 0.02, "FT27D the bolt sound is the 0.757 second cycle (%.3f s)" % (bolt.get_length() if bolt != null else -1.0))
	_expect(not ResourceLoader.exists("res://assets/audio/sniper/sniper_fire_a.ogg"), "FT27D only the approved file names are used")


func _test_curves() -> void:
	_expect(SniperRecoil.kick(0.0) == 0.0 and SniperRecoil.kick(-1.0) == 0.0, "FT27D the kick is 0 at and before the shot") # API
	_expect(is_equal_approx(SniperRecoil.kick(SniperRecoil.RISE_S), 1.0), "FT27D the kick peaks at 1 after the 0.04 s rise") # API
	var falling := true
	var last := 1.0
	var t := SniperRecoil.RISE_S
	while t < SniperRecoil.SETTLE_S:
		var v := SniperRecoil.kick(t)
		if v > last + 1e-9:
			falling = false
		last = v
		t += 0.005
	_expect(falling, "FT27D after the peak the kick only falls") # API
	_expect(SniperRecoil.kick(SniperRecoil.SETTLE_S) == 0.0 and SniperRecoil.kick(0.5) == 0.0 and SniperRecoil.SETTLE_S == 0.25, "FT27D the kick is exactly 0 from 0.25 s on") # API
	_expect(is_equal_approx(rad_to_deg(SniperRecoil.camera_kick_rad(SniperRecoil.RISE_S, false)), 2.5), "FT27D the camera kick at the hip is 2.5 degrees") # API
	_expect(is_equal_approx(rad_to_deg(SniperRecoil.camera_kick_rad(SniperRecoil.RISE_S, true)), 1.0), "FT27D scoped in the camera kick is 40 percent, 1.0 degree") # API
	var peak := SniperRecoil.view_position(SniperRecoil.RISE_S)
	_expect(absf(peak.z - 0.07) < 0.0001 and peak.y > 0.0 and is_equal_approx(SniperRecoil.view_pitch_deg(SniperRecoil.RISE_S), 4.0), "FT27D the gun kicks 7 cm back, a little up, and 4 degrees muzzle-up at the peak") # API
	_expect(SniperRecoil.TOTAL_S <= PlayerController.FIRE_INTERVAL_S + 0.00001 and PlayerController.FIRE_INTERVAL_S == 0.70, "FT27D everything is done within the unchanged 0.70 s fire interval") # API
	_expect(SniperRecoil.BOLT_DOWN.y <= SniperRecoil.TOTAL_S + 0.0001 and SniperRecoil.BOLT_LIFT.x >= SniperRecoil.BOLT_START_S - 0.0001, "FT27D the bolt motion starts with the bolt sound and ends inside the window") # API
	var at_end := SniperRecoil.view_position(SniperRecoil.TOTAL_S)
	_expect(at_end == Vector3.ZERO and SniperRecoil.view_pitch_deg(SniperRecoil.TOTAL_S) == 0.0 and SniperRecoil.view_roll_deg(SniperRecoil.TOTAL_S) == 0.0 and SniperRecoil.bolt_lift_deg(SniperRecoil.TOTAL_S) == 0.0 and SniperRecoil.bolt_slide_m(SniperRecoil.TOTAL_S) == 0.0, "FT27D at 0.70 s the gun and the bolt are exactly at rest") # API
	_expect(SniperRecoil.bolt_lift_deg(0.10) > 20.0 and SniperRecoil.bolt_slide_m(0.15) == 0.0, "FT27D the handle lifts before the bolt slides") # API
	_expect(is_equal_approx(SniperRecoil.bolt_slide_m(0.36), SniperRecoil.BOLT_SLIDE_M) and SniperRecoil.bolt_lift_deg(0.36) > 60.0, "FT27D at full pull the bolt is 7.5 cm back with the handle still up") # API
	_expect(SniperRecoil.bolt_slide_m(0.50) == 0.0 and SniperRecoil.bolt_lift_deg(0.50) > 60.0, "FT27D the bolt is forward again before the handle goes down") # API
	_expect(SniperSounds.BOLT_DELAY_S == SniperRecoil.BOLT_START_S, "FT27D the bolt sound starts when the bolt motion starts") # API
	_expect(SniperSounds.FIRE_VOLUME_DB < 0.0 and SniperSounds.FIRE_VOLUME_DB > SniperSounds.BOLT_VOLUME_DB - 6.0, "FT27D the shot is trimmed below full scale but stays the loudest sniper sound") # API


func _test_take_order() -> void:
	var never_same := true
	var seen := {}
	var last := 0
	for step in 600:
		var roll := float(step % 100) / 100.0
		var take := SniperSounds.next_take(last, roll) # API
		if take == last or take < 1 or take > 3:
			never_same = false
		seen[take] = true
		last = take
	_expect(never_same and seen.size() == 3, "FT27D fire takes are picked from all three and never the same one twice in a row") # API
	_expect(SniperSounds.next_take(0, 0.0) == 1 and SniperSounds.next_take(0, 0.5) == 2 and SniperSounds.next_take(0, 0.99) == 3, "FT27D the very first shot can be any of the three") # API
	_expect(SniperSounds.next_take(1, 0.0) == 2 and SniperSounds.next_take(1, 0.99) == 3 and SniperSounds.next_take(3, 0.0) == 1 and SniperSounds.next_take(3, 0.99) == 2, "FT27D after take 1 comes 2 or 3, after take 3 comes 1 or 2") # API


func _test_body_kick_placement() -> void:
	for k in [1.0, 0.7144]:
		var plain: Dictionary = BodyRifle.placement(k, 0.0) # API
		var kicked: Dictionary = BodyRifle.placement(k, 1.0) # API
		var default_p: Dictionary = BodyRifle.placement(k) # API
		var pr: Transform3D = (plain["fists"] as Dictionary)["Right"]
		var kr: Transform3D = (kicked["fists"] as Dictionary)["Right"]
		var dr: Transform3D = (default_p["fists"] as Dictionary)["Right"]
		_expect(pr.is_equal_approx(dr), "FT27D placement with no kick is the FT27C hold (k=%.2f)" % k) # API
		var rifle_k: Transform3D = kr * (kicked["rifle_in_right_fist"] as Transform3D)
		var rifle_0: Transform3D = pr * (plain["rifle_in_right_fist"] as Transform3D)
		var up_k := (rifle_k.basis * Vector3(0.0, 0.0, -1.0)).y
		var up_0 := (rifle_0.basis * Vector3(0.0, 0.0, -1.0)).y
		_expect(up_k > up_0 + 0.08, "FT27D at full kick the third-person muzzle is tipped up more (%.3f to %.3f) (k=%.2f)" % [up_0, up_k, k]) # API
		_expect(absf((kr.origin.z - pr.origin.z) - BodyRifle.KICK_BACK_M * k) < 0.0001 and absf(kr.origin.x - pr.origin.x) < 0.0001 and absf(kr.origin.y - pr.origin.y) < 0.0001, "FT27D the right hand pulls back %.1f cm at full kick, scaled to the arm (k=%.2f)" % [BodyRifle.KICK_BACK_M * k * 100.0, k]) # API
		var s := float(kicked["scale"])
		var lk: Transform3D = (kicked["fists"] as Dictionary)["Left"]
		var right_point := rifle_k * (BodyRifle.RIGHT_GRIP_ORIGIN * s)
		var left_point := rifle_k * (BodyRifle.RIGHT_GRIP_ORIGIN.lerp(BodyRifle.LEFT_GRIP_ORIGIN, BodyRifle.LEFT_HAND_ALONG) * s)
		_expect(right_point.distance_to(kr.origin) < 0.001 and left_point.distance_to(lk.origin) < 0.001, "FT27D at full kick both fists are still on the grip and the forend (k=%.2f)" % k) # API
		_expect(is_equal_approx(kr.basis.determinant(), 1.0) and is_equal_approx(lk.basis.determinant(), 1.0), "FT27D the kicked fist targets carry no scale (k=%.2f)" % k) # API
		var over: Dictionary = BodyRifle.placement(k, 5.0) # API
		_expect(((over["fists"] as Dictionary)["Right"] as Transform3D).is_equal_approx(kr), "FT27D a kick above 1 is held at 1 (k=%.2f)" % k) # API


# ---------- live ----------

func _enter_warm_up() -> void:
	_player.enter_warm_up(_player.global_transform)
	_player.warm_up_allow_fire()


func _leave_warm_up() -> void:
	_player.exit_warm_up(_player.global_transform, 0.0)


func _sounds() -> SniperSounds:
	return _player.call("sniper_sounds") as SniperSounds


func _test_warm_up_shot_sounds() -> void:
	var snd := _sounds()
	_expect(snd != null and snd.get_parent() == _player and snd.voice_count() == SniperSounds.MAX_VOICES, "FT27D the player has one SniperSounds node with four voices") # API
	snd.seed_rng(11)
	_enter_warm_up()
	_player.aim_pitch_degrees(0.0)
	var before := snd.fire_plays
	var fired := _player.fire_sniper()
	_expect(fired and snd.fire_plays == before + 1, "FT27D a Warm Up shot plays the fire sound") # API
	_expect(FIRE_FILES.has(snd.last_fire_path.get_file()) and is_equal_approx(snd.last_fire_volume_db, SniperSounds.FIRE_VOLUME_DB), "FT27D it is one of the three takes at the shot's volume (%s, %.1f dB)" % [snd.last_fire_path.get_file(), snd.last_fire_volume_db]) # API
	var voice := snd.get_node("FireVoice1") as AudioStreamPlayer
	var voice2 := snd.get_node("FireVoice2") as AudioStreamPlayer
	_expect(is_equal_approx(voice.pitch_scale, 1.0) and is_equal_approx(voice2.pitch_scale, 1.0), "FT27D no pitch randomizing: the pitch stays at 1.0") # API
	_expect(snd.bolt_pending() and snd.bolt_plays == 0, "FT27D the bolt sound is queued, not played yet") # API
	var started := Time.get_ticks_msec()
	var guard := 0
	while snd.bolt_plays == 0 and guard < 600:
		await process_frame
		guard += 1
	var waited := float(Time.get_ticks_msec() - started) / 1000.0
	_expect(snd.bolt_plays == 1 and waited >= 0.04 and waited < 0.30 and snd.last_bolt_path.get_file() == "sniper_bolt_01.ogg", "FT27D the bolt sound follows the shot after about 0.06 s (%.3f s)" % waited) # API
	_expect(not snd.bolt_pending(), "FT27D the bolt sound plays once per shot") # API
	# Several shots in a row: never the same take twice, all three get used, never more than four voices.
	var takes := {}
	var last := snd.last_fire_take
	var repeat := false
	var most := 0
	for _i in 12:
		_player.set("_cooldown", 0.0)
		_player.fire_sniper()
		if snd.last_fire_take == last:
			repeat = true
		last = snd.last_fire_take
		takes[last] = true
		most = maxi(most, snd.playing_count())
		await physics_frame
	_expect(not repeat and takes.size() == 3, "FT27D twelve shots: no take repeats back to back, all three takes were used (%d)" % takes.size()) # API
	_expect(most <= SniperSounds.MAX_VOICES, "FT27D never more than four sniper sounds at once (%d)" % most) # API
	_expect(snd.fire_plays == 13 and snd.bolt_plays >= 1, "FT27D every shot counted once (%d fire sounds)" % snd.fire_plays) # API
	# A reset drops a queued bolt sound.
	_player.set("_cooldown", 0.0)
	_player.fire_sniper()
	_expect(snd.bolt_pending(), "FT27D the next shot queues a bolt sound") # API
	_player.aim_pitch_degrees(0.0)
	_expect(not snd.bolt_pending() and not _player.call("recoil_active"), "FT27D a reset or re-aim drops the queued bolt sound and the recoil") # API
	_leave_warm_up()


func _rifle_node() -> Node3D:
	return _player.get("_rifle") as Node3D


func _test_recoil_cycle() -> void:
	_enter_warm_up()
	_player.aim_pitch_degrees(5.0)
	await physics_frame
	var base_pivot := _pivot.rotation.x
	var rifle := _rifle_node()
	var base_pos := rifle.position
	var base_rot := rifle.rotation_degrees
	var bolt := rifle.find_child("Rifle_Bolt", true, false) as Node3D
	var bolt_rest := bolt.position
	_expect(bolt != null and is_equal_approx(bolt.rotation.z, 0.0), "FT27D the rifle model has its Rifle_Bolt part and it starts shut")
	_player.set("_cooldown", 0.0)
	var fired := _player.fire_sniper()
	_expect(fired and _player.call("recoil_active"), "FT27D the shot starts the recoil")
	var peak_up := 0.0
	var peak_back := 0.0
	var peak_pitch := 0.0
	var bolt_lift_max := 0.0
	var bolt_slide_max := 0.0
	var wrong_way := false
	var guard := 0
	var cooldown_zero_checked := false
	var rest_at_ready := false
	while guard < 120:
		await physics_frame
		guard += 1
		var up_deg := rad_to_deg(_pivot.rotation.x - base_pivot)
		peak_up = maxf(peak_up, up_deg)
		if up_deg < -0.0001:
			wrong_way = true
		peak_back = maxf(peak_back, rifle.position.z - base_pos.z)
		peak_pitch = maxf(peak_pitch, rifle.rotation_degrees.x - base_rot.x)
		bolt_lift_max = maxf(bolt_lift_max, rad_to_deg(bolt.rotation.z))
		bolt_slide_max = maxf(bolt_slide_max, bolt.position.z - bolt_rest.z)
		if not cooldown_zero_checked and float(_player.get("_cooldown")) <= 0.0:
			cooldown_zero_checked = true
			rest_at_ready = not _player.call("recoil_active") and absf(_pivot.rotation.x - base_pivot) < 1e-9 and rifle.position.is_equal_approx(base_pos) and rifle.rotation_degrees.is_equal_approx(base_rot) and bolt.position.is_equal_approx(bolt_rest) and absf(bolt.rotation.z) < 1e-9
		if cooldown_zero_checked and guard > 50:
			break
	_expect(peak_up > 2.0 and peak_up < 2.6 and not wrong_way, "FT27D the camera kicks UP about 2.5 degrees and never dips below where I aimed (peak %.2f)" % peak_up)
	_expect(peak_back > 0.055 and peak_back < 0.075, "FT27D the gun kicks about 7 cm back (peak %.3f m)" % peak_back)
	_expect(peak_pitch > 3.0 and peak_pitch < 4.2, "FT27D the muzzle tips up about 4 degrees (peak %.2f)" % peak_pitch)
	_expect(bolt_lift_max > 55.0 and bolt_slide_max > 0.06, "FT27D the bolt handle lifts (%.0f degrees) and slides back (%.3f m)" % [bolt_lift_max, bolt_slide_max])
	_expect(cooldown_zero_checked and rest_at_ready, "FT27D by the time the next shot can fire the view, the gun and the bolt are exactly at rest")
	_expect(is_equal_approx(_pivot.rotation.x, base_pivot) and not _player.call("recoil_active"), "FT27D the aim I had is exactly the aim I have after the recoil")
	_leave_warm_up()


func _test_aim_not_moved_by_recoil() -> void:
	_enter_warm_up()
	_player.aim_pitch_degrees(2.0)
	await physics_frame
	var base_forward := -_eye.global_transform.basis.z
	_player.set("_cooldown", 0.0)
	_player.fire_sniper()
	var first_end := _player.last_shot_end
	var first_fwd: Vector3 = _player.call("aim_forward")
	_expect(first_fwd.distance_to(base_forward) < 1e-5, "FT27D aim_forward is the aim without the kick, right after the shot")
	# Fire again with the kick at its peak (the cooldown is forced open on purpose).
	var guard := 0
	while float(_player.call("recoil_seconds")) < SniperRecoil.RISE_S and guard < 30:
		await physics_frame
		guard += 1
	var kicked_forward := -_eye.global_transform.basis.z
	_expect(kicked_forward.angle_to(base_forward) > deg_to_rad(1.5), "FT27D at the peak the view really is kicked (%.2f degrees)" % rad_to_deg(kicked_forward.angle_to(base_forward)))
	var aim_during: Vector3 = _player.call("aim_forward")
	_expect(aim_during.angle_to(base_forward) < 1e-4, "FT27D while kicked, the shot direction is still the aim I had (%.5f degrees off)" % rad_to_deg(aim_during.angle_to(base_forward)))
	_player.set("_cooldown", 0.0)
	_player.fire_sniper()
	var second_end := _player.last_shot_end
	_expect(first_end.distance_to(second_end) < 0.01, "FT27D a shot fired mid-kick lands on the same spot as the first (%.4f m apart)" % first_end.distance_to(second_end))
	_player.aim_pitch_degrees(0.0)
	_leave_warm_up()


func _test_ads_kick() -> void:
	_enter_warm_up()
	_player.aim_pitch_degrees(0.0)
	await physics_frame
	var base_pivot := _pivot.rotation.x
	Input.action_press("ads")
	await physics_frame
	_expect(bool(_player.get("_ads")), "FT27D the ads input scopes in")
	_player.set("_cooldown", 0.0)
	_player.fire_sniper()
	var peak := 0.0
	for _i in 8:
		await physics_frame
		peak = maxf(peak, rad_to_deg(_pivot.rotation.x - base_pivot))
	_expect(peak > 0.8 and peak < 1.1, "FT27D scoped in the kick is the smaller 1.0 degree (peak %.2f)" % peak)
	Input.action_release("ads")
	await physics_frame
	_player.aim_pitch_degrees(0.0)
	_leave_warm_up()


func _press_fire(frames: int) -> void:
	Input.action_press("fire")
	for _i in frames:
		await physics_frame
	Input.action_release("fire")
	await physics_frame
	await physics_frame


func _test_dry_clicks() -> void:
	var snd := _sounds()
	PlayerController.force_captured_for_tests = true
	# A flip is running: the rifle is locked.
	await _airborne(4)
	await physics_frame
	_player.set("_fire_latched", false)
	_expect(_player.call("dry_fire_reason") == "", "FT27D with the rifle ready there is no dry click")
	_player.flip_pressed(true)
	_expect(_player.call("flip_fire_locked") and _player.call("dry_fire_reason") == "flip", "FT27D a running flip gives the reason flip")
	var dry := snd.dry_plays
	var shots := snd.fire_plays
	await _press_fire(12)
	_expect(snd.dry_plays == dry + 1 and snd.fire_plays == shots, "FT27D pressing and holding fire during the flip clicks once, with no shot (%d clicks)" % (snd.dry_plays - dry))
	_expect(snd.last_dry_path.get_file() == "sniper_dryfire_01.ogg" and _player.get("last_dry_reason") == "flip", "FT27D it is the dry-fire sound")
	dry = snd.dry_plays
	_player.set("_flip_left", 0.0)
	_player.set("_flip_recover_left", 0.5)
	_expect(_player.call("dry_fire_reason") == "flip", "FT27D the short recovery after a flip is also locked")
	await _press_fire(3)
	await _press_fire(3)
	_expect(snd.dry_plays == dry + 2, "FT27D each new press clicks again (%d clicks)" % (snd.dry_plays - dry))
	# Holding fire while the lock starts later does not click out of nowhere.
	_player.set("_flip_recover_left", 0.0)
	_player.call("_clear_flip")
	# A two-hand trick stows the rifle.
	await _airborne(4)
	await physics_frame
	_player.kit_trick_pressed("defib_charge")
	_expect(_player.call("kit_trick_fire_locked") and _player.call("dry_fire_reason") == "trick", "FT27D a two-hand trick gives the reason trick")
	dry = snd.dry_plays
	await _press_fire(4)
	_expect(snd.dry_plays == dry + 1, "FT27D pressing fire during a two-hand trick clicks (%d)" % (snd.dry_plays - dry))
	_player.call("_clear_kit_trick")
	# The clip is over: landed.
	var guard := 0
	while _player.get_clip().state != ClipState.State.LANDED and guard < 900:
		await physics_frame
		guard += 1
	_player.set("_fire_latched", false)
	_expect(_player.get_clip().state == ClipState.State.LANDED and _player.call("dry_fire_reason") == "clip_over", "FT27D after landing the reason is clip_over")
	dry = snd.dry_plays
	await _press_fire(4)
	_expect(snd.dry_plays == dry + 1, "FT27D pressing fire after the run is over clicks (%d)" % (snd.dry_plays - dry))
	# The wait between shots is silent: only a real lock-out clicks.
	await _airborne(4)
	await physics_frame
	_player.set("_fire_latched", false)
	_player.set("_cooldown", 0.4)
	_expect(_player.call("dry_fire_reason") == "", "FT27D waiting out the 0.70 s between shots never gives a click")
	dry = snd.dry_plays
	await _press_fire(3)
	_expect(snd.dry_plays == dry, "FT27D pressing fire inside the 0.70 s window is silent")
	_player.set("_cooldown", 0.0)
	# Paused: silent.
	_player.set("_flip_recover_left", 0.5)
	paused = true
	_expect(_player.call("dry_fire_reason") == "", "FT27D a paused game never clicks")
	paused = false
	_player.set("_flip_recover_left", 0.0)
	Input.action_release("fire")
	PlayerController.force_captured_for_tests = false
	_player.teleport_to_drop(4)


# ---------- a real kill and its killcam ----------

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


func _test_real_shot_and_killcam_kick(id: String) -> void:
	var snd := _sounds()
	await _airborne(4)
	_player.flip_pressed(id == "frontflip")
	for _i in 60:
		await physics_frame
	var t := _target()
	_player.aim_at_world(t.aim_point())
	var shots := snd.fire_plays
	var fired := _player.fire_sniper()
	_expect(fired and snd.fire_plays == shots + 1 and _player.get_clip().kills >= 1, "FT27D %s a real kill shot plays the fire sound" % id)
	var guard := 0
	while not _player.is_replaying() and guard < 150:
		await physics_frame
		guard += 1
	_expect(_player.is_replaying() and not _player.call("recoil_active"), "FT27D %s the gun is still and the recoil cleared when the killcam starts" % id)
	var an := _player.body_animator()
	var kill := _player.replay_kill_frame()
	var base_fwd_y := []
	var kicked := []
	var eye_kick_ok := true
	var eye_kick_max := 0.0
	var gun_kick_ok := true
	var gun_kick_max := 0.0
	var right_err := 0.0
	var bone_err := 0.0
	var hold_ok := true
	var have_base := false
	var base_fist := Vector3.ZERO
	var max_move := 0.0
	guard = 0
	while _player.is_replaying() and guard < 3000:
		var cursor_t := float(_player.call("_replay_kill_seconds"))
		var index := _player.replay_index()
		if index >= kill and cursor_t >= 0.0:
			# First person: the kill shot's kick shows in the replay.
			var recorded := float((_player.get("_replay_frame") as Dictionary).get("pivot_x", 0.0))
			var extra := _pivot.rotation.x - recorded
			var want := SniperRecoil.camera_kick_rad(cursor_t, false)
			eye_kick_max = maxf(eye_kick_max, extra)
			if absf(extra - want) > 0.001:
				eye_kick_ok = false
			var recorded_rifle := (_player.get("_replay_frame") as Dictionary).get("rifle", Transform3D.IDENTITY) as Transform3D
			var gun_extra := _rifle_node().position - recorded_rifle.origin
			if gun_extra.distance_to(SniperRecoil.kick_position(cursor_t)) > 0.002:
				gun_kick_ok = false
			gun_kick_max = maxf(gun_kick_max, gun_extra.z)
		var third := _player.pov_cam_active() and _view() == _player.pov_cam_node() and _player.pov_weight() > 0.3 and an.hold_weight > 0.999
		if third:
			var rifle := _player.get("_third_rifle") as Node3D
			if rifle != null and rifle.visible and an.hold_fists.has("Right"):
				var sk := an.skeleton
				var rel := sk.global_transform.basis.orthonormalized().inverse() * (rifle.global_transform.basis.orthonormalized() * Vector3(0.0, 0.0, -1.0))
				var k := SniperRecoil.body_kick(cursor_t) if (index >= kill and cursor_t >= 0.0) else 0.0
				var placed: Dictionary = BodyRifle.placement(an.arm_scale, k)
				var fist_now := (an.hold_fists["Right"] as Transform3D).origin
				var placed_move := ((placed["fists"] as Dictionary)["Right"] as Transform3D).origin - ((BodyRifle.placement(an.arm_scale, 0.0)["fists"] as Dictionary)["Right"] as Transform3D).origin
				if k == 0.0:
					base_fist = fist_now
					have_base = true
				elif have_base:
					# The hold settles a hair on its own, so compare with the last frame before the kick (within 1 cm).
					if absf((fist_now - base_fist).length() - placed_move.length()) > 0.01:
						hold_ok = false
				max_move = maxf(max_move, (fist_now - base_fist).length())
				if k > 0.5:
					kicked.append(rel.y)
				elif index < kill:
					base_fwd_y.append(rel.y)
				var right_world := rifle.global_transform * BodyRifle.RIGHT_GRIP_ORIGIN
				right_err = maxf(right_err, right_world.distance_to((sk.global_transform * (an.hold_fists["Right"] as Transform3D)).origin))
				for side in ["Left", "Right"]:
					var up := sk.get_bone_global_pose(sk.find_bone(side + "UpperArm")).origin
					var lo := sk.get_bone_global_pose(sk.find_bone(side + "LowerArm")).origin
					var ha := sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin
					var rup := sk.get_bone_global_rest(sk.find_bone(side + "UpperArm")).origin
					var rlo := sk.get_bone_global_rest(sk.find_bone(side + "LowerArm")).origin
					var rha := sk.get_bone_global_rest(sk.find_bone(side + "Hand")).origin
					bone_err = maxf(bone_err, maxf(absf(up.distance_to(lo) - rup.distance_to(rlo)), absf(lo.distance_to(ha) - rlo.distance_to(rha))))
		await physics_frame
		guard += 1
	_expect(eye_kick_ok and eye_kick_max > deg_to_rad(1.5), "FT27D %s in the killcam the eyes see the kill shot's kick, matching the curve (peak %.2f degrees)" % [id, rad_to_deg(eye_kick_max)])
	_expect(gun_kick_ok and gun_kick_max > 0.05, "FT27D %s in the killcam the first-person gun kicks back on the kill shot too (up to %.3f m)" % [id, gun_kick_max])
	_expect(base_fwd_y.size() > 3 and kicked.size() > 2, "FT27D %s the third-person body was sampled before the shot (%d) and kicking (%d)" % [id, base_fwd_y.size(), kicked.size()])
	if base_fwd_y.size() > 3 and kicked.size() > 2:
		var base_mean := 0.0
		for v in base_fwd_y:
			base_mean += float(v)
		base_mean /= float(base_fwd_y.size())
		var kick_mean := 0.0
		for v in kicked:
			kick_mean += float(v)
		kick_mean /= float(kicked.size())
		_expect(kick_mean > base_mean + 0.05, "FT27D %s the third-person rifle tips up on the kill shot (muzzle height %.3f to %.3f)" % [id, base_mean, kick_mean])
	_expect(hold_ok and max_move > 0.02, "FT27D %s the hands follow the kick curve frame by frame (right fist moved up to %.3f m)" % [id, max_move])
	_expect(right_err < 0.02 and bone_err < 0.002, "FT27D %s through the kick the right hand stays on the grip (%.3f m) and no arm bone stretches (%.4f m)" % [id, right_err, bone_err])
	_expect(_view() == _eye and _rifle_node().visible and not _player.call("recoil_active"), "FT27D %s after the killcam the eyes are back, the gun is shown and still" % id)
	var bolt := _rifle_node().find_child("Rifle_Bolt", true, false) as Node3D
	_expect(is_equal_approx(bolt.rotation.z, 0.0), "FT27D %s the bolt is shut when the killcam is over" % id)


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print(("PASS " if ok else "FAIL ") + label)
