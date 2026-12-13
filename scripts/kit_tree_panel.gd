class_name KitTreePanel
extends Control

## KIT & TREE. Spend banked Likes, unlock tier 1, and set the four trick slots.

signal closed

const PANEL_WIDTH := 1180.0
const GREY := Color("#94A3B8")

var _player: PlayerController
var _built := false
var _status := ""
var _bank_label: Label
var _points_label: Label
var _status_label: Label
var _buy: Button
var _reset: Button
var _node_buttons := {}
var _slot_buttons: Array[Button] = []


func setup(player: PlayerController) -> void:
	_player = player
	name = "KitTree"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func is_open() -> bool:
	return visible


func open_panel() -> void:
	_ensure_built()
	_status = ""
	_refresh()
	visible = true
	move_to_front()


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func bank_text() -> String:
	return _bank_label.text if _bank_label != null else ""


func points_text() -> String:
	return _points_label.text if _points_label != null else ""


func status_text() -> String:
	return _status_label.text if _status_label != null else ""


func buy_button() -> Button:
	return _buy


func reset_button() -> Button:
	return _reset


func node_button(id: String) -> Button:
	return _node_buttons.get(id) as Button


func slot_button(index: int) -> Button:
	if index < 0 or index >= _slot_buttons.size():
		return null
	return _slot_buttons[index]


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# Clicks belong to the buttons. Keys and pad buttons must not reach the game underneath.
	if event is InputEventMouse:
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction:
		get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if _is_close(event):
		close_panel()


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
	var title := _label(36, Color(0.96, 0.97, 0.99))
	title.text = "KIT & TREE"
	column.add_child(title)
	_bank_label = _label(26, Color("#FDE68A"))
	column.add_child(_bank_label)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	body.add_child(_build_tree())
	body.add_child(_build_kit())
	_status_label = _label(20, Color("#CBD5E1"))
	column.add_child(_status_label)
	var close := _button("CLOSE (B)")
	close.pressed.connect(close_panel)
	column.add_child(close)


