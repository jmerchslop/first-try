extends SceneTree

## FT29A: Ruin Run (Map 2) hookup and the Shipyard / Ruin Run map picker on the title menu.

const SHIPYARD_SCENE := "res://scenes/maps/shipyard.tscn"
const RUIN_SCENE := "res://scenes/maps/ruin_run.tscn"
const RUIN_GLB := "res://assets/models/maps/ruin_run/ruin_run.glb"
const SAVE_PATH := "user://ft29a_character.cfg"
const SPAWNS: Array[Vector3] = [
	Vector3(4.0, 6.0, 12.25),
	Vector3(26.45, 16.5, -0.5),
	Vector3(6.0, 28.0, -15.0),
	Vector3(-9.0, 44.0, 0.0),
]
# Forward (-Z of the marker) for each spawn: north, west, south, east.
const SPAWN_FORWARD: Array[Vector3] = [
	Vector3(0, 0, -1),
	Vector3(-1, 0, 0),
	Vector3(0, 0, 1),
	Vector3(1, 0, 0),
]
const SPAWN_NAMES: PackedStringArray = ["RIVER WALL", "ROPE BRIDGE", "WATERFALL LEDGE", "TEMPLE SUMMIT"]
const DIFFICULTY: PackedStringArray = ["EASY", "MEDIUM", "HARD", "EXPERT"]
const TARGETS: Array[Vector3] = [
	Vector3(1.0, 1.5, -8.5),
	Vector3(4.0, 1.35, 2.0),
	Vector3(7.0, 2.3, -5.5),
	Vector3(9.0, 1.4, 6.0),
	Vector3(12.5, 1.8, -10.0),
	Vector3(14.5, 2.7, 0.5),
	Vector3(18.5, 1.5, -5.0),
	Vector3(20.0, 2.0, 6.5),
	Vector3(1.5, 1.9, 7.5),
]

const LIVE_FILES: PackedStringArray = ["user://settings.cfg", "user://profile.cfg", "user://character.cfg"]

