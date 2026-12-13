class_name SpawnPicker
extends Control

## Top-down spawn picker. It reads DropPoints and MinimapBounds from whatever map is loaded.

signal kit_tree_requested

static var force_active_for_tests := false

const MAP_HEIGHT_PX := 720
const MAP_MAX_WIDTH_PX := 1040
const CAMERA_HEIGHT_M := 150.0
const MARKER_PX := 56
const ROW_COLOR := Color(0.85, 0.88, 0.92)
const ROW_HOT := Color("#FDE68A")

var _player: PlayerController
var _active := false
var _open := false
var _built := false
var _highlight := 1
var _last_chosen := 0
var _map_size := Vector2(MAP_HEIGHT_PX, MAP_HEIGHT_PX)
var _centers: Array[Vector2] = []

var _dim: ColorRect
var _viewport: SubViewport
var _camera: Camera3D
var _map: TextureRect
var _markers: Array[Button] = []
var _rows: Array[Label] = []
var _kit_button: Button
var startup_gate: Callable


func setup(player: PlayerController) -> void:
	_player = player
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	call_deferred("_activate")


func is_active() -> bool:
	return _active


func is_open() -> bool:
	return _open


func highlighted() -> int:
	return _highlight


func last_chosen() -> int:
	return _last_chosen


func marker_screen_position(index: int) -> Vector2:
	if index < 1 or index > _centers.size():
		return Vector2.ZERO
	return _centers[index - 1]


func open_picker() -> bool:
	if not _active or _open or _player == null:
		return false
	if _player.is_frozen():
		return false
	var clip := _player.get_clip()
	if clip.state == ClipState.State.AIRBORNE and not clip.round_over:
		return false
	if not _built:
		_build_ui()
	_highlight = _last_chosen if _last_chosen > 0 else 1
	_player.set_ads_held(false)
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_place_markers()
	_apply_highlight()
	_sync_kit_button()
	visible = true
	_open = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return true


func choose(index: int) -> void:
	if not _open or _player == null:
		return
	if index < 1 or index > _player.spawn_markers().size():
		return
	_last_chosen = index
	_highlight = index
	_close_view()
	get_tree().paused = false
	_player.teleport_to_drop(index)
	_capture_mouse()


func close_picker() -> void:
	if not _open or _last_chosen <= 0:
		return
	_close_view()
	get_tree().paused = false
	_capture_mouse()


func _activate() -> void:
	if _player == null:
		return
	var parent := _player.get_parent()
	_active = force_active_for_tests or (parent != null and parent == get_tree().current_scene)
	if not _active:
		return
	# The main menu owns the first screen. It opens the map itself from PLAY RUN.
	if startup_gate.is_valid() and bool(startup_gate.call()):
		return
	open_picker()


func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		if _open:
			get_viewport().set_input_as_handled()
		return
	if not _open:
		if _is_open_request(event) and not get_tree().paused and open_picker():
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse:
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction:
		get_viewport().set_input_as_handled()
	if not event.is_pressed():
		return
	if _moves_previous(event):
		_shift(-1)
	elif _moves_next(event):
		_shift(1)
	elif _is_confirm(event):
		choose(_highlight)
	elif _is_reset(event) and _last_chosen > 0:
		choose(_last_chosen)
	elif _is_close_request(event):
		close_picker()
	elif _is_kit_request(event):
		kit_tree_requested.emit()


func _build_ui() -> void:
	_built = true
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.04, 0.07, 0.82)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	var title := Label.new()
	title.text = "PICK YOUR DROP"
	title.position = Vector2(80, 90)
	title.add_theme_font_size_override("font_size", 48)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	_kit_button = Button.new()
	_kit_button.name = "KitTreeButton"
	_kit_button.text = "KIT & TREE (B)"
	_kit_button.position = Vector2(560, 92)
	_kit_button.custom_minimum_size = Vector2(240, 48)
	_kit_button.focus_mode = Control.FOCUS_NONE
	_kit_button.add_theme_font_size_override("font_size", 22)
	_kit_button.pressed.connect(func() -> void: kit_tree_requested.emit())
	add_child(_kit_button)
	_sync_kit_button()
	var extent := _bounds_xz()
	var depth := maxf(extent.size.y, 1.0)
	var width_m := maxf(extent.size.x, 1.0)
	var map_w := clampi(roundi(float(MAP_HEIGHT_PX) * width_m / depth), 360, MAP_MAX_WIDTH_PX)
	_map_size = Vector2(map_w, MAP_HEIGHT_PX)
	_viewport = SubViewport.new()
	_viewport.name = "MapViewport"
	_viewport.own_world_3d = false
	_viewport.handle_input_locally = false
	_viewport.size = Vector2i(map_w, MAP_HEIGHT_PX)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.transparent_bg = false
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.name = "MapCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.size = depth
	_camera.near = 0.5
	_camera.far = 170.0
	_camera.position = Vector3(extent.position.x + extent.size.x * 0.5, CAMERA_HEIGHT_M, extent.position.y + extent.size.y * 0.5)
	_camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_viewport.add_child(_camera)
	_camera.current = true
	_map = TextureRect.new()
	_map.name = "MapImage"
	_map.texture = _viewport.get_texture()
	_map.position = Vector2(80, 180)
	_map.size = _map_size
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_map)
	var markers := _player.spawn_markers()
	for index in markers.size():
		var button := Button.new()
		button.text = str(index + 1)
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(MARKER_PX, MARKER_PX)
		button.size = Vector2(MARKER_PX, MARKER_PX)
		button.pivot_offset = Vector2(MARKER_PX, MARKER_PX) * 0.5
		var spawn_index := index + 1
		button.pressed.connect(func() -> void: choose(spawn_index))
		button.mouse_entered.connect(func() -> void: _set_highlight(spawn_index))
		_map.add_child(button)
		_markers.append(button)
		var row := Label.new()
		row.text = _player.spawn_title(spawn_index)
		row.position = Vector2(80.0 + _map_size.x + 40.0, 220.0 + float(index) * 70.0)
		row.add_theme_font_size_override("font_size", 28)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		_rows.append(row)
	_centers.resize(markers.size())


