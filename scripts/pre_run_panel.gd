class_name PreRunPanel
extends Control

## PRE-RUN TRICK KIT. Pick the four slots, then drop into the spawn map.

signal drop_in_requested
signal back_requested
signal change_character_requested

const PANEL_WIDTH := 1240.0
const TRICK_LIST_HEIGHT := 360.0
const GREY := Color("#94A3B8")
const GOLD := Color("#FDE68A")
const ONE_HAND_COLOR := Color("#5EEAD4")
const TWO_HAND_COLOR := Color("#FB923C")

var _player: PlayerController
var _built := false
var _selected := 0
var _status := ""
var _character: Label
var _status_label: Label
var _drop_in: Button
var _back: Button
var _change: Button
var _clear: Button
var _slot_buttons: Array[Button] = []
var _trick_buttons := {}


func setup(player: PlayerController) -> void:
	_player = player
	name = "PreRun"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open_panel() -> void:
	_ensure_built()
	_selected = 0
	_status = ""
	_refresh()
	visible = true
	move_to_front()
	if _drop_in != null:
		_drop_in.grab_focus()


func close_panel() -> void:
	visible = false


func is_open() -> bool:
	return visible


func selected_slot() -> int:
	return _selected


func select_slot(index: int) -> void:
	if index < 0 or index >= CreatorProfile.SLOT_COUNT:
		return
	_selected = index
	_status = "SLOT %d SELECTED - PICK A TRICK" % (index + 1)
	_refresh()


func assign_trick(id: String) -> void:
	var profile := _profile()
	if profile == null or _player == null:
		return
	if not profile.set_kit_slot(_selected, id):
		return
	_player.save_profile()
	_status = "SLOT %d   %s" % [_selected + 1, TrickCatalog.title(id)]
	_refresh()


func clear_selected_slot() -> void:
	var profile := _profile()
	if profile == null or _player == null:
		return
	if not profile.set_kit_slot(_selected, ""):
		return
	_player.save_profile()
	_status = "SLOT %d   EMPTY" % (_selected + 1)
	_refresh()


func drop_in() -> void:
	if not visible:
		return
	close_panel()
	drop_in_requested.emit()


func go_back() -> void:
	if not visible:
		return
	close_panel()
	back_requested.emit()


func change_character() -> void:
	if not visible:
		return
	close_panel()
	change_character_requested.emit()


func drop_in_button() -> Button:
	return _drop_in


func back_button() -> Button:
	return _back


func change_character_button() -> Button:
	return _change


func clear_button() -> Button:
	return _clear


func slot_button(index: int) -> Button:
	if index < 0 or index >= _slot_buttons.size():
		return null
	return _slot_buttons[index]


func trick_button(id: String) -> Button:
	return _trick_buttons.get(id) as Button


func character_text() -> String:
	return _character.text if _character != null else ""


func status_text() -> String:
	return _status_label.text if _status_label != null else ""


static func slot_text(index: int, id: String) -> String:
	var number := index + 1
	if id == "" or not TrickCatalog.has(id):
		return "SLOT %d  [%d]   EMPTY" % [number, number]
	return "SLOT %d  [%d]   %s   %s   %s   %s LIKES" % [
		number,
		number,
		TrickCatalog.title(id),
		TrickCatalog.hand_badge(id),
		TrickCatalog.duration_text(id),
		LikeQuotaRun.format_likes(TrickCatalog.likes(id)),
	]