func _build_tree() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := _label(22, Color(0.96, 0.97, 0.99))
	heading.text = "TREE"
	column.add_child(heading)
	_points_label = _label(20, Color(0.96, 0.97, 0.99))
	column.add_child(_points_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	column.add_child(actions)
	_buy = _button("BUY POINT")
	_buy.pressed.connect(_on_buy)
	_reset = _button("RESET TREE")
	_reset.pressed.connect(_on_reset)
	actions.add_child(_buy)
	actions.add_child(_reset)
	var branches := HBoxContainer.new()
	branches.add_theme_constant_override("separation", 16)
	column.add_child(branches)
	for index in CreatorProfile.BRANCHES.size():
		branches.add_child(_build_branch(CreatorProfile.BRANCHES[index], CreatorProfile.BRANCH_TITLES[index]))
	return column


func _build_branch(branch_id: String, title_text: String) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.custom_minimum_size = Vector2(250, 0)
	var title := _label(18, Color("#FDE68A"))
	title.text = title_text
	column.add_child(title)
	var node_id := ""
	for id in CreatorProfile.NODES.keys():
		if str(CreatorProfile.NODES[id]["branch"]) == branch_id:
			node_id = str(id)
			break
	var button := _button("...")
	button.name = node_id
	var captured := node_id
	button.pressed.connect(func() -> void: _on_unlock(captured))
	_node_buttons[node_id] = button
	column.add_child(button)
	var info := _label(16, Color("#CBD5E1"))
	info.text = str(CreatorProfile.NODES[node_id]["info"])
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(info)
	var previews: Array = CreatorProfile.PREVIEWS[branch_id]
	for line in previews:
		var preview := _label(15, GREY)
		preview.text = "LOCKED  %s" % str(line)
		preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(preview)
	return column


func _build_kit() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size = Vector2(420, 0)
	var heading := _label(22, Color(0.96, 0.97, 0.99))
	heading.text = "KIT"
	column.add_child(heading)
	var always := _label(16, GREY)
	always.text = "ALWAYS ON: Spins, Y-Y, Gadget Swap, Inspect, Ladder Stall / Lurch, Pause"
	always.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(always)
	var slots := _label(18, Color(0.96, 0.97, 0.99))
	slots.text = "TRICK SLOTS (click to change)"
	column.add_child(slots)
	var pads: Array[String] = ["UP", "DOWN", "LEFT", "RIGHT"]
	for index in CreatorProfile.SLOT_COUNT:
		var button := _button("SLOT")
		var captured := index
		button.pressed.connect(func() -> void: _on_slot(captured))
		_slot_buttons.append(button)
		column.add_child(button)
		var hint := _label(14, GREY)
		hint.text = "key %d or D-PAD %s, in the air" % [index + 1, pads[index]]
		column.add_child(hint)
	return column


func _on_buy() -> void:
	var profile := _profile()
	if profile == null:
		return
	var cost := profile.next_point_cost()
	if cost < 0:
		_status = "SKILL POINT CAP REACHED (MAX %d)" % CreatorProfile.POINT_CAP
	elif not profile.can_buy_skill_point():
		_status = "NEED %s BANKED LIKES" % LikeQuotaRun.format_likes(cost)
	elif profile.buy_skill_point():
		_status = "BOUGHT A SKILL POINT FOR %s LIKES" % LikeQuotaRun.format_likes(cost)
		_player.save_profile()
	_refresh()


func _on_unlock(id: String) -> void:
	var profile := _profile()
	if profile == null or not CreatorProfile.NODES.has(id):
		return
	if profile.is_unlocked(id):
		_refresh()
		return
	if not profile.can_unlock_node(id):
		_status = "NO FREE SKILL POINT - BUY ONE FIRST"
	elif profile.unlock_node(id):
		_status = "%s UNLOCKED" % str(CreatorProfile.NODES[id]["title"]).to_upper()
		_player.save_profile()
	_refresh()


func _on_reset() -> void:
	var profile := _profile()
	if profile == null:
		return
	if profile.spent_points() <= 0:
		_status = "NOTHING TO RESET"
	elif not profile.can_reset_tree():
		_status = "NEED %s BANKED LIKES" % LikeQuotaRun.format_likes(profile.reset_tree_cost())
	else:
		var fee := profile.reset_tree_cost()
		if profile.reset_tree():
			_status = "TREE RESET FOR %s LIKES - POINTS REFUNDED" % LikeQuotaRun.format_likes(fee)
			_player.save_profile()
	_refresh()


func _on_slot(index: int) -> void:
	var profile := _profile()
	if profile == null:
		return
	if profile.cycle_kit_slot(index):
		_status = "SLOT %d   %s" % [index + 1, CreatorProfile.trick_title(profile.kit_slot(index))]
		_player.save_profile()
	_refresh()


func _refresh() -> void:
	var profile := _profile()
	if profile == null or not _built:
		return
	_bank_label.text = "BANKED LIKES %s" % LikeQuotaRun.format_likes(profile.banked_likes)
	_points_label.text = "SKILL POINTS: %d FREE / %d BOUGHT (MAX %d)" % [profile.available_skill_points(), profile.skill_points_bought, CreatorProfile.POINT_CAP]
	var cost := profile.next_point_cost()
	if cost < 0:
		_buy.text = "BUY POINT (MAXED)"
	else:
		_buy.text = "BUY POINT (%s)" % LikeQuotaRun.format_likes(cost)
	_buy.disabled = not profile.can_buy_skill_point()
	_reset.text = "RESET TREE (%s)" % LikeQuotaRun.format_likes(profile.reset_tree_cost())
	_reset.disabled = not profile.can_reset_tree()
	for id in _node_buttons.keys():
		var button := _node_buttons[id] as Button
		var title := str(CreatorProfile.NODES[id]["title"])
		if profile.is_unlocked(str(id)):
			button.text = "%s  UNLOCKED" % title
			button.disabled = true
		else:
			button.text = "%s  (1 PT)" % title
			button.disabled = not profile.can_unlock_node(str(id))
	for index in _slot_buttons.size():
		_slot_buttons[index].text = "SLOT %d   %s" % [index + 1, CreatorProfile.trick_title(profile.kit_slot(index))]
	_status_label.text = _status


func _profile() -> CreatorProfile:
	if _player == null:
		return null
	return _player.creator_profile()


func _is_close(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := (event as InputEventKey).physical_keycode
		return key == KEY_B or key == KEY_ESCAPE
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
