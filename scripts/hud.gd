class_name FirstTryHud
extends CanvasLayer

const HINT := "1-4 DROP  R RESET  LMB FIRE  RMB ADS  Q SWAP  F INSPECT  ESC SETTINGS"
const HINT_PICKER := "TAB MAP  R RESET  LMB FIRE  RMB ADS  Q SWAP  F INSPECT  ESC SETTINGS"
const BANNER_HINT := "R RETRY   1-4 DROP"
const BANNER_HINT_PICKER := "R RETRY   TAB MAP"
const TAPE_REST := Color(0.96, 0.97, 0.99)
const TAPE_WARN := Color(1.0, 0.35, 0.08)
const DRAIN_PULSE_HZ := 2.0
const BANNER_TITLE_SIZE := 72
const BANNER_LINE_SIZE := 32
const BANNER_COLLATERAL_COLOR := Color("#FDE68A")

var _player: PlayerController
var _clip_label: Label
var _quota_line: Label
var _run_line: Label
var _banner_run: Label
var _kills_label: Label
var _shots_label: Label
var _drop_label: Label
var _hint_label: Label
var _cross_h: ColorRect
var _cross_v: ColorRect
var _scope: Control
var _pause: Control
var _spawn_map_button: Button
var _sens_slider: HSlider
var _ads_slider: HSlider
var _fov_slider: HSlider
var _steady_flips: CheckButton
var _combo_set: OptionButton
var _combo_volume_slider: HSlider
var _combo_volume_label: Label
var _sniper_row: HBoxContainer
var _sniper_volume_slider: HSlider
var _sniper_volume_label: Label
var _sens_label: Label
var _ads_label: Label
var _fov_label: Label
var _flash := 0.0
var _seen_hits := 0
var _building_ui := false
var _cross: Control
var _cross_shadow: Control
var _view_laid_for := Rect2()
var _banner: VBoxContainer
var _banner_title: Label
var _banner_callout: Label
var _banner_rest: Label
var _banner_hint: Label
var _banner_likes: Label
var _banner_aim: Label
var _play_column: VBoxContainer
var _replay_tag: VBoxContainer
var _replay_title: Label
var _replay_hint: Label
var _replay_badge: Label
var _letterbox: Control
var _pop: Label
var _kill_flash: ColorRect
var _pop_age := -1.0
var _pop_count := 0
var _pop_last := ""
var _flash_pending := true
var _flash_left := -1.0
var _watch_button: Button
var _kit_tree_button: Button
var _kit_tree: KitTreePanel
var _kit_from := ""
var _main_menu: MainMenuPanel
var _main_menu_button: Button
var _warm_up: WarmUpMode
var _pre_run: PreRunPanel
var _settings_from_menu := false
var _menu_hid: Array[CanvasItem] = []
var _tape: VBoxContainer
var _tape_chain: Label
var _tape_math: Label
var _tape_chain_font_size := 28
var _pulse_phase := 0.0
var _tape_pulsing := false
var _tap_flash: Control
var _picker: SpawnPicker


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	_build_play_hud()
	_build_replay_tag()
	_build_banner()
	_build_tape()
	_build_scope()
	_build_pause()
	_build_tap_flash()
	_sync_sliders_from_settings()
	if _player != null and not _player.clip_changed.is_connected(_refresh_banner):
		_player.clip_changed.connect(_refresh_banner)
		_player.clip_changed.connect(_refresh_tape)
	_ensure_picker()
	_ensure_kit_tree()
	_ensure_main_menu()
	_ensure_pre_run()
	_build_killcam_overlay()
	call_deferred("_startup_main_menu")
	_refresh_banner()
	_refresh_tape()


func _menu_tap_allowed() -> bool:
	if _player == null or get_tree().paused:
		return false
	var clip := _player.get_clip()
	return clip.state == ClipState.State.AIRBORNE and not clip.round_over


func _sync_tap_flash() -> void:
	if _tap_flash == null or _player == null:
		return
	_tap_flash.visible = _player.pause_flash_active()


func tap_flash_visible() -> bool:
	return _tap_flash != null and _tap_flash.visible


func settings_visible() -> bool:
	return _pause != null and _pause.visible


func _spawn_map_blocked() -> bool:
	if _player == null:
		return true
	if _player.is_frozen():
		return true
	var clip := _player.get_clip()
	return clip.state == ClipState.State.AIRBORNE and not clip.round_over


func _sync_spawn_map_button() -> void:
	var blocked := _spawn_map_blocked()
	if _spawn_map_button != null:
		_spawn_map_button.disabled = blocked
	if _kit_tree_button != null:
		_kit_tree_button.disabled = blocked
		_kit_tree_button.visible = _player != null and _player.progression_enabled()
	if _main_menu_button != null:
		_main_menu_button.disabled = blocked
		_main_menu_button.visible = _main_menu != null and _main_menu.wants_startup()


func _open_spawn_map() -> void:
	if _spawn_map_blocked():
		return
	set_paused(false)
	if _picker != null:
		_picker.open_picker()


func set_paused(should_pause: bool) -> void:
	if not should_pause and _settings_from_menu:
		_return_to_menu_from_settings()
		return
	if should_pause and _player != null:
		_player.set_ads_held(false)
	_pause.visible = should_pause
	get_tree().paused = should_pause
	if should_pause:
		_sync_sliders_from_settings()
	_sync_spawn_map_button()
	if should_pause:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func replay_visible() -> bool:
	return _replay_tag != null and _replay_tag.visible


func replay_title() -> String:
	return _replay_title.text if _replay_title != null else ""


func replay_hint() -> String:
	return _replay_hint.text if _replay_hint != null else ""


func letterbox_visible() -> bool:
	return _letterbox != null and _letterbox.visible


func badge_visible() -> bool:
	return _replay_badge != null and _replay_badge.visible


func pop_text() -> String:
	if _pop == null or not _pop.visible:
		return ""
	return _pop.text


func pop_visible() -> bool:
	return _pop != null and _pop.visible