static func trick_text(id: String) -> String:
	return "%s\n%s   %s   %s LIKES" % [
		TrickCatalog.title(id),
		TrickCatalog.hand_badge(id),
		TrickCatalog.duration_text(id),
		LikeQuotaRun.format_likes(TrickCatalog.likes(id)),
	]


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# Clicks belong to the buttons. Keys and the pad must not reach the game.
	if event is InputEventMouse:
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction:
		get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if _is_drop(event):
		drop_in()
	elif _is_back(event):
		go_back()
	elif event is InputEventKey:
		var code := (event as InputEventKey).physical_keycode
		if code >= KEY_1 and code <= KEY_4:
			select_slot(code - KEY_1)


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.07, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.14, 0.96)
	style.set_corner_radius_all(12)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	column.add_child(_build_header())
	var always := _label(16, GREY)
	always.text = "ALWAYS ON (no slot needed): Spins, Switchback, Y-Y, Gadget Swap, Knife Throw, Inspect, Ladder Stall / Lurch, Pause"
	always.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(always)
	var rules := _label(16, Color("#CBD5E1"))
	rules.text = "1H · CAN SHOOT: sniper stays up, fire mid-trick.   2H · STOWS GUN: no shot or scope until it ends, bigger Likes."
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(rules)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	body.add_child(_build_slots())
	body.add_child(_build_tricks())
	_status_label = _label(20, Color("#CBD5E1"))
	column.add_child(_status_label)
	var hint := _label(16, GREY)
	hint.text = "CLICK A SLOT (OR PRESS 1-4), THEN CLICK A TRICK.   ENTER / SPACE: DROP IN   ESC: BACK"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	column.add_child(actions)
	_back = _button("BACK")
	_back.pressed.connect(go_back)
	_drop_in = _button("DROP IN")
	_drop_in.focus_mode = Control.FOCUS_ALL
	_drop_in.custom_minimum_size = Vector2(280, 56)
	_drop_in.add_theme_font_size_override("font_size", 22)
	_drop_in.add_theme_color_override("font_color", GOLD)
	_drop_in.add_theme_color_override("font_hover_color", GOLD)
	_drop_in.add_theme_color_override("font_pressed_color", GOLD)
	_drop_in.pressed.connect(drop_in)
	actions.add_child(_back)
	actions.add_child(_drop_in)


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var title := _label(36, Color(0.96, 0.97, 0.99))
	title.text = "PRE-RUN TRICK KIT"
	row.add_child(title)
	_character = _label(26, GOLD)
	_character.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_character)
	_change = _button("CHANGE CHARACTER")
	_change.pressed.connect(change_character)
	row.add_child(_change)
	return row


func _build_slots() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := _label(22, Color(0.96, 0.97, 0.99))
	heading.text = "YOUR SLOTS (keys 1-4 in the air)"
	column.add_child(heading)
	for index in CreatorProfile.SLOT_COUNT:
		var button := _button("SLOT")
		button.custom_minimum_size = Vector2(520, 44)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var captured := index
		button.pressed.connect(func() -> void: select_slot(captured))
		_slot_buttons.append(button)
		column.add_child(button)
	_clear = _button("CLEAR SLOT")
	_clear.pressed.connect(clear_selected_slot)
	column.add_child(_clear)
	return column


func _build_tricks() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size = Vector2(420, 0)
	var heading := _label(22, Color(0.96, 0.97, 0.99))
	heading.text = "TRICKS"
	column.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.name = "TrickScroll"
	scroll.custom_minimum_size = Vector2(420, TRICK_LIST_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for id in TrickCatalog.ids():
		var button := _button("TRICK")
		button.name = id
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(400, 64)
		var captured := id
		button.pressed.connect(func() -> void: assign_trick(captured))
		_trick_buttons[id] = button
		list.add_child(button)
	return column


func _refresh() -> void:
	if not _built:
		return
	var profile := _profile()
	if _character != null and _player != null:
		var entry := CharacterRoster.get_character(_player.character_id)
		_character.text = "CHARACTER: %s" % str(entry["display_name"])
	for index in _slot_buttons.size():
		var trick_id := "" if profile == null else profile.kit_slot(index)
		var prefix := "> " if index == _selected else "   "
		_slot_buttons[index].text = prefix + slot_text(index, trick_id)
	for id in TrickCatalog.ids():
		var button := trick_button(id)
		if button == null:
			continue
		var text := trick_text(id)
		var equipped := _equipped_slot(id)
		if equipped >= 0:
			text += "   IN SLOT %d" % (equipped + 1)
		button.text = text
		var color := ONE_HAND_COLOR if TrickCatalog.is_one_hand(id) else TWO_HAND_COLOR
		button.add_theme_color_override("font_color", color)
		button.add_theme_color_override("font_hover_color", color)
		button.add_theme_color_override("font_pressed_color", color)
	if _status_label != null:
		_status_label.text = _status


func _equipped_slot(id: String) -> int:
	var profile := _profile()
	if profile == null or id == "":
		return -1
	for index in CreatorProfile.SLOT_COUNT:
		if profile.kit_slot(index) == id:
			return index
	return -1


func _profile() -> CreatorProfile:
	if _player == null:
		return null
	return _player.creator_profile()


func _is_drop(event: InputEvent) -> bool:
	if event is InputEventKey:
		var code := (event as InputEventKey).physical_keycode
		return code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE
	if event is InputEventJoypadButton:
		var button := (event as InputEventJoypadButton).button_index
		return button == JOY_BUTTON_A or button == JOY_BUTTON_START
	return false


func _is_back(event: InputEvent) -> bool:
	if event is InputEventKey:
		return (event as InputEventKey).physical_keycode == KEY_ESCAPE
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	return false


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(220, 40)
	return button


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
