class_name WarmUpMode
extends Control

## The aim-range bay and the two 30-second drills. It never touches the clip or the quota.

signal exit_requested

const RANGE_ORIGIN := Vector3(0, 400, 0)
const LIVE_PATH := "user://warmup.cfg"

static var force_save_path := ""
static var force_seed := -1

var _player: PlayerController
var _hud: FirstTryHud
var _drill := WarmUpDrill.new()
var _active := false
var _bay: Node3D
var _backboard: MeshInstance3D
var _live: Array[WarmUpTarget] = []
var _saved_transform := Transform3D.IDENTITY
var _saved_pitch := 0.0
var _best_grid := 0
var _best_flick := 0
var _last_drill := WarmUpDrill.ID_GRIDSHOT
var _card: PanelContainer
var _card_title: Label
var _card_best: Label
var _card_body: Label
var _stats: Label
var _hint: Label
var _round_closed := false


func setup(player: PlayerController, hud: FirstTryHud) -> void:
	_player = player
	_hud = hud
	name = "WarmUpMode"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if not player.warm_up_shot.is_connected(_on_shot):
		player.warm_up_shot.connect(_on_shot)
	_build_hud()


func is_active() -> bool:
	return _active


func drill() -> WarmUpDrill:
	return _drill


func hud_text() -> String:
	return _stats.text if _stats != null else ""


func hint_text() -> String:
	return _hint.text if _hint != null else ""


func card_text() -> String:
	if _card == null or not _card.visible:
		return ""
	var best_line := _card_best.text if _card_best != null and _card_best.visible else ""
	return "%s\n%s\n%s" % [_card_title.text, best_line, _card_body.text]


func live_targets() -> Array[WarmUpTarget]:
	return _live.duplicate()


func range_node() -> Node3D:
	return _bay


func enter() -> void:
	_ensure_bay()
	_load_save()
	_bay.visible = true
	_saved_transform = _player.global_transform
	_saved_pitch = _player.pitch_radians()
	var spot := Transform3D(Basis.IDENTITY, RANGE_ORIGIN + Vector3(0.0, 0.02, 0.0))
	_player.enter_warm_up(spot)
	_active = true
	visible = true
	start_drill(_last_drill)


func start_drill(drill_id: String) -> void:
	_clear_targets()
	_round_closed = false
	if _card != null:
		_card.visible = false
	_drill.feet = RANGE_ORIGIN + Vector3(0.0, 0.02, 0.0)
	var best := _best_flick if drill_id == WarmUpDrill.ID_FLICK else _best_grid
	_drill.reset(drill_id, best, force_seed)
	_last_drill = drill_id
	if _backboard != null:
		_backboard.visible = drill_id != WarmUpDrill.ID_FLICK
	var count := 1 if drill_id == WarmUpDrill.ID_FLICK else WarmUpDrill.GRID_LIVE
	for _i in count:
		_spawn_one(true)
	_player.aim_at_world(_drill.grid_center())
	_player.warm_up_allow_fire()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_save()
	_refresh_hud()


func leave() -> void:
	if not _active and _player != null and not _player.warm_up_active:
		return
	_clear_targets()
	if _bay != null:
		_bay.visible = false
	_active = false
	visible = false
	if _card != null:
		_card.visible = false
	if _player != null and _player.warm_up_active:
		_player.exit_warm_up(_saved_transform, _saved_pitch)


func _process(delta: float) -> void:
	if not _active:
		return
	_drill.tick(delta)
	if _drill.state == WarmUpDrill.State.RUNNING:
		for target in _live:
			if not target.waiting_born:
				target.spawn_elapsed += delta
	_refresh_hud()
	if _drill.state == WarmUpDrill.State.DONE and not _round_closed:
		_close_round()


func _input(event: InputEvent) -> void:
	if not _active or get_tree().paused:
		return
	if not event.is_pressed() or event.is_echo():
		return
	if _is_exit(event):
		get_viewport().set_input_as_handled()
		exit_requested.emit()
		return
	if _is_restart(event):
		get_viewport().set_input_as_handled()
		start_drill(_drill.id)
		return
	if _is_tab(event):
		get_viewport().set_input_as_handled()
		if _drill.state != WarmUpDrill.State.RUNNING:
			var other := WarmUpDrill.ID_FLICK if _drill.id == WarmUpDrill.ID_GRIDSHOT else WarmUpDrill.ID_GRIDSHOT
			start_drill(other)