func flash_visible() -> bool:
	return _kill_flash != null and _kill_flash.visible


func watch_replay_button() -> Button:
	return _watch_button


func _watch_replay() -> void:
	set_paused(false)
	if _player != null:
		_player.start_replay()


func _handle_killcam_input(event: InputEvent) -> bool:
	if get_tree().paused or _player == null:
		return false
	if not event.is_pressed() or event.is_echo():
		return false
	var retry := event.is_action_pressed("reset_drop") or _physical_key(event, KEY_R)
	var replay_key := _physical_key(event, KEY_K) or _joy_button(event, JOY_BUTTON_Y)
	var skip_key := (
		_physical_key(event, KEY_SPACE)
		or _physical_key(event, KEY_ESCAPE)
		or _joy_button(event, JOY_BUTTON_B)
		or event.is_action_pressed("pause")
	)
	if _player.is_hit_stopping():
		if retry:
			_player.teleport_to_drop(_player.get_clip().active_drop)
		elif replay_key:
			_player.start_replay()
		elif skip_key:
			_player.cancel_auto_replay()
		else:
			return false
		get_viewport().set_input_as_handled()
		return true
	if _player.is_replaying():
		if retry:
			_player.stop_replay()
			_player.teleport_to_drop(_player.get_clip().active_drop)
		elif replay_key or skip_key:
			_player.stop_replay()
		else:
			return false
		get_viewport().set_input_as_handled()
		return true
	if replay_key and _player.can_replay():
		_player.start_replay()
		get_viewport().set_input_as_handled()
		return true
	return false


func _physical_key(event: InputEvent, keycode: Key) -> bool:
	return event is InputEventKey and (event as InputEventKey).physical_keycode == keycode


func _joy_button(event: InputEvent, button: JoyButton) -> bool:
	return event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button


func _build_replay_tag() -> void:
	var anchor := Control.new()
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(anchor)
	add_child(anchor)
	_replay_tag = VBoxContainer.new()
	_replay_tag.visible = false
	_replay_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_replay_tag.alignment = BoxContainer.ALIGNMENT_CENTER
	_replay_tag.add_theme_constant_override("separation", 4)
	_replay_tag.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_replay_tag.offset_left = -520.0
	_replay_tag.offset_right = 520.0
	_replay_tag.offset_top = 28.0
	_replay_tag.offset_bottom = 140.0
	anchor.add_child(_replay_tag)
	_replay_title = _label(48)
	_replay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replay_title.add_theme_color_override("font_color", Color("#F43F5E"))
	_replay_title.text = "● KILLCAM"
	_replay_tag.add_child(_replay_title)
	_replay_hint = _label(20)
	_replay_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replay_hint.text = "K / SPACE / ESC  SKIP     R RETRY"
	_replay_tag.add_child(_replay_hint)
	_replay_badge = _label(36)
	_replay_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replay_badge.add_theme_color_override("font_color", Color("#FDE68A"))
	_replay_badge.text = "0.25x"
	_replay_badge.visible = false
	_replay_tag.add_child(_replay_badge)
	_replay_tag.offset_bottom = 220.0


func _build_killcam_overlay() -> void:
	_letterbox = Control.new()
	_letterbox.name = "Letterbox"
	_letterbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letterbox.visible = false
	_fill(_letterbox)
	add_child(_letterbox)
	_letterbox.add_child(_letter_bar(0.0, 0.09))
	_letterbox.add_child(_letter_bar(0.91, 1.0))
	_pop = _label(64)
	_pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pop.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pop.add_theme_color_override("font_color", Color("#FDE68A"))
	_pop.set_anchors_preset(Control.PRESET_CENTER)
	_pop.offset_left = -500.0
	_pop.offset_right = 500.0
	_pop.offset_top = -220.0
	_pop.offset_bottom = -130.0
	_pop.pivot_offset = Vector2(500.0, 45.0)
	_pop.visible = false
	add_child(_pop)
	_kill_flash = ColorRect.new()
	_kill_flash.name = "KillFlash"
	_kill_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kill_flash.color = Color(1, 1, 1, 0.6)
	_kill_flash.visible = false
	_fill(_kill_flash)
	add_child(_kill_flash)
	move_child(_letterbox, 0)


func _letter_bar(top: float, bottom: float) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = Color(0, 0, 0, 1)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = top
	bar.anchor_bottom = bottom
	bar.offset_left = 0.0
	bar.offset_top = 0.0
	bar.offset_right = 0.0
	bar.offset_bottom = 0.0
	return bar


func _sync_killcam(delta: float, playing: bool) -> void:
	if _letterbox != null:
		_letterbox.visible = playing
	var slow := playing and _player != null and _player.replay_speed() < 1.0
	if _replay_badge != null:
		_replay_badge.visible = slow
	if not playing:
		_reset_killcam_fx()
		return
	_sync_pop(delta)
	_sync_flash(delta)


func _reset_killcam_fx() -> void:
	_pop_age = -1.0
	_pop_count = 0
	_pop_last = ""
	_flash_pending = true
	_flash_left = -1.0
	if _pop != null:
		_pop.visible = false
		_pop.scale = Vector2.ONE
		_pop.modulate.a = 1.0
	if _kill_flash != null:
		_kill_flash.visible = false


func _sync_pop(delta: float) -> void:
	if _pop == null or _player == null:
		return
	var parts := _chain_parts(_player.tape_chain_text())
	var newest := parts[parts.size() - 1] if not parts.is_empty() else ""
	var fresh := parts.size() > _pop_count or (newest != "" and newest != _pop_last)
	var just_started := false
	if fresh and newest != "":
		_pop_age = 0.0
		_pop.text = newest
		_pop.visible = true
		_pop.modulate.a = 1.0
		_pop.scale = Vector2(1.35, 1.35)
		just_started = true
	_pop_count = parts.size()
	_pop_last = newest
	if _pop_age < 0.0:
		return
	if not just_started:
		_pop_age += delta
	_apply_pop_pose()


