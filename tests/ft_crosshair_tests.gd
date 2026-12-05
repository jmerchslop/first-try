extends SceneTree

## The hip plus and the ADS brackets stay on the shot, at every window size.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController
var _hud: FirstTryHud


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	_hud = _arena.get_node("HUD") as FirstTryHud
	for _i in 12:
		await process_frame
	await _check_shape()
	await _measure("1920x1080", false)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await _settle()
	await _measure("window 1600x900", true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	await _settle()
	await _measure("fullscreen", true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	await _resize(Vector2i(1280, 960), "1280x960")
	await _resize(Vector2i(1001, 701), "1001x701")
	await _resize(Vector2i(1920, 1080), "1920x1080 restored")
	print("CROSSHAIR_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _resize(size: Vector2i, label: String) -> void:
	root.size = size
	DisplayServer.window_set_size(size)
	await _settle()
	await _measure(label, true)


func _settle() -> void:
	for _i in 4:
		await process_frame


func _measure(label: String, ads: bool) -> void:
	var view := _hud.get_viewport().get_visible_rect()
	var center := view.position + view.size * 0.5
	var plus := _plus_center()
	var plus_err := plus.distance_to(center)
	if ads:
		Input.action_press("ads")
	else:
		Input.action_release("ads")
	_player.set_ads_held(ads)
	await _settle()
	var scope := _scope_center()
	var scope_err := scope.distance_to(center)
	var camera := _player.get_node("CameraPivot/Camera3D") as Camera3D
	var forward := -camera.global_transform.basis.z
	var shot := PlayerController.shot_direction(forward)
	var far := camera.global_position + forward * PlayerController.FIRE_RANGE_M
	var unprojected := camera.unproject_position(far)
	var unproject_err := unprojected.distance_to(plus)
	var aimed := camera.project_ray_normal(center)
	var aim_dot := aimed.dot(shot)
	var window := DisplayServer.window_get_size()
	print("crosshair %s window=%s view_rect=%s view=%s plus=%s scope=%s unproject=%s plus_err=%.3f scope_err=%.3f unproject_err=%.3f aim_dot=%.6f ads=%s" % [label, window, view, center, plus, scope, unprojected, plus_err, scope_err, unproject_err, aim_dot, ads])
	_expect(plus_err <= 0.5, "crosshair %s plus is on the view center (err %.3f)" % [label, plus_err])
	_expect(scope_err <= 0.5, "crosshair %s scope brackets are on that center (err %.3f)" % [label, scope_err])
	_expect(unproject_err <= 0.5, "crosshair %s camera forward unprojects onto the plus (err %.3f)" % [label, unproject_err])
	_expect(aim_dot > 0.999, "crosshair %s project_ray_normal matches the shot (dot %.6f)" % [label, aim_dot])
	_expect(is_zero_approx(camera.v_offset) and is_zero_approx(camera.h_offset), "crosshair %s camera offsets stay 0" % label)
	_expect(_hud.get_node("Scope").visible == ads, "crosshair %s ADS overlay visibility" % label)
	_expect(_cross_bars()[0].visible and _cross_bars()[1].visible, "crosshair %s plus stays visible" % label)
	Input.action_release("ads")
	_player.set_ads_held(false)


func _check_shape() -> void:
	var bars := _cross_bars()
	var horizontal: ColorRect = bars[0]
	var vertical: ColorRect = bars[1]
	var cross := horizontal.get_parent() as Control
	_expect(is_equal_approx(cross.size.x, 18.0) and is_equal_approx(cross.size.y, 18.0), "crosshair plus control is 18x18")
	_expect(is_equal_approx(horizontal.size.x, 18.0) and is_equal_approx(horizontal.size.y, 2.0), "crosshair horizontal bar is 18x2")
	_expect(is_equal_approx(vertical.size.x, 2.0) and is_equal_approx(vertical.size.y, 18.0), "crosshair vertical bar is 2x18")
	var rest := Color(0.96, 0.97, 0.98, 0.95)
	for _i in 40:
		if horizontal.color.is_equal_approx(rest):
			break
		await process_frame
	_expect(horizontal.color.is_equal_approx(rest), "crosshair rest color is unchanged (%s)" % horizontal.color)
	var node: Node = cross
	var in_margin := false
	while node != null:
		if node is MarginContainer:
			in_margin = true
		node = node.get_parent()
	_expect(not in_margin, "crosshair plus is outside the play-HUD margins")
	_expect(cross.get_parent().name == "Crosshair", "crosshair plus is on the viewport overlay")


func _plus_center() -> Vector2:
	var bars := _cross_bars()
	var horizontal := (bars[0] as ColorRect).get_global_rect()
	var vertical := (bars[1] as ColorRect).get_global_rect()
	return Vector2(vertical.get_center().x, horizontal.get_center().y)


func _scope_center() -> Vector2:
	var box := Rect2()
	var first := true
	for child in _hud.get_node("Scope").get_children():
		if not child is ColorRect or child.is_queued_for_deletion():
			continue
		var rect := (child as ColorRect).get_global_rect()
		if first:
			box = rect
			first = false
		else:
			box = box.merge(rect)
	return box.position + box.size * 0.5


func _cross_bars() -> Array:
	var found := [null, null]
	_find_bars(_hud, found)
	return found


func _find_bars(node: Node, found: Array) -> void:
	if node is ColorRect:
		var rect := node as ColorRect
		if is_equal_approx(rect.size.x, 18.0) and is_equal_approx(rect.size.y, 2.0):
			found[0] = rect
		elif is_equal_approx(rect.size.x, 2.0) and is_equal_approx(rect.size.y, 18.0):
			found[1] = rect
	for child in node.get_children():
		_find_bars(child, found)


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