func _on_shot(collider: Object) -> void:
	if not _active or _drill.state == WarmUpDrill.State.DONE:
		return
	var target := _find_target(collider)
	if target != null:
		_drill.register_shot(true, _age_of(target), _player.is_ads(), _player.ads_hold_seconds())
		_replace(target)
		if _hud != null:
			_hud.poke_hit_flash()
	else:
		_drill.register_shot(false, 0.0, false, 0.0)
	_refresh_hud()


func _replace(target: WarmUpTarget) -> void:
	if _drill.id == WarmUpDrill.ID_GRIDSHOT:
		_drill.release_grid_cell(target.cell)
	_live.erase(target)
	target.retire()
	_spawn_one(false)


func _spawn_one(from_waiting: bool) -> void:
	var target := WarmUpTarget.new()
	_bay.add_child(target)
	if _drill.id == WarmUpDrill.ID_FLICK:
		target.configure(_drill.take_flick_point(), WarmUpDrill.FLICK_RADIUS, -1, from_waiting)
	else:
		var cell := _drill.take_grid_cell()
		target.configure(_drill.cell_position(cell), WarmUpDrill.GRID_RADIUS, cell, from_waiting)
	_live.append(target)


func _age_of(target: WarmUpTarget) -> float:
	if target.waiting_born:
		if _drill.state == WarmUpDrill.State.WAITING:
			return 0.0
		return WarmUpDrill.ROUND_S - _drill.time_left
	return target.spawn_elapsed


func _find_target(collider: Object) -> WarmUpTarget:
	if collider is WarmUpTarget:
		var target := collider as WarmUpTarget
		if _live.has(target) and not target.retired:
			return target
	return null


func _close_round() -> void:
	_round_closed = true
	_player.warm_up_can_fire = false
	_player.set_ads_held(false)
	_clear_targets()
	if _drill.id == WarmUpDrill.ID_FLICK:
		_best_flick = _drill.best
	else:
		_best_grid = _drill.best
	_save()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_card()


func _clear_targets() -> void:
	for target in _live:
		if is_instance_valid(target):
			target.retire()
	_live.clear()


func _refresh_hud() -> void:
	if _stats == null:
		return
	_stats.text = "%s    TIME %.1f    HITS %d    ACC %s    SCORE %d    BEST %d" % [
		_drill.display_name(),
		_drill.time_left,
		_drill.hits,
		_drill.accuracy_text(),
		_drill.score,
		_drill.shown_best(),
	]
	if _hint == null:
		return
	if _drill.state == WarmUpDrill.State.WAITING:
		_hint.text = "SHOOT TO START   TAB SWITCH DRILL   R RESTART   ESC MAIN MENU"
	elif _drill.state == WarmUpDrill.State.RUNNING:
		_hint.text = "R RESTART   ESC MAIN MENU"
	else:
		_hint.text = ""


func _show_card() -> void:
	_card_title.text = "%s - ROUND OVER" % _drill.display_name()
	_card_best.visible = _drill.new_best
	_card_body.text = "SCORE %d\nBEST %d\nHITS %d\nACCURACY %s%%\nAVG TIME-TO-HIT %.2fs" % [
		_drill.score,
		_drill.best,
		_drill.hits,
		_drill.accuracy_text(),
		_drill.avg_time(),
	]
	_card.visible = true
	var again := _card.find_child("PlayAgain", true, false) as Button
	if again != null:
		again.grab_focus()


func _build_hud() -> void:
	_stats = Label.new()
	_stats.position = Vector2(28, 22)
	_stats.add_theme_font_size_override("font_size", 22)
	_stats.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stats)
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -64
	_hint.offset_bottom = -28
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.add_theme_color_override("font_color", Color("#CBD5E1"))
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	_card.visible = false
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.14, 0.96)
	style.border_color = Color("#22D3EE")
	style.set_border_width_all(3)
	style.set_content_margin_all(28)
	_card.add_theme_stylebox_override("panel", style)
	center.add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_child(column)
	_card_title = _label(32, Color(0.96, 0.97, 0.99))
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_card_title)
	_card_best = _label(28, Color("#FDE68A"))
	_card_best.text = "NEW BEST!"
	_card_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_best.visible = false
	column.add_child(_card_best)
	_card_body = _label(22, Color(0.96, 0.97, 0.99))
	_card_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_card_body)
	var again := _card_button("PLAY AGAIN (R)")
	again.name = "PlayAgain"
	again.pressed.connect(func() -> void: start_drill(_drill.id))
	var grid := _card_button("GRIDSHOT")
	grid.pressed.connect(func() -> void: start_drill(WarmUpDrill.ID_GRIDSHOT))
	var flick := _card_button("QUICKSCOPE FLICK")
	flick.pressed.connect(func() -> void: start_drill(WarmUpDrill.ID_FLICK))
	var menu := _card_button("MAIN MENU (ESC)")
	menu.pressed.connect(func() -> void: exit_requested.emit())
	column.add_child(again)
	column.add_child(grid)
	column.add_child(flick)
	column.add_child(menu)


