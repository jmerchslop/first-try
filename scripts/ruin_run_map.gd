extends Node3D

## Ruin Run play map (Map 2). Same contract as shipyard_map.gd: the glb supplies collision and the special empties,
## and this script turns them into the drop points, targets, minimap bounds, surface tags and ladders the player reads.

const TARGET_SCENE := preload("res://scenes/target.tscn")

const SPAWN_NAMES: PackedStringArray = ["RIVER WALL", "ROPE BRIDGE", "WATERFALL LEDGE", "TEMPLE SUMMIT"]
const SPAWN_DIFFICULTY: PackedStringArray = ["EASY", "MEDIUM", "HARD", "EXPERT"]

# Low golden-hour sun from the south-east, so the temple's east face and the basin are lit.
const SUN_ROTATION_DEGREES := Vector3(-28.0, 40.0, 0.0)
const SKY_FILL_ROTATION_DEGREES := Vector3(-55.0, -140.0, 0.0)

# Specs from Polycount's handoff (notes/ruin_run.md). The rails have no collision; the wall behind them does.
const LADDERS := {
	"Ladder_TempleTerrace": {
		"outward": Vector3(1, 0, 0),
		"y_min": 0.3,
		"y_max": 6.5,
		"hang_top_y": 5.5,
	},
	"Ladder_RiverWall": {
		"outward": Vector3(0, 0, -1),
		"y_min": 0.3,
		"y_max": 7.0,
		"hang_top_y": 6.0,
	},
}

var _model: Node


func _ready() -> void:
	_model = get_node("Model")
	_build_spawns()
	_build_bounds()
	_build_targets()
	_tag_surfaces("Wallbang_", "wallbangable", "amber_thin")
	_tag_surfaces("Ricochet_", "ricochet", "ricochet_plate")
	_tag_ladders()
	_aim_lights()
	var player := get_node("Player") as PlayerController
	player.boot()


func _aim_lights() -> void:
	var sun := get_node("Sun") as DirectionalLight3D
	sun.rotation_degrees = SUN_ROTATION_DEGREES
	var fill := get_node_or_null("SkyFill") as DirectionalLight3D
	if fill != null:
		fill.rotation_degrees = SKY_FILL_ROTATION_DEGREES


func _build_spawns() -> void:
	var points := Node3D.new()
	points.name = "DropPoints"
	add_child(points)
	for index in 4:
		var wanted := "Spawn_%d" % (index + 1)
		var empty := _find_exact(wanted)
		var marker := Marker3D.new()
		marker.name = wanted
		points.add_child(marker)
		if empty != null:
			marker.global_transform = empty.global_transform
			empty.free()
		marker.set_meta("spawn_name", SPAWN_NAMES[index])
		marker.set_meta("difficulty", SPAWN_DIFFICULTY[index])


func _build_bounds() -> void:
	var source := _find_exact("MinimapBounds")
	var bounds := Node3D.new()
	bounds.name = "MinimapBounds"
	add_child(bounds)
	for corner_name in ["Min", "Max"]:
		var corner := Node3D.new()
		corner.name = corner_name
		bounds.add_child(corner)
		if source != null:
			var empty := _child_named(source, corner_name)
			if empty != null:
				corner.position = empty.global_position
			else:
				push_error("Ruin Run missing MinimapBounds/%s" % corner_name)
	if source != null:
		source.free()


func _build_targets() -> void:
	var targets := Node3D.new()
	targets.name = "Targets"
	add_child(targets)
	for index in 9:
		var wanted := "Target_%d" % (index + 1)
		var empty := _find_exact(wanted)
		var dummy := TARGET_SCENE.instantiate() as TargetDummy
		dummy.name = wanted
		targets.add_child(dummy)
		if empty != null:
			dummy.global_position = empty.global_position
			empty.free()


func _tag_surfaces(prefix: String, group_name: String, surface_kind: String) -> void:
	for node in _find_prefix(prefix):
		var body := _collision_body(node)
		if body == null:
			push_error("Ruin Run missing collision body on %s" % node.name)
			continue
		body.add_to_group(group_name)
		body.set_meta("surface_kind", surface_kind)


func _tag_ladders() -> void:
	for ladder_name in LADDERS:
		var ladder := _find_exact(ladder_name)
		if ladder == null:
			continue
		var spec: Dictionary = LADDERS[ladder_name]
		ladder.add_to_group("grab_ladder")
		ladder.set_meta("outward", spec["outward"])
		ladder.set_meta("y_min", spec["y_min"])
		ladder.set_meta("y_max", spec["y_max"])
		ladder.set_meta("hang_top_y", spec["hang_top_y"])


func _collision_body(node: Node) -> StaticBody3D:
	if node is StaticBody3D:
		return node as StaticBody3D
	for child in node.get_children():
		if child is StaticBody3D:
			return child as StaticBody3D
	return null


func _find_exact(wanted: String) -> Node:
	var found := _search(_model, wanted, false)
	if found.is_empty():
		push_error("Ruin Run missing %s" % wanted)
		return null
	return found[0]


func _find_prefix(prefix: String) -> Array[Node]:
	return _search(_model, prefix, true)


func _search(node: Node, wanted: String, prefix: bool) -> Array[Node]:
	var found: Array[Node] = []
	_walk(node, wanted, prefix, found)
	return found


func _walk(node: Node, wanted: String, prefix: bool, found: Array[Node]) -> void:
	var stripped := _stripped_name(String(node.name))
	var hit := stripped.begins_with(wanted) if prefix else stripped == wanted
	if hit:
		found.append(node)
	for child in node.get_children():
		_walk(child, wanted, prefix, found)


func _child_named(parent: Node, wanted: String) -> Node:
	for child in parent.get_children():
		if _stripped_name(String(child.name)) == wanted:
			return child
	return null


func _stripped_name(node_name: String) -> String:
	if node_name.ends_with("-colonly"):
		return node_name.substr(0, node_name.length() - 8)
	if node_name.ends_with("-col"):
		return node_name.substr(0, node_name.length() - 4)
	return node_name