func _chain_parts(chain: String) -> PackedStringArray:
	var parts := PackedStringArray()
	if chain.strip_edges() == "":
		return parts
	for piece in chain.split(" + "):
		parts.append(piece)
	return parts


func _apply_pop_pose() -> void:
	const POP_IN_S := 0.20
	const POP_HOLD_S := 0.70
	const POP_FADE_S := 0.25
	if _pop_age >= POP_IN_S + POP_HOLD_S + POP_FADE_S:
		_pop.visible = false
		_pop_age = -1.0
		return
	_pop.visible = true
	if _pop_age < POP_IN_S:
		var scale := lerpf(1.35, 1.0, _pop_age / POP_IN_S)
		_pop.scale = Vector2(scale, scale)
		_pop.modulate.a = 1.0
	elif _pop_age < POP_IN_S + POP_HOLD_S:
		_pop.scale = Vector2.ONE
		_pop.modulate.a = 1.0
	else:
		var faded := (_pop_age - POP_IN_S - POP_HOLD_S) / POP_FADE_S
		_pop.scale = Vector2.ONE
		_pop.modulate.a = 1.0 - faded


func _sync_flash(delta: float) -> void:
	if _kill_flash == null or _player == null:
		return
	if _flash_pending and _player.replay_kill_reached():
		_flash_pending = false
		_flash_left = 0.12
		_kill_flash.visible = true
		_kill_flash.color = Color(1, 1, 1, 0.6)
		return
	if _flash_left < 0.0:
		return
	_flash_left -= delta
	if _flash_left <= 0.0:
		_flash_left = -1.0
		_kill_flash.visible = false
		return
	_kill_flash.visible = true
	_kill_flash.color = Color(1, 1, 1, _flash_left / 0.12 * 0.6)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if warm_up_active():
		return
	if _handle_killcam_input(event):
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.physical_keycode == KEY_F11 and key.pressed:
			WindowFit.toggle_fullscreen(get_window())
			get_viewport().set_input_as_handled()
			return
		if key.physical_keycode == KEY_B and key.pressed and not get_tree().paused and open_kit_tree("game"):
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("pause"):
		if _menu_tap_allowed():
			if _player.pause_flash_active():
				_player.close_pause_flash()
			else:
				_player.menu_tap_pressed()
			_sync_tap_flash()
		else:
			set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as PlayerController
		if _player == null:
			return
	_clip_label.text = _player.clip_status_text()
	var target_count := get_tree().get_nodes_in_group("targets").size()
	_kills_label.text = "KILLS: %d / %d" % [_player.clip_kills(), target_count]
	_shots_label.text = "SHOTS: %d" % _player.clip_shots()
	_drop_label.text = _player.drop_label()
	_ensure_picker()
	_ensure_kit_tree()
	_ensure_main_menu()
	_ensure_pre_run()
	if _main_menu != null and _main_menu.is_open():
		return
	if _warm_up != null and _warm_up.is_active():
		if _play_column != null:
			_play_column.visible = false
		if _banner != null:
			_banner.visible = false
		if _tape != null:
			_tape.visible = false
		_scope.visible = _player.is_ads()
		var warm_view := get_viewport().get_visible_rect()
		if warm_view != _view_laid_for and warm_view.size.x > 0.0:
			_view_laid_for = warm_view
			_layout_scope_marks(64.0, 26.0, 3.0)
			_layout_crosshair()
		if _flash > 0.0:
			_flash -= delta
			_set_cross_color(Color("#4ADE80"))
		else:
			_set_cross_color(Color(0.96, 0.97, 0.98, 0.95))
		return
	var picker_on := _picker != null and _picker.is_active()
	_hint_label.text = HINT_PICKER if picker_on else HINT
	_hint_label.visible = _player.is_clip_ready() and not (_picker != null and _picker.is_open())
	if _banner_hint != null:
		var hint := BANNER_HINT_PICKER if picker_on else BANNER_HINT
		if _player.quota_run_enabled():
			hint = hint.replace("R RETRY", _player.quota_run().retry_hint())
		if _player.can_replay():
			hint += "   K REPLAY"
		_banner_hint.text = hint
	var quota_on := _player.quota_run_enabled()
	if _quota_line != null:
		_quota_line.visible = quota_on
		_run_line.visible = quota_on
		if quota_on:
			var run := _player.quota_run()
			_quota_line.text = run.hud_line()
			_run_line.text = run.run_line()
			var quota_color := Color("#FDE68A")
			if run.result == LikeQuotaRun.Result.CLEARED:
				quota_color = Color("#4ADE80")
			elif run.result == LikeQuotaRun.Result.MISSED:
				quota_color = Color("#F87171")
			_quota_line.add_theme_color_override("font_color", quota_color)
	var showing_replay := _player.is_replaying()
	if _play_column != null:
		_play_column.visible = not showing_replay
	if _replay_tag != null:
		_replay_tag.visible = showing_replay
	_sync_killcam(delta, showing_replay)
	if _watch_button != null:
		_watch_button.disabled = not _player.can_replay()
	_scope.visible = _player.is_ads() and not get_tree().paused
	_refresh_banner()
	_refresh_tape()
	_sync_tap_flash()
	_sync_spawn_map_button()
	if not get_tree().paused:
		_pulse_phase += delta
	_apply_tape_pulse()
	var view := get_viewport().get_visible_rect()
	if view != _view_laid_for and view.size.x > 0.0:
		_view_laid_for = view
		_layout_scope_marks(64.0, 26.0, 3.0)
		_layout_crosshair()
	if _player.confirmed_hits_serial != _seen_hits:
		_seen_hits = _player.confirmed_hits_serial
		_flash = 0.15
	if _flash > 0.0:
		_flash -= delta
		_set_cross_color(Color("#4ADE80"))
	else:
		_set_cross_color(Color(0.96, 0.97, 0.98, 0.95))


func poke_hit_flash() -> void:
	_flash = 0.15
	_set_cross_color(Color("#4ADE80"))


func tape_visible() -> bool:
	return _tape != null and _tape.visible


