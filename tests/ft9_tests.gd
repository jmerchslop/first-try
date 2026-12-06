extends SceneTree

## Headless checks for the ricochet plate and the BOUNCE flourish.

const TARGET_SCENE := preload("res://scenes/target.tscn")
const CYAN := Color("#7DD3FC")
const CYAN_GLOW := Color("#22D3EE")

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud
var _plate: StaticBody3D
var _saved_bounce_point := Vector3.ZERO
var _saved_bounce_dir := Vector3.ZERO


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
	_plate = _arena.get_node("RicochetCover/RicochetPlate_1") as StaticBody3D
	_test_plate()
	await _measure_full_tape()
	await _test_center_bounce()
	await _test_image_point()
	await _test_direct_block()
	await _test_edge_miss()
	await _test_airborne()
	await _test_spin_bounce()
	await _test_outgoing_blockers()
	await _test_incoming_wallbang()
	await _test_incoming_collateral()
	await _test_incoming_only()
	print("FT9_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_constants() -> void:
	_expect(TrickTracker.BOUNCE_BASE == 1000, "FT9 BOUNCE base is 1000")
	_expect(TrickTracker.LABEL_BOUNCE == "BOUNCE", "FT9 the label is BOUNCE")
	_expect(PlayerController.RICOCHET_MAX_BOUNCES == 1, "FT9 one bounce")
	_expect(PlayerController.WALLBANG_MAX_LAYERS == 1, "FT9 one wallbang layer")
	_expect(PlayerController.PIERCE_MAX_TARGETS == 4, "FT9 pierce cap is still 4 targets")
	_expect(is_zero_approx(PlayerController.SPREAD), "FT9 spread stays 0")
	_expect(is_equal_approx(PlayerController.RICOCHET_TRACER_SECONDS, 0.30), "FT9 the bounce tracer lasts 0.30s")
	_expect(is_equal_approx(PlayerController.TRACER_SECONDS, 0.10), "FT9 a straight tracer still lasts 0.10s")


func _test_tracker_rows() -> void:
	var twice := TrickTracker.new()
	twice.register_bounce()
	twice.register_bounce()
	_expect(twice.base_sum() == 1500, "FT9 two bounces are 1000 + 500")
	twice.register_bounce()
	_expect(twice.base_sum() == 1750, "FT9 three bounces are 1000 + 500 + 250")
	var ground := TrickTracker.new()
	_expect(ground.register_bounce(), "FT9 a bounce registers on the ground")
	ground.settle_kill(1, false, 0.0)
	_expect(ground.chain_text() == "BOUNCE + NO-SCOPE" and ground.math_text() == "1600 x 2" and ground.likes() == 3200, "FT9 BOUNCE + NO-SCOPE is 1600 x 2")
	var spin := _air()
	spin.add_yaw_degrees(360.0)
	spin.register_bounce()
	_expect(spin.unique_mult() == 2, "FT9 360 + BOUNCE is 2x before the scope")
	spin.settle_kill(1, false, 0.0)
	_expect(spin.unique_mult() == 3 and spin.chain_text() == "360 + BOUNCE + NO-SCOPE", "FT9 a no-scope on that line is 3x")
	var full := _air()
	full.add_yaw_degrees(360.0)
	full.add_yaw_degrees(-90.0)
	full.register_yy()
	full.register_inspect()
	full.register_pause_shot()
	full.register_bounce()
	full.register_wallbang()
	full.settle_kill(1, false, 0.0)
	_expect(full.unique_mult() == 8, "FT9 all eight categories are 8x (%s / %d)" % [full.chain_text(), full.unique_mult()])


func _test_plate() -> void:
	_expect(_plate != null and _plate.is_in_group("ricochet"), "FT9 RicochetPlate_1 is in group ricochet")
	_expect(not _plate.is_in_group("wallbangable"), "FT9 the plate is not wallbangable")
	_expect(_plate.get_parent().name == "RicochetCover", "FT9 the plate sits under RicochetCover")
	_expect(_plate.get_parent().get_parent() != _arena.get_node("ArenaGeometry"), "FT9 the plate is not under ArenaGeometry")
	_expect(_plate.global_position.is_equal_approx(Vector3(9.5, 1.4, 3.4)), "FT9 the plate is at (9.5, 1.4, 3.4)")
	_expect(is_equal_approx(_plate.rotation_degrees.y, -10.0), "FT9 the plate yaws -10 degrees")
	var mesh := _plate.get_child(1) as MeshInstance3D
	var mat := mesh.material_override as StandardMaterial3D
	_expect(mat.albedo_color.is_equal_approx(CYAN) and is_equal_approx(mat.metallic, 0.8) and is_equal_approx(mat.roughness, 0.2), "FT9 the plate is cyan-silver")
	_expect(mat.emission_enabled and mat.emission.is_equal_approx(CYAN_GLOW) and is_equal_approx(mat.emission_energy_multiplier, 0.35), "FT9 the plate glows cyan")
	_expect(_arena.get_node_or_null("ArenaGeometry/PlateA") == null and _arena.get_node_or_null("ArenaGeometry/PlateB") == null, "FT9 PlateA and PlateB are gone")
	_expect(_arena.find_child("PlateA", true, false) == null and _arena.find_child("PlateB", true, false) == null, "FT9 no leftover cyan slabs remain")


func _measure_full_tape() -> void:
	var full := _air()
	full.add_yaw_degrees(360.0)
	full.add_yaw_degrees(-90.0)
	full.register_yy()
	full.register_inspect()
	full.register_pause_shot()
	full.register_bounce()
	full.register_wallbang()
	full.settle_kill(1, false, 0.0)
	var label := Label.new()
	label.text = full.chain_text()
	label.add_theme_font_size_override("font_size", 16)
	root.add_child(label)
	await process_frame
	print("FT9_TAPE font16_width=%.1f text=%s" % [label.get_minimum_size().x, full.chain_text()])
	label.queue_free()


func _test_center_bounce() -> void:
	await _ready_drop()
	var target := _target(5)
	_player.aim_at_world(_plate.global_position)
	_expect(_player.fire_sniper(), "FT9 the center bounce fires")
	_expect(_player.last_collider_name == "RicochetPlate_1", "FT9 the first hit is the plate (%s)" % _player.last_collider_name)
	_expect(_player.shot_bounced, "FT9 the center shot bounced")
	_expect(target.is_down(), "FT9 Target_5 falls")
	_expect(_player.last_shot_kill_names.size() == 1 and _player.last_shot_kill_names[0] == "Target_5", "FT9 the only kill is Target_5")
	_expect(_player.tape_chain_text() == "BOUNCE + NO-SCOPE", "FT9 the chain is BOUNCE + NO-SCOPE")
	_expect(_hud.tape_math_text() == "1600 x 2" and _hud.likes() == 3200, "FT9 the center bounce pays 3200 (%s / %d)" % [_hud.tape_math_text(), _hud.likes()])
	_saved_bounce_point = _player.last_bounce_point
	_saved_bounce_dir = _player.last_bounce_dir
	_expect(_saved_bounce_point.distance_to(_plate.global_position) < 1.5, "FT9 the bounce point is on the plate (%.2f m)" % _saved_bounce_point.distance_to(_plate.global_position))
	_expect(_player.last_shot_end.distance_to(_saved_bounce_point) > 1.0, "FT9 the second leg travels past the plate")
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	var incoming := (_saved_bounce_point - camera.global_position).normalized()
	var normal := _plate.global_transform.basis.z.normalized()
	var mirrored := (incoming - 2.0 * incoming.dot(normal) * normal).normalized()
	_expect(_saved_bounce_dir.distance_to(mirrored) < 0.02, "FT9 the bounce direction matches the mirror (err %.4f)" % _saved_bounce_dir.distance_to(mirrored))
	_expect(is_equal_approx(_saved_bounce_dir.y, mirrored.y), "FT9 the bounce keeps the vertical part")
	var bounce_tracer := _player.get_node("TracerBounce") as MeshInstance3D
	var yellow := _player.get_node("Tracer") as MeshInstance3D
	_expect(bounce_tracer.visible and yellow.visible, "FT9 both tracer legs are visible")
	var span := _saved_bounce_point.distance_to(_player.last_shot_end)
	_expect(is_equal_approx(bounce_tracer.scale.z, span), "FT9 the cyan tracer matches the second leg (%.2f vs %.2f)" % [bounce_tracer.scale.z, span])
	_expect(not _player.fire_sniper() and not _player.shot_bounced and _player.last_bounce_dir == Vector3.ZERO, "FT9 an early return still clears the bounce")


func _test_image_point() -> void:
	await _ready_drop()
	var target := _target(5)
	_player.aim_at_world(_image_point(target))
	_expect(_player.fire_sniper(), "FT9 the image-point shot fires")
	_expect(target.is_down() and _player.shot_bounced, "FT9 the image point kills Target_5")
	_expect(_player.tape_chain_text() == "BOUNCE + NO-SCOPE" and _hud.likes() == 3200, "FT9 the image point pays BOUNCE + NO-SCOPE")


func _test_direct_block() -> void:
	await _ready_drop()
	var target := _target(5)
	_player.aim_at_world(target.aim_point())
	_expect(_player.fire_sniper(), "FT9 the direct Target_5 shot fires")
	_expect(_player.last_collider_name == "ArenaGeometry" and not target.is_down(), "FT9 slate still blocks a direct Target_5 shot")
	_expect(not _player.shot_bounced and not _player.get_clip().round_over, "FT9 a blocked bunker shot is not a bounce")
	var bounce_tracer := _player.get_node("TracerBounce") as MeshInstance3D
	_expect(not bounce_tracer.visible, "FT9 a straight shot hides the cyan tracer")


func _test_edge_miss() -> void:
	await _ready_drop()
	var target := _target(5)
	_player.aim_at_world(_plate.to_global(Vector3(1.0, 0.0, 0.0)))
	_expect(_player.fire_sniper(), "FT9 the off-center bounce fires")
	_expect(_player.shot_bounced and not target.is_down(), "FT9 an off-center bounce misses Target_5")
	_expect(_player.tape_chain_text() == "" and _hud.likes() == 0 and not _player.get_clip().round_over, "FT9 a bounce with no kill pays nothing")


func _test_airborne() -> void:
	await _airborne()
	var target := _target(5)
	_player.aim_at_world(_image_point(target))
	_expect(_player.fire_sniper(), "FT9 the airborne bounce fires")
	_expect(target.is_down() and _player.shot_bounced, "FT9 the airborne bounce kills Target_5")
	_expect(_player.tape_chain_text() == "BOUNCE + NO-SCOPE" and _hud.likes() == 3200, "FT9 the airborne bounce pays 3200")
	_expect(is_equal_approx(_player.aim_settle_bonus(), 1.0), "FT9 a bounce alone stays at 1.0x aim-settle")
	_expect(_hud.banner_text().contains("MID-AIR") and _hud.banner_text().contains("LIKES 3200"), "FT9 the mid-air banner lists LIKES 3200")


func _test_spin_bounce() -> void:
	await _airborne()
	_player.apply_yaw_degrees(360.0)
	_player.aim_at_world(_image_point(_target(5)))
	_expect(_player.fire_sniper(), "FT9 the 360 bounce fires")
	_expect(_player.tape_chain_text() == "360 + BOUNCE + NO-SCOPE" and _hud.tape_math_text() == "1900 x 3" and _hud.likes() == 5700, "FT9 360 then a bounce is 1900 x 3 (%s / %d)" % [_hud.tape_math_text(), _hud.likes()])
	_expect(is_equal_approx(_player.aim_settle_bonus(), 1.0), "FT9 a scripted 360 stays at 1.0x aim-settle")


func _test_outgoing_blockers() -> void:
	var stop := _saved_bounce_point + _saved_bounce_dir * 1.5
	await _expect_stopper("TempRicochet", "ricochet", stop, "FT9 a second plate stops the bullet")
	await _expect_stopper("TempSlate", "", stop, "FT9 a plain wall stops the bounced bullet")
	await _ready_drop()
	var panel := _box("TempBang", "wallbangable", stop)
	await physics_frame
	_player.aim_at_world(_plate.global_position)
	_expect(_player.fire_sniper(), "FT9 the bounced wallbang fires")
	_expect(_target(5).is_down() and _player.shot_bounced and _player.shot_passed_wallbang, "FT9 amber on the way out still reaches Target_5")
	_expect(_player.tape_chain_text() == "BOUNCE + WALLBANG + NO-SCOPE" and _hud.tape_math_text() == "2500 x 3" and _hud.likes() == 7500, "FT9 bounce plus wallbang is 2500 x 3 (%s / %d)" % [_hud.tape_math_text(), _hud.likes()])
	panel.queue_free()
	await physics_frame


func _expect_stopper(body_name: String, group_name: String, at: Vector3, label: String) -> void:
	await _ready_drop()
	var body := _box(body_name, group_name, at)
	await physics_frame
	_player.aim_at_world(_plate.global_position)
	_expect(_player.fire_sniper(), "FT9 the %s shot fires" % body_name)
	_expect(_player.shot_bounced and not _target(5).is_down() and not _player.get_clip().round_over, label)
	_expect(not _player.tape_chain_text().contains("BOUNCE") and _hud.likes() == 0, "FT9 %s pays no BOUNCE" % body_name)
	body.queue_free()
	await physics_frame


func _test_incoming_wallbang() -> void:
	await _ready_drop()
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	_player.aim_at_world(_plate.global_position)
	var panel := _box("TempBangIn", "wallbangable", camera.global_position.lerp(_plate.global_position, 0.5))
	await physics_frame
	_expect(_player.fire_sniper(), "FT9 the incoming wallbang fires")
	_expect(_target(5).is_down() and _player.shot_bounced and _player.shot_passed_wallbang, "FT9 amber on the way in still bounces into Target_5")
	_expect(_player.tape_chain_text() == "BOUNCE + WALLBANG + NO-SCOPE", "FT9 the tape reads BOUNCE then WALLBANG")
	panel.queue_free()
	await physics_frame


func _test_incoming_collateral() -> void:
	await _ready_drop()
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	_player.aim_at_world(_plate.global_position)
	var dummy := _dummy(camera.global_position.lerp(_plate.global_position, 0.5))
	await physics_frame
	_expect(_player.fire_sniper(), "FT9 the collateral bounce fires")
	_expect(dummy.is_down() and _target(5).is_down(), "FT9 both the incoming dummy and Target_5 fall")
	_expect(_player.tape_chain_text() == "BOUNCE + NO-SCOPE" and _hud.tape_math_text() == "1600 x 2 x 2" and _hud.likes() == 6400, "FT9 the collateral bounce is 1600 x 2 x 2 (%s / %d)" % [_hud.tape_math_text(), _hud.likes()])
	dummy.queue_free()
	await physics_frame


func _test_incoming_only() -> void:
	await _ready_drop()
	var aim := _plate.to_global(Vector3(1.0, 0.0, 0.0))
	_player.aim_at_world(aim)
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	var eye := camera.global_position
	var dummy := _dummy(eye + (aim - eye).normalized() * eye.distance_to(_plate.global_position) * 0.5)
	await physics_frame
	_expect(_player.fire_sniper(), "FT9 the incoming-only shot fires")
	_expect(dummy.is_down() and not _target(5).is_down(), "FT9 the incoming dummy falls and Target_5 stays up")
	_expect(_player.tape_chain_text() == "NO-SCOPE" and _hud.likes() == 600, "FT9 a kill before the plate with a miss after is just NO-SCOPE")
	_expect(not _player.tape_chain_text().contains("BOUNCE"), "FT9 that shot does not add BOUNCE")
	dummy.queue_free()
	await physics_frame


func _image_point(target: TargetDummy) -> Vector3:
	var normal := _plate.global_transform.basis.z.normalized()
	var point := target.aim_point()
	return point - 2.0 * (point - _plate.global_position).dot(normal) * normal


func _box(body_name: String, group_name: String, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = 1
	body.collision_mask = 0
	if group_name != "":
		body.add_to_group(group_name)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.6, 1.6)
	shape.shape = box
	body.add_child(shape)
	_arena.add_child(body)
	body.global_position = at
	return body


func _dummy(at: Vector3) -> TargetDummy:
	var dummy := TARGET_SCENE.instantiate() as TargetDummy
	dummy.name = "TempBounceDummy"
	_arena.add_child(dummy)
	dummy.global_position = at
	return dummy


func _target(index: int) -> TargetDummy:
	return _arena.get_node("Targets/Target_%d" % index) as TargetDummy


func _air() -> TrickTracker:
	var tracker := TrickTracker.new()
	tracker.set_airborne(true)
	return tracker


func _airborne() -> void:
	await _ready_drop()
	await _walk_off()
	_expect(_player.get_clip().state == ClipState.State.AIRBORNE, "FT9 the clip is airborne")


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
