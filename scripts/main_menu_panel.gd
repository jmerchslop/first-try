class_name MainMenuPanel
extends Control

## Title menu over the live map. One click on PLAY RUN opens the spawn map.

signal play_requested
signal settings_requested
signal kit_tree_requested
signal warm_up_requested
signal map_change_requested(map_id: String)

const SHADE_WIDTH := 0.42
const ORBIT_DISTANCE_M := 42.0
const ORBIT_HEIGHT_M := 26.0
const ORBIT_LOOK_UP_M := 4.0
const ORBIT_DEG_PER_SEC := 2.0
const BUTTON_SIZE := Vector2(420, 56)

static var force_main_menu_for_tests := false
static var force_settings_path := ""

var quit_called := false

var _player: PlayerController
var _view := "title"
var _open := false
var _title_column: Control
var _characters_view: Control
var _subtitle: Label
var _play: Button
var _map: Button
var _characters: Button
var _kit: Button
var _warm_up: Button
var _settings: Button
var _quit: Button
var _back: Button
var _cards := {}
var _menu_cam: Camera3D
var _remembered_cam: Camera3D
var _orbit_deg := 0.0


func setup(player: PlayerController) -> void:
	_player = player
	name = "MainMenu"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func wants_startup() -> bool:
	if force_main_menu_for_tests:
		return true
	if _player == null:
		return false
	var parent := _player.get_parent()
	var tree := _player.get_tree()
	return parent != null and tree != null and parent == tree.current_scene


func settings_path() -> String:
	if force_settings_path != "":
		return force_settings_path
	return CharacterRoster.LIVE_PATH


func is_open() -> bool:
	return _open


func current_view() -> String:
	return _view


