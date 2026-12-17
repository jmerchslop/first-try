extends SceneTree

## Headless checks for wallbang cover and the WALLBANG flourish.

const AMBER := Color("#F59E0B")
const SLATE := Color("#64748B")

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_constants()
	_test_tracker_rows()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await physics_frame
	_test_materials()
	await _test_panel_kills()
	await _test_clean_shots()
	await _test_second_layer()
	await _test_airborne_and_spin()
	print("FT8_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.WALLBANG_BASE == 900, "FT8 WALLBANG base is 900")
	_expect(TrickTracker.LABEL_WALLBANG == "WALLBANG", "FT8 the label is WALLBANG")
	_expect(PlayerController.WALLBANG_MAX_LAYERS == 1, "FT8 one wallbang layer")
	_expect(PlayerController.PIERCE_MAX_TARGETS == 4, "FT8 pierce cap is still 4 targets")
	_expect(is_zero_approx(PlayerController.SPREAD), "FT8 spread stays 0")
	_expect(is_equal_approx(TrickTracker.PAUSE_SHOT_WINDOW_S, 0.35), "FT8 the pause window stays 0.35s")


func _test_tracker_rows() -> void:
	var twice := TrickTracker.new()
	twice.register_wallbang()
	twice.register_wallbang()
	_expect(twice.base_sum() == 1350, "FT8 two wallbangs are 900 + 450")
	twice.register_wallbang()
	_expect(twice.base_sum() == 1575, "FT8 three wallbangs are 900 + 450 + 225")
	var spin := _air()
	spin.add_yaw_degrees(360.0)
	spin.register_wallbang()
	_expect(spin.unique_mult() == 2, "FT8 360 + WALLBANG is 2x before the scope")
	spin.settle_kill(1, false, 0.0)
	_expect(spin.unique_mult() == 3 and spin.chain_text() == "360 + WALLBANG + NO-SCOPE", "FT8 a no-scope on that line is 3x")
	var inspect := _air()
	inspect.register_inspect()
	inspect.register_wallbang()
	inspect.settle_kill(1, false, 0.0)
	_expect(inspect.unique_mult() == 3 and inspect.chain_text() == "INSPECT + WALLBANG + NO-SCOPE", "FT8 INSPECT + WALLBANG + NO-SCOPE is 3x")
	var both := _air()
	both.register_pause_shot()
	both.register_wallbang()
	both.settle_kill(1, false, 0.0)
	_expect(both.chain_text() == "PAUSE SHOT + WALLBANG + NO-SCOPE" and both.math_text() == "2000 x 3" and both.likes() == 6000, "FT8 pause shot plus wallbang is 2000 x 3")
	var full := _air()
	full.add_yaw_degrees(360.0)
	full.add_yaw_degrees(-90.0)
	full.register_yy()
	full.register_inspect()
	full.register_pause_shot()
	full.register_wallbang()
	full.settle_kill(1, false, 0.0)
	_expect(full.unique_mult() == 7, "FT8 all seven categories are 7x (%s / %d)" % [full.chain_text(), full.unique_mult()])


func _test_materials() -> void:
	var geometry := _arena.get_node("ArenaGeometry")
	for cover_name in ["CoverBlock", "CoverWest", "CoverNorth", "CoverFarWest"]:
		var box := geometry.get_node(cover_name) as CSGBox3D
		var color := (box.material as StandardMaterial3D).albedo_color
		_expect(color.is_equal_approx(SLATE) and not color.is_equal_approx(AMBER), "FT8 %s is slate, not amber" % cover_name)
	for panel_name in ["WallbangPanel_3", "WallbangPanel_2"]:
		var panel := _arena.get_node("WallbangCover/%s" % panel_name) as StaticBody3D
		_expect(panel.is_in_group("wallbangable"), "FT8 %s is wallbangable" % panel_name)
		_expect(panel.get_parent().name != "ArenaGeometry", "FT8 %s is not part of ArenaGeometry" % panel_name)
		var mesh := panel.get_child(1) as MeshInstance3D
		var color := (mesh.material_override as StandardMaterial3D).albedo_color
		_expect(color.is_equal_approx(AMBER), "FT8 %s is amber" % panel_name)


func _test_panel_kills() -> void:
	await _ready_drop()
	await _expect_wallbang(3)
	await _ready_drop()
	await _expect_wallbang(2)


func _expect_wallbang(index: int) -> void:
	var target := _arena.get_node("Targets/Target_%d" % index) as TargetDummy
	var panel := _arena.get_node("WallbangCover/WallbangPanel_%d" % index) as StaticBody3D
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper(), "FT8 the Target_%d wallbang fires" % index)
	_expect(_player.last_collider_name == panel.name, "FT8 the first hit is %s (%s)" % [panel.name, _player.last_collider_name])
	_expect(target.is_down(), "FT8 Target_%d falls" % index)
	_expect(_player.shot_passed_wallbang, "FT8 the shot is flagged as a wallbang")
	_expect(_player.tape_chain_text() == "WALLBANG + NO-SCOPE", "FT8 Target_%d chain" % index)
	_expect(_hud.tape_math_text() == "1500 x 2" and _hud.likes() == 3000, "FT8 Target_%d pays 3000 (%s / %d)" % [index, _hud.tape_math_text(), _hud.likes()])
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	var origin := camera.global_position
	var end_distance := origin.distance_to(_player.last_shot_end)
	var panel_distance := origin.distance_to(panel.global_position)
	var dummy_distance := origin.distance_to(target.global_position)
	_expect(end_distance > panel_distance + 0.25, "FT8 the tracer goes past WallbangPanel_%d (end %.2f panel %.2f)" % [index, end_distance, panel_distance])
	_expect(end_distance + 0.5 >= dummy_distance, "FT8 the tracer reaches Target_%d or beyond (end %.2f dummy %.2f)" % [index, end_distance, dummy_distance])


