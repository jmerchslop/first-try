class_name MapCatalog
extends RefCounted

## The playable maps, in picker order. Shipyard is the default and stays the main scene.

const DEFAULT_ID := "shipyard"

const MAPS: Array[Dictionary] = [
	{
		"id": "shipyard",
		"display_name": "SHIPYARD",
		"scene_path": "res://scenes/maps/shipyard.tscn",
	},
	{
		"id": "ruin_run",
		"display_name": "RUIN RUN",
		"scene_path": "res://scenes/maps/ruin_run.tscn",
	},
]


static func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for entry in MAPS:
		out.append(str(entry["id"]))
	return out


static func has(id: String) -> bool:
	return ids().has(id)


static func get_map(id: String) -> Dictionary:
	for entry in MAPS:
		if str(entry["id"]) == id:
			return entry
	return MAPS[0]


static func display_name(id: String) -> String:
	return str(get_map(id)["display_name"])


static func scene_path(id: String) -> String:
	return str(get_map(id)["scene_path"])


## The map id for a scene path, or "" when the scene is not a picker map (the test arena).
static func id_for_scene(path: String) -> String:
	for entry in MAPS:
		if str(entry["scene_path"]) == path:
			return str(entry["id"])
	return ""


## The next map in picker order. An unknown id gives the default.
static func next_id(id: String) -> String:
	var list := ids()
	var index := list.find(id)
	if index < 0:
		return DEFAULT_ID
	return list[(index + 1) % list.size()]
