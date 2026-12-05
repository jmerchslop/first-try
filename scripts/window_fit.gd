class_name WindowFit
extends Object

## Shrink a windowed game so the title bar and the bottom edge stay on the screen. Never grows the window.


static func fit_size(content: Vector2i, decorations: Vector2i, usable: Vector2i) -> Vector2i:
	if content.x <= 0 or content.y <= 0:
		return content
	var room := usable - decorations
	if room.x <= 0 or room.y <= 0:
		return content
	var scale := minf(1.0, float(room.x) / float(content.x))
	scale = minf(scale, float(room.y) / float(content.y))
	if scale >= 1.0:
		return content
	return Vector2i(_even_down(floori(float(content.x) * scale)), _even_down(floori(float(content.y) * scale)))


static func apply_to(window: Window) -> bool:
	if window == null:
		return false
	if DisplayServer.get_name() == "headless":
		return false
	if Engine.is_embedded_in_editor():
		return false
	if window.mode != Window.MODE_WINDOWED:
		return false
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen).size
	var decorations := window.get_size_with_decorations() - window.size
	var fitted := fit_size(window.size, decorations, usable)
	if fitted == window.size:
		return false
	window.size = fitted
	window.move_to_center()
	return true


static func toggle_fullscreen(window: Window) -> void:
	if window == null or DisplayServer.get_name() == "headless":
		return
	if window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		window.mode = Window.MODE_WINDOWED
		apply_to(window)
	else:
		window.mode = Window.MODE_FULLSCREEN


static func _even_down(value: int) -> int:
	if value % 2 == 0:
		return value
	return value - 1
