class_name CharacterRoster
extends RefCounted

## The playable creators. A slot unlocks itself once both of its model files exist.

const DEFAULT_ID := "arcade_ace"
const LIVE_PATH := "user://character.cfg"
const SECTION := "character"
const COMING_SOON_TEXT := "COMING SOON - DROP .GLB TO UNLOCK"

# Tests point a slot at stand-in files. Real play leaves this empty.
static var path_overrides_for_tests := {}


static func all() -> Array:
	return [
		{
			"id": "arcade_ace",
			"display_name": "ARCADE ACE",
			"tagline": "The original trickshot creator.",
			"accent_color": Color(0.96, 0.62, 0.04),
			"body_glb_path": "res://assets/models/characters/player_body.glb",
			"arms_glb_path": "res://assets/models/characters/player_arms_viewmodel.glb",
		},
		{
			"id": "character_2",
			"display_name": "NEW CHALLENGER",
			"tagline": "A new creator is on the way.",
			"accent_color": Color(0.93, 0.29, 0.6),
			"body_glb_path": "res://assets/models/characters/character_2_body.glb",
			"arms_glb_path": "res://assets/models/characters/character_2_arms_viewmodel.glb",
		},
	]


static func ids() -> PackedStringArray:
	var names := PackedStringArray()
	for entry in all():
		names.append(str(entry["id"]))
	return names


static func has(id: String) -> bool:
	for entry in all():
		if str(entry["id"]) == id:
			return true
	return false


static func get_character(id: String) -> Dictionary:
	for entry in all():
		if str(entry["id"]) == id:
			return entry
	return all()[0]


static func body_path(id: String) -> String:
	return _raw_path(id, "body", "body_glb_path")


static func arms_path(id: String) -> String:
	return _raw_path(id, "arms", "arms_glb_path")


static func is_ready(id: String) -> bool:
	if not has(id):
		return false
	return ResourceLoader.exists(body_path(id)) and ResourceLoader.exists(arms_path(id))


static func resolve_id(id: String) -> String:
	if is_ready(id):
		return id
	return DEFAULT_ID


static func body_path_for(id: String) -> String:
	return body_path(resolve_id(id))


static func arms_path_for(id: String) -> String:
	return arms_path(resolve_id(id))


static func load_selected(path: String = LIVE_PATH) -> String:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return DEFAULT_ID
	return resolve_id(str(file.get_value(SECTION, "selected_id", DEFAULT_ID)))


static func save_selected(id: String, path: String = LIVE_PATH) -> bool:
	if not is_ready(id):
		return false
	var file := ConfigFile.new()
	file.set_value(SECTION, "selected_id", id)
	return file.save(path) == OK


static func _raw_path(id: String, override_key: String, field: String) -> String:
	if path_overrides_for_tests.has(id):
		var spec: Dictionary = path_overrides_for_tests[id]
		if spec.has(override_key):
			return str(spec[override_key])
	return str(get_character(id)[field])
