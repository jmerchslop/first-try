extends SceneTree

## The gloves sit on the sniper. The extra downward nudge stays at zero.

var _passed := 0
var _failed := 0
var _arena: Node
var _player: PlayerController


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 0
	_test_offset()
	_arena = (load("res://scenes/test_arena.tscn") as PackedScene).instantiate()
	root.add_child(_arena)
	_player = _arena.get_node("Player") as PlayerController
	for _i in 8:
		await physics_frame
	_test_anchor()
	_test_hands()
	print("FT17A2_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_offset() -> void:
	_expect(PlayerController.PLAYER_ARMS_OFFSET.is_equal_approx(Vector3.ZERO), "FT17A2 the arms offset is zero")


func _test_anchor() -> void:
	var packed := load(PlayerController.PLAYER_ARMS_PATH) as PackedScene
	var imported := packed.instantiate()
	var anchor := (imported.get_node("PlayerArms/GunAnchor_Sniper") as Node3D).transform.affine_inverse()
	imported.free()
	var arms := _player.player_arms_node()
	_expect(arms.position.distance_to(anchor.origin) <= 0.001, "FT17A2 the arms sit on the gun anchor with no extra nudge")


func _test_hands() -> void:
	var left := _hand_in_sniper("LeftHand")
	var right := _hand_in_sniper("RightHand")
	_expect(left.distance_to(Vector3(-0.048076, 0.026745, -0.433913)) <= 0.02, "FT17A2 the left hand is on the handguard (%s)" % left)
	_expect(right.distance_to(Vector3(0.034, 0.013859, 0.058849)) <= 0.02, "FT17A2 the right hand is on the grip (%s)" % right)
	_expect(left.y > 0.0, "FT17A2 the left hand stays above the bottom of the rifle")


func _hand_in_sniper(bone_name: String) -> Vector3:
	var arms := _player.player_arms_node()
	var skeleton := arms.find_child("Skeleton3D", true, false) as Skeleton3D
	var sniper := _player.get_node("CameraPivot/Camera3D/Rifle/SniperViewmodel") as Node3D
	_player.force_update_transform()
	var index := skeleton.find_bone(bone_name)
	var world := skeleton.global_transform * skeleton.get_bone_global_pose(index)
	return sniper.global_transform.affine_inverse() * world.origin


func _expect(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