func tape_chain_text() -> String:
	return _tape_chain.text if _tape_chain != null else ""


func tape_math_text() -> String:
	return _tape_math.text if _tape_math != null else ""


func likes() -> int:
	return _player.likes() if _player != null else 0


func spawn_picker() -> SpawnPicker:
	return _picker


func kit_tree() -> KitTreePanel:
	return _kit_tree


func kit_tree_visible() -> bool:
	return _kit_tree != null and _kit_tree.is_open()


func kit_tree_button() -> Button:
	return _kit_tree_button


func open_kit_tree(from: String) -> bool:
	if _player == null or not _player.progression_enabled():
		return false
	if _kit_tree != null and _kit_tree.is_open():
		return false
	if _spawn_map_blocked():
		return false
	if from == "game" and get_tree().paused:
		return false
	_ensure_kit_tree()
	if _kit_tree == null:
		return false
	_kit_from = from
	_player.set_ads_held(false)
	if from == "pause" and _pause != null:
		_pause.visible = false
	if from == "menu" and _main_menu != null:
		_main_menu.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_kit_tree.open_panel()
	return true


func _on_kit_tree_closed() -> void:
	var from := _kit_from
	_kit_from = ""
	if from == "pause":
		if _pause != null:
			_pause.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if from == "picker":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if from == "menu":
		if _main_menu != null and _main_menu.is_open():
			_main_menu.visible = true
			_main_menu.show_title()
			get_tree().paused = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return
		set_paused(false)
		return
	set_paused(false)


func _open_kit_from_picker() -> void:
	open_kit_tree("picker")


func _ensure_kit_tree() -> void:
	if _kit_tree != null or _player == null:
		return
	_kit_tree = KitTreePanel.new()
	add_child(_kit_tree)
	_kit_tree.setup(_player)
	_kit_tree.closed.connect(_on_kit_tree_closed)


func hint_text() -> String:
	return _hint_label.text if _hint_label != null else ""


func _ensure_picker() -> void:
	if _picker != null or _player == null:
		return
	_picker = SpawnPicker.new()
	_picker.name = "SpawnPicker"
	add_child(_picker)
	_picker.setup(_player)
	if not _picker.kit_tree_requested.is_connected(_open_kit_from_picker):
		_picker.kit_tree_requested.connect(_open_kit_from_picker)
	if _main_menu != null:
		_picker.startup_gate = Callable(_main_menu, "wants_startup")


func main_menu() -> MainMenuPanel:
	return _main_menu


func main_menu_visible() -> bool:
	return _main_menu != null and _main_menu.visible


func main_menu_button() -> Button:
	return _main_menu_button


func open_main_menu() -> bool:
	return go_to_main_menu()


func warm_up_mode() -> WarmUpMode:
	return _warm_up


func warm_up_active() -> bool:
	return _warm_up != null and _warm_up.is_active()


func start_warm_up() -> bool:
	if _main_menu == null or not _main_menu.is_open():
		return false
	_ensure_warm_up()
	if _warm_up == null:
		return false
	_main_menu.close_menu()
	_show_play_hud()
	get_tree().paused = false
	_warm_up.enter()
	return true


## Loads another picker map from the title menu. The new map boots fresh and opens its own title menu.
func switch_map(map_id: String) -> bool:
	if _main_menu == null or not _main_menu.is_open():
		return false
	if not MapCatalog.has(map_id) or map_id == _main_menu.current_map_id():
		return false
	var path := MapCatalog.scene_path(map_id)
	if not ResourceLoader.exists(path):
		return false
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	return true


func go_to_main_menu() -> bool:
	if _warm_up != null and _warm_up.is_active():
		_warm_up.leave()
	_ensure_main_menu()
	if _main_menu == null or not _main_menu.open_menu():
		return false
	if _pause != null:
		_pause.visible = false
	_hide_play_hud()
	return true


func settings_from_menu() -> void:
	if _main_menu == null or not _main_menu.is_open():
		return
	_settings_from_menu = true
	_main_menu.visible = false
	if _pause != null:
		_pause.visible = true
	_sync_sliders_from_settings()
	if _spawn_map_button != null:
		_spawn_map_button.visible = false
	if _watch_button != null:
		_watch_button.visible = false
	if _kit_tree_button != null:
		_kit_tree_button.visible = false
	if _main_menu_button != null:
		_main_menu_button.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func play_hud_hidden() -> bool:
	if _main_menu == null or not _main_menu.is_open():
		return false
	for child in get_children():
		if _menu_keeps(child):
			continue
		if child is CanvasItem and (child as CanvasItem).visible:
			return false
	return true


func _ensure_warm_up() -> void:
	if _warm_up != null or _player == null:
		return
	_warm_up = WarmUpMode.new()
	add_child(_warm_up)
	_warm_up.setup(_player, self)
	_warm_up.exit_requested.connect(go_to_main_menu)


func _ensure_main_menu() -> void:
	if _main_menu != null or _player == null:
		return
	_main_menu = MainMenuPanel.new()
	add_child(_main_menu)
	_main_menu.setup(_player)
	_main_menu.play_requested.connect(_on_menu_play)
	_main_menu.settings_requested.connect(settings_from_menu)
	_main_menu.kit_tree_requested.connect(_on_menu_kit)
	if not _main_menu.warm_up_requested.is_connected(start_warm_up):
		_main_menu.warm_up_requested.connect(start_warm_up)
	if not _main_menu.map_change_requested.is_connected(switch_map):
		_main_menu.map_change_requested.connect(switch_map)
	if _picker != null:
		_picker.startup_gate = Callable(_main_menu, "wants_startup")


func _startup_main_menu() -> void:
	if _main_menu == null or _player == null or not _main_menu.wants_startup():
		return
	_player.apply_character(CharacterRoster.load_selected(_main_menu.settings_path()))
	if _main_menu.open_menu():
		_hide_play_hud()


func _on_menu_play() -> void:
	if _player != null and _player.progression_enabled() and _main_menu != null and _main_menu.is_open():
		open_pre_run()
		return
	_start_run_from_menu()