func open_menu() -> bool:
	if _open or _player == null:
		return false
	if _player.is_frozen():
		return false
	var clip := _player.get_clip()
	if clip.state == ClipState.State.AIRBORNE and not clip.round_over:
		return false
	_player.set_ads_held(false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_start_backdrop()
	_open = true
	visible = true
	show_title()
	return true


func close_menu() -> void:
	_open = false
	visible = false
	_end_backdrop()


func show_title() -> void:
	_view = "title"
	if _title_column != null:
		_title_column.visible = true
	if _characters_view != null:
		_characters_view.visible = false
	_refresh_subtitle()
	_refresh_map_button()
	if _kit != null and _player != null:
		_kit.visible = _player.progression_enabled()
	if _play != null:
		_play.grab_focus()


func show_characters() -> void:
	_view = "characters"
	if _title_column != null:
		_title_column.visible = false
	if _characters_view != null:
		_characters_view.visible = true
	refresh_cards()


func refresh_cards() -> void:
	for id in _cards.keys():
		_fill_card(str(id))


func select_character(id: String) -> void:
	if _player == null or not CharacterRoster.is_ready(id):
		return
	var resolved := _player.apply_character(id)
	CharacterRoster.save_selected(resolved, settings_path())
	_refresh_subtitle()
	refresh_cards()


func play_button() -> Button:
	return _play


func map_button() -> Button:
	return _map


## The map this menu sits on ("" on a scene that is not a picker map, like the test arena).
func current_map_id() -> String:
	if _player == null or _player.get_parent() == null:
		return ""
	return MapCatalog.id_for_scene(_player.get_parent().scene_file_path)


func map_text() -> String:
	return _map.text if _map != null else ""


## MAP button: ask the HUD to load the next map in picker order.
func cycle_map() -> void:
	var current := current_map_id()
	if current == "":
		return
	map_change_requested.emit(MapCatalog.next_id(current))


func characters_button() -> Button:
	return _characters


func kit_button() -> Button:
	return _kit


func warm_up_button() -> Button:
	return _warm_up


func settings_button() -> Button:
	return _settings


func quit_button() -> Button:
	return _quit


func back_button() -> Button:
	return _back


func subtitle_text() -> String:
	return _subtitle.text if _subtitle != null else ""


func card_status_text(id: String) -> String:
	var card: Dictionary = _cards.get(id, {})
	var label := card.get("status") as Label
	return label.text if label != null else ""


func card_select_button(id: String) -> Button:
	var card: Dictionary = _cards.get(id, {})
	return card.get("button") as Button


func menu_camera() -> Camera3D:
	return _menu_cam


func _process(delta: float) -> void:
	if not _open or _menu_cam == null or _player == null:
		return
	_orbit_deg = wrapf(_orbit_deg + ORBIT_DEG_PER_SEC * delta, 0.0, 360.0)
	_place_menu_cam()


func _input(event: InputEvent) -> void:
	if not visible or not _open:
		return
	if not _is_back_request(event):
		return
	get_viewport().set_input_as_handled()
	# Esc on the title leaves the menu up. It only leaves Character Select.
	if _view == "characters":
		show_title()


func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.07, 0.62)
	shade.anchor_left = 0.0
	shade.anchor_top = 0.0
	shade.anchor_right = SHADE_WIDTH
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	_title_column = VBoxContainer.new()
	_title_column.position = Vector2(96, 120)
	_title_column.add_theme_constant_override("separation", 14)
	_title_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_column)
	var title := _label(96, Color(0.96, 0.97, 0.99))
	title.text = "FIRST TRY"
	_title_column.add_child(title)
	_subtitle = _label(26, Color("#FDE68A"))
	_title_column.add_child(_subtitle)
	_play = _menu_button("PLAY RUN")
	_play.pressed.connect(func() -> void: play_requested.emit())
	_map = _menu_button("MAP")
	_map.name = "MapButton"
	_map.pressed.connect(cycle_map)
	_characters = _menu_button("CHARACTERS")
	_characters.pressed.connect(show_characters)
	_kit = _menu_button("KIT & TREE")
	_kit.visible = false
	_kit.pressed.connect(func() -> void: kit_tree_requested.emit())
	_warm_up = _menu_button("WARM UP")
	_warm_up.tooltip_text = "30-second aim drills with your real sens, FOV and rifle."
	_warm_up.pressed.connect(func() -> void: warm_up_requested.emit())
	_settings = _menu_button("SETTINGS")
	_settings.pressed.connect(func() -> void: settings_requested.emit())
	_quit = _menu_button("QUIT")
	_quit.pressed.connect(_on_quit)
	_title_column.add_child(_play)
	_title_column.add_child(_map)
	_title_column.add_child(_characters)
	_title_column.add_child(_kit)
	_title_column.add_child(_warm_up)
	_title_column.add_child(_settings)
	_title_column.add_child(_quit)
	_build_characters()
	_refresh_subtitle()
	_refresh_map_button()


func _build_characters() -> void:
	_characters_view = VBoxContainer.new()
	_characters_view.position = Vector2(96, 80)
	_characters_view.add_theme_constant_override("separation", 16)
	_characters_view.visible = false
	_characters_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_characters_view)
	var heading := _label(48, Color(0.96, 0.97, 0.99))
	heading.text = "CHARACTERS"
	_characters_view.add_child(heading)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_characters_view.add_child(row)
	for entry in CharacterRoster.all():
		row.add_child(_make_card(entry))
	_back = _menu_button("BACK")
	_back.pressed.connect(show_title)
	_characters_view.add_child(_back)


