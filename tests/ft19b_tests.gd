extends SceneTree

## A knife kill eases the killcam onto a chase camera behind the knife. Rifle killcams stay in the eyes.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _eye: Camera3D


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_constants()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_eye = _player.get_node("CameraPivot/Camera3D") as Camera3D
	for _i in 8:
		await physics_frame
	_expect(_view_camera() == _eye, "FT19B the eye camera is current before any replay")
	await _test_wall()
	await _test_knife_replay()
	await _test_skip_and_reset()
	await _test_rifle_after_throw()
	await _test_plain_rifle()
	PlayerController.force_quota_run_for_tests = false
	PlayerController.force_killcam_auto_for_tests = false
	print("FT19B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(is_equal_approx(PlayerController.KNIFE_CAM_BACK_M, 1.35) and is_equal_approx(PlayerController.KNIFE_CAM_UP_M, 0.35) and is_equal_approx(PlayerController.KNIFE_CAM_WALL_PAD_M, 0.15), "FT19B the chase sits 1.35 m back, 0.35 m up, and 0.15 m off a wall")
	var chased := PlayerController.knife_chase_point(Vector3(2, 5, 0), Vector3(0, 0, -3))
	_expect(chased.is_equal_approx(Vector3(2, 5.35, 1.35)), "FT19B knife_chase_point puts the camera behind and above")
	var pose := PlayerController.knife_chase_pose(Vector3(4, 2, 1), Vector3(4, 2, -6))
	var want := Vector3(0, 0, -1)
	_expect(pose.origin.is_equal_approx(Vector3(4, 2, 1)) and (-pose.basis.z).dot(want) > 0.999, "FT19B knife_chase_pose looks at its target")
	var down := PlayerController.knife_chase_pose(Vector3(0, 5, 0), Vector3(0, 0, 0))
	var finite := true
	for column in 3:
		var axis: Vector3 = down.basis[column]
		if is_nan(axis.x) or is_nan(axis.y) or is_nan(axis.z) or is_inf(axis.x) or is_inf(axis.y) or is_inf(axis.z):
			finite = false
	_expect(finite and (-down.basis.z).y < -0.9, "FT19B a straight-down look stays finite and points down")
	var leaked := ""
	for action in InputMap.get_actions():
		var action_name := String(action)
		if action_name == "drop_1" or action_name == "drop_2" or action_name == "drop_3" or action_name == "drop_4":
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				var code := (event as InputEventKey).physical_keycode
				if code == KEY_1 or code == KEY_2 or code == KEY_3 or code == KEY_4:
					leaked = action_name
	_expect(leaked == "" and _key_is("drop_1", KEY_1) and _key_is("drop_4", KEY_4), "FT19B keys 1 to 4 belong only to the off drop actions")


func _test_wall() -> void:
	var knife_pos := Vector3(0, 80, 0)
	var wanted := PlayerController.knife_chase_point(knife_pos, Vector3(0, 0, -1))
	var wall: StaticBody3D = await _wall_at(knife_pos + Vector3(0, 0.35, 0.8))
	await physics_frame
	var pulled := _player.knife_cam_wall_safe(knife_pos, wanted)
	var hit_pos := _ray_hit(knife_pos, wanted)
	_expect(hit_pos != Vector3.INF and is_equal_approx(pulled.distance_to(hit_pos), PlayerController.KNIFE_CAM_WALL_PAD_M) and pulled.distance_to(knife_pos) < wanted.distance_to(knife_pos) - 0.2 and pulled.z < 0.7 and _ray_hit(pulled, knife_pos) == Vector3.INF, "FT19B a close wall pulls the camera to the knife side, 0.15 m clear of the wall")
	wall.global_position = knife_pos + Vector3(0, 0.35, 6.0)
	await physics_frame
	await physics_frame
	var clear := _player.knife_cam_wall_safe(knife_pos, wanted)
	_expect(clear.is_equal_approx(wanted), "FT19B a far wall leaves the camera at the full offset")
	wall.free()
	await physics_frame


func _test_knife_replay() -> void:
	PlayerController.force_killcam_auto_for_tests = true
	await _airborne(4)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_aim_arc(_target(1))
	_player.throw_knife()
	var guard := 0
	var live := _player.thrown_knife_node()
	while live != null and live.is_flying() and guard < 180:
		await physics_frame
		guard += 1
	guard = 0
	while not _player.is_replaying() and guard < 80:
		await physics_frame
		guard += 1
	var eyes := 0
	var knife_frames := 0
	var flight := 0
	var flight_ok := true
	var holds := 0
	var holds_ok := true
	var hidden_ok := true
	var did_follow := false
	var follow_after_start := false
	guard = 0
	while _player.is_replaying() and guard < 1500:
		var index := _player.replay_index()
		var first := _player.knife_follow_first_index()
		var kill := _player.replay_kill_frame()
		var view := _view_camera()
		if _player.replay_follows_knife():
			did_follow = true
			if first > _player.killcam_start_index():
				follow_after_start = true
		if first >= 0 and index < first and view == _eye:
			eyes += 1
		if first >= 0 and index >= first and view == _player.knife_cam_node():
			knife_frames += 1
			if not _eye_children_hidden():
				hidden_ok = false
			var replay := _player.replay_knife_node()
			if replay != null and index >= first + PlayerController.KNIFE_CAM_BLEND_FRAMES and index < kill:
				flight += 1
				if not _chase_ok(view, replay):
					flight_ok = false
			if replay != null and index >= kill + PlayerController.KNIFE_CAM_SETTLE_FRAMES:
				holds += 1
				if not _looks_at(view, replay.global_position):
					holds_ok = false
		await physics_frame
		guard += 1
	_expect(did_follow and follow_after_start, "FT19B the replay follows the knife, and the follow starts after the eyes")
	_expect(_player.replay_follows_knife() == false and _player.knife_follow_first_index() == -1, "FT19B the knife follow is cleared when the replay ends")
	# The counts were taken while the replay was running. Re-check them from the tallies.
	_expect(eyes >= 3, "FT19B beat 1 keeps the eye camera for at least 3 frames (eyes=%d)" % eyes)
	_expect(knife_frames >= 10 and hidden_ok, "FT19B beat 2 uses KnifeCam and hides the gun (frames=%d)" % knife_frames)
	_expect(flight > 0 and flight_ok, "FT19B the chase rides behind and above the knife after the ease (frames=%d)" % flight)
	_expect(holds > 0 and holds_ok, "FT19B the hold looks straight at the stuck knife (frames=%d)" % holds)
	_expect(not _player.is_replaying() and not _player.knife_cam_active() and _view_camera() == _eye and (_player.knife_cam_node() == null or not _player.knife_cam_node().current), "FT19B the replay ends on the eye camera with the knife cam off")


func _test_skip_and_reset() -> void:
	var killed := _down_name()
	_player.start_replay()
	var guard := 0
	while _player.is_replaying() and not _player.knife_cam_active() and guard < 400:
		await physics_frame
		guard += 1
	_expect(_player.knife_cam_active() and _view_camera() == _player.knife_cam_node(), "FT19B a rewatch reaches the knife cam")
	_player.stop_replay()
	var before_xform := _eye.global_transform
	var before_fov := _eye.fov
	var before_rifle: bool = (_eye.get_node("Rifle") as Node3D).visible
	_player.start_replay()
	guard = 0
	while _player.is_replaying() and not _player.knife_cam_active() and guard < 400:
		await physics_frame
		guard += 1
	_player.stop_replay()
	_expect(_eye.global_transform.is_equal_approx(before_xform) and is_equal_approx(_eye.fov, before_fov) and (_eye.get_node("Rifle") as Node3D).visible == before_rifle and _view_camera() == _eye, "FT19B stop_replay restores the eye transform, FOV, and rifle")
	_player.start_replay()
	guard = 0
	while _player.is_replaying() and not _player.knife_cam_active() and guard < 400:
		await physics_frame
		guard += 1
	_player.teleport_to_drop(1)
	for _i in 8:
		await physics_frame
	var dummy_up := killed == "" or not (_arena.get_node_or_null("Targets/%s" % killed) as TargetDummy).is_down()
	_expect(_view_camera() == _eye and not _player.knife_cam_active() and _player.thrown_knife_node() == null and dummy_up and is_equal_approx(_eye.fov, FirstTrySettings.live.fov), "FT19B R mid-follow returns to the spawn in the normal view")


func _test_rifle_after_throw() -> void:
	PlayerController.force_killcam_auto_for_tests = true
	await _airborne(4)
	_player.gadget_pressed()
	_player.tick_swap(0.25)
	_player.aim_pitch_degrees(55.0)
	_player.throw_knife()
	var guard := 0
	while _player.gadget_fire_locked() and guard < 40:
		await physics_frame
		guard += 1
	_player.aim_at_world(_target(1).aim_point())
	var fired := _player.fire_sniper()
	guard = 0
	while not _player.is_replaying() and guard < 80:
		await physics_frame
		guard += 1
	var saw_knife := false
	var eyes_only := true
	guard = 0
	while _player.is_replaying() and guard < 1500:
		if _player.replay_follows_knife() or _view_camera() != _eye:
			eyes_only = false
		var replay := _player.replay_knife_node()
		if replay != null and replay.visible:
			saw_knife = true
		await physics_frame
		guard += 1
	_expect(fired and _player.tape_chain_text() == "KNIFE THROW + NO-SCOPE", "FT19B a rifle kill after a throw is still KNIFE THROW + NO-SCOPE")
	_expect(eyes_only and saw_knife, "FT19B that replay stays in the eyes and still shows the knife")
	_expect(not _player.is_replaying() and _view_camera() == _eye and not _player.replay_follows_knife(), "FT19B the rifle-after-throw replay restores the eyes")
	var flying := _player.thrown_knife_node()
	if flying != null and is_instance_valid(flying):
		flying.free()


func _test_plain_rifle() -> void:
	await _ready_drop(1)
	var target := _target(2)
	_player.aim_at_world(target.aim_point())
	var fired := _player.fire_sniper()
	var guard := 0
	while not _player.is_replaying() and guard < 80:
		await physics_frame
		guard += 1
	var eyes_only := true
	guard = 0
	while _player.is_replaying() and guard < 1500:
		if _player.replay_follows_knife() or _view_camera() != _eye:
			eyes_only = false
		await physics_frame
		guard += 1
	_expect(fired and target.is_down() and eyes_only, "FT19B a plain rifle kill stays in the eyes")
	_expect(not _player.is_replaying() and _view_camera() == _eye and not _player.knife_cam_active(), "FT19B the plain rifle replay restores the eyes")


func _chase_ok(cam: Camera3D, knife: Node3D) -> bool:
	var flight := -knife.global_transform.basis.z
	if flight.length_squared() < 0.000001:
		return false
	flight = flight.normalized()
	var from_knife := cam.global_position - knife.global_position
	var behind := from_knife.dot(-flight)
	var forward := -cam.global_transform.basis.z
	var expected := (Vector3.UP * PlayerController.KNIFE_CAM_UP_M - flight * PlayerController.KNIFE_CAM_BACK_M).length()
	return behind > 1.0 and cam.global_position.y > knife.global_position.y + 0.2 and forward.normalized().dot(flight) > 0.9 and absf(from_knife.length() - expected) < 0.05


func _looks_at(cam: Camera3D, point: Vector3) -> bool:
	var to_point := point - cam.global_position
	if to_point.length_squared() < 0.000001:
		return false
	return (-cam.global_transform.basis.z).normalized().dot(to_point.normalized()) > 0.999


func _eye_children_hidden() -> bool:
	for child in _eye.get_children():
		if child is Node3D and (child as Node3D).visible:
			return false
	return true


func _view_camera() -> Camera3D:
	return _player.get_viewport().get_camera_3d()


func _down_name() -> String:
	for child in _arena.get_node("Targets").get_children():
		if child is TargetDummy and (child as TargetDummy).is_down():
			return child.name
	return ""


func _wall_at(at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "KnifeCamWall"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 4.0, 0.2)
	shape.shape = box
	body.add_child(shape)
	_arena.add_child(body)
	body.global_position = at
	await physics_frame
	return body


func _ray_hit(from: Vector3, to: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	query.exclude = [_player.get_rid()]
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return Vector3.INF
	return hit.get("position") as Vector3


func _aim_arc(target: TargetDummy) -> void:
	var eye := _player.global_position + Vector3(0.0, 1.6, 0.0)
	var gap := target.global_position - eye
	var t := Vector2(gap.x, gap.z).length() / 22.0
	for _i in 5:
		var lift := 0.5 * 9.8 * t * t
		t = eye.distance_to(target.global_position + Vector3(0.0, lift, 0.0)) / ThrownKnife.SPEED_MPS
	_player.aim_at_world(target.global_position + Vector3(0.0, 0.5 * 9.8 * t * t, 0.0))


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
	_player.teleport_to_drop(index)
	for _i in 30:
		await physics_frame
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return


func _key_is(action: String, keycode: Key) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == keycode:
			return true
	return false


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		if label != "":
			print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