func _start_run_from_menu() -> void:
	if _main_menu != null:
		_main_menu.close_menu()
	_show_play_hud()
	if _picker == null or not _picker.is_active() or not _picker.open_picker():
		get_tree().paused = false
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func open_pre_run() -> bool:
	if _main_menu == null or not _main_menu.is_open():
		return false
	_ensure_pre_run()
	if _pre_run == null:
		return false
	_main_menu.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pre_run.open_panel()
	return true


func _on_pre_run_back() -> void:
	if _main_menu == null:
		return
	_main_menu.visible = true
	_main_menu.show_title()


func _on_pre_run_change_character() -> void:
	if _main_menu == null:
		return
	_main_menu.visible = true
	_main_menu.show_characters()


func pre_run_panel() -> PreRunPanel:
	return _pre_run


func pre_run_visible() -> bool:
	return _pre_run != null and _pre_run.is_open()


func _ensure_pre_run() -> void:
	if _pre_run != null or _player == null:
		return
	_pre_run = PreRunPanel.new()
	add_child(_pre_run)
	_pre_run.setup(_player)
	_pre_run.drop_in_requested.connect(_start_run_from_menu)
	_pre_run.back_requested.connect(_on_pre_run_back)
	_pre_run.change_character_requested.connect(_on_pre_run_change_character)


func _on_menu_kit() -> void:
	open_kit_tree("menu")


func _on_main_menu_pressed() -> void:
	if _player != null and _player.is_replaying():
		_player.stop_replay()
	go_to_main_menu()


func _hide_play_hud() -> void:
	_menu_hid.clear()
	for child in get_children():
		if _menu_keeps(child):
			continue
		if child is CanvasItem and (child as CanvasItem).visible:
			(child as CanvasItem).visible = false
			_menu_hid.append(child)


func _show_play_hud() -> void:
	for item in _menu_hid:
		if is_instance_valid(item):
			item.visible = true
	_menu_hid.clear()


func _menu_keeps(child: Node) -> bool:
	return child == _main_menu or child == _pause or child == _picker or child == _kit_tree or child == _pre_run


func _return_to_menu_from_settings() -> void:
	_settings_from_menu = false
	if _pause != null:
		_pause.visible = false
	if _spawn_map_button != null:
		_spawn_map_button.visible = true
	if _watch_button != null:
		_watch_button.visible = true
	_sync_spawn_map_button()
	if _main_menu != null:
		_main_menu.visible = true
		_main_menu.show_title()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func tape_chain_font_size() -> int:
	return _tape_chain_font_size


func tape_pulse_active() -> bool:
	return _tape_pulsing


func _fit_tape_chain() -> void:
	var width := _tape.offset_right - _tape.offset_left
	_tape_chain_font_size = 28
	for size in [28, 24, 20, 16]:
		_tape_chain_font_size = size
		_tape_chain.add_theme_font_size_override("font_size", size)
		if _tape_chain.get_minimum_size().x <= width:
			return


func _refresh_tape() -> void:
	if _tape == null or _player == null:
		return
	var show := _player.tape_visible()
	_tape.visible = show
	if not show:
		_tape_chain.text = ""
		_tape_math.text = ""
		return
	_tape_chain.text = _player.tape_chain_text()
	_fit_tape_chain()
	_tape_math.text = _player.tape_math_text()


func _apply_tape_pulse() -> void:
	if _tape_chain == null or _tape_math == null:
		return
	var warn := _tape != null and _tape.visible and _player != null and _player.drain_warning()
	_tape_pulsing = warn
	var color := TAPE_REST
	if warn:
		var wave := 0.5 + 0.5 * sin(_pulse_phase * TAU * DRAIN_PULSE_HZ)
		color = TAPE_REST.lerp(TAPE_WARN, 0.35 + 0.65 * wave)
	_tape_chain.add_theme_color_override("font_color", color)
	_tape_math.add_theme_color_override("font_color", color)


func _build_tape() -> void:
	_tape = VBoxContainer.new()
	_tape.name = "TrickTape"
	_tape.visible = false
	_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tape.alignment = BoxContainer.ALIGNMENT_CENTER
	_tape.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tape.offset_left = -560.0
	_tape.offset_right = 560.0
	_tape.offset_top = -108.0
	_tape.offset_bottom = -28.0
	_tape.add_theme_constant_override("separation", 2)
	add_child(_tape)
	_tape_chain = _label(28)
	_tape_chain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tape_math = _label(22)
	_tape_math.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tape.add_child(_tape_chain)
	_tape.add_child(_tape_math)
	_flash = 0.15
	_set_cross_color(Color("#4ADE80"))


func banner_visible() -> bool:
	return _banner != null and _banner.visible


func banner_text() -> String:
	if _banner_title == null:
		return ""
	var likes_line := _banner_likes.text
	if _banner_aim != null and _banner_aim.text != "":
		likes_line = _banner_aim.text + "\n" + likes_line
	var run_line := ""
	if _banner_run != null and _banner_run.text != "":
		run_line = "\n" + _banner_run.text
	return "%s\n%s%s\n%s%s\n%s" % [_banner_title.text, _banner_callout.text, _banner_rest.text, likes_line, run_line, _banner_hint.text]


func quota_text() -> String:
	if _quota_line == null or not _quota_line.visible:
		return ""
	return _quota_line.text


func run_text() -> String:
	if _run_line == null or not _run_line.visible:
		return ""
	return _run_line.text