var _passed := 0
var _failed := 0
var _map: Node
var _live_before := {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_remove(SAVE_PATH)
	_live_before = _snapshot_live()
	_test_project()
	_test_catalog()
	_map = (load(RUIN_SCENE) as PackedScene).instantiate()
	root.add_child(_map)
	for _i in 4:
		await physics_frame
	_test_model()
	_test_spawns()
	_test_targets_and_bounds()
	_test_surfaces()
	_test_ladders()
	await _test_floors()
	_test_look()
	await _test_teleport()
	root.remove_child(_map)
	_map.free()
	_map = null
	await process_frame
	await _test_arena_hides_map_button()
	await _test_switching()
	MainMenuPanel.force_settings_path = ""
	paused = false
	_remove(SAVE_PATH)
	_expect(_snapshot_live() == _live_before, "FT29A the live settings, profile and character files are left alone")
	print("FT29A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_project() -> void:
	_expect(str(ProjectSettings.get_setting("application/run/main_scene")) == SHIPYARD_SCENE, "FT29A the main scene is still the Shipyard")
	_expect(FileAccess.file_exists(RUIN_GLB) and ResourceLoader.exists(RUIN_GLB), "FT29A ruin_run.glb is in the project and imports")
	_expect(ResourceLoader.exists(RUIN_SCENE), "FT29A scenes/maps/ruin_run.tscn exists")


func _test_catalog() -> void:
	var ids := MapCatalog.ids()
	_expect(ids.size() == 2 and ids[0] == "shipyard" and ids[1] == "ruin_run", "FT29A the map list is Shipyard then Ruin Run")
	_expect(MapCatalog.DEFAULT_ID == "shipyard", "FT29A the default map is the Shipyard")
	_expect(MapCatalog.display_name("shipyard") == "SHIPYARD" and MapCatalog.display_name("ruin_run") == "RUIN RUN", "FT29A the picker names are SHIPYARD and RUIN RUN")
	_expect(MapCatalog.scene_path("shipyard") == SHIPYARD_SCENE and MapCatalog.scene_path("ruin_run") == RUIN_SCENE, "FT29A each map points at its scene")
	_expect(MapCatalog.id_for_scene(SHIPYARD_SCENE) == "shipyard" and MapCatalog.id_for_scene(RUIN_SCENE) == "ruin_run" and MapCatalog.id_for_scene("res://scenes/test_arena.tscn") == "", "FT29A scene paths map back to ids, the test arena is not a picker map")
	_expect(MapCatalog.next_id("shipyard") == "ruin_run" and MapCatalog.next_id("ruin_run") == "shipyard" and MapCatalog.next_id("nope") == "shipyard", "FT29A MAP cycles Shipyard -> Ruin Run -> Shipyard, unknown goes to Shipyard")
	_expect(MapCatalog.scene_path("nope") == SHIPYARD_SCENE and not MapCatalog.has("nope"), "FT29A an unknown map falls back to the Shipyard")


func _test_model() -> void:
	var model := _map.get_node_or_null("Model")
	_expect(model != null and model.scene_file_path == RUIN_GLB, "FT29A Model is the Ruin Run glb")
	_expect(_map.get_node_or_null("Player") is PlayerController and _map.get_node_or_null("HUD") is FirstTryHud, "FT29A Ruin Run has the Player and the HUD")
	var leftovers := 0
	for wanted in ["Spawn_1", "Spawn_4", "Target_1", "Target_9", "MinimapBounds"]:
		if model.find_child(wanted, true, false) != null:
			leftovers += 1
	_expect(leftovers == 0, "FT29A the glb spawn, target and bounds empties are consumed")


func _test_spawns() -> void:
	var points := _map.get_node_or_null("DropPoints")
	_expect(points != null and points.get_child_count() == 4, "FT29A Ruin Run has four drop points")
	var player := _map.get_node("Player") as PlayerController
	_expect(player.spawn_markers().size() == 4, "FT29A the player cached four Ruin Run spawns")
	for index in 4:
		var marker := points.get_node_or_null("Spawn_%d" % (index + 1)) as Marker3D
		var ok := marker != null and _near(marker.global_position, SPAWNS[index], 0.01)
		_expect(ok, "FT29A Spawn_%d stands at the Polycount feet %s" % [index + 1, SPAWNS[index]])
		if marker == null:
			continue
		var forward := -marker.global_transform.basis.z
		_expect(forward.distance_to(SPAWN_FORWARD[index]) < 0.01, "FT29A Spawn_%d faces out over the drop" % (index + 1))
		_expect(str(marker.get_meta("spawn_name", "")) == SPAWN_NAMES[index] and str(marker.get_meta("difficulty", "")) == DIFFICULTY[index], "FT29A Spawn_%d is %s %s" % [index + 1, SPAWN_NAMES[index], DIFFICULTY[index]])
	_expect(player.spawn_title(1) == "1  RIVER WALL 6M  EASY", "FT29A drop 1 reads RIVER WALL 6M EASY")
	_expect(player.spawn_title(2) == "2  ROPE BRIDGE 17M  MEDIUM", "FT29A drop 2 reads ROPE BRIDGE 17M MEDIUM")
	_expect(player.spawn_title(3) == "3  WATERFALL LEDGE 28M  HARD", "FT29A drop 3 reads WATERFALL LEDGE 28M HARD")
	_expect(player.spawn_title(4) == "4  TEMPLE SUMMIT 44M  EXPERT", "FT29A drop 4 reads TEMPLE SUMMIT 44M EXPERT")


func _test_targets_and_bounds() -> void:
	var targets := _map.get_node_or_null("Targets")
	_expect(targets != null and targets.get_child_count() == 9, "FT29A Ruin Run has nine target dummies")
	var placed := 0
	for index in 9:
		var dummy := targets.get_node_or_null("Target_%d" % (index + 1)) as TargetDummy
		if dummy != null and _near(dummy.global_position, TARGETS[index], 0.01):
			placed += 1
	_expect(placed == 9, "FT29A all nine dummies sit at the Polycount target centers")
	var grouped := 0
	for node in get_nodes_in_group("targets"):
		if _map.is_ancestor_of(node):
			grouped += 1
	_expect(grouped == 9, "FT29A the nine dummies are in the targets group the kill count reads")
	var bounds := _map.get_node_or_null("MinimapBounds")
	var lo := bounds.get_node_or_null("Min") as Node3D if bounds != null else null
	var hi := bounds.get_node_or_null("Max") as Node3D if bounds != null else null
	_expect(lo != null and hi != null and _near(lo.position, Vector3(-32, 0, -24), 0.01) and _near(hi.position, Vector3(32, 0, 24), 0.01), "FT29A MinimapBounds is 64 x 48 m")


func _test_surfaces() -> void:
	var wall := _tagged("wallbangable", "amber_thin")
	var rico := _tagged("ricochet", "ricochet_plate")
	_expect(wall.size() == 2 and wall.has("Wallbang_RuinNorth") and wall.has("Wallbang_RuinSouth"), "FT29A both amber Wallbang panels are tagged")
	_expect(rico.size() == 2 and rico.has("Ricochet_SkipStone") and rico.has("Ricochet_Obelisk"), "FT29A both Ricochet plates are tagged")


func _test_ladders() -> void:
	var specs := {
		"Ladder_TempleTerrace": [Vector3(-10.2, 0.3, -3.5), Vector3(1, 0, 0), 0.3, 6.5, 5.5],
		"Ladder_RiverWall": [Vector3(9.0, 0.3, 11.65), Vector3(0, 0, -1), 0.3, 7.0, 6.0],
	}
	var found := 0
	for node in get_nodes_in_group("grab_ladder"):
		if not _map.is_ancestor_of(node):
			continue
		var name := String(node.name)
		if not specs.has(name):
			continue
		var spec: Array = specs[name]
		var ladder := node as Node3D
		var ok: bool = _near(ladder.global_position, spec[0], 0.01) and (ladder.get_meta("outward") as Vector3).distance_to(spec[1]) < 0.001
		ok = ok and is_equal_approx(float(ladder.get_meta("y_min")), spec[2]) and is_equal_approx(float(ladder.get_meta("y_max")), spec[3]) and is_equal_approx(float(ladder.get_meta("hang_top_y")), spec[4])
		_expect(ok, "FT29A %s is a grab ladder with Polycount's spec" % name)
		found += 1
	_expect(found == 2, "FT29A Ruin Run has exactly two grab ladders")


func _test_floors() -> void:
	await physics_frame
	var space := (_map as Node3D).get_world_3d().direct_space_state
	for index in 4:
		var feet := SPAWNS[index]
		var query := PhysicsRayQueryParameters3D.create(feet + Vector3(0, 0.5, 0), feet - Vector3(0, 0.5, 0))
		query.exclude = [(_map.get_node("Player") as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(query)
		_expect(not hit.is_empty() and absf(float((hit["position"] as Vector3).y) - feet.y) < 0.05, "FT29A Spawn_%d stands on solid collision" % (index + 1))
	var ground := PhysicsRayQueryParameters3D.create(Vector3(10, 5, 0), Vector3(10, -5, 0))
	ground.exclude = [(_map.get_node("Player") as CollisionObject3D).get_rid()]
	var hit2 := space.intersect_ray(ground)
	_expect(not hit2.is_empty() and absf(float((hit2["position"] as Vector3).y)) < 0.6, "FT29A the basin floor has collision")


func _test_look() -> void:
	var env := (_map.get_node("WorldEnvironment") as WorldEnvironment).environment
	var mat := env.sky.sky_material as ProceduralSkyMaterial
	_expect(mat != null and mat.sky_top_color.g > mat.sky_top_color.r + 0.3 and mat.sky_top_color.b > mat.sky_top_color.r + 0.3, "FT29A the Ruin Run sky top is teal")
	_expect(mat.sky_horizon_color.r - mat.sky_horizon_color.b > 0.3, "FT29A the Ruin Run horizon is golden")
	_expect(env.fog_enabled and env.fog_density > 0.0 and env.fog_density <= 0.004, "FT29A Ruin Run has light distance haze")
	var sun := _map.get_node("Sun") as DirectionalLight3D
	_expect(sun.shadow_enabled and sun.light_color.r > sun.light_color.b + 0.3 and sun.rotation_degrees.x > -35.0 and sun.rotation_degrees.x < -20.0, "FT29A the sun is a low warm golden-hour light")
	var yard := (load(SHIPYARD_SCENE) as PackedScene).instantiate()
	var yard_env := (yard.get_node("WorldEnvironment") as WorldEnvironment).environment
	_expect(not is_equal_approx(yard_env.fog_density, env.fog_density) and yard_env.sky != env.sky, "FT29A Ruin Run has its own sky, Shipyard keeps its own")
	yard.free()


func _test_teleport() -> void:
	var player := _map.get_node("Player") as PlayerController
	for index in [4, 2]:
		player.teleport_to_drop(index)
		for _i in 3:
			await physics_frame
		_expect(player.get_clip().active_drop == index and player.global_position.distance_to(SPAWNS[index - 1]) < 0.6, "FT29A drop %d puts the player on the Ruin Run spawn" % index)


func _test_arena_hides_map_button() -> void:
	MainMenuPanel.force_main_menu_for_tests = true
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	for _i in 6:
		await process_frame
	var menu := (arena.get_node("HUD") as FirstTryHud).main_menu()
	_expect(menu != null and menu.map_button() != null and not menu.map_button().visible and menu.current_map_id() == "", "FT29A the test arena hides the MAP button")
	MainMenuPanel.force_main_menu_for_tests = false
	paused = false
	root.remove_child(arena)
	arena.free()
	await process_frame


func _test_switching() -> void:
	MainMenuPanel.force_settings_path = SAVE_PATH
	change_scene_to_file(SHIPYARD_SCENE)
	var hud := await _wait_for_scene(SHIPYARD_SCENE)
	_expect(hud != null, "FT29A the Shipyard loads as the current scene")
	if hud == null:
		return
	var menu := hud.main_menu()
	_expect(menu.is_open() and menu.current_map_id() == "shipyard", "FT29A the Shipyard opens on its title menu")
	var button := menu.map_button()
	_expect(button != null and button.visible and button.text == "MAP: SHIPYARD   >", "FT29A the title shows MAP: SHIPYARD")
	_expect(button.get_parent() == menu.play_button().get_parent() and button.get_index() == menu.play_button().get_index() + 1, "FT29A MAP sits right under PLAY RUN")
	_expect(_inside_view(button) and not _overlaps(button, menu.play_button()) and not _overlaps(button, menu.characters_button()), "FT29A MAP fits on screen without overlapping the other buttons")
	_expect(not hud.switch_map("shipyard") and not hud.switch_map("nope"), "FT29A switching to the same or an unknown map does nothing")
	button.pressed.emit()
	hud = await _wait_for_scene(RUIN_SCENE)
	_expect(hud != null and current_scene.scene_file_path == RUIN_SCENE, "FT29A MAP loads Ruin Run")
	if hud == null:
		return
	menu = hud.main_menu()
	_expect(menu.is_open() and menu.current_map_id() == "ruin_run" and menu.map_button().text == "MAP: RUIN RUN   >", "FT29A Ruin Run opens on its title menu showing MAP: RUIN RUN")
	_expect(root.get_children().filter(func(n: Node) -> bool: return n.scene_file_path == SHIPYARD_SCENE).is_empty(), "FT29A the Shipyard is gone after the switch")
	# Play a run on Ruin Run: PLAY RUN, through the kit screen if it shows, then drop 3.
	menu.play_button().pressed.emit()
	await process_frame
	for child in hud.get_children():
		if child is PreRunPanel and (child as PreRunPanel).is_open():
			(child as PreRunPanel).drop_in()
	await process_frame
	var picker := hud.spawn_picker()
	_expect(picker.is_open(), "FT29A PLAY RUN on Ruin Run opens the spawn map")
	picker.choose(3)
	for _i in 8:
		await physics_frame
	var player := current_scene.get_node("Player") as PlayerController
	_expect(not paused and player.get_clip().active_drop == 3 and player.global_position.distance_to(SPAWNS[2]) < 0.6 and player.drop_label() == "3  WATERFALL LEDGE 28M  HARD", "FT29A drop 3 starts the run on the Waterfall Ledge")
	_expect(not player.quota_run_enabled() or player.quota_run().hud_line() != "", "FT29A the Like Quota run is live on Ruin Run")
	_expect(hud.go_to_main_menu() and hud.main_menu().is_open(), "FT29A the main menu opens again from Ruin Run")
	hud.main_menu().map_button().pressed.emit()
	hud = await _wait_for_scene(SHIPYARD_SCENE)
	_expect(hud != null and hud.main_menu().is_open() and hud.main_menu().map_button().text == "MAP: SHIPYARD   >", "FT29A MAP switches back to the Shipyard")
	if hud != null:
		var yard_player := current_scene.get_node("Player") as PlayerController
		_expect(yard_player.spawn_title(4) == "4  BOOM 38M  EXPERT", "FT29A the Shipyard drops are unchanged after switching back")


func _wait_for_scene(path: String) -> FirstTryHud:
	for _i in 60:
		await process_frame
		var scene := current_scene
		if scene != null and scene.scene_file_path == path and scene.get_node_or_null("HUD") != null:
			var hud := scene.get_node("HUD") as FirstTryHud
			if hud.main_menu() != null and hud.main_menu().is_open():
				return hud
	return null


func _inside_view(control: Control) -> bool:
	var rect := control.get_global_rect()
	return rect.position.x >= 0.0 and rect.position.y >= 0.0 and rect.end.x <= 1280.0 and rect.end.y <= 720.0


func _overlaps(a: Control, b: Control) -> bool:
	return a.get_global_rect().intersects(b.get_global_rect())


func _tagged(group_name: String, kind: String) -> PackedStringArray:
	var names := PackedStringArray()
	for node in get_nodes_in_group(group_name):
		if not _map.is_ancestor_of(node) or str(node.get_meta("surface_kind", "")) != kind:
			continue
		names.append(String(node.get_parent().name))
	return names


func _near(a: Vector3, b: Vector3, tolerance: float) -> bool:
	return a.distance_to(b) <= tolerance


func _snapshot_live() -> Dictionary:
	var out := {}
	for path in LIVE_FILES:
		out[path] = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "<missing>"
	return out


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
