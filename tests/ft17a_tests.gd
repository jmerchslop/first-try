extends SceneTree

## Gloved hands ride on the rifle, and the body only casts a shadow.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_files()
	_test_body_file()
	_test_arms_file()
	_test_fallbacks()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	for _i in 8:
		await physics_frame
	_test_body_on_player()
	_test_arms_on_rifle()
	_test_visibility()
	_test_yaw()
	print("FT17A_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_files() -> void:
	var body := FileAccess.open(PlayerController.PLAYER_BODY_PATH, FileAccess.READ)
	var arms := FileAccess.open(PlayerController.PLAYER_ARMS_PATH, FileAccess.READ)
	_expect(body != null and body.get_length() == 880188, "FT17A the body glb is 880188 bytes")
	_expect(arms != null and arms.get_length() == 501572, "FT17A the arms glb is 501572 bytes")
	if body != null:
		body.close()
	if arms != null:
		arms.close()


func _test_body_file() -> void:
	var body := PlayerController.player_body_from(PlayerController.PLAYER_BODY_PATH)
	var skeleton := _skeleton(body)
	var mesh_node := body.find_child("Player_Body", true, false) as MeshInstance3D
	var eye := body.get_node_or_null("EyeAnchor") as Node3D
	var aabb := mesh_node.mesh.get_aabb() if mesh_node != null and mesh_node.mesh != null else AABB()
	_expect(body.name == "PlayerBody" and skeleton != null and skeleton.get_bone_count() == 51, "FT17A the body is PlayerBody with 51 bones")
	_expect(mesh_node != null and absf(aabb.size.y - 1.85) <= 0.02 and absf(aabb.position.y) <= 0.02, "FT17A the body mesh is about 1.85 m tall with its feet at y = 0")
	var eye_at := eye.position if eye != null else Vector3.INF
	_expect(eye != null and eye_at.distance_to(Vector3(0.0, 1.6437, -0.0925)) <= 0.01, "FT17A EyeAnchor sits at the model's eyes (%s)" % eye_at)
	body.free()


func _test_arms_file() -> void:
	var anchor := _file_anchor()
	var arms := PlayerController.player_arms_from(PlayerController.PLAYER_ARMS_PATH)
	var skeleton := _skeleton(arms)
	_expect(arms != null and arms.name == "PlayerArms" and skeleton != null and skeleton.get_bone_count() == 38, "FT17A the arms are PlayerArms with 38 bones")
	_expect(arms.get_node_or_null(PlayerController.PLAYER_ARMS_ANCHOR_NODE) == null, "FT17A GunAnchor_Sniper is removed from the arms")
	_expect(arms.transform.is_equal_approx(anchor.affine_inverse()), "FT17A the arms transform is the inverse of the gun anchor")
	arms.free()


func _test_fallbacks() -> void:
	_expect(PlayerController.player_arms_from("res://assets/models/characters/missing_arms.glb") == null, "FT17A a missing arms file returns null")
	var grey := PlayerController.player_body_from("res://assets/models/characters/missing_body.glb")
	var capsule := grey.get_node_or_null("Body_Capsule") as MeshInstance3D
	_expect(grey.name == "PlayerBody" and capsule != null and capsule.mesh is CapsuleMesh, "FT17A a missing body file is a grey capsule")
	grey.free()


func _test_body_on_player() -> void:
	var body := _player.player_body_node()
	var capsule := _player_capsule()
	_expect(body != null and body.get_parent() == _player and body.position.is_equal_approx(Vector3.ZERO), "FT17A the shadow body is a child of the player at the origin")
	_expect(_shadows_only(body) and not _has_collision(body), "FT17A every body mesh is shadows-only and the body has no collision")
	_expect(capsule != null and is_equal_approx(capsule.radius, 0.4) and is_equal_approx(capsule.height, 1.8), "FT17A the player capsule is still radius 0.4 and height 1.8")


func _test_arms_on_rifle() -> void:
	var rifle := _player.get_node("CameraPivot/Camera3D/Rifle") as Node3D
	var arms := _player.player_arms_node()
	var anchor := _file_anchor().affine_inverse().origin + PlayerController.PLAYER_ARMS_OFFSET
	_expect(arms != null and arms.get_parent() == rifle, "FT17A the arms are a child of the Rifle node")
	_expect(_viewmodel_flags(arms), "FT17A the arms use the 50 degree viewmodel material and cast no shadow")
	_expect(arms.position.is_equal_approx(anchor), "FT17A the arms sit on the anchor inverse plus the offset")
	_expect(rifle.position.is_equal_approx(PlayerController.VIEWMODEL_POSITION), "FT17A the rifle is still at VIEWMODEL_POSITION")


func _test_visibility() -> void:
	var arms := _player.player_arms_node()
	_expect(arms.is_visible_in_tree(), "FT17A the arms are visible at the start")
	_player.set_ads_held(true)
	_expect(not arms.is_visible_in_tree(), "FT17A the arms hide while aiming")
	_player.set_ads_held(false)
	_expect(arms.is_visible_in_tree(), "FT17A the arms come back when aiming stops")
	_player.swap_pressed()
	_player.tick_swap(0.15)
	_expect(not arms.is_visible_in_tree(), "FT17A the arms hide with the rifle while the pistol is out")


func _test_yaw() -> void:
	_player.rotation = Vector3.ZERO
	_player.force_update_transform()
	var body := _player.player_body_node()
	var before := -body.global_transform.basis.z
	_player.rotate_y(deg_to_rad(90.0))
	_player.force_update_transform()
	var after := -body.global_transform.basis.z
	_expect(before.normalized().is_equal_approx(Vector3(0.0, 0.0, -1.0)) and after.normalized().is_equal_approx(Vector3(-1.0, 0.0, 0.0)), "FT17A turning 90 degrees swings the body from -Z to -X")


func _file_anchor() -> Transform3D:
	var packed := load(PlayerController.PLAYER_ARMS_PATH) as PackedScene
	var imported := packed.instantiate()
	var anchor := imported.get_node("PlayerArms/GunAnchor_Sniper") as Node3D
	var xform := anchor.transform
	imported.free()
	return xform


func _skeleton(root: Node) -> Skeleton3D:
	return root.find_child("Skeleton3D", true, false) as Skeleton3D


func _player_capsule() -> CapsuleShape3D:
	for node in _player.find_children("*", "CollisionShape3D", true, false):
		var shape := (node as CollisionShape3D).shape
		if shape is CapsuleShape3D:
			return shape as CapsuleShape3D
	return null


func _shadows_only(node: Node) -> bool:
	if node is GeometryInstance3D and (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	for child in node.get_children():
		if not _shadows_only(child):
			return false
	return true


func _has_collision(node: Node) -> bool:
	if node is CollisionObject3D:
		return true
	for child in node.get_children():
		if _has_collision(child):
			return true
	return false


func _viewmodel_flags(node: Node) -> bool:
	var saw := false
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return false
		if mesh.mesh != null:
			for surface in mesh.mesh.get_surface_count():
				var mat := mesh.get_surface_override_material(surface) as BaseMaterial3D
				if mat == null or not mat.use_fov_override or not is_equal_approx(mat.fov_override, PlayerController.VIEWMODEL_FOV):
					return false
				saw = true
	for child in node.get_children():
		if not _viewmodel_flags(child):
			return false
	return saw or node.get_child_count() > 0 and _has_mesh(node)


func _has_mesh(node: Node) -> bool:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return true
	for child in node.get_children():
		if _has_mesh(child):
			return true
	return false


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
