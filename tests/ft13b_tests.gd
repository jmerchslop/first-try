extends SceneTree

## Headless checks for the Shipyard play map. Rooftop stays the old tests' map.

const SPAWNS: Array[Vector3] = [
	Vector3(-9.0, 7.8, 11.0),
	Vector3(27.0, 14.0, 0.0),
	Vector3(17.0, 24.0, -6.5),
	Vector3(-7.0, 38.0, 0.0),
]
const TITLES: PackedStringArray = [
	"1  STACKS 8M  EASY",
	"2  SHIP DECK 14M  MEDIUM",
	"3  CRANE DECK 24M  HARD",
	"4  BOOM 38M  EXPERT",
]
const TARGETS: Array[Vector3] = [
	Vector3(9.0, 8.7, -8.0),
	Vector3(-2.0, 0.9, -14.5),
	Vector3(0.0, 0.9, 7.5),
	Vector3(-2.2, 0.9, -7.06),
	Vector3(-19.0, 3.5, -9.0),
	Vector3(-15.0, 0.9, 0.0),
	Vector3(-16.4, 0.9, 0.0),
	Vector3(-17.8, 0.9, 0.0),
	Vector3(-9.55, 0.9, -7.3),
]
const MARKER_EXPECT: Array[Vector2] = [
	Vector2(255.0, 525.0),
	Vector2(795.0, 360.0),
	Vector2(645.0, 262.5),
	Vector2(285.0, 360.0),
]