func _refresh_banner() -> void:
	if _banner == null or _player == null:
		return
	var clip := _player.get_clip()
	var run_on := _player.quota_run_enabled()
	if not run_on:
		_banner.visible = clip.round_over and not _player.is_replaying()
		_banner_title.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
		if _banner_run != null:
			_banner_run.text = ""
		if not clip.round_over:
			return
		_fill_kill_banner(clip)
		return
	var run := _player.quota_run()
	var decided := clip.round_over or run.result != LikeQuotaRun.Result.PENDING
	_banner.visible = decided and not _player.is_replaying()
	if not decided:
		return
	if run.result == LikeQuotaRun.Result.CLEARED:
		_banner_title.add_theme_color_override("font_color", Color("#4ADE80"))
	else:
		_banner_title.add_theme_color_override("font_color", Color("#F87171"))
	if clip.round_over:
		_fill_kill_banner(clip)
	else:
		_banner_callout.text = "NO KILL"
		_banner_callout.add_theme_color_override("font_color", Color(0.96, 0.97, 0.98))
		_banner_rest.text = ""
		_banner_aim.text = ""
	_banner_title.text = run.banner_title()
	_banner_likes.text = run.banner_likes_line()
	if _banner_run != null:
		_banner_run.text = run.banner_run_line()
		if _player.progression_enabled() and _player.last_banked_likes() > 0:
			var banked := _player.last_banked_likes()
			var total := _player.creator_profile().banked_likes
			_banner_run.text += "\n+%s BANKED   BANK %s" % [LikeQuotaRun.format_likes(banked), LikeQuotaRun.format_likes(total)]


func _fill_kill_banner(clip: ClipState) -> void:
	_banner_title.text = ClipState.ROUND_OVER_TEXT
	var place := "MID-AIR" if clip.killed_airborne else "ON THE GROUND"
	if clip.is_collateral(PlayerController.COLLATERAL_MIN):
		_banner_callout.text = "COLLATERAL x%d" % clip.kills
		_banner_callout.add_theme_color_override("font_color", BANNER_COLLATERAL_COLOR)
		_banner_rest.text = "  %d KILLS  %s" % [clip.kills, place]
	else:
		_banner_callout.text = "%d KILL" % clip.kills
		_banner_callout.add_theme_color_override("font_color", Color(0.96, 0.97, 0.98))
		_banner_rest.text = "  %s" % place
	_banner_likes.text = "LIKES %d" % _player.likes()
	_banner_aim.text = _player.aim_settle_callout()


func _build_banner() -> void:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(center)
	add_child(center)
	_banner = VBoxContainer.new()
	_banner.name = "RoundBanner"
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.add_theme_constant_override("separation", 6)
	center.add_child(_banner)
	_banner_title = _label(BANNER_TITLE_SIZE)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_title)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.add_child(line)
	_banner_callout = _label(BANNER_LINE_SIZE)
	_banner_rest = _label(BANNER_LINE_SIZE)
	line.add_child(_banner_callout)
	line.add_child(_banner_rest)
	_banner_aim = _label(BANNER_LINE_SIZE)
	_banner_aim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_aim)
	_banner_likes = _label(BANNER_LINE_SIZE)
	_banner_likes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_likes)
	_banner_run = _label(26)
	_banner_run.name = "RunResult"
	_banner_run.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_run)
	_banner_hint = _label(24)
	_banner_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_hint.text = BANNER_HINT
	_banner.add_child(_banner_hint)


func _set_cross_color(color: Color) -> void:
	_cross_h.color = color
	_cross_v.color = color


func _build_play_hud() -> void:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(margin)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	margin.add_child(column)
	_play_column = column

	_quota_line = _label(30)
	_quota_line.name = "QuotaLine"
	_quota_line.visible = false
	_quota_line.add_theme_color_override("font_color", Color("#FDE68A"))
	_run_line = _label(22)
	_run_line.name = "RunLine"
	_run_line.visible = false
	_run_line.add_theme_color_override("font_color", Color("#CBD5E1"))
	_clip_label = _label(34)
	_kills_label = _label(24)
	_shots_label = _label(24)
	_drop_label = _label(24)
	_hint_label = _label(18)
	_hint_label.text = HINT
	_hint_label.add_theme_color_override("font_color", Color("#CBD5E1"))
	column.add_child(_quota_line)
	column.add_child(_run_line)
	column.add_child(_clip_label)
	column.add_child(_kills_label)
	column.add_child(_shots_label)
	column.add_child(_drop_label)
	column.add_child(_hint_label)

	var holder := Control.new()
	holder.name = "Crosshair"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(holder)
	add_child(holder)
	_cross_shadow = Control.new()
	_cross_shadow.name = "CrosshairShadow"
	_cross_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross_shadow.size = Vector2(18, 18)
	_cross_shadow.custom_minimum_size = Vector2(18, 18)
	holder.add_child(_cross_shadow)
	var shadow_h := ColorRect.new()
	shadow_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow_h.color = Color(0, 0, 0, 0.55)
	shadow_h.position = Vector2(-1, 7)
	shadow_h.size = Vector2(20, 4)
	_cross_shadow.add_child(shadow_h)
	var shadow_v := ColorRect.new()
	shadow_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow_v.color = Color(0, 0, 0, 0.55)
	shadow_v.position = Vector2(7, -1)
	shadow_v.size = Vector2(4, 20)
	_cross_shadow.add_child(shadow_v)
	_cross = Control.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.size = Vector2(18, 18)
	_cross.custom_minimum_size = Vector2(18, 18)
	holder.add_child(_cross)
	var cross := _cross
	_cross_h = ColorRect.new()
	_cross_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross_h.position = Vector2(0, 8)
	_cross_h.size = Vector2(18, 2)
	cross.add_child(_cross_h)
	_cross_v = ColorRect.new()
	_cross_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross_v.position = Vector2(8, 0)
	_cross_v.size = Vector2(2, 18)
	cross.add_child(_cross_v)
	_layout_crosshair()


func _layout_crosshair() -> void:
	if _cross == null:
		return
	var view := get_viewport().get_visible_rect()
	if view.size.x <= 0.0:
		return
	var center := view.position + view.size * 0.5
	_cross.position = center - _cross.size * 0.5
	if _cross_shadow != null:
		_cross_shadow.position = _cross.position


func _build_scope() -> void:
	_scope = Control.new()
	_scope.name = "Scope"
	_scope.visible = false
	_scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(_scope)
	add_child(_scope)
	var gap := 64.0
	var arm := 26.0
	var thick := 3.0
	# Four corners around the screen center. Positions are updated to the viewport.
	_layout_scope_marks(gap, arm, thick)
	call_deferred("_layout_scope")


