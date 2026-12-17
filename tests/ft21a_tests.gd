extends SceneTree

## Shipyard lighting only. Rooftop Relay keeps the old sky.

const MODEL_PATH := "res://assets/models/maps/shipyard/shipyard.glb"

var _passed := 0
var _failed := 0
var _yard: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_project()
	_test_rooftop()
	_yard = (load("res://scenes/maps/shipyard.tscn") as PackedScene).instantiate()
	root.add_child(_yard)
	await process_frame
	_test_sky()
	_test_environment()
	_test_sun()
	_test_fill()
	_test_budget()
	_test_gameplay()
	print("FT21A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_project() -> void:
	_expect(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "forward_plus", "FT21A the renderer is still forward_plus")
	_expect(str(ProjectSettings.get_setting("application/run/main_scene")) == "res://scenes/maps/shipyard.tscn", "FT21A the main scene is still the Shipyard")


func _test_rooftop() -> void:
	var arena := (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	var env := (arena.get_node("WorldEnvironment") as WorldEnvironment).environment
	_expect(env.tonemap_mode == Environment.TONE_MAPPER_FILMIC and not env.fog_enabled and not env.glow_enabled, "FT21A Rooftop Relay is still Filmic with fog and glow off")
	arena.free()


func _test_sky() -> void:
	var env := _environment()
	var sky := env.sky
	var mat := sky.sky_material as ProceduralSkyMaterial
	_expect(env.background_mode == Environment.BG_SKY and mat != null, "FT21A the background is a procedural sky")
	_expect(mat.sky_top_color.b - mat.sky_top_color.r > 0.4, "FT21A the sky top is blue")
	_expect(mat.sky_horizon_color.r - mat.sky_horizon_color.b > 0.2, "FT21A the horizon is warm gold")
	_expect(mat.ground_bottom_color.b > mat.ground_bottom_color.r and mat.ground_bottom_color.g > mat.ground_bottom_color.r, "FT21A the ground bottom is deep sea teal")
	_expect(mat.ground_horizon_color.b > mat.ground_horizon_color.r, "FT21A the ground horizon is blue")
	_expect(is_equal_approx(mat.sun_angle_max, 30.0) and is_equal_approx(mat.sun_curve, 0.12), "FT21A the sun disc is 30 degrees with curve 0.12")
	_expect(is_equal_approx(mat.sky_curve, 0.12) and is_equal_approx(mat.ground_curve, 0.06), "FT21A the sky and ground curves stay shallow")


func _test_environment() -> void:
	var env := _environment()
	_expect(env.tonemap_mode == Environment.TONE_MAPPER_ACES and is_equal_approx(env.tonemap_exposure, 0.9), "FT21A tonemap is ACES at exposure 0.9")
	_expect(env.ambient_light_source == Environment.AMBIENT_SOURCE_SKY and is_equal_approx(env.ambient_light_energy, 0.75) and is_equal_approx(env.ambient_light_sky_contribution, 0.7) and env.ambient_light_color.b > env.ambient_light_color.r, "FT21A ambient is a cool sky fill at energy 0.75")
	var kept := exp(-env.fog_density * 60.0)
	_expect(env.fog_enabled and env.fog_density > 0.0 and env.fog_density <= 0.0015 and is_equal_approx(env.fog_sky_affect, 0.0) and is_equal_approx(env.fog_aerial_perspective, 0.35) and kept >= 0.9, "FT21A fog is a light haze that leaves the sky crisp")
	_expect(not env.volumetric_fog_enabled and not env.ssao_enabled and not env.sdfgi_enabled and not env.ssr_enabled, "FT21A volumetric fog, SSAO, SDFGI and SSR stay off")
	_expect(env.glow_enabled and env.glow_hdr_threshold >= 1.0 and env.glow_intensity <= 0.5 and is_equal_approx(env.glow_bloom, 0.0), "FT21A glow only catches real highlights")
	_expect(env.adjustment_enabled and is_equal_approx(env.adjustment_saturation, 1.15) and is_equal_approx(env.adjustment_brightness, 1.0) and is_equal_approx(env.adjustment_contrast, 1.0), "FT21A saturation is 1.15 with brightness and contrast at 1")


func _test_sun() -> void:
	var sun := _yard.get_node("Sun") as DirectionalLight3D
	_expect(sun.shadow_enabled, "FT21A the sun casts shadows")
	_expect(sun.light_color.r > sun.light_color.b + 0.2 and sun.light_color.g > sun.light_color.b, "FT21A the sun is warm")
	_expect(is_equal_approx(sun.light_energy, 1.5) and is_equal_approx(sun.shadow_bias, 0.06) and is_equal_approx(sun.directional_shadow_max_distance, 140.0), "FT21A the sun energy is 1.5, bias 0.06, and shadow distance 140")
	_expect(sun.rotation_degrees.is_equal_approx(Vector3(-38.0, -32.0, 0.0)), "FT21A the sun sits at -38, -32, 0")
	_expect(sun.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY, "FT21A the sun still draws the sky disc")


func _test_fill() -> void:
	var fill := _yard.get_node_or_null("SkyFill") as DirectionalLight3D
	_expect(fill != null and not fill.shadow_enabled, "FT21A SkyFill exists and casts no shadows")
	_expect(fill.light_color.b > fill.light_color.r + 0.3, "FT21A SkyFill is cool blue")
	_expect(is_equal_approx(fill.light_energy, 0.3) and is_equal_approx(fill.light_specular, 0.0), "FT21A SkyFill energy is 0.3 with no specular")
	_expect(fill.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_ONLY, "FT21A SkyFill is light only")
	var sun := _yard.get_node("Sun") as DirectionalLight3D
	var sun_dir := _light_direction(sun)
	var fill_dir := _light_direction(fill)
	var sun_flat := Vector2(sun_dir.x, sun_dir.z).normalized()
	var fill_flat := Vector2(fill_dir.x, fill_dir.z).normalized()
	_expect(sun_dir.y < 0.0 and fill_dir.y < 0.0 and sun_flat.dot(fill_flat) < -0.9, "FT21A both lights point down from opposite sides")


func _test_budget() -> void:
	var directional := 0
	var other := 0
	for node in _yard.find_children("*", "Light3D", true, false):
		if node is DirectionalLight3D:
			directional += 1
		else:
			other += 1
	_expect(directional == 2 and other == 0, "FT21A the Shipyard has two directional lights and no other lights")


func _test_gameplay() -> void:
	_expect(_yard.get_node("Targets").get_child_count() == 9, "FT21A Targets still has 9 children")
	_expect(get_nodes_in_group("wallbangable").size() == 3 and get_nodes_in_group("ricochet").size() == 1, "FT21A wallbang and ricochet groups are unchanged")
	_expect(_yard.get_node("DropPoints").get_child_count() == 4, "FT21A DropPoints still has 4 children")
	_expect(_yard.get_node("Model").scene_file_path == MODEL_PATH, "FT21A Model is still the shipyard glb")


func _environment() -> Environment:
	return (_yard.get_node("WorldEnvironment") as WorldEnvironment).environment


func _light_direction(light: DirectionalLight3D) -> Vector3:
	return -light.global_transform.basis.z


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