func _ensure_bay() -> void:
	if _bay != null and is_instance_valid(_bay):
		return
	var parent := _player.get_parent()
	if parent == null:
		return
	_bay = Node3D.new()
	_bay.name = "WarmUpRange"
	parent.add_child(_bay)
	_bay.global_position = RANGE_ORIGIN
	_add_box("Floor", Vector3(0, -0.5, -18), Vector3(40, 1, 56), Color("#1E293B"), true)
	_add_box("BackWall", Vector3(0, 9, -52), Vector3(120, 18, 1), Color("#0F172A"), true)
	_add_grid_lines()
	_add_box("SideLeft", Vector3(-34, 6, -26), Vector3(1, 12, 56), Color("#0F172A"), true)
	_add_box("SideRight", Vector3(34, 6, -26), Vector3(1, 12, 56), Color("#0F172A"), true)
	_backboard = _add_box("GridBackboard", Vector3(0, 2.2, -15.5), Vector3(9, 7, 0.2), Color("#334155"), false)
	var lamp := OmniLight3D.new()
	lamp.name = "LaneLight"
	lamp.position = Vector3(0, 8, -18)
	lamp.light_energy = 1.4
	lamp.omni_range = 48.0
	_bay.add_child(lamp)


func _add_box(box_name: String, at: Vector3, size: Vector3, color: Color, solid: bool) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = box_name
	var box := BoxMesh.new()
	box.size = size
	mesh_node.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh_node.material_override = mat
	mesh_node.position = at
	if solid:
		var body := StaticBody3D.new()
		body.name = box_name + "Body"
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = at
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		body.add_child(shape_node)
		_bay.add_child(body)
		mesh_node.position = Vector3.ZERO
		body.add_child(mesh_node)
		return mesh_node
	_bay.add_child(mesh_node)
	return mesh_node


func _add_grid_lines() -> void:
	for row in 7:
		_add_box("GridH%d" % row, Vector3(0, 2.0 + float(row) * 2.2, -51.4), Vector3(40, 0.04, 0.04), Color("#334155"), false)
	for col in 9:
		_add_box("GridV%d" % col, Vector3(-16.0 + float(col) * 4.0, 9.0, -51.4), Vector3(0.04, 16, 0.04), Color("#334155"), false)


func _save() -> void:
	var file := ConfigFile.new()
	var path := _path()
	file.load(path)
	file.set_value("best", "gridshot", _best_grid)
	file.set_value("best", "quickscope_flick", _best_flick)
	file.set_value("warm_up", "last_drill", _last_drill)
	file.save(path)


func _load_save() -> void:
	var file := ConfigFile.new()
	if file.load(_path()) != OK:
		_best_grid = 0
		_best_flick = 0
		_last_drill = WarmUpDrill.ID_GRIDSHOT
		return
	_best_grid = int(file.get_value("best", "gridshot", 0))
	_best_flick = int(file.get_value("best", "quickscope_flick", 0))
	_last_drill = str(file.get_value("warm_up", "last_drill", WarmUpDrill.ID_GRIDSHOT))


func _path() -> String:
	if force_save_path != "":
		return force_save_path
	return LIVE_PATH


func _is_exit(event: InputEvent) -> bool:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		return true
	return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE


func _is_restart(event: InputEvent) -> bool:
	if event.is_action_pressed("reset_drop"):
		return true
	return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_R


func _is_tab(event: InputEvent) -> bool:
	return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_TAB


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _card_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(280, 44)
	button.focus_mode = Control.FOCUS_ALL
	return button