func _layout_scope() -> void:
	_layout_scope_marks(64.0, 26.0, 3.0)


func _layout_scope_marks(gap: float, arm: float, thick: float) -> void:
	for child in _scope.get_children():
		child.queue_free()
	var view := get_viewport().get_visible_rect()
	var center := view.position + view.size * 0.5
	var corners: Array[Vector2] = [
		Vector2(-1, -1),
		Vector2(1, -1),
		Vector2(-1, 1),
		Vector2(1, 1),
	]
	for corner in corners:
		var origin := center + Vector2(corner.x * gap, corner.y * gap)
		var horizontal := ColorRect.new()
		horizontal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		horizontal.color = Color(1, 1, 1, 0.95)
		horizontal.size = Vector2(arm, thick)
		horizontal.position = origin + Vector2(0.0 if corner.x > 0.0 else -arm, -thick * 0.5)
		_scope.add_child(horizontal)
		var vertical := ColorRect.new()
		vertical.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vertical.color = Color(1, 1, 1, 0.95)
		vertical.size = Vector2(thick, arm)
		vertical.position = origin + Vector2(-thick * 0.5, 0.0 if corner.y > 0.0 else -arm)
		_scope.add_child(vertical)


func _build_tap_flash() -> void:
	_tap_flash = Control.new()
	_tap_flash.name = "PauseFlash"
	_tap_flash.visible = false
	_tap_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(_tap_flash)
	add_child(_tap_flash)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.07, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(dim)
	_tap_flash.add_child(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(center)
	_tap_flash.add_child(center)
	var title := _label(72)
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)


func _build_pause() -> void:
	_pause = Control.new()
	_pause.name = "Pause"
	_pause.visible = false
	_pause.mouse_filter = Control.MOUSE_FILTER_STOP
	_fill(_pause)
	add_child(_pause)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.07, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_fill(dim)
	_pause.add_child(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(center)
	_pause.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.14, 0.96)
	style.set_corner_radius_all(12)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 26
	style.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	var title_row := HBoxContainer.new()
	title_row.name = "TitleRow"
	title_row.add_theme_constant_override("separation", 12)
	column.add_child(title_row)
	var title := _label(36)
	title.text = "SETTINGS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	_add_combo_controls(title_row)

	_sens_label = _label(22)
	_sens_slider = _slider(FirstTrySettings.MIN_SENS, FirstTrySettings.MAX_SENS, 0.01)
	_ads_label = _label(22)
	_ads_slider = _slider(FirstTrySettings.MIN_ADS, FirstTrySettings.MAX_ADS, 0.01)
	_fov_label = _label(22)
	_fov_slider = _slider(FirstTrySettings.MIN_FOV, FirstTrySettings.MAX_FOV, 1.0)
	column.add_child(_sens_label)
	column.add_child(_sens_slider)
	column.add_child(_ads_label)
	column.add_child(_ads_slider)
	column.add_child(_fov_label)
	column.add_child(_fov_slider)
	_steady_flips = CheckButton.new()
	_steady_flips.name = "SteadyFlips"
	_steady_flips.text = "Steady flips (small nod, no full roll)"
	_steady_flips.add_theme_font_size_override("font_size", 22)
	column.add_child(_steady_flips)
	_add_sniper_volume(column)

	var keys := _label(18)
	keys.text = "WASD move    Mouse look    Space jump\nLMB fire    RMB hold ADS    Q swap    F inspect\nTab spawn map    R reset drop    Esc settings\n1-4 kit tricks (1 frontflip, 2 backflip)    B kit & tree\nG knife (click to throw)\nIn the air, Esc or Start is a menu tap (a PAUSE trick)"
	keys.add_theme_color_override("font_color", Color("#CBD5E1"))
	column.add_child(keys)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(buttons)
	var resume := _button("RESUME")
	resume.pressed.connect(func() -> void: set_paused(false))
	_spawn_map_button = _button("SPAWN MAP")
	_spawn_map_button.pressed.connect(_open_spawn_map)
	var quit := _button("QUIT")
	quit.pressed.connect(func() -> void: get_tree().quit())
	buttons.add_child(resume)
	buttons.add_child(_spawn_map_button)
	buttons.add_child(quit)
	var watch_row := HBoxContainer.new()
	watch_row.add_theme_constant_override("separation", 16)
	watch_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(watch_row)
	_watch_button = _button("WATCH REPLAY")
	_watch_button.custom_minimum_size = Vector2(240, 44)
	_watch_button.disabled = true
	_watch_button.pressed.connect(_watch_replay)
	watch_row.add_child(_watch_button)
	_kit_tree_button = _button("KIT & TREE")
	_kit_tree_button.name = "KitTreeButton"
	_kit_tree_button.custom_minimum_size = Vector2(240, 44)
	_kit_tree_button.visible = false
	_kit_tree_button.focus_mode = Control.FOCUS_NONE
	_kit_tree_button.pressed.connect(func() -> void: open_kit_tree("pause"))
	watch_row.add_child(_kit_tree_button)
	_main_menu_button = _button("MAIN MENU")
	_main_menu_button.name = "MainMenuButton"
	_main_menu_button.custom_minimum_size = Vector2(240, 44)
	_main_menu_button.visible = false
	_main_menu_button.focus_mode = Control.FOCUS_NONE
	_main_menu_button.pressed.connect(_on_main_menu_pressed)
	watch_row.add_child(_main_menu_button)
	_sync_spawn_map_button()

	_sens_slider.value_changed.connect(_on_sens_changed)
	_ads_slider.value_changed.connect(_on_ads_changed)
	_fov_slider.value_changed.connect(_on_fov_changed)
	_steady_flips.toggled.connect(_on_steady_flips_toggled)
	_combo_set.item_selected.connect(_on_combo_set_selected)
	_combo_volume_slider.value_changed.connect(_on_combo_volume_changed)
	_combo_volume_slider.drag_ended.connect(_on_combo_volume_released)
	_sniper_volume_slider.value_changed.connect(_on_sniper_volume_changed)
	_sniper_volume_slider.drag_ended.connect(_on_sniper_volume_released)