func _make_card(entry: Dictionary) -> Control:
	var id := str(entry["id"])
	var accent: Color = entry["accent_color"]
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 300)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.14, 0.96)
	style.border_color = accent
	style.border_width_left = 8
	style.content_margin_left = 22
	style.content_margin_right = 18
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var name_label := _label(40, accent)
	name_label.text = str(entry["display_name"])
	column.add_child(name_label)
	var tagline := _label(20, Color("#CBD5E1"))
	tagline.text = str(entry["tagline"])
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(tagline)
	var status := _label(18, Color(0.96, 0.97, 0.99))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	var note := _label(16, Color("#94A3B8"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(220, 48)
	button.add_theme_font_size_override("font_size", 22)
	var captured := id
	button.pressed.connect(func() -> void: select_character(captured))
	column.add_child(button)
	_cards[id] = {"status": status, "note": note, "button": button}
	_fill_card(id)
	return panel


func _fill_card(id: String) -> void:
	var card: Dictionary = _cards.get(id, {})
	var status := card.get("status") as Label
	var note := card.get("note") as Label
	var button := card.get("button") as Button
	if status == null or button == null:
		return
	var current := _player.character_id if _player != null else CharacterRoster.DEFAULT_ID
	if not CharacterRoster.is_ready(id):
		status.text = CharacterRoster.COMING_SOON_TEXT
		var body_name := CharacterRoster.body_path(id).get_file()
		var arms_name := CharacterRoster.arms_path(id).get_file()
		if note != null:
			note.text = "Needs:\n%s\n%s" % [body_name, arms_name]
			note.visible = true
		button.text = "LOCKED"
		button.disabled = true
		return
	if note != null:
		note.text = ""
		note.visible = false
	if id == current:
		status.text = "SELECTED"
		button.text = "SELECTED"
		button.disabled = true
		return
	status.text = "READY"
	button.text = "SELECT"
	button.disabled = false


func _refresh_subtitle() -> void:
	if _subtitle == null:
		return
	var id := _player.character_id if _player != null else CharacterRoster.DEFAULT_ID
	_subtitle.text = "CHARACTER: %s" % str(CharacterRoster.get_character(id)["display_name"])


func _refresh_map_button() -> void:
	if _map == null:
		return
	var current := current_map_id()
	_map.visible = current != ""
	if current == "":
		return
	var next := MapCatalog.next_id(current)
	_map.text = "MAP: %s   >" % MapCatalog.display_name(current)
	_map.tooltip_text = "Click to switch to %s." % MapCatalog.display_name(next)


func _on_quit() -> void:
	if force_main_menu_for_tests:
		quit_called = true
		return
	get_tree().quit()


func _start_backdrop() -> void:
	_ensure_menu_cam()
	if _menu_cam == null:
		return
	var viewport := get_viewport()
	_remembered_cam = viewport.get_camera_3d() if viewport != null else null
	_place_menu_cam()
	_menu_cam.make_current()


func _end_backdrop() -> void:
	if _menu_cam != null and is_instance_valid(_menu_cam):
		_menu_cam.current = false
	if _remembered_cam != null and is_instance_valid(_remembered_cam):
		_remembered_cam.make_current()
	elif _player != null:
		var eye := _player.get_node_or_null("CameraPivot/Camera3D") as Camera3D
		if eye != null:
			eye.make_current()
	_remembered_cam = null


func _ensure_menu_cam() -> void:
	if _menu_cam != null and is_instance_valid(_menu_cam):
		return
	if _player == null:
		return
	var parent := _player.get_parent()
	if parent == null:
		return
	_menu_cam = Camera3D.new()
	_menu_cam.name = "MenuCam"
	_menu_cam.fov = 60.0
	_menu_cam.current = false
	parent.add_child(_menu_cam)


func _place_menu_cam() -> void:
	if _menu_cam == null or _player == null:
		return
	var center := _map_center()
	var yaw := deg_to_rad(_orbit_deg)
	_menu_cam.global_position = center + Vector3(sin(yaw) * ORBIT_DISTANCE_M, ORBIT_HEIGHT_M, cos(yaw) * ORBIT_DISTANCE_M)
	_menu_cam.look_at(center + Vector3(0.0, ORBIT_LOOK_UP_M, 0.0), Vector3.UP)


func _map_center() -> Vector3:
	var markers := _player.spawn_markers()
	if markers.is_empty():
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for marker in markers:
		sum += marker.global_position
	var average := sum / float(markers.size())
	average.y = 0.0
	return average


func _is_back_request(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		return true
	return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE


func _menu_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override("font_size", 28)
	return button


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
