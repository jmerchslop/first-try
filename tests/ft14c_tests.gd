extends SceneTree

## Polycount's throwing knife replaces the greybox in the hand and in the world.

const VIEWMODEL := "res://assets/models/gadgets/throwing_knife_viewmodel.glb"
const WORLD := "res://assets/models/gadgets/throwing_knife_world.glb"

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_files()
	_test_viewmodel_file()
	_test_world_file()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	for _i in 8:
		await physics_frame
	_test_equipped()
	await _test_stuck()
	print("FT14C_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_files() -> void:
	_expect(FileAccess.file_exists(VIEWMODEL) and FileAccess.file_exists(WORLD), "FT14C both knife files are in the project")
	_expect(FileAccess.get_file_as_bytes(VIEWMODEL).size() == 49840 and FileAccess.get_file_as_bytes(WORLD).size() == 24312, "FT14C the knife files keep Polycount's byte sizes")


func _test_viewmodel_file() -> void:
	var knife := PlayerController.gadget_viewmodel_from(VIEWMODEL)
	_arena_holder(knife)
	var names := _child_names(knife)
	var tip := _find_named(knife, "KnifeTip")
	var tip_local := knife.to_local(tip.global_position) if tip != null else Vector3(999, 999, 999)
	_expect(knife.name == "KnifeViewmodel" and _has_all(names, ["Knife_Blade", "Knife_Guard", "Knife_Handle", "Knife_Wrap", "Knife_Pommel", "KnifeGrip", "KnifeTip"]), "FT14C the viewmodel root is KnifeViewmodel with the real parts")
	_expect(tip != null and tip_local.distance_to(Vector3(0, 0, -0.197)) < 0.01, "FT14C KnifeTip is near (0, 0, -0.197) (%s)" % tip_local)
	knife.free()


func _test_world_file() -> void:
	var knife := ThrownKnife.model_from(WORLD)
	_arena_holder(knife)
	var grip := _find_named(knife, "KnifeGrip")
	var grip_local := knife.to_local(grip.global_position) if grip != null else Vector3(999, 999, 999)
	_expect(knife.name == "KnifeWorld" and grip != null and grip_local.distance_to(Vector3(0, 0, 0.197)) < 0.01, "FT14C KnifeWorld has KnifeGrip near (0, 0, 0.197) (%s)" % grip_local)
	knife.free()


func _test_equipped() -> void:
	var knife := _player.get_node("CameraPivot/Camera3D/Gadget/KnifeViewmodel") as Node3D
	var names := _child_names(knife)
	_expect(_has_all(names, ["Knife_Wrap", "Knife_Pommel", "KnifeGrip", "KnifeTip"]) and not _has_all(names, ["greybox"]), "FT14C the equipped knife uses Polycount's meshes")


func _test_stuck() -> void:
	var knife := ThrownKnife.new()
	_arena.add_child(knife)
	var start := Vector3(10.0, 3.5, 2.0)
	knife.launch(start, Vector3.RIGHT, 9.8, _player.get_rid())
	var guard := 0
	while knife.is_flying() and guard < 180:
		knife.step(1.0 / 60.0)
		guard += 1
	var grip := _find_named(knife, "KnifeGrip")
	var into := knife.global_position - knife.hit_point
	var grip_side := grip.global_position - knife.hit_point if grip != null else Vector3.ZERO
	_expect(knife.is_stuck() and into.dot(Vector3.RIGHT) > 0.0 and grip != null and grip_side.dot(Vector3.RIGHT) < 0.0, "FT14C the tip is in the wall and the grip sticks out (%s / %s)" % [into, grip_side])
	knife.free()


func _arena_holder(node: Node) -> void:
	if _arena == null:
		_arena = Node3D.new()
		root.add_child(_arena)
	_arena.add_child(node)


func _child_names(node: Node) -> PackedStringArray:
	var names := PackedStringArray()
	_collect_names(node, names)
	return names


func _collect_names(node: Node, names: PackedStringArray) -> void:
	names.append(String(node.name))
	for child in node.get_children():
		_collect_names(child, names)


func _has_all(names: PackedStringArray, wanted: Array) -> bool:
	for item in wanted:
		if not names.has(String(item)):
			return false
	return true


func _find_named(node: Node, wanted: String) -> Node3D:
	if String(node.name) == wanted and node is Node3D:
		return node as Node3D
	for child in node.get_children():
		var found := _find_named(child, wanted)
		if found != null:
			return found
	return null


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