var _passed := 0
var _failed := 0
var _yard: Node
var _player: PlayerController


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_project()
	await _test_rooftop_still_builds()
	_yard = (load("res://scenes/maps/shipyard.tscn") as PackedScene).instantiate()
	root.add_child(_yard)
	await process_frame
	_player = _yard.get_node("Player") as PlayerController
	_test_spawns()
	_test_bounds()
	_test_targets()
	_test_surfaces()
	_test_ladder_node()
	await _test_stand()
	await _test_shots()
	await _test_ladder_hang()
	_yard.free()
	_yard = null
	await _test_picker()
	print("FT13B_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_project() -> void:
	_expect(str(ProjectSettings.get_setting("application/run/main_scene")) == "res://scenes/maps/shipyard.tscn", "FT13B the main scene is the Shipyard")
	_expect(FileAccess.file_exists("res://assets/models/maps/shipyard/shipyard.glb"), "FT13B the shipyard glb is in the project")


func _test_rooftop_still_builds() -> void:
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	await process_frame
	_expect(arena.get_node_or_null("DropPoints/Spawn_4") != null, "FT13B Rooftop still has Spawn_4")
	_expect(arena.get_node_or_null("RicochetCover/RicochetPlate_1") != null, "FT13B Rooftop still has RicochetPlate_1")
	_expect(arena.get_node_or_null("GrabLadders/LadderA") != null, "FT13B Rooftop still has LadderA")
	arena.free()


func _test_spawns() -> void:
	for index in 4:
		var marker := _yard.get_node("DropPoints/Spawn_%d" % (index + 1)) as Marker3D
		_expect(marker != null and _near(marker.global_position, SPAWNS[index], 0.01), "FT13B Spawn_%d is a marker at the shipyard feet" % (index + 1))
		_expect(_player.spawn_title(index + 1) == TITLES[index], "FT13B spawn %d title is %s" % [index + 1, TITLES[index]])
	var west := _yard.get_node("DropPoints/Spawn_2") as Marker3D
	var north := _yard.get_node("DropPoints/Spawn_4") as Marker3D
	_expect(_faces(west, Vector3(-1, 0, 0)), "FT13B Spawn_2 faces west")
	_expect(_faces(north, Vector3(0, 0, -1)), "FT13B Spawn_4 faces north")
	_expect(_model_leftovers().is_empty(), "FT13B the model keeps no Spawn or Target empties (%s)" % " ".join(_model_leftovers()))


func _test_bounds() -> void:
	var bounds := _yard.get_node("MinimapBounds") as Node3D
	_expect(bounds != null and bounds.get_parent() == _yard, "FT13B MinimapBounds sits on the scene root")
	var min_corner := bounds.get_node("Min") as Node3D
	var max_corner := bounds.get_node("Max") as Node3D
	_expect(_near(min_corner.position, Vector3(-26, 0, -24), 0.01), "FT13B Min is (-26, 0, -24)")
	_expect(_near(max_corner.position, Vector3(38, 0, 24), 0.01), "FT13B Max is (38, 0, 24)")


func _test_targets() -> void:
	var nodes := get_nodes_in_group("targets")
	_expect(nodes.size() == 9, "FT13B there are exactly 9 targets (%d)" % nodes.size())
	for index in 9:
		var dummy := _yard.get_node_or_null("Targets/Target_%d" % (index + 1)) as TargetDummy
		_expect(dummy != null and _near(dummy.global_position, TARGETS[index], 0.01), "FT13B Target_%d is at its mark" % (index + 1))


func _test_surfaces() -> void:
	var walls := get_nodes_in_group("wallbangable")
	var names: PackedStringArray = []
	var bodies_ok := walls.size() == 3
	var meshes_clean := true
	for node in walls:
		if not node is StaticBody3D or str(node.get_meta("surface_kind", "")) != "amber_thin":
			bodies_ok = false
		var parent_name := ""
		if node.get_parent() != null:
			parent_name = String(node.get_parent().name)
			if node.get_parent().is_in_group("wallbangable"):
				meshes_clean = false
		names.append(parent_name)
	names.sort()
	_expect(bodies_ok, "FT13B exactly 3 amber bodies are wallbangable")
	_expect(meshes_clean, "FT13B the amber meshes themselves are not in the group")
	_expect(names == PackedStringArray(["Wallbang_A1Roof", "Wallbang_A3EDoor", "Wallbang_B1West"]), "FT13B the amber bodies hang under the three wall meshes (%s)" % " ".join(names))
	var plates := get_nodes_in_group("ricochet")
	var plate_ok := plates.size() == 1 and plates[0] is StaticBody3D
	if plate_ok:
		plate_ok = str(plates[0].get_meta("surface_kind", "")) == "ricochet_plate"
		plate_ok = plate_ok and plates[0].get_parent() != null and String(plates[0].get_parent().name) == "Ricochet_BoomSkip"
	_expect(plate_ok, "FT13B the one ricochet body is under Ricochet_BoomSkip")


func _test_ladder_node() -> void:
	var ladders := get_nodes_in_group("grab_ladder")
	_expect(ladders.size() == 1 and String(ladders[0].name) == "Ladder_CraneNW", "FT13B the only grab ladder is Ladder_CraneNW")
	var ladder := ladders[0] as Node3D
	_expect(_near(ladder.global_position, Vector3(16.25, 0.75, -6.5), 0.02), "FT13B the crane ladder is at the west leg (%.2f, %.2f, %.2f)" % [ladder.global_position.x, ladder.global_position.y, ladder.global_position.z])
	var outward := ladder.get_meta("outward") as Vector3
	_expect(outward.is_equal_approx(Vector3(-1, 0, 0)), "FT13B the ladder outward is west")
	_expect(is_equal_approx(float(ladder.get_meta("y_min")), 2.0) and is_equal_approx(float(ladder.get_meta("y_max")), 25.0) and is_equal_approx(float(ladder.get_meta("hang_top_y")), 24.0), "FT13B the ladder grab window is y 2 to 25, hang top 24")
	var collision := false
	if ladder is StaticBody3D:
		collision = true
	for child in ladder.get_children():
		if child is StaticBody3D or child is CollisionShape3D:
			collision = true
	_expect(not collision, "FT13B the crane ladder has no collision child")


func _test_stand() -> void:
	for index in 4:
		_player.teleport_to_drop(index + 1)
		for _i in 30:
			await physics_frame
		var spawn := (_yard.get_node("DropPoints/Spawn_%d" % (index + 1)) as Node3D).global_position
		var feet := _player.global_position
		var sideways := Vector2(feet.x - spawn.x, feet.z - spawn.z).length()
		_expect(_player.is_on_floor() and _player.get_clip().state == ClipState.State.READY and absf(feet.y - spawn.y) <= 0.08 and sideways <= 0.05, "FT13B the player stands on Spawn_%d (feet %s, side %.3f)" % [index + 1, feet, sideways])


func _test_shots() -> void:
	await _settle(1)
	var target_3 := _target(3)
	_player.aim_at_world(Vector3(2.0, 1.3, 7.5))
	_player.fire_sniper()
	_expect(not _any_down(), "FT13B a shot over the amber onto slate kills nothing")
	await _settle(1)
	_player.aim_at_world(target_3.aim_point())
	var fired := _player.fire_sniper()
	_expect(fired and target_3.is_down() and _player.shot_passed_wallbang and _player.tape_chain_text().contains("WALLBANG"), "FT13B Spawn_1 through the amber drops Target_3 with WALLBANG")
	await _settle(2)
	var target_4 := _target(4)
	_player.aim_at_world(target_4.aim_point())
	_player.fire_sniper()
	_expect(target_4.is_down() and _player.shot_passed_wallbang, "FT13B Spawn_2 through the amber door drops Target_4")
	await _settle(2)
	_player.aim_at_world(Vector3(-16.4, 1.0, 0.0))
	_player.fire_sniper()
	_expect(_target(6).is_down() and _target(7).is_down() and _target(8).is_down() and _player.tape_math_text().ends_with("x 3"), "FT13B the spine lineup falls in one shot and the math ends x 3 (%s)" % _player.tape_math_text())
	await _fall_from_boom(28.0)
	var target_5 := _target(5)
	_player.aim_at_world(target_5.aim_point())
	_player.fire_sniper()
	_expect(target_5.is_down() and _player.shot_passed_wallbang, "FT13B the boom fall through the amber roof drops Target_5")
	await _fall_from_boom(26.0)
	var target_9 := _target(9)
	_player.aim_at_world(target_9.aim_point())
	_player.fire_sniper()
	_expect(not target_9.is_down(), "FT13B a straight shot at Target_9 from the boom is blocked")
	await _fall_from_boom(26.0)
	var plate := get_nodes_in_group("ricochet")[0] as Node3D
	var aim := (plate.get_parent() as Node3D).to_global(Vector3(0.25, 0.6, 0.0))
	_player.aim_at_world(aim)
	_player.fire_sniper()
	_expect(_player.shot_bounced and target_9.is_down() and _player.tape_chain_text().contains("BOUNCE") and not _player.shot_passed_wallbang, "FT13B the plate skips into Target_9 with BOUNCE (chain %s)" % _player.tape_chain_text())


func _test_ladder_hang() -> void:
	await _settle(3)
	Input.action_press("move_forward")
	var frames := 0
	while not _player.is_hanging() and frames < 240:
		await physics_frame
		frames += 1
	Input.action_release("move_forward")
	_expect(_player.is_hanging() and frames < 240 and _player.tape_chain_text() == "LADDER STALL", "FT13B walking off the crane deck grabs the ladder (%d, %s)" % [frames, _player.tape_chain_text()])
	var hung := 0
	while _player.is_hanging() and hung < 100:
		await physics_frame
		hung += 1
	_expect(not _player.is_hanging() and _player.ladder_release_reason == "time" and hung >= 68 and hung <= 90, "FT13B the hang ends on time after about 80 frames (%d, %s)" % [hung, _player.ladder_release_reason])


func _test_picker() -> void:
	SpawnPicker.force_active_for_tests = true
	_yard = (load("res://scenes/maps/shipyard.tscn") as PackedScene).instantiate()
	root.add_child(_yard)
	await process_frame
	_player = _yard.get_node("Player") as PlayerController
	var picker := (_yard.get_node("HUD") as FirstTryHud).spawn_picker()
	_expect(picker.is_open() and paused, "FT13B the picker opens on the Shipyard and pauses")
	var printed: PackedStringArray = []
	var marks_ok := true
	for index in 4:
		var mark := picker.marker_screen_position(index + 1)
		printed.append(str(mark))
		if absf(mark.x - MARKER_EXPECT[index].x) > 4.0 or absf(mark.y - MARKER_EXPECT[index].y) > 4.0:
			marks_ok = false
	print("FT13B_MARKERS %s" % " ".join(printed))
	_expect(marks_ok, "FT13B the four markers sit on the 960 x 720 map (%s)" % " ".join(printed))
	await _tap_key(KEY_S)
	await _tap_key(KEY_S)
	await _tap_key(KEY_S)
	await _tap_key(KEY_ENTER)
	for _i in 10:
		await physics_frame
	var spawn_4 := (_yard.get_node("DropPoints/Spawn_4") as Node3D).global_position
	_expect(_player.global_position.distance_to(spawn_4) < 0.3, "FT13B three S and Enter stands on Spawn_4")
	var before := _player.global_position
	await _tap_key(KEY_2)
	_expect(_player.global_position.distance_to(before) < 0.05 and _player.get_clip().active_drop == 4, "FT13B key 2 does nothing on the Shipyard")


func _settle(index: int) -> void:
	_release_move()
	_player.teleport_to_drop(index)
	for _i in 30:
		await physics_frame


func _fall_from_boom(limit_y: float) -> void:
	await _settle(4)
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 360:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")
	Input.action_press("move_back")
	guard = 0
	while Vector2(_player.velocity.x, _player.velocity.z).length() > 0.2 and guard < 180:
		await physics_frame
		guard += 1
	Input.action_release("move_back")
	guard = 0
	while _player.global_position.y > limit_y and guard < 400:
		await physics_frame
		guard += 1


func _target(index: int) -> TargetDummy:
	return _yard.get_node("Targets/Target_%d" % index) as TargetDummy


func _any_down() -> bool:
	for index in 9:
		if _target(index + 1).is_down():
			return true
	return false


func _model_leftovers() -> PackedStringArray:
	var names: PackedStringArray = []
	var model := _yard.get_node("Model")
	_walk_names(model, names)
	return names


func _walk_names(node: Node, names: PackedStringArray) -> void:
	var stripped := String(node.name)
	if stripped.ends_with("-colonly"):
		stripped = stripped.substr(0, stripped.length() - 8)
	elif stripped.ends_with("-col"):
		stripped = stripped.substr(0, stripped.length() - 4)
	if stripped.begins_with("Spawn_") or stripped.begins_with("Target_"):
		names.append(String(node.name))
	for child in node.get_children():
		_walk_names(child, names)


func _faces(marker: Node3D, expected: Vector3) -> bool:
	var forward := -marker.global_transform.basis.z
	return forward.normalized().dot(expected) > 0.99


func _near(got: Vector3, want: Vector3, tolerance: float) -> bool:
	return got.distance_to(want) <= tolerance


func _tap_key(code: Key) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = code
	press.keycode = code
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventKey.new()
	release.physical_keycode = code
	release.keycode = code
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame


func _release_move() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