func _sync_sliders_from_settings() -> void:
	_building_ui = true
	_sens_slider.set_value_no_signal(FirstTrySettings.live.mouse_sensitivity)
	_ads_slider.set_value_no_signal(FirstTrySettings.live.ads_sensitivity_multiplier)
	_fov_slider.set_value_no_signal(FirstTrySettings.live.fov)
	if _steady_flips != null and FirstTrySettings.live != null:
		_steady_flips.set_pressed_no_signal(FirstTrySettings.live.steady_flips)
	if _combo_set != null and FirstTrySettings.live != null:
		_combo_set.select(1 if FirstTrySettings.live.combo_set == ComboSounds.SET_METAL else 0)
		_combo_volume_slider.set_value_no_signal(FirstTrySettings.live.combo_volume)
	if _sniper_volume_slider != null and FirstTrySettings.live != null:
		_sniper_volume_slider.set_value_no_signal(FirstTrySettings.live.sniper_volume)
	_refresh_slider_labels()
	_building_ui = false


func _on_sens_changed(value: float) -> void:
	if _building_ui:
		return
	FirstTrySettings.live.set_mouse_sensitivity(value)
	_refresh_slider_labels()


func _on_ads_changed(value: float) -> void:
	if _building_ui:
		return
	FirstTrySettings.live.set_ads_sensitivity_multiplier(value)
	_refresh_slider_labels()


func _on_fov_changed(value: float) -> void:
	if _building_ui:
		return
	FirstTrySettings.live.set_fov(value)
	_refresh_slider_labels()


func _on_steady_flips_toggled(pressed: bool) -> void:
	if _building_ui or FirstTrySettings.live == null:
		return
	FirstTrySettings.live.set_steady_flips(pressed)


## The combo sound controls sit in the title row, so the Settings panel is no taller and still fits a 720 px window.
func _add_combo_controls(row: HBoxContainer) -> void:
	var caption := _label(20)
	caption.text = "Combo sound"
	row.add_child(caption)
	_combo_set = OptionButton.new()
	_combo_set.name = "ComboSet"
	_combo_set.add_theme_font_size_override("font_size", 20)
	_combo_set.add_item("Vinyl scratch")
	_combo_set.add_item("Metal riff")
	row.add_child(_combo_set)
	_combo_volume_slider = _slider(0.0, 1.0, 0.05)
	_combo_volume_slider.name = "ComboVolume"
	_combo_volume_slider.custom_minimum_size = Vector2(200, 28)
	_combo_volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_combo_volume_slider)
	_combo_volume_label = _label(20)
	row.add_child(_combo_volume_label)


func _on_combo_set_selected(index: int) -> void:
	if _building_ui or FirstTrySettings.live == null:
		return
	FirstTrySettings.live.set_combo_set(ComboSounds.SET_METAL if index == 1 else ComboSounds.SET_SCRATCH)
	if _player != null:
		_player.play_combo_preview()


func _on_combo_volume_changed(value: float) -> void:
	if _building_ui or FirstTrySettings.live == null:
		return
	FirstTrySettings.live.set_combo_volume(value)
	_refresh_slider_labels()


## FT28A: the sniper volume shares the Steady flips row, so the Settings panel keeps its height and fits a 720 px window.
func _add_sniper_volume(column: VBoxContainer) -> void:
	var steady_index := _steady_flips.get_index()
	column.remove_child(_steady_flips)
	_sniper_row = HBoxContainer.new()
	_sniper_row.name = "SteadySniperRow"
	_sniper_row.add_theme_constant_override("separation", 12)
	column.add_child(_sniper_row)
	column.move_child(_sniper_row, steady_index)
	_steady_flips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sniper_row.add_child(_steady_flips)
	var caption := _label(20)
	caption.text = "Sniper volume"
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sniper_row.add_child(caption)
	_sniper_volume_slider = _slider(0.0, 1.0, 0.05)
	_sniper_volume_slider.name = "SniperVolume"
	_sniper_volume_slider.custom_minimum_size = Vector2(160, 28)
	_sniper_volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sniper_row.add_child(_sniper_volume_slider)
	_sniper_volume_label = _label(20)
	_sniper_volume_label.custom_minimum_size = Vector2(52, 0)
	_sniper_volume_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sniper_row.add_child(_sniper_volume_label)


func _on_sniper_volume_changed(value: float) -> void:
	if _building_ui or FirstTrySettings.live == null:
		return
	FirstTrySettings.live.set_sniper_volume(value)
	_refresh_slider_labels()


func _on_sniper_volume_released(_changed: bool) -> void:
	if _player != null:
		_player.play_sniper_preview()


func _on_combo_volume_released(_changed: bool) -> void:
	if _player != null:
		_player.play_combo_preview()


func _refresh_slider_labels() -> void:
	_sens_label.text = "Mouse sensitivity   %.2f deg/pixel    (0.05 – 2.50)" % _sens_slider.value
	_ads_label.text = "ADS sensitivity   %.2f    (0.20 – 1.50)" % _ads_slider.value
	_fov_label.text = "FOV   %d    (70 – 120)" % int(_fov_slider.value)
	if _combo_volume_label != null and _combo_volume_slider != null:
		_combo_volume_label.text = "%d%%" % roundi(_combo_volume_slider.value * 100.0)
	if _sniper_volume_label != null and _sniper_volume_slider != null:
		_sniper_volume_label.text = "%d%%" % roundi(_sniper_volume_slider.value * 100.0)


func _slider(min_value: float, max_value: float, step: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.custom_minimum_size = Vector2(600, 28)
	return slider


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(180, 44)
	return button


func _label(size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.88))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _fill(control: Control) -> void:
	control.set_anchors_preset(Control.PRESET_FULL_RECT)
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0
