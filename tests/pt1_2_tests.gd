extends SceneTree

## Window fit, F11, and the dark outline behind the centered plus.

const CONTENT := Vector2i(1920, 1080)
const PLUS_COLOR := Color(0.96, 0.97, 0.98, 0.95)

var _passed := 0
var _failed := 0
var _hud: FirstTryHud


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_fit_cases()
	_test_fit_unchanged()
	_test_fit_zero()
	_test_headless_window()
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	_hud = arena.get_node("HUD") as FirstTryHud
	for _i in 8:
		await process_frame
	_test_shadow()
	await create_timer(0.25).timeout
	_test_plus()
	_test_project()
	await _test_f11()
	print("PT1_2_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_fit_cases() -> void:
	_check_fit(Vector2i(1920, 1040), Vector2i(0, 31), Vector2i(1792, 1008), "a 1080p screen with a title bar")
	_check_fit(Vector2i(1366, 728), Vector2i(0, 31), Vector2i(1238, 696), "a 1366x768 screen with a title bar")
	_check_fit(Vector2i(1440, 875), Vector2i(0, 28), Vector2i(1440, 810), "a 1440 wide screen")
	_check_fit(Vector2i(1200, 1900), Vector2i(0, 31), Vector2i(1200, 674), "a tall screen")


func _check_fit(usable: Vector2i, decorations: Vector2i, expected: Vector2i, label: String) -> void:
	var fitted := WindowFit.fit_size(CONTENT, decorations, usable)
	var ratio := float(fitted.x) / float(fitted.y)
	var target := 16.0 / 9.0
	var fits := fitted.x + decorations.x <= usable.x and fitted.y + decorations.y <= usable.y
	var even := fitted.x % 2 == 0 and fitted.y % 2 == 0
	var not_bigger := fitted.x <= CONTENT.x and fitted.y <= CONTENT.y
	var widescreen := absf(ratio / target - 1.0) <= 0.02
	_expect(fitted == expected and fits and even and not_bigger and widescreen, "PT1-2 %s fits as %s (got %s)" % [label, expected, fitted])


func _test_fit_unchanged() -> void:
	_expect(WindowFit.fit_size(CONTENT, Vector2i(0, 31), Vector2i(2560, 1400)) == CONTENT, "PT1-2 a big screen keeps 1920x1080")
	_expect(WindowFit.fit_size(Vector2i(1280, 720), Vector2i(0, 31), Vector2i(1920, 1040)) == Vector2i(1280, 720), "PT1-2 a 1280x720 window on a 1080p screen stays 1280x720")
	_expect(WindowFit.fit_size(CONTENT, Vector2i(0, 31), Vector2i(1920, 1111)) == CONTENT, "PT1-2 exactly enough room leaves the window alone")


func _test_fit_zero() -> void:
	var zero_content := WindowFit.fit_size(Vector2i(0, 1080), Vector2i(0, 31), Vector2i(1920, 1040))
	var zero_room := WindowFit.fit_size(CONTENT, Vector2i(0, 31), Vector2i(0, 100))
	_expect(zero_content == Vector2i(0, 1080) and zero_room == CONTENT, "PT1-2 a zero size does not crash")


func _test_headless_window() -> void:
	var mode_before := root.mode
	_expect(not WindowFit.apply_to(root), "PT1-2 apply_to does nothing headless")
	_expect(not WindowFit.apply_to(null), "PT1-2 apply_to does nothing for a missing window")
	WindowFit.toggle_fullscreen(root)
	_expect(root.mode == mode_before, "PT1-2 toggle_fullscreen leaves the headless window mode unchanged")


func _test_f11() -> void:
	var mode_before := root.mode
	var press := InputEventKey.new()
	press.physical_keycode = KEY_F11
	press.keycode = KEY_F11
	press.pressed = true
	root.push_input(press)
	var release := InputEventKey.new()
	release.physical_keycode = KEY_F11
	release.keycode = KEY_F11
	release.pressed = false
	root.push_input(release)
	await process_frame
	_expect(root.mode == mode_before and not paused, "PT1-2 F11 changes nothing headless and does not pause")


func _test_shadow() -> void:
	var shadow := _hud.get_node("Crosshair/CrosshairShadow") as Control
	var rects: Array[ColorRect] = []
	for child in shadow.get_children():
		if child is ColorRect:
			rects.append(child as ColorRect)
	_expect(rects.size() == 2, "PT1-2 there are exactly two shadow bars")
	var wide := false
	var tall := false
	var dark := true
	var ignored := shadow.mouse_filter == Control.MOUSE_FILTER_IGNORE
	var box := Rect2()
	var first := true
	for rect in rects:
		if is_equal_approx(rect.size.x, 20.0) and is_equal_approx(rect.size.y, 4.0):
			wide = true
		if is_equal_approx(rect.size.x, 4.0) and is_equal_approx(rect.size.y, 20.0):
			tall = true
		if rect.color.a < 0.4 or rect.color.a > 0.7 or rect.color.r > 0.05 or rect.color.g > 0.05 or rect.color.b > 0.05:
			dark = false
		if rect.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			ignored = false
		var global := rect.get_global_rect()
		if first:
			box = global
			first = false
		else:
			box = box.merge(global)
	var view := _hud.get_viewport().get_visible_rect()
	var center := box.position + box.size * 0.5
	_expect(wide and tall, "PT1-2 the shadow bars are 20x4 and 4x20")
	_expect(dark, "PT1-2 the shadow is a thin dark edge")
	_expect(ignored, "PT1-2 the shadow ignores the mouse")
	_expect(center.distance_to(view.get_center()) <= 0.5, "PT1-2 the shadow is centered within 0.5 px (%.2f)" % center.distance_to(view.get_center()))
	var plus := _hud.get_node("Crosshair").get_child(1)
	_expect(shadow.get_index() < plus.get_index(), "PT1-2 the shadow is drawn behind the plus")


func _test_plus() -> void:
	var bars: Array[ColorRect] = []
	_find_plus(_hud, bars)
	_expect(bars.size() == 2, "PT1-2 the plus is still exactly two bars")
	var color_ok := true
	var horizontal: ColorRect
	var vertical: ColorRect
	for rect in bars:
		if not rect.color.is_equal_approx(PLUS_COLOR):
			color_ok = false
		if is_equal_approx(rect.size.x, 18.0):
			horizontal = rect
		else:
			vertical = rect
	_expect(color_ok, "PT1-2 the plus keeps its color")
	var center := Vector2(vertical.get_global_rect().get_center().x, horizontal.get_global_rect().get_center().y)
	var view := _hud.get_viewport().get_visible_rect()
	_expect(center.distance_to(view.get_center()) <= 0.5, "PT1-2 the plus stays on the visible-rect center (%.2f)" % center.distance_to(view.get_center()))


func _find_plus(node: Node, bars: Array[ColorRect]) -> void:
	if node is ColorRect:
		var rect := node as ColorRect
		var wide := is_equal_approx(rect.size.x, 18.0) and is_equal_approx(rect.size.y, 2.0)
		var tall := is_equal_approx(rect.size.x, 2.0) and is_equal_approx(rect.size.y, 18.0)
		if wide or tall:
			bars.append(rect)
	for child in node.get_children():
		_find_plus(child, bars)


func _test_project() -> void:
	var width := int(ProjectSettings.get_setting("display/window/size/viewport_width"))
	var height := int(ProjectSettings.get_setting("display/window/size/viewport_height"))
	var mode := str(ProjectSettings.get_setting("display/window/stretch/mode"))
	var aspect := str(ProjectSettings.get_setting("display/window/stretch/aspect"))
	_expect(width == 1920 and height == 1080 and mode == "canvas_items" and aspect == "keep", "PT1-2 the base size and stretch settings are unchanged")


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