func _test_clean_shots() -> void:
	await _ready_drop()
	var target1 := _arena.get_node("Targets/Target_1") as TargetDummy
	_player.aim_at_world(target1.aim_point())
	_expect(_player.fire_sniper(), "FT8 the Target_1 shot fires")
	_expect(target1.is_down() and not _player.shot_passed_wallbang, "FT8 Target_1 is a clean kill")
	_expect(_player.tape_chain_text() == "NO-SCOPE" and _hud.likes() == 600, "FT8 Target_1 pays 600")
	await _ready_drop()
	_player.aim_at_world(Vector3(0.0, 1.3, -13.0))
	_expect(_player.fire_sniper(), "FT8 the lineup shot fires")
	var down := 0
	for index in [6, 7, 8]:
		if (_arena.get_node("Targets/Target_%d" % index) as TargetDummy).is_down():
			down += 1
	_expect(down == 3 and not _player.shot_passed_wallbang, "FT8 the lineup is still a collateral of 3")
	_expect(not _player.tape_chain_text().contains("WALLBANG") and _hud.tape_math_text() == "600 x 1 x 3", "FT8 the lineup has no WALLBANG")
	await _ready_drop()
	var target5 := _arena.get_node("Targets/Target_5") as TargetDummy
	_player.aim_at_world(target5.aim_point())
	_expect(_player.fire_sniper(), "FT8 the bunker shot fires")
	_expect(_player.last_collider_name == "ArenaGeometry" and not target5.is_down(), "FT8 slate cover still blocks Target_5")
	_expect(not _player.shot_passed_wallbang and not _player.get_clip().round_over and not _player.tape_chain_text().contains("WALLBANG"), "FT8 a blocked bunker shot is not a wallbang")
	await _ready_drop()
	var panel := _arena.get_node("WallbangCover/WallbangPanel_3") as StaticBody3D
	_player.aim_at_world(panel.to_global(Vector3(0.75, 0.0, 0.0)))
	_expect(_player.fire_sniper(), "FT8 the high panel miss fires")
	_expect(_player.shot_passed_wallbang and not _player.get_clip().round_over, "FT8 a panel miss does not end the round")
	_expect(not _player.tape_chain_text().contains("WALLBANG") and _hud.likes() == 0, "FT8 a panel miss does not add WALLBANG")


func _test_second_layer() -> void:
	await _ready_drop()
	var target := _arena.get_node("Targets/Target_3") as TargetDummy
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	var eye := camera.global_position
	var blocker := StaticBody3D.new()
	blocker.name = "TempWall"
	blocker.collision_layer = 1
	blocker.collision_mask = 0
	blocker.add_to_group("wallbangable")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 3.0, 3.0)
	shape.shape = box
	blocker.add_child(shape)
	_arena.add_child(blocker)
	blocker.global_position = eye.lerp(target.aim_point(), 0.28)
	await physics_frame
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper(), "FT8 the two-layer shot fires")
	_expect(not target.is_down() and not _player.get_clip().round_over, "FT8 a second amber layer stops the bullet")
	_expect(not _player.tape_chain_text().contains("WALLBANG") and _hud.likes() == 0, "FT8 a blocked second layer pays no WALLBANG")
	blocker.queue_free()
	await physics_frame


func _test_airborne_and_spin() -> void:
	await _airborne()
	var target := _arena.get_node("Targets/Target_3") as TargetDummy
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper(), "FT8 the airborne wallbang fires")
	_expect(target.is_down() and _player.shot_passed_wallbang, "FT8 the airborne shot still pierces the panel")
	_expect(_player.tape_chain_text() == "WALLBANG + NO-SCOPE" and _hud.likes() == 3000, "FT8 the airborne wallbang pays 3000")
	_expect(_hud.banner_text().contains("MID-AIR") and _hud.banner_text().contains("LIKES 3000"), "FT8 the airborne banner lists the wallbang likes")
	_expect(is_equal_approx(_player.aim_settle_bonus(), 1.0), "FT8 a wallbang alone does not start aim-settle")
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_player.aim_at_world((_arena.get_node("Targets/Target_3") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT8 the 360 wallbang fires")
	_expect(_player.tape_chain_text() == "360 + WALLBANG + NO-SCOPE" and _hud.tape_math_text() == "1800 x 3" and _hud.likes() == 5400, "FT8 360 then a wallbang is 1800 x 3 (%s / %d)" % [_hud.tape_math_text(), _hud.likes()])
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_player.aim_at_world((_arena.get_node("Targets/Target_1") as TargetDummy).aim_point())
	_expect(_player.fire_sniper(), "FT8 the plain 360 fires")
	_expect(_player.tape_chain_text() == "360 + NO-SCOPE" and _hud.likes() == 1800, "FT8 a 360 no-scope without amber is still 1800")


func _air() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _airborne() -> void:
	await _ready_drop()
	await _walk_off()
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "FT8 the clip is airborne")


func _ready_drop() -> void:
	Input.action_release("move_forward")
	_player.teleport_to_drop(1)
	await _until_grounded()


func _walk_off() -> void:
	Input.action_press("move_forward")
	var guard := 0
	while _player.get_clip().state != ClipState.State.AIRBORNE and guard < 180:
		await physics_frame
		guard += 1
	Input.action_release("move_forward")


func _until_grounded() -> void:
	for _i in 40:
		if _player.is_on_floor() and _player.get_clip().state == ClipState.State.READY:
			return
		await physics_frame


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