func _place_markers() -> void:
	if _camera == null or _player == null:
		return
	var markers := _player.spawn_markers()
	for index in markers.size():
		var center: Vector2 = _camera.unproject_position(markers[index].global_position)
		if index < _centers.size():
			_centers[index] = center
		if index < _markers.size():
			_markers[index].position = center - _markers[index].pivot_offset


func _apply_highlight() -> void:
	for index in _markers.size():
		var hot := index + 1 == _highlight
		_markers[index].scale = Vector2.ONE * (1.25 if hot else 1.0)
		if index < _rows.size():
			_rows[index].add_theme_color_override("font_color", ROW_HOT if hot else ROW_COLOR)


func _set_highlight(index: int) -> void:
	_highlight = index
	_apply_highlight()


func _shift(direction: int) -> void:
	var count := _player.spawn_markers().size()
	if count <= 0:
		return
	_highlight += direction
	if _highlight > count:
		_highlight = 1
	elif _highlight < 1:
		_highlight = count
	_apply_highlight()


func _bounds_xz() -> Rect2:
	var arena := _player.get_parent() if _player != null else null
	var node := arena.get_node_or_null("MinimapBounds") if arena != null else null
	if node != null and node.get_node_or_null("Min") != null and node.get_node_or_null("Max") != null:
		var min_point := (node.get_node("Min") as Node3D).position
		var max_point := (node.get_node("Max") as Node3D).position
		var min_x := minf(min_point.x, max_point.x)
		var max_x := maxf(min_point.x, max_point.x)
		var min_z := minf(min_point.z, max_point.z)
		var max_z := maxf(min_point.z, max_point.z)
		return Rect2(Vector2(min_x, min_z), Vector2(max_x - min_x, max_z - min_z))
	var min_x := 0.0
	var max_x := 0.0
	var min_z := 0.0
	var max_z := 0.0
	var first := true
	for marker in _player.spawn_markers():
		var point := marker.global_position
		if first:
			min_x = point.x
			max_x = point.x
			min_z = point.z
			max_z = point.z
			first = false
		else:
			min_x = minf(min_x, point.x)
			max_x = maxf(max_x, point.x)
			min_z = minf(min_z, point.z)
			max_z = maxf(max_z, point.z)
	return Rect2(Vector2(min_x - 20.0, min_z - 20.0), Vector2(max_x - min_x + 40.0, max_z - min_z + 40.0))


func _close_view() -> void:
	visible = false
	_open = false
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _capture_mouse() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _is_open_request(event: InputEvent) -> bool:
	return _key_pressed(event, KEY_TAB) or _button_pressed(event, JOY_BUTTON_BACK)


func _is_close_request(event: InputEvent) -> bool:
	return _key_pressed(event, KEY_TAB) or _button_pressed(event, JOY_BUTTON_BACK) or _button_pressed(event, JOY_BUTTON_B)


func _is_kit_request(event: InputEvent) -> bool:
	if _player == null or not _player.progression_enabled():
		return false
	return _key_pressed(event, KEY_B) or _button_pressed(event, JOY_BUTTON_Y)


func _sync_kit_button() -> void:
	if _kit_button == null:
		return
	_kit_button.visible = _player != null and _player.progression_enabled()


func _is_reset(event: InputEvent) -> bool:
	if event is InputEventAction:
		return (event as InputEventAction).action == "reset_drop" and event.is_pressed()
	return event.is_action_pressed("reset_drop")


func _is_confirm(event: InputEvent) -> bool:
	return _key_pressed(event, KEY_ENTER) or _key_pressed(event, KEY_KP_ENTER) or _button_pressed(event, JOY_BUTTON_A)


func _moves_previous(event: InputEvent) -> bool:
	return _key_pressed(event, KEY_W) or _key_pressed(event, KEY_A) or _key_pressed(event, KEY_UP) or _key_pressed(event, KEY_LEFT) or _button_pressed(event, JOY_BUTTON_DPAD_UP) or _button_pressed(event, JOY_BUTTON_DPAD_LEFT)


func _moves_next(event: InputEvent) -> bool:
	return _key_pressed(event, KEY_S) or _key_pressed(event, KEY_D) or _key_pressed(event, KEY_DOWN) or _key_pressed(event, KEY_RIGHT) or _button_pressed(event, JOY_BUTTON_DPAD_DOWN) or _button_pressed(event, JOY_BUTTON_DPAD_RIGHT)


func _key_pressed(event: InputEvent, keycode: Key) -> bool:
	if not event.is_pressed() or not event is InputEventKey:
		return false
	return (event as InputEventKey).physical_keycode == keycode


func _button_pressed(event: InputEvent, button: JoyButton) -> bool:
	if not event.is_pressed() or not event is InputEventJoypadButton:
		return false
	return (event as InputEventJoypadButton).button_index == button
